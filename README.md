# ECGx — Plataforma de IA Médica para Interpretação de ECG

Nosso projeto desenvolve uma plataforma de **inteligência artificial médica** integrada a um aplicativo **Flutter multiplataforma e offline**, capaz de **analisar automaticamente eletrocardiogramas (ECGs)** usando um modelo de **aprendizado profundo treinado no banco PTB‑XL**. A ferramenta gera **interpretações com confiança probabilística**, permite **visualização e download do traçado em alta definição** e apresenta um **resumo educacional gerado por IA** (se habilitado), democratizando o acesso a análises cardiológicas — inclusive em cenários com baixa conectividade.

> Aviso: Este software é destinado a fins educacionais e de pesquisa. **Não é um dispositivo médico**, **não fornece diagnóstico, prescrição ou conduta**.

## Requisitos
- Python 3.8+
- Flutter 3.x
- PTB‑XL local (não incluso no repositório)
- Artefatos do modelo compatíveis (pesos .pth, standard_scaler.pkl, mlb.pkl)

## Instalação do Backend
```bash
cd backend
python3 -m venv venv
source venv/bin/activate
pip install -r requirements-pip.txt
cp .env.example .env
# Edite .env com seus caminhos locais (PTB‑XL, artefatos do modelo, etc.)
./run_api.sh
# Testes:
curl http://127.0.0.1:8000/healthz
curl http://127.0.0.1:8000/classes
```

## Execução do App Flutter
```bash
# Na raiz do projeto (onde está pubspec.yaml e a pasta lib/)
flutter pub get
flutter run
# Android emulador: baseUrl = http://10.0.2.2:8000
# Desktop/Web:       baseUrl = http://127.0.0.1:8000
# Dispositivo físico: baseUrl = http://SEU_IP_LAN:8000 (abra a porta no firewall/roteador)
```

## Endpoints principais (FastAPI)
- `GET /healthz`
- `GET /classes`
- `POST /infer/by-ecg-id`
- `GET /ptbxl/labels/{ecg_id}?translate=pt` (tradução opcional se OPENAI_API_KEY setada)
- `GET /ptbxl/plot/{ecg_id}` (PNG)
- `GET /ptbxl/plot/download/{ecg_id}` (força download)
- `POST /explain` (nota educacional — não diagnóstica)

## Classes do modelo (10)
`NORM, SBRAD, SR, SARRH, ABQRS, VCLVH, IVCD, LVH, SVARR, PVC`.

## Configuração do LLM (opcional)
No arquivo `backend/.env`, defina:
```
OPENAI_API_KEY=sk-...
OPENAI_MODEL=gpt-4o-mini
```
Sem chave, o backend retorna mensagens educativas estáticas.

## Dados (PTB‑XL)
Baixe separadamente (licença própria) e aponte `ECGDX_DATA_ROOT` para a pasta com:
`ptbxl_database.csv`, `scp_statements.csv`, `records100/`, `records500/`.

## Licença
Sugestão: **MIT License** para este repositório. Respeite as licenças de terceiros (PTB‑XL, ecg_plot, etc.).
