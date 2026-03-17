import os
from dotenv import load_dotenv
from pydantic_settings import BaseSettings

load_dotenv()

class Settings(BaseSettings):
    APP_NAME: str = "AI Companion"
    DATABASE_URL: str = "sqlite:///./companion.db"
    MODEL_PATH: str = os.getenv("MODEL_PATH", "models/phi-3-mini-4k-instruct.Q4_K_M.gguf")
    
    class Config:
        env_file = ".env"
        extra = "ignore"

settings = Settings()
