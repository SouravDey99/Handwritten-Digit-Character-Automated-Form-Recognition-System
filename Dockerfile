FROM python:3.12-slim

# Minimal OS libs for OpenCV headless and crisp TrueType fonts for synthetic forms
RUN apt-get update && apt-get install -y --no-install-recommends \
    libglib2.0-0 \
    fonts-dejavu-core \
    && rm -rf /var/lib/apt/lists/*

# Create non-root user required by Hugging Face Spaces (UID 1000)
RUN useradd -m -u 1000 user

ENV HOME=/home/user \
    PATH=/home/user/.local/bin:$PATH \
    HF_HOME=/home/user/.cache/huggingface \
    MPLCONFIGDIR=/home/user/.cache/matplotlib \
    PYTHONUNBUFFERED=1 \
    HOST=0.0.0.0 \
    PORT=7860

WORKDIR /app
RUN chown -R user:user /app

# Install Python dependencies first for better layer caching
COPY --chown=user:user requirements-hf.txt ./requirements-hf.txt
USER user
RUN pip install --no-cache-dir --user --upgrade pip && \
    pip install --no-cache-dir --user -r requirements-hf.txt

# Copy application code, models, sample forms, templates, reports, and frontend
COPY --chown=user:user server.py ./server.py
COPY --chown=user:user src ./src
COPY --chown=user:user web ./web
COPY --chown=user:user models ./models
COPY --chown=user:user data ./data
COPY --chown=user:user reports ./reports

# Pre-create writable runtime directories
RUN mkdir -p data/raw data/sample_forms reports/figures reports/metrics "$HF_HOME" "$MPLCONFIGDIR"

# Optional build-time cache of TrOCR so first cursive-note scan is fast.
# Falls back to lazy runtime loading if offline during build.
RUN python -c "from transformers import TrOCRProcessor, VisionEncoderDecoderModel; m='microsoft/trocr-small-handwritten'; TrOCRProcessor.from_pretrained(m); VisionEncoderDecoderModel.from_pretrained(m)" \
    || echo "Skipping TrOCR pre-download; it will load lazily on first cursive scan."

EXPOSE 7860

CMD ["uvicorn", "server:web_app", "--host", "0.0.0.0", "--port", "7860"]
