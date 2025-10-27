from fastapi import FastAPI, HTTPException, Response, Query
from fastapi.middleware.cors import CORSMiddleware
from typing import Dict, Optional

from .config import FS
from .schemas import (
    InferByEcgIdRequest, InferBySignalRequest, InferResponse,
    ExplainRequest, ExplainResponse, LabelProb, PtBxlLabelsResponse,
)
from .model_server import (
    load_by_ecg_id, coerce_signal_2d, predict_batch, topk_and_threshold,
    CLASSES, get_ptbxl_labels, generate_plot_png_bytes, compute_basic_features,
)
# Import functions directly to avoid attribute lookup issues
from .llm import build_messages, call_openai, translate_text

app = FastAPI(title="ECGx Backend", version="0.5.2")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

DISCLAIMER = (
    "Esta saída é gerada por máquina para fins educacionais e não constitui diagnóstico médico. "
    "Não utilize para decisões clínicas. Procure um profissional habilitado."
)

@app.get("/healthz")
def healthz() -> Dict[str, str]:
    return {"status": "ok"}

@app.get("/classes")
def get_classes() -> Dict[str, object]:
    return {"fs": FS, "num_classes": len(CLASSES), "classes": CLASSES}

@app.post("/infer/by-ecg-id", response_model=InferResponse)
def infer_by_ecg_id(req: InferByEcgIdRequest):
    fs = req.fs or FS
    try:
        sig = load_by_ecg_id(req.ecg_id, fs)
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))
    probs = predict_batch([sig], fs)
    topk, thr_list = topk_and_threshold(probs, k=5, thr=0.5)
    return InferResponse(
        fs=fs, classes=CLASSES,
        topk=[LabelProb(**x) for x in topk],
        thresholded=[LabelProb(**x) for x in thr_list],
        raw_probs=[float(x) for x in probs[0]],
        notes=f"Predições agregadas por janelas a {fs} Hz.",
        disclaimer=DISCLAIMER,
    )

@app.post("/infer/by-signal", response_model=InferResponse)
def infer_by_signal(req: InferBySignalRequest):
    fs = req.fs or FS
    try:
        sig = coerce_signal_2d(req.signal)
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))
    probs = predict_batch([sig], fs)
    topk, thr_list = topk_and_threshold(probs, k=5, thr=0.5)
    return InferResponse(
        fs=fs, classes=CLASSES,
        topk=[LabelProb(**x) for x in topk],
        thresholded=[LabelProb(**x) for x in thr_list],
        raw_probs=[float(x) for x in probs[0]],
        notes=f"Predições agregadas por janelas a {fs} Hz.",
        disclaimer=DISCLAIMER,
    )

@app.get("/ptbxl/labels/{ecg_id}", response_model=PtBxlLabelsResponse)
def ptbxl_labels(ecg_id: int, translate: Optional[str] = Query(default=None, description="e.g., 'pt' for Portuguese")):
    try:
        payload = get_ptbxl_labels(ecg_id)
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))
    if translate and payload.get("report"):
        payload["report_pt"] = translate_text(payload["report"], target_lang=translate)
    return payload

@app.get("/ptbxl/plot/{ecg_id}")
def ptbxl_plot(ecg_id: int, fs: int = FS):
    try:
        png_bytes = generate_plot_png_bytes(ecg_id, fs)
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))
    return Response(content=png_bytes, media_type="image/png")

@app.get("/ptbxl/plot/download/{ecg_id}")
def ptbxl_plot_download(ecg_id: int, fs: int = FS):
    try:
        png_bytes = generate_plot_png_bytes(ecg_id, fs)
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))
    headers = {"Content-Disposition": f'attachment; filename="ecg_{ecg_id}.png"'}
    return Response(content=png_bytes, media_type="image/png", headers=headers)

@app.get("/ptbxl/features/{ecg_id}")
def ptbxl_features(ecg_id: int, fs: int = FS):
    try:
        feats = compute_basic_features(ecg_id, fs)
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))
    return feats

@app.post("/explain", response_model=ExplainResponse)
def explain(req: ExplainRequest):
    messages = build_messages(
        predictions=[p.dict() for p in req.predictions],
        ground_truth_labels=req.ground_truth_labels or [],
        patient=req.patient or {},
        context=req.context or {},
        lang=req.lang or "pt",
    )
    text, disclaimer = call_openai(messages, temperature=0.4)
    return ExplainResponse(
        impression=text,
        highlights=[],
        limitations=[
            "Texto educacional e não diagnóstico.",
            "A saída do modelo é probabilística e limitada ao conjunto de 10 classes.",
            "Sempre correlacionar com o quadro clínico.",
        ],
        disclaimer=disclaimer,
    )