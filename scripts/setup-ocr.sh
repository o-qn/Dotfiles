#!/usr/bin/env bash
set -euo pipefail

# Set up the isolated Python venv and pre-download PP-OCRv5 ONNX models
# (English + Arabic + Numbers) for desktop-ocr.

OCR_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/desktop-ocr"
VENV_DIR="$OCR_HOME/.venv"

if ! command -v uv >/dev/null 2>&1; then
    printf 'Missing uv. Install uv first (e.g. pacman -S uv or curl -LsSf https://astral.sh/uv/install.sh | sh).\n' >&2
    exit 1
fi

mkdir -p "$OCR_HOME"

if [[ ! -x "$VENV_DIR/bin/python" ]]; then
    printf '==> Creating OCR virtualenv in %s\n' "$VENV_DIR"
    uv venv "$VENV_DIR" --python 3.12 || uv venv "$VENV_DIR"
fi

printf '==> Installing RapidOCR (PP-OCRv5 + RTL), ONNX Runtime, OpenCV, and Pillow\n'
uv pip install --python "$VENV_DIR/bin/python" \
    rapidocr \
    python-bidi \
    onnxruntime \
    opencv-python-headless \
    pillow

printf '==> Pre-downloading PP-OCRv5 ONNX models (det + Arabic + English)\n'
"$VENV_DIR/bin/python" - <<'PY'
import numpy as np
from rapidocr import LangRec, ModelType, OCRVersion, RapidOCR

dummy_det = np.full((64, 256, 3), 255, dtype=np.uint8)
dummy_rec = np.full((48, 160, 3), 255, dtype=np.uint8)
for lang in (LangRec.ARABIC, LangRec.EN):
    engine = RapidOCR(params={
        "Det.ocr_version": OCRVersion.PPOCRV5,
        "Det.model_type": ModelType.MOBILE,
        "Rec.ocr_version": OCRVersion.PPOCRV5,
        "Rec.model_type": ModelType.MOBILE,
        "Rec.lang_type": lang,
        "Global.use_cls": False,
    })
    engine(dummy_det, use_det=True, use_cls=False, use_rec=False)
    engine(dummy_rec, use_det=False, use_cls=False, use_rec=True)
print("Models ready.")
PY

printf 'OCR environment ready at %s\n' "$VENV_DIR"
