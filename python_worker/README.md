# Nexus Super Classificados — Python Hybrid Marketing Worker (FastAPI + Playwright Anti-Ban)

Microserviço opcional para replicação automática de anúncios (Produtos, Veículos, Imóveis, Serviços e Vagas) em navegadores persistentes e isolados (`user_<id>__<channel>` vs `owner_app__<channel>`) acionado pelo backend seguro PHP (`backend_php/services/inteligence_marketing_service.php`).

## Portais Suportados
- Produtos & Gerais: `olx`, `facebook_marketplace`, `mercado_livre`, `enjoei`
- Veículos: `webmotors`, `icarros`, `mobiauto`
- Imóveis: `zap_imoveis`, `vivareal`, `quintoandar`, `imovelweb`, `chaves_na_mao`
- Vagas & Oportunidades: `vagas_com`, `infojobs`

## Instalação e Execução

```bash
python -m venv .venv
source .venv/bin/activate  # No Windows: .venv\Scripts\activate
pip install -r requirements.txt
playwright install chromium

export OMNI_PYTHON_WORKER_SECRET="troque-por-um-segredo-forte"
export OMNI_RPA_HEADLESS="true"
uvicorn main:app --host 127.0.0.1 --port 8090
```

## Endpoints & Segurança Anti-Ban
- `GET /health` • `GET /channels` • `POST /publish` • `GET /jobs/{job_id}`
- Perfis persistentes separados em `./rpa_profiles/<owner_session_key>__<channel_id>/`.
- Cadência máxima por hora e por dia + intervalo mínimo entre disparos (`throttled_wait`).
- Detecção automática de telas de login, 2FA ou CAPTCHA retornando `requires_action` para intervenção segura do anunciante/dono.
