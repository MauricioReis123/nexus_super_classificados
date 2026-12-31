import hmac
import os
from typing import Dict, List

from fastapi import Depends, FastAPI, Header, HTTPException

from models import PublishJobRequest, PublishJobResult
from playwright_worker import IsolatedPlaywrightRunner
from strategies import list_supported_channels

app = FastAPI(title="Nexus Super Classificados — Hybrid Marketing Worker", version="2.0.0")
runner = IsolatedPlaywrightRunner()
job_store: Dict[str, PublishJobResult] = {}


def verify_worker_secret(x_worker_secret: str = Header(default="")) -> None:
    expected = os.getenv("OMNI_PYTHON_WORKER_SECRET", "").strip()
    if expected and not hmac.compare_digest(x_worker_secret, expected):
        raise HTTPException(status_code=401, detail="Invalid worker secret")


@app.get("/health")
async def health() -> Dict[str, str]:
    return {"status": "ok", "service": "nexus_classificados_python_worker"}


@app.get("/channels")
async def supported_channels() -> Dict[str, List[Dict[str, str]]]:
    return {"channels": list_supported_channels()}


@app.get("/sessions/{owner_key}/{channel_id}", dependencies=[Depends(verify_worker_secret)])
async def session_status(owner_key: str, channel_id: str) -> Dict[str, str]:
    return runner.check_session_status(owner_key, channel_id)


@app.post("/publish", response_model=PublishJobResult, dependencies=[Depends(verify_worker_secret)])
async def publish_job(req: PublishJobRequest) -> PublishJobResult:
    result = await runner.execute_publish(req)
    job_store[req.job_id] = result
    return result


@app.get("/jobs/{job_id}", response_model=PublishJobResult, dependencies=[Depends(verify_worker_secret)])
async def get_job_status(job_id: str) -> PublishJobResult:
    if job_id not in job_store:
        raise HTTPException(status_code=404, detail="Job not found")
    return job_store[job_id]
