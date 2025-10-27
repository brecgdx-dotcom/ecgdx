from typing import List, Optional, Literal, Dict
from pydantic import BaseModel, Field

class InferByEcgIdRequest(BaseModel):
    ecg_id: int
    fs: Optional[int] = Field(default=None, description="Sampling rate; default=server training FS")

class InferBySignalRequest(BaseModel):
    signal: List[List[float]]
    fs: Optional[int] = None

class LabelProb(BaseModel):
    label: str
    prob: float
    description: Optional[str] = None
    group: Optional[str] = None

class InferResponse(BaseModel):
    fs: int
    classes: List[str]
    topk: List[LabelProb]
    thresholded: List[LabelProb]
    raw_probs: List[float]
    notes: Optional[str] = None
    disclaimer: str

class ExplainRequest(BaseModel):
    ecg_id: Optional[int] = None
    patient: Optional[dict] = None
    predictions: List[LabelProb]
    ground_truth_labels: Optional[List[str]] = None
    mode: Literal["general-info", "clinician-review"] = "general-info"
    lang: Optional[str] = "pt"  # 'pt' or 'en'
    context: Optional[dict] = None  # eixo_cardiaco, ritmo, anormalidades, dados_paciente extras

class ExplainResponse(BaseModel):
    impression: str
    highlights: List[str] = []
    limitations: List[str] = []
    disclaimer: str

class PtBxlPatient(BaseModel):
    patient_id: Optional[int] = None
    age: Optional[float] = None
    sex: Optional[str] = None
    heart_rate: Optional[float] = None
    strat_fold: Optional[int] = None

class PtBxlLabelsResponse(BaseModel):
    ecg_id: int
    scp_codes: Dict[str, float]
    scp_codes_present_ge50: List[str]
    scp_codes_model_intersection_ge50: List[str]
    report: Optional[str] = None
    patient: Optional[PtBxlPatient] = None