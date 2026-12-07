FROM python:3.12-slim
WORKDIR /app
RUN pip install --no-cache-dir edge-tts
COPY server.py .
EXPOSE 5050
CMD ["python", "server.py"]
