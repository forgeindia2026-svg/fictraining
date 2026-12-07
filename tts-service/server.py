import asyncio
import io
import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import edge_tts

DEFAULT_VOICE = "en-IN-NeerjaNeural"


async def synthesize_mp3(text: str, voice: str) -> bytes:
    communicate = edge_tts.Communicate(text=text, voice=voice, rate="-2%")
    buffer = io.BytesIO()
    async for chunk in communicate.stream():
        if chunk["type"] == "audio":
            buffer.write(chunk["data"])
    return buffer.getvalue()


def read_request_body(handler: BaseHTTPRequestHandler) -> bytes:
    if "chunked" in (handler.headers.get("Transfer-Encoding") or "").lower():
        chunks = []
        while True:
            line = handler.rfile.readline().strip()
            if not line:
                break
            chunk_size = int(line.split(b";", 1)[0], 16)
            if chunk_size == 0:
                handler.rfile.readline()
                break
            chunks.append(handler.rfile.read(chunk_size))
            handler.rfile.read(2)  # trailing CRLF
        return b"".join(chunks)
    length = int(handler.headers.get("Content-Length", "0"))
    return handler.rfile.read(length) if length > 0 else b""


class TtsHandler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def do_GET(self):
        if self.path == "/health":
            body = b'{"status":"ok","voice":"en-IN-NeerjaNeural"}'
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return
        self.send_response(404)
        self.send_header("Content-Length", "0")
        self.end_headers()

    def do_POST(self):
        if self.path != "/speak":
            self.send_response(404)
            self.send_header("Content-Length", "0")
            self.end_headers()
            return
        try:
            raw = read_request_body(self)
            payload = json.loads(raw.decode("utf-8"))
            text = str(payload.get("text", "")).strip()
            voice = str(payload.get("voice", DEFAULT_VOICE)).strip() or DEFAULT_VOICE
            if not text:
                self.send_response(400)
                self.send_header("Content-Length", "0")
                self.end_headers()
                return

            mp3_bytes = asyncio.run(synthesize_mp3(text, voice))
            self.send_response(200)
            self.send_header("Content-Type", "audio/mpeg")
            self.send_header("Content-Length", str(len(mp3_bytes)))
            self.end_headers()
            self.wfile.write(mp3_bytes)
        except Exception as exc:
            msg = json.dumps({"error": str(exc)}).encode("utf-8")
            self.send_response(500)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(msg)))
            self.end_headers()
            self.wfile.write(msg)

    def log_message(self, format, *args):
        return


if __name__ == "__main__":
    port = int(os.environ.get("PORT", "5050"))
    server = ThreadingHTTPServer(("0.0.0.0", port), TtsHandler)
    print(f"FIC Neural TTS server listening on :{port} (en-IN-NeerjaNeural)", flush=True)
    server.serve_forever()
