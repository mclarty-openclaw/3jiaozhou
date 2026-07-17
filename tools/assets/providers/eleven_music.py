from .base import ProviderAdapter


class ElevenMusicProvider(ProviderAdapter):
    name = "eleven_music"
    env_var = "ELEVENLABS_API_KEY"
    quota_hint = "Confirm music-generation quota and loop duration before submitting."
    requires_output = True

    def build_request(self, prompt, key):
        return {
            "method": "POST",
            "url": "https://api.elevenlabs.io/v1/music",
            "headers": {"xi-api-key": key, "Content-Type": "application/json"},
            "payload": {
                "prompt": prompt,
                "music_length_ms": 90000,
                "force_instrumental": True,
            },
        }
