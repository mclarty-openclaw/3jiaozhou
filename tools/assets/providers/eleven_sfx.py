from .base import ProviderAdapter


class ElevenSfxProvider(ProviderAdapter):
    name = "eleven_sfx"
    env_var = "ELEVENLABS_API_KEY"
    quota_hint = "Confirm ElevenLabs character quota; one approved master precedes variations."
    requires_output = True

    def build_request(self, prompt, key):
        return {
            "method": "POST",
            "url": "https://api.elevenlabs.io/v1/sound-generation",
            "headers": {"xi-api-key": key, "Content-Type": "application/json"},
            "payload": {
                "text": prompt,
                "duration_seconds": 2.0,
                "loop": False,
                "model_id": "eleven_text_to_sound_v2",
            },
        }
