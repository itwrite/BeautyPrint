from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    ai_service_shared_secret: str = "dev-only-shared-secret-change-me"
    ai_signature_max_skew: int = 300
    host: str = "0.0.0.0"
    port: int = 8090
    mock_process_delay_seconds: float = 0.2


settings = Settings()
