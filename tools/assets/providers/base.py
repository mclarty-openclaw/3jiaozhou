from __future__ import annotations

import hashlib
import json
import os
import pathlib
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone


class ProviderAdapter:
    name = "provider"
    env_var = ""
    quota_hint = "Review provider quota before submission."
    max_retries = 2
    supports_remote = True
    requires_output = False

    def __init__(self, transport=None, job_directory="build/asset_jobs", retry_delay=0.25):
        self.transport = transport or self._default_transport
        self.job_directory = job_directory
        self.retry_delay = retry_delay

    def submit(self, asset_id, prompt="", output_path=None, dry_run=False):
        if dry_run:
            return self._finish(self._result(asset_id, "planned", "dry_run", attempts=0))
        if not self.supports_remote:
            return self._finish(self._result(asset_id, "blocked", self.blocked_reason(), attempts=0))
        key = os.getenv(self.env_var, "") if self.env_var else ""
        if self.env_var and not key:
            return self._finish(self._result(
                asset_id, "blocked", f"missing environment variable {self.env_var}", attempts=0
            ))
        if not str(prompt).strip():
            return self._finish(self._result(asset_id, "blocked", "explicit generation prompt is required", attempts=0))
        if self.requires_output and output_path is None:
            return self._finish(self._result(asset_id, "blocked", "explicit output path is required", attempts=0))

        request = self.build_request(prompt, key)
        try:
            result, attempts = self.with_retries(
                lambda: self._successful_result(asset_id, self._send(request), output_path, attempts=0)
            )
            result["attempts"] = attempts
        except Exception as error:
            result = self._result(asset_id, "failed", str(error), attempts=self.max_retries + 1)
        return self._finish(result)

    def build_request(self, prompt, key):
        raise NotImplementedError

    def blocked_reason(self):
        return "remote submission is unavailable"

    def with_retries(self, operation):
        last_error = None
        for attempt in range(1, self.max_retries + 2):
            try:
                return operation(), attempt
            except Exception as error:  # provider failures are recorded, never hidden
                last_error = str(error)
                if attempt <= self.max_retries and self.retry_delay:
                    time.sleep(self.retry_delay * attempt)
        raise RuntimeError(last_error or "provider request failed")

    def _send(self, request):
        response = self.transport(request)
        status_code = int(response.get("status_code", 0))
        if status_code < 200 or status_code >= 300:
            raise RuntimeError(f"provider returned HTTP {status_code}")
        return response

    def _successful_result(self, asset_id, response, output_path, attempts):
        json_data = response.get("json") or {}
        headers = {str(key).lower(): value for key, value in response.get("headers", {}).items()}
        provider_job_id = json_data.get("result") or json_data.get("id") or headers.get("song-id")
        body = response.get("body", b"")
        output_sha256 = ""
        output = ""
        if body and output_path is not None:
            target = pathlib.Path(output_path)
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(body)
            output = str(target)
            output_sha256 = hashlib.sha256(body).hexdigest()
        if not provider_job_id and not output_sha256:
            raise RuntimeError("provider response contained neither a job id nor generated output")
        result = self._result(
            asset_id,
            "generated" if output_sha256 else "submitted",
            "provider response validated",
            attempts=attempts,
        )
        if provider_job_id:
            result["provider_job_id"] = str(provider_job_id)
        if output_sha256:
            result["output"] = output
            result["output_sha256"] = output_sha256
        return result

    def _default_transport(self, request):
        payload = request.get("payload")
        encoded = json.dumps(payload).encode("utf-8") if payload is not None else None
        http_request = urllib.request.Request(
            request["url"], data=encoded, headers=request["headers"], method=request.get("method", "POST")
        )
        try:
            with urllib.request.urlopen(http_request, timeout=60) as response:
                body = response.read()
                headers = dict(response.headers.items())
                content_type = response.headers.get("Content-Type", "")
                parsed = json.loads(body.decode("utf-8")) if "json" in content_type else None
                return {
                    "status_code": response.status,
                    "headers": headers,
                    "body": body if parsed is None else b"",
                    "json": parsed,
                }
        except urllib.error.HTTPError as error:
            raise RuntimeError(f"provider returned HTTP {error.code}") from error

    def record_job(self, record):
        root = pathlib.Path(__file__).resolve().parents[3]
        target_directory = pathlib.Path(self.job_directory)
        if not target_directory.is_absolute():
            target_directory = root / target_directory
        target_directory.mkdir(parents=True, exist_ok=True)
        path = target_directory / f"{self.name}.jsonl"
        with path.open("a", encoding="utf-8") as handle:
            handle.write(json.dumps(record, ensure_ascii=False) + "\n")
        return path

    def _finish(self, result):
        result["recorded_at"] = datetime.now(timezone.utc).isoformat()
        self.record_job(result)
        return result

    def _result(self, asset_id, status, reason, attempts):
        return {
            "asset_id": asset_id,
            "provider": self.name,
            "status": status,
            "reason": reason,
            "attempts": attempts,
            "max_retries": self.max_retries,
            "quota_hint": self.quota_hint,
        }
