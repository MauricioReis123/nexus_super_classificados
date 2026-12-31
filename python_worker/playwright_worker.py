import asyncio
import base64
import os
import random
import time
from collections import defaultdict, deque
from pathlib import Path
from typing import Deque, Dict, Tuple

from models import PublishJobRequest, PublishJobResult
from strategies import resolve_channel_url

BASE_PROFILES_DIR = Path(os.getenv("OMNI_RPA_PROFILES_DIR", "./rpa_profiles")).resolve()
BASE_PROFILES_DIR.mkdir(parents=True, exist_ok=True)


class AntiBanRateLimiter:
    """Controle estrito de cadência por (owner_session_key, channel_id) para evitar bloqueios."""

    def __init__(self) -> None:
        self._history: Dict[Tuple[str, str], Deque[float]] = defaultdict(deque)
        self._last_run: Dict[Tuple[str, str], float] = {}

    def check_allowed(self, owner_key: str, channel_id: str, hourly: int, daily: int, min_delay_sec: int) -> Tuple[bool, str]:
        now = time.time()
        bucket = self._history[(owner_key, channel_id)]
        while bucket and now - bucket[0] > 86400:
            bucket.popleft()

        last_ts = self._last_run.get((owner_key, channel_id), 0.0)
        if min_delay_sec > 0 and now - last_ts < min_delay_sec:
            wait_left = int(min_delay_sec - (now - last_ts))
            return False, f"Cooldown anti-ban ativo: aguarde {wait_left}s antes do próximo disparo."

        recent_hour = sum(1 for ts in bucket if now - ts <= 3600)
        if recent_hour >= hourly:
            return False, f"Limite horário anti-ban atingido ({hourly}/h para {channel_id})."

        if len(bucket) >= daily:
            return False, f"Limite diário anti-ban atingido ({daily}/dia para {channel_id})."

        return True, "ok"

    def record_execution(self, owner_key: str, channel_id: str) -> None:
        now = time.time()
        self._history[(owner_key, channel_id)].append(now)
        self._last_run[(owner_key, channel_id)] = now


class IsolatedPlaywrightRunner:
    """Executa fluxos em browser persistente isolado por usuário/dono + canal."""

    def __init__(self) -> None:
        self.limiter = AntiBanRateLimiter()

    def session_dir(self, owner_key: str, channel_id: str) -> Path:
        safe_owner = "".join(c for c in owner_key if c.isalnum() or c in ("_", "-")) or "default"
        safe_chan = "".join(c for c in channel_id if c.isalnum() or c in ("_", "-")) or "channel"
        target = (BASE_PROFILES_DIR / f"{safe_owner}__{safe_chan}").resolve()
        if BASE_PROFILES_DIR not in target.parents:
            raise ValueError("Resolved profile path escapes base directory")
        target.mkdir(parents=True, exist_ok=True)
        return target

    def check_session_status(self, owner_key: str, channel_id: str) -> Dict[str, str]:
        p = self.session_dir(owner_key, channel_id)
        has_state = any(p.iterdir())
        return {
            "owner_session_key": owner_key,
            "channel_id": channel_id,
            "profile_exists": "true" if has_state else "false",
            "entry_url": resolve_channel_url(channel_id),
        }

    async def _prefill_common_fields(self, page, req: PublishJobRequest) -> int:
        filled = 0
        title_selectors = ['input[name*="title" i]', 'input[placeholder*="título" i]', 'input[placeholder*="title" i]']
        for sel in title_selectors:
            loc = page.locator(sel).first
            if await loc.count() > 0:
                await loc.fill(req.title[:120])
                filled += 1
                break
        desc_selectors = ['textarea', '[contenteditable="true"]']
        body_text = f"{req.title}\n\n{req.copy_text}" + (f"\nValor: {req.price_label}" if req.price_label else "") + (f"\n{req.target_url}" if req.target_url else "")
        for sel in desc_selectors:
            loc = page.locator(sel).first
            if await loc.count() > 0:
                await loc.fill(body_text[:2800])
                filled += 1
                break
        if req.price_label:
            price_loc = page.locator('input[name*="price" i], input[name*="preco" i], input[placeholder*="preço" i]').first
            if await price_loc.count() > 0:
                await price_loc.fill("".join(c for c in req.price_label if c.isdigit() or c in ".,") or req.price_label)
                filled += 1
        return filled

    async def execute_publish(self, req: PublishJobRequest) -> PublishJobResult:
        allowed, reason = self.limiter.check_allowed(
            req.owner_session_key,
            req.channel_id,
            req.rate_policy.hourly,
            req.rate_policy.daily,
            req.rate_policy.min_delay_sec,
        )
        if not allowed:
            return PublishJobResult(
                job_id=req.job_id,
                channel_id=req.channel_id,
                owner_session_key=req.owner_session_key,
                status="throttled_wait",
                detail=reason,
            )

        target_url = resolve_channel_url(req.channel_id)
        if not target_url:
            return PublishJobResult(
                job_id=req.job_id,
                channel_id=req.channel_id,
                owner_session_key=req.owner_session_key,
                status="failed",
                detail=f"Canal '{req.channel_id}' não possui rota RPA mapeada.",
            )

        try:
            from playwright.async_api import async_playwright
        except ImportError:
            return PublishJobResult(
                job_id=req.job_id,
                channel_id=req.channel_id,
                owner_session_key=req.owner_session_key,
                status="requires_action",
                detail="Playwright não instalado neste host. Execute pip install -r requirements.txt && playwright install chromium.",
            )

        profile_path = self.session_dir(req.owner_session_key, req.channel_id)
        headless = os.getenv("OMNI_RPA_HEADLESS", "true").lower() != "false"

        try:
            async with async_playwright() as pw:
                context = await pw.chromium.launch_persistent_context(
                    user_data_dir=str(profile_path),
                    headless=headless,
                    viewport={"width": 1280, "height": 840},
                    locale="pt-BR",
                )
                page = context.pages[0] if context.pages else await context.new_page()
                await page.goto(target_url, wait_until="domcontentloaded", timeout=30000)
                await asyncio.sleep(random.uniform(1.2, 2.5 + min(3.0, req.rate_policy.jitter_sec * 0.1)))

                current_url = page.url.lower()
                html_snippet = (await page.content())[:6000].lower()
                needs_login = any(k in current_url for k in ["login", "signin", "entrar", "checkpoint", "auth", "accounts/login"])
                has_captcha = any(k in html_snippet for k in ["captcha", "recaptcha", "hcaptcha", "verificação em duas etapas", "qr code"])

                if needs_login or has_captcha:
                    await context.close()
                    return PublishJobResult(
                        job_id=req.job_id,
                        channel_id=req.channel_id,
                        owner_session_key=req.owner_session_key,
                        status="requires_action",
                        detail="Sessão requer login inicial, QR Code, 2FA ou CAPTCHA no perfil persistente deste canal.",
                        external_url=page.url,
                    )

                filled_fields = await self._prefill_common_fields(page, req)
                png_bytes = await page.screenshot(type="png")
                shot_b64 = base64.b64encode(png_bytes).decode("ascii")[:2048]
                self.limiter.record_execution(req.owner_session_key, req.channel_id)
                final_url = page.url
                await context.close()
                return PublishJobResult(
                    job_id=req.job_id,
                    channel_id=req.channel_id,
                    owner_session_key=req.owner_session_key,
                    status="rpa_completed",
                    detail=f"Sessão autenticada validada e anúncio Nexus pré-preenchido ({filled_fields} campos) com cadência anti-ban.",
                    external_url=final_url,
                    metadata={
                        "listing_id": req.listing_id,
                        "category": req.category,
                        "subcategory": req.subcategory,
                        "condition": req.condition,
                        "city": req.city,
                        "filled_fields": str(filled_fields),
                        "screenshot_prefix_b64": shot_b64,
                    },
                )
        except Exception as exc:
            return PublishJobResult(
                job_id=req.job_id,
                channel_id=req.channel_id,
                owner_session_key=req.owner_session_key,
                status="failed",
                detail=f"Falha controlada no worker RPA: {exc}",
            )
