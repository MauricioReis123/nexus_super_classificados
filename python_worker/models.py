from typing import Any, Dict, List, Literal, Optional
from pydantic import BaseModel, Field


class RatePolicy(BaseModel):
    hourly: int = Field(default=3, ge=1, le=60)
    daily: int = Field(default=12, ge=1, le=300)
    min_delay_sec: int = Field(default=120, ge=0, le=3600)
    jitter_sec: int = Field(default=15, ge=0, le=120)


class PublishJobRequest(BaseModel):
    job_id: str
    channel_id: str
    owner_session_key: str  # Ex: "user_123" or "owner_app"
    entity_kind: str = "product"
    listing_id: str = ""
    category: str = ""
    subcategory: str = ""
    condition: str = ""
    tags: List[str] = Field(default_factory=list)
    dynamic_specs: Dict[str, Any] = Field(default_factory=dict)
    title: str
    copy_text: str
    price_label: str = ""
    city: str = ""
    target_url: str = ""
    media_paths: List[str] = Field(default_factory=list)
    whatsapp_recipients: List[str] = Field(default_factory=list)
    rate_policy: RatePolicy = Field(default_factory=RatePolicy)


class PublishJobResult(BaseModel):
    job_id: str
    channel_id: str
    owner_session_key: str
    status: Literal[
        "rpa_completed",
        "queued",
        "throttled_wait",
        "requires_action",
        "failed",
    ]
    detail: str
    external_url: Optional[str] = None
    metadata: Dict[str, str] = Field(default_factory=dict)
