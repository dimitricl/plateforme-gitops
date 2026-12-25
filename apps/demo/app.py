"""Tiny demo site: shows its version and the commit it was built from."""
import html
import os
import signal
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

VERSION = "1.1.0"
MESSAGE = "Texte modifié, poussé, mis en ligne sans toucher au serveur."
COMMIT = os.environ.get("GIT_SHA", "dev")

PAGE = f"""<!doctype html>
<html lang="fr">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Démo plateforme-gitops</title>
<style>
  body {{ font: 1.1rem/1.6 system-ui, sans-serif; max-width: 40rem; margin: 15vh auto; padding: 0 1rem; }}
  code {{ overflow-wrap: anywhere; }}
  @media (prefers-color-scheme: dark) {{ body {{ background: #111; color: #eee; }} a {{ color: #8bf; }} }}
</style>
<h1>{html.escape(MESSAGE)}</h1>
<p>Version <strong>{VERSION}</strong>, commit <code>{html.escape(COMMIT)}</code></p>
<p><a href="https://github.com/dimitricl/plateforme-gitops">Code et documentation</a></p>
</html>
""".encode()

HEADERS = {
    "Cache-Control": "no-store",
    "Content-Security-Policy": "default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; frame-ancestors 'none'",
    "X-Content-Type-Options": "nosniff",
    "Referrer-Policy": "no-referrer",
}


class Handler(BaseHTTPRequestHandler):
    timeout = 10  # drops clients that send nothing
    server_version = "demo"
    sys_version = ""

    def do_GET(self):
        status, kind, body = {
            "/": (200, "text/html; charset=utf-8", PAGE),
            "/healthz": (200, "text/plain", b"ok\n"),
        }.get(self.path.partition("?")[0], (404, "text/plain", b"not found\n"))
        self.send_response(status)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body)))
        for name, value in HEADERS.items():
            self.send_header(name, value)
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    do_HEAD = do_GET

    def log_message(self, format, *args):
        pass  # no visitor data in the logs


if __name__ == "__main__":
    # As PID 1, Python ignores SIGTERM unless told otherwise: Kubernetes would wait 30 s, then kill it.
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    ThreadingHTTPServer(("", 8080), Handler).serve_forever()
