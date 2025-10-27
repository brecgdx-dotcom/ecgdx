#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# Carrega variáveis locais, se existir backend/.env
if [ -f ".env" ]; then
  # shellcheck disable=SC2046
  export $(grep -v '^#' .env | xargs -d $'\n' || true)
fi

# NUNCA defina chaves aqui. Use backend/.env:
# OPENAI_API_KEY=sk-...   # <- coloque em .env (não versionado)
# OPENAI_MODEL=gpt-4o-mini

# Ativa venv se existir
if [ -f "venv/bin/activate" ]; then
  source venv/bin/activate
fi

# Dependências mínimas (instala se faltar)
python - <<'PY' >/dev/null 2>&1 || pip install fastapi==0.110.0 uvicorn==0.29.0
import fastapi, uvicorn
PY

python - <<'PY' >/dev/null 2>&1 || pip install ecg-plot==0.2.8 neurokit2==0.2.7 wfdb==4.1.2
import ecg_plot, neurokit2, wfdb
PY

if [[ -n "${OPENAI_API_KEY:-}" ]]; then
  python - <<'PY' >/dev/null 2>&1 || pip install "openai>=1.0.0"
import openai
PY
fi

exec uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
