import sys
import ast
import io
import os
import pickle
import numpy as np
import pandas as pd
import wfdb
from pathlib import Path
from typing import List, Tuple, Dict, Optional

from .config import REPO_ROOT, DATA_ROOT, MODEL_ROOT, SCALER_PATH, MLB_PATH, MODEL_NAME, FS

# Headless plotting for server-side image generation
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

# Make repo code importable
REPO_CODE = REPO_ROOT / "code"
if not REPO_CODE.exists():
    raise FileNotFoundError(f"Repo code not found at {REPO_CODE}")
sys.path.insert(0, str(REPO_CODE))

from models.fastai_model import fastai_model
from utils.utils import apply_standardizer

# Optional libs (installed via run_api.sh)
try:
    import ecg_plot as _ecg_plot  # dy1901/ecg_plot
except Exception:
    _ecg_plot = None

try:
    import neurokit2 as nk
except Exception:
    nk = None

# Load scaler and label mapping
with open(SCALER_PATH, "rb") as f:
    SS = pickle.load(f)
with open(MLB_PATH, "rb") as f:
    MLB = pickle.load(f)
CLASSES: List[str] = list(MLB.classes_)
N_CLASSES = len(CLASSES)

# Optional descriptions/groups from scp_statements.csv
SCP_PATH = (DATA_ROOT / "scp_statements.csv")
SCP_META: Dict[str, Dict[str, str]] = {}
if SCP_PATH.exists():
    df_scp = pd.read_csv(SCP_PATH, index_col=0)
    for c in CLASSES:
        if c in df_scp.index:
            row = df_scp.loc[c]
            desc = str(row.get("description", "")) if "description" in row else ""
            dclass = None
            if "diagnostic" in row and row["diagnostic"] == 1.0 and "diagnostic_class" in row:
                dclass = str(row["diagnostic_class"])
            SCP_META[c] = {"description": desc if desc != "nan" else "", "group": dclass}
        else:
            SCP_META[c] = {"description": "", "group": None}

# Load DB once
DB_CSV = DATA_ROOT / "ptbxl_database.csv"
if not DB_CSV.exists():
    raise FileNotFoundError(f"PTB-XL CSV not found at {DB_CSV}")
DB = pd.read_csv(DB_CSV, index_col="ecg_id")

# Build and keep model in memory
MODEL = fastai_model(
    name=MODEL_NAME,
    n_classes=N_CLASSES,
    freq=FS,
    outputfolder=str(MODEL_ROOT),
    input_shape=(1000, 12),
)

def load_by_ecg_id(ecg_id: int, fs: int) -> np.ndarray:
    col = "filename_lr" if fs == 100 else "filename_hr"
    if ecg_id not in DB.index:
        raise ValueError(f"ecg_id {ecg_id} not found")
    rel = DB.loc[ecg_id, col]
    sig, _meta = wfdb.rdsamp(str(DATA_ROOT / rel))
    return sig.astype(np.float32)  # (time, 12)

def coerce_signal_2d(sig: List[List[float]]) -> np.ndarray:
    arr = np.asarray(sig, dtype=np.float32)
    if arr.ndim != 2:
        raise ValueError("signal must be a 2D array like [time, 12] or [12, time]")
    if arr.shape[0] == 12 and arr.shape[1] != 12:
        arr = arr.T
    if arr.shape[1] != 12:
        raise ValueError(f"Signal must have 12 leads as second dimension; got shape {arr.shape}")
    return arr

def predict_batch(X_list: List[np.ndarray], fs: int) -> np.ndarray:
    X_std = apply_standardizer(X_list, SS)  # (N, time, 12)
    probs = MODEL.predict(list(X_std))  # (N, n_classes)
    return probs

def topk_and_threshold(probs: np.ndarray, k: int = 5, thr: float = 0.5) -> Tuple[List[Dict], List[Dict]]:
    p = probs[0]
    idx_k = np.argsort(p)[-k:][::-1]
    topk = []
    for j in idx_k:
        meta = SCP_META.get(CLASSES[j], {})
        topk.append({
            "label": CLASSES[j],
            "prob": float(p[j]),
            "description": meta.get("description"),
            "group": meta.get("group"),
        })
    idx_thr = np.where(p >= thr)[0]
    thr_list = []
    for j in sorted(idx_thr, key=lambda x: p[x], reverse=True):
        meta = SCP_META.get(CLASSES[j], {})
        thr_list.append({
            "label": CLASSES[j],
            "prob": float(p[j]),
            "description": meta.get("description"),
            "group": meta.get("group"),
        })
    return topk, thr_list

def get_ptbxl_labels(ecg_id: int) -> Dict:
    if ecg_id not in DB.index:
        raise ValueError(f"ecg_id {ecg_id} not found")
    row = DB.loc[ecg_id]
    scp_raw = row["scp_codes"]
    if isinstance(scp_raw, str):
        scp = ast.literal_eval(scp_raw)
    else:
        scp = scp_raw if isinstance(scp_raw, dict) else {}
    present_ge50 = sorted([k for k, v in scp.items() if float(v) >= 50.0])
    intersection_ge50 = [c for c in present_ge50 if c in CLASSES]

    report = None
    if "report" in DB.columns:
        report = row["report"]
        if isinstance(report, float):
            report = None

    patient = {
        "patient_id": int(row["patient_id"]) if "patient_id" in DB.columns and not pd.isna(row["patient_id"]) else None,
        "age": float(row["age"]) if "age" in DB.columns and not pd.isna(row["age"]) else None,
        "sex": str(row["sex"]) if "sex" in DB.columns and not pd.isna(row["sex"]) else None,
        "heart_rate": float(row["heart_rate"]) if "heart_rate" in DB.columns and not pd.isna(row["heart_rate"]) else None,
        "strat_fold": int(row["strat_fold"]) if "strat_fold" in DB.columns and not pd.isna(row["strat_fold"]) else None,
    }

    scp_float = {k: float(v) for k, v in scp.items()}
    return {
        "ecg_id": int(ecg_id),
        "scp_codes": scp_float,
        "scp_codes_present_ge50": present_ge50,
        "scp_codes_model_intersection_ge50": intersection_ge50,
        "report": report,
        "patient": patient,
    }

def _clean_signal_biosppy(sig: np.ndarray, fs: int) -> np.ndarray:
    """
    Clean each lead using NeuroKit2's BioSPPy method.
    sig shape: (time, 12)
    """
    if nk is None:
        return sig
    sig = np.asarray(sig, dtype=np.float32)
    if sig.ndim != 2 or sig.shape[1] != 12:
        return sig
    clean = np.zeros_like(sig)
    for i in range(sig.shape[1]):
        try:
            clean[:, i] = nk.ecg_clean(sig[:, i], sampling_rate=fs, method="biosppy").astype(np.float32)
        except Exception:
            clean[:, i] = sig[:, i]
    return clean

def generate_plot_png_bytes(ecg_id: int, fs: int = 100) -> bytes:
    """
    Render an ECG plot to PNG bytes.
    - Cleans per-lead with NeuroKit2 (BioSPPy) before plotting.
    - Uses Matplotlib Agg backend to save directly to an in-memory buffer.
    - Keeps ECG grid by hiding tick labels/marks (not the ticks themselves).
    """
    if _ecg_plot is None:
        raise RuntimeError("ecg-plot is not installed on the server.")
    sig = load_by_ecg_id(ecg_id, fs)  # (time, 12)

    # Clean signal per-lead (BioSPPy)
    sig_clean = _clean_signal_biosppy(sig, fs)  # (time, 12)
    data = sig_clean.T  # ecg-plot expects (leads, samples)

    # Draw via ecg-plot with grid visible
    _ecg_plot.plot(data, sample_rate=fs, columns=2, show_grid=True, show_separate_line=True, title=f"ECG ID: {ecg_id} at {fs} Hz")

    # Keep grid: enable it and only hide labels/marks
    fig = plt.gcf()
    for ax in fig.axes:
        ax.grid(True, which='both')
        ax.tick_params(axis='both', which='both', labelbottom=False, labelleft=False, length=0)
        ax.set_frame_on(True)

    buf = io.BytesIO()
    try:
        plt.savefig(buf, format="png", dpi=300, bbox_inches="tight", pad_inches=0.1)
        plt.close()
        buf.seek(0)
        return buf.read()
    finally:
        try:
            buf.close()
        except Exception:
            pass

def compute_basic_features(ecg_id: int, fs: int = 100) -> Dict[str, float]:
    """
    Basic HR/RR features via NeuroKit2 if available; safe stub otherwise.
    Returns:
      - hr_mean, hr_std: mean and std of ECG_Rate
      - rr_std: std of RR intervals (s)
      - regularity_score: 1/(1+rr_std) heuristic
    """
    try:
        sig = load_by_ecg_id(ecg_id, fs)
        lead_index = 1 if sig.shape[1] > 1 else 0  # use lead II if available
        sig1 = sig[:, lead_index]
        if nk is None:
            # No neurokit2: return NaNs but keep keys
            return {"hr_mean": float("nan"), "hr_std": float("nan"), "rr_std": float("nan"), "regularity_score": float("nan")}
        signals, info = nk.ecg_process(sig1, sampling_rate=fs)
        hr = float(np.nanmean(signals["ECG_Rate"]))
        hr_std = float(np.nanstd(signals["ECG_Rate"]))
        rr = np.diff(info["ECG_R_Peaks"]) / fs if "ECG_R_Peaks" in info else np.array([])
        rr_std = float(np.nanstd(rr)) if rr.size > 1 else float("nan")
        regularity = float(1.0 / (1.0 + rr_std)) if rr_std == rr_std else float("nan")
        return {"hr_mean": hr, "hr_std": hr_std, "rr_std": rr_std, "regularity_score": regularity}
    except Exception:
        # Defensive fallback
        return {"hr_mean": float("nan"), "hr_std": float("nan"), "rr_std": float("nan"), "regularity_score": float("nan")}