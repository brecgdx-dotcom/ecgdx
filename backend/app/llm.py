import os
from typing import List, Optional, Dict, Tuple

OPENAI_API_KEY = os.getenv("OPENAI_API_KEY", "")
OPENAI_MODEL = os.getenv("OPENAI_MODEL", "gpt-4o-mini")

DISCLAIMER_PT = (
    "Nota: Este texto foi gerado por IA apenas para fins educacionais. "
    "Não constitui aconselhamento médico, diagnóstico, prescrição ou plano terapêutico. "
    "Consulte um profissional de saúde habilitado."
)
DISCLAIMER_EN = (
    "Note: This AI-generated text is for educational purposes only. "
    "It is not medical advice, diagnosis, prescription, or a treatment plan. "
    "Consult a licensed clinician."
)

def build_messages(
    predictions: List[Dict],
    ground_truth_labels: List[str],
    patient: Optional[Dict] = None,
    context: Optional[Dict] = None,
    lang: str = "pt",
) -> List[Dict[str, str]]:
    """
    Create safe, non-diagnostic messages for an LLM.
    - predictions: [{label, prob, description?, group?}, ...]
    - ground_truth_labels: intersected PTB-XL labels in model class space
    - patient: {age?, sex?, heart_rate?}
    - context: optional structured info (eixo_cardiaco, ritmo, anormalidades, dados_paciente)
    - lang: 'pt' or 'en'
    """
    preds_str = ", ".join([f"{p.get('label')} ({p.get('prob', 0):.2f})" for p in predictions[:10]])
    gt_str = ", ".join(ground_truth_labels or [])
    patient_bits = []
    if patient:
        for k in ("age", "sex", "heart_rate"):
            if patient.get(k) is not None:
                patient_bits.append(f"{k}={patient[k]}")
    patient_str = "; ".join(patient_bits) if patient_bits else "N/A"

    ctx_lines = []
    if context:
        if "eixo_cardiaco" in context: ctx_lines.append(f"Eixo cardíaco: {context['eixo_cardiaco']}")
        if "ritmo" in context: ctx_lines.append(f"Ritmo: {context['ritmo']}")
        if "anormalidades" in context: ctx_lines.append(f"Anormalidades: {', '.join(context['anormalidades'])}")
        if "dados_paciente" in context: ctx_lines.append(f"Dados do paciente: {context['dados_paciente']}")
    ctx_str = "\n".join(ctx_lines) if ctx_lines else "Sem contexto adicional."

    if lang.lower().startswith("pt"):
        system = (
            "Você é um assistente de informação médica. Responda em português do Brasil, com tom técnico e neutro. "
            "NÃO forneça diagnóstico, prescrições, posologia, indicações/contraindicações ou procedimentos. "
            "Forneça apenas contexto educacional, citando diretrizes nominalmente, e ressalte que não substitui avaliação clínica."
        )
        user = (
            "Resultados do modelo (SCP/probabilidades): " + preds_str + ".\n"
            "Rótulos PTB-XL (interseção): " + (gt_str or "N/A") + ".\n"
            "Paciente: " + patient_str + ".\n"
            "Contexto estruturado:\n" + ctx_str + "\n\n"
            "Produza um RESUMO EDUCACIONAL conciso (200–250 palavras), cobrindo: significado dos achados, "
            "diferenças diagnósticas comuns segundo diretrizes (sem orientar conduta), limitações do modelo e "
            "citações nominais de diretrizes (ex.: ESC 2020, AHA 2022). Declare explicitamente que não é orientação clínica."
        )
    else:
        system = (
            "You are a medical information assistant. Respond in a neutral technical tone. "
            "Do NOT provide diagnosis, prescriptions, dosages, indications/contraindications, or procedures. "
            "Provide educational context only; nominally cite guidelines; emphasize non-clinical nature."
        )
        user = (
            "Model outputs (SCP/probabilities): " + preds_str + ".\n"
            "PTB-XL labels (intersection): " + (gt_str or "N/A") + ".\n"
            "Patient: " + patient_str + ".\n"
            "Structured context:\n" + ctx_str + "\n\n"
            "Produce an EDUCATIONAL summary (200–250 words) describing general meaning, common differentials per guidelines, "
            "model limitations, and nominal guideline citations. Explicitly state this is not clinical advice."
        )
    return [{"role": "system", "content": system}, {"role": "user", "content": user}]

def call_openai(messages: List[Dict[str, str]], temperature: float = 0.4) -> Tuple[str, str]:
    """
    Call OpenAI if key available. Returns (text, disclaimer).
    If no key or error, returns a safe static message with disclaimer.
    """
    is_pt = "portugu" in (messages[0]["content"] + messages[1]["content"]).lower()
    disclaimer = DISCLAIMER_PT if is_pt else DISCLAIMER_EN

    if not OPENAI_API_KEY:
        text = ("Geração desativada: nenhuma chave OPENAI_API_KEY configurada." if is_pt
                else "Generation disabled: no OPENAI_API_KEY configured.")
        return text, disclaimer
    try:
        import openai  # type: ignore
        openai.api_key = OPENAI_API_KEY
        resp = openai.chat.completions.create(
            model=OPENAI_MODEL,
            messages=messages,
            temperature=temperature,
        )
        text = resp.choices[0].message.content.strip()
        return text, disclaimer
    except Exception as e:
        return f"LLM call failed: {e}", disclaimer

def translate_text(text: str, target_lang: str = "pt") -> str:
    """
    Translate narrative text using OpenAI. If no key or failure, returns original text.
    """
    if not text:
        return text
    if not OPENAI_API_KEY:
        return text
    try:
        import openai  # type: ignore
        openai.api_key = OPENAI_API_KEY
        sys_prompt = (
            "You are a professional medical translator. Translate the following ECG narrative into Brazilian Portuguese, "
            "preserving medical terminology and meaning. Return only the translated text."
            if target_lang.lower().startswith("pt") else
            "You are a professional medical translator. Translate into English; preserve medical meaning; return only the translation."
        )
        resp = openai.chat.completions.create(
            model=OPENAI_MODEL,
            messages=[{"role": "system", "content": sys_prompt}, {"role": "user", "content": text}],
            temperature=0.0,
        )
        return resp.choices[0].message.content.strip()
    except Exception:
        return text