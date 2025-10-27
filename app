import os
from pathlib import Path

def _req_env(name: str) -> str:
    v = os.getenv(name)
    if not v:
        raise EnvironmentError(f"Missing required environment variable: {name}")
    return v

# Required: where your downloaded repo lives (with code/, output/, etc.)
REPO_ROOT = Path(_req_env("ECGDX_REPO_ROOT")).expanduser().resolve()
# Required: PTB-XL data root (folder containing ptbxl_database.csv, records100, records500, scp_statements.csv)
DATA_ROOT = Path(_req_env("ECGDX_DATA_ROOT")).expanduser().resolve()
# Required: model root directory containing models/<model_name>.pth
MODEL_ROOT = Path(_req_env("ECGDX_MODEL_ROOT")).expanduser().resolve()
# Required: scaler and mlb from the same experiment as the weights
SCALER_PATH = Path(_req_env("ECGDX_SCALER_PATH")).expanduser().resolve()
MLB_PATH = Path(_req_env("ECGDX_MLB_PATH")).expanduser().resolve()

# Optional
MODEL_NAME = os.getenv("ECGDX_MODEL_NAME", "fastai_xresnet1d101")
FS = int(os.getenv("ECGDX_FS", "100"))  # sampling rate used in training (exp0 used 100)

# Optional LLM settings (for /explain); if not set, endpoint returns a static stub.
OPENAI_API_KEY = os.getenv("OPENAI_API_KEY", "")
OPENAI_MODEL = os.getenv("OPENAI_MODEL", "gpt-4o-mini")
