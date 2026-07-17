from .base import ProviderAdapter


class CodexImagegenProvider(ProviderAdapter):
    name = "codex_imagegen"
    env_var = ""
    quota_hint = "Codex imagegen runs through the built-in tool and requires human review before approval."
    supports_remote = False

    def blocked_reason(self):
        return "requires Codex built-in imagegen tool; Python pipeline cannot claim generation success"
