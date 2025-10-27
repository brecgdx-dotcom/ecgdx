# ECGx — Plataforma de IA Médica para Interpretação de ECG

Nosso projeto desenvolve uma plataforma de **inteligência artificial médica** integrada a um aplicativo **Flutter multiplataforma e offline**, capaz de **analisar automaticamente eletrocardiogramas (ECGs)** usando um modelo de **aprendizado profundo treinado no banco PTB‑XL**. A ferramenta gera **interpretações com confiança probabilística**, permite **visualização e download do traçado em alta definição** e apresenta um **resumo educacional gerado por IA** (se habilitado), democratizando o acesso a análises cardiológicas — inclusive em cenários com baixa conectividade.

> Aviso: Este software é destinado a fins educacionais e de pesquisa. **Não é um dispositivo médico**, **não fornece diagnóstico, prescrição ou conduta**. Sempre confirme achados com profissionais habilitados.

## Visão Geral

- Backend em **FastAPI**:
  - Carrega o modelo (xresnet1d101, 10 classes).
  - Inferência por `ecg_id` do PTB‑XL.
  - Geração de PNG do traçado com limpeza BioSPPy/NeuroKit2.
  - Rótulos do PTB‑XL (com opção de tradução automática da narrativa para PT‑BR).
  - Resumo educacional via LLM (OpenAI, opcional; sem orientação clínica).
- App **Flutter** (UI PT‑BR + alternância PT/EN):
  - Exibe top‑k predições com probabilidades.
  - Mostra rótulos do PTB‑XL (≥50) e narrativa original/traduzida.
  - Abre e baixa o traçado do ECG em PNG.
  - Gera nota educacional (se LLM habilitado).

## Requisitos

- Python 3.8+
- Flutter 3.x
- PTB‑XL local (não incluso neste repositório)
- Artefatos do modelo compatíveis: pesos `.pth`, `standard_scaler.pkl`, `mlb.pkl` (não inclusos)

## Instalação do Backend

```bash
cd backend
python3 -m venv venv
source venv/bin/activate
pip install -r requirements-pip.txt
cp .env.example .env
# Edite .env com seus caminhos locais (PTB‑XL, artefatos do modelo, etc.)
./run_api.sh
# Teste:
curl http://127.0.0.1:8000/healthz
curl http://127.0.0.1:8000/classes
```

## Execução do App Flutter

```bash
# Na raiz (onde estão pubspec.yaml e lib/)
flutter pub get
flutter run
# Emulador Android: baseUrl = http://10.0.2.2:8000
# Desktop/Web:      baseUrl = http://127.0.0.1:8000
# Dispositivo físico: baseUrl = http://SEU_IP_LAN:8000 (abra a porta 8000 no firewall)
```

## Endpoints (FastAPI)

- `GET /healthz`
- `GET /classes`
- `POST /infer/by-ecg-id`
- `GET /ptbxl/labels/{ecg_id}?translate=pt` (requer OPENAI_API_KEY para tradução)
- `GET /ptbxl/plot/{ecg_id}` (PNG do traçado)
- `GET /ptbxl/plot/download/{ecg_id}` (força download)
- `POST /explain` (nota educacional — não diagnóstica)

## Classes previstas pelo modelo (10)

`NORM, SBRAD, SR, SARRH, ABQRS, VCLVH, IVCD, LVH, SVARR, PVC`.

## Dados (PTB‑XL)

- Este repositório **não** inclui o dataset. Baixe via [PhysioNet (PTB‑XL)](https://physionet.org/content/ptb-xl/), conforme a licença (normalmente **ODC‑By 1.0**).
- Aponte `ECGDX_DATA_ROOT` para a pasta contendo:
  - `ptbxl_database.csv`, `scp_statements.csv`, `records100/`, `records500/`.
- Atribuição obrigatória (ver “Data License & Attribution”):
  - Cite “Wagner et al., Scientific Data (2020)” e o DOI do dataset; cite “Strodthoff et al., JBHI (2021)” ao reportar resultados.

## Licenças e Créditos

- Este repositório é distribuído sob **GPL‑3.0‑or‑later** (veja o arquivo `LICENSE`).
- Inclui/depende de:
  - `ecg_ptbxl_benchmarking` (código): **GPL‑3.0** — projeto: [helme/ecg_ptbxl_benchmarking](https://github.com/helme/ecg_ptbxl_benchmarking/). Ao incorporar este código, o trabalho combinado deve ser compatível com GPL.
  - `ecg-plot` (PyPI): **MIT** — projeto: [dy1901/ecg_plot](https://github.com/dy1901/ecg_plot). Texto da licença em `THIRD_PARTY_LICENSES.md`.
  - `PTB‑XL` (dados): **ODC‑By 1.0** (via PhysioNet). Não redistribuímos dados; ver `DATA_LICENSE_AND_ATTRIBUTION.md`.

> Observação legal: Por incluir código GPL do `ecg_ptbxl_benchmarking`, adotamos **GPL‑3.0‑or‑later** neste repositório. Em caso de dúvidas, consulte assessoria jurídica.

## Citações

- Strodthoff N, Wagner P, Schaeffter T, Samek W. “Deep Learning for ECG Analysis: Benchmarks and Insights from PTB‑XL.” IEEE JBHI, 2021. DOI: 10.1109/jbhi.2020.3022989  
- Wagner P, Strodthoff N, et al. “PTB‑XL, a large publicly available electrocardiography dataset.” Scientific Data, 2020. DOI: 10.1038/s41597-020-0495-6  
- PhysioNet entry: DOI 10.13026/qgmg-0d46

## Aviso de Responsabilidade

Este software e a nota gerada por IA têm caráter **educacional**. Não constituem diagnóstico, prescrição, indicação/contraindicação ou conduta clínica. O uso é de responsabilidade do usuário.
