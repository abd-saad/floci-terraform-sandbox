FROM python:3.13-slim
WORKDIR /app
# Print logs right away.
ENV PYTHONUNBUFFERED=1
COPY requirements.txt .
RUN pip install --no-cache-dir --root-user-action=ignore -r requirements.txt
COPY worker.py .
USER nobody
CMD ["python", "worker.py"]
