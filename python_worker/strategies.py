from typing import Dict, List

CHANNEL_ENTRY_URLS: Dict[str, str] = {
    "olx": "https://www.olx.com.br/anunciar",
    "facebook_marketplace": "https://www.facebook.com/marketplace/create/item",
    "instagram_graph": "https://www.instagram.com/",
    "linkedin": "https://www.linkedin.com/feed/",
    "google_business_profile": "https://business.google.com/locations",
    "mercado_livre": "https://www.mercadolivre.com.br/anunciar",
    "enjoei": "https://www.enjoei.com.br/quero-vender",
    "shopee": "https://seller.shopee.com.br/portal/product/new",
    "amazon": "https://sellercentral.amazon.com.br/abis/listing/syh",
    "tiktok_publish": "https://www.tiktok.com/creator-center/upload",
    "youtube": "https://studio.youtube.com/",
    "x_twitter": "https://x.com/compose/post",
    "pinterest": "https://www.pinterest.com/pin-creation-tool/",
    "kwai": "https://www.kwai.com/",
    "hotmart": "https://app.hotmart.com/products",
    "kiwify": "https://dashboard.kiwify.com.br/products",
    "eduzz": "https://orbita.eduzz.com/",
    "webmotors": "https://www.webmotors.com.br/vender",
    "icarros": "https://www.icarros.com.br/anunciar",
    "mobiauto": "https://www.mobiauto.com.br/vender",
    "zap_imoveis": "https://www.zapimoveis.com.br/anunciar",
    "vivareal": "https://www.vivareal.com.br/anunciar",
    "quintoandar": "https://www.quintoandar.com.br/anunciar-imovel",
    "imovelweb": "https://www.imovelweb.com.br/anunciar",
    "chaves_na_mao": "https://www.chavesnamao.com.br/anunciar",
    "vagas_com": "https://www.vagas.com.br/empresas",
    "infojobs": "https://www.infojobs.com.br/empresas",
    "whatsapp_broadcast": "https://web.whatsapp.com/",
}


def resolve_channel_url(channel_id: str) -> str:
    return CHANNEL_ENTRY_URLS.get(channel_id.strip().lower(), "")


def list_supported_channels() -> List[Dict[str, str]]:
    return [
        {"channel_id": cid, "entry_url": url}
        for cid, url in CHANNEL_ENTRY_URLS.items()
    ]
