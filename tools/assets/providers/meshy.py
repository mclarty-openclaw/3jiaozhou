from __future__ import annotations

import hashlib
import os
import pathlib
import time

from .base import ProviderAdapter


class MeshyProvider(ProviderAdapter):
    name = "meshy"
    env_var = "MESHY_API_KEY"
    quota_hint = "Confirm Meshy credits and the per-model triangle budget before submitting."

    def __init__(self, poll_attempts=60, poll_delay=5.0, **kwargs):
        super().__init__(**kwargs)
        self.poll_attempts = poll_attempts
        self.poll_delay = poll_delay

    def build_request(self, prompt, key):
        return {
            "method": "POST",
            "url": "https://api.meshy.ai/openapi/v2/text-to-3d",
            "headers": {"Authorization": f"Bearer {key}", "Content-Type": "application/json"},
            "payload": {
                "mode": "preview",
                "prompt": prompt,
                "model_type": "lowpoly",
                "target_formats": ["glb"],
            },
        }

    def submit(self, asset_id, prompt="", output_path=None, dry_run=False):
        if dry_run or not os.getenv(self.env_var):
            return super().submit(asset_id, prompt=prompt, output_path=output_path, dry_run=dry_run)
        if output_path is None:
            return self._finish(self._result(asset_id, "blocked", "explicit GLB output path is required", attempts=0))

        submitted = super().submit(asset_id, prompt=prompt, output_path=None, dry_run=False)
        if submitted["status"] != "submitted":
            return submitted
        job_id = submitted["provider_job_id"]
        key = os.environ[self.env_var]
        task = None
        poll_request = {
            "method": "GET",
            "url": f"https://api.meshy.ai/openapi/v2/text-to-3d/{job_id}",
            "headers": {"Authorization": f"Bearer {key}"},
            "payload": None,
        }
        try:
            for poll_index in range(1, self.poll_attempts + 1):
                response, _attempts = self.with_retries(lambda: self._send(poll_request))
                task = response.get("json") or {}
                status = str(task.get("status", "")).upper()
                if status == "SUCCEEDED":
                    break
                if status in {"FAILED", "CANCELED"}:
                    reason = (task.get("task_error") or {}).get("message") or f"Meshy task {status.lower()}"
                    return self._finish(self._result(asset_id, "failed", reason, attempts=submitted["attempts"]))
                if self.poll_delay:
                    time.sleep(self.poll_delay)
            else:
                return self._finish(self._result(
                    asset_id, "failed", "Meshy task polling timed out", attempts=submitted["attempts"]
                ))

            glb_url = (task.get("model_urls") or {}).get("glb")
            if not glb_url:
                raise RuntimeError("Meshy succeeded without a GLB download URL")
            download_request = {"method": "GET", "url": glb_url, "headers": {}, "payload": None}
            download, _attempts = self.with_retries(lambda: self._send(download_request))
            body = download.get("body", b"")
            if not body:
                raise RuntimeError("Meshy GLB download was empty")
            target = pathlib.Path(output_path)
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(body)
            result = self._result(
                asset_id, "generated", "Meshy task completed and GLB downloaded", attempts=submitted["attempts"]
            )
            result.update({
                "provider_job_id": job_id,
                "polls": poll_index,
                "output": str(target),
                "output_sha256": hashlib.sha256(body).hexdigest(),
            })
            return self._finish(result)
        except Exception as error:
            return self._finish(self._result(
                asset_id, "failed", str(error), attempts=submitted["attempts"]
            ))
