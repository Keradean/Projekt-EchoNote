#!/usr/bin/env python3
# Spike C — WEGWERF minimaler Desktop-Sidecar (nur stdlib, keine Abhängigkeiten).
# Validiert Entscheidung 6: loopback-only + Bearer-Token + Orchestrierung des nativen
# llama-cli. KEIN Produktionscode (Prod: FastAPI/gRPC + saubere FFI/Parsing).
import os, json, subprocess, tempfile
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

HOST = "127.0.0.1"                                  # NUR loopback (nie 0.0.0.0)
PORT = int(os.environ.get("SIDE_PORT", "8765"))
TOKEN = os.environ.get("SIDE_TOKEN", "")            # prozesslokales Secret
LLAMA = os.environ.get("LLAMACLI",
    os.path.expanduser("~/echonote-spike-cache/llama.cpp/build/bin/llama-cli"))
MODEL = os.environ.get("MODEL",
    os.path.expanduser("~/echonote-spike-cache/models/Qwen2.5-3B-Instruct-Q4_K_M.gguf"))

SYS = ("Du fasst deutschen Text zusammen. Verwende ausschliesslich Informationen aus dem "
       "Text. Erfinde nichts. Kennzeichne Unsicheres als unklar. Antworte kurz auf Deutsch.")

def summarize(text: str) -> str:
    userf = sysf = None
    try:
        with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False) as f:
            f.write("Fasse den folgenden Text zusammen:\n" + text); userf = f.name
        with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False) as f:
            f.write(SYS); sysf = f.name
        out = subprocess.run(
            [LLAMA, "-m", MODEL, "-ngl", "0", "-t", "8", "-c", "2048", "-n", "300",
             "--temp", "0", "--jinja", "-st", "--no-display-prompt",
             "-sysf", sysf, "-f", userf],
            capture_output=True, text=True, timeout=300)
        return out.stdout.strip()[-1200:]           # grobe Extraktion (Spike)
    finally:
        for p in (userf, sysf):
            if p and os.path.exists(p): os.unlink(p)

class H(BaseHTTPRequestHandler):
    def _send(self, code, obj):
        b = json.dumps(obj, ensure_ascii=False).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(b)))
        self.end_headers(); self.wfile.write(b)
    def _auth_ok(self):
        return self.headers.get("Authorization", "") == f"Bearer {TOKEN}"
    def do_GET(self):
        if self.path == "/health":
            return self._send(200, {"status": "ok", "model": os.path.basename(MODEL)})
        self._send(404, {"error": "not_found"})
    def do_POST(self):
        if not self._auth_ok():
            return self._send(401, {"error": "unauthorized"})
        if self.path != "/summarize":
            return self._send(404, {"error": "not_found"})
        n = int(self.headers.get("Content-Length", "0"))
        body = json.loads(self.rfile.read(n) or b"{}")
        text = body.get("text", "")
        if not text:
            return self._send(400, {"error": "missing_text"})
        self._send(200, {"summary": summarize(text)})
    def log_message(self, *a):  # kein Zugriffs-Logspam
        pass

if __name__ == "__main__":
    srv = ThreadingHTTPServer((HOST, PORT), H)
    print(f"sidecar on {HOST}:{PORT}", flush=True)
    srv.serve_forever()
