#!/usr/bin/env python3
"""Serve build/web/ over HTTPS with a self-signed cert (Godot Web needs a secure context).

Usage: python tools/serve_https.py [port]      (default 8443)

On the phone, open https://<pc-ip>:<port>, accept the certificate warning once.
The cert is generated into build/certs/ (git-ignored) and covers localhost + the LAN IP.
"""
import http.server
import shutil
import socket
import ssl
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WEB = ROOT / "build" / "web"
CERTS = ROOT / "build" / "certs"
GIT_OPENSSL = Path("C:/Program Files/Git/mingw64/bin/openssl.exe")


def lan_ip() -> str:
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(("10.255.255.255", 1))  # no packets sent; picks the outbound interface
        return s.getsockname()[0]
    finally:
        s.close()


def find_openssl() -> str:
    found = shutil.which("openssl")
    if found:
        return found
    if GIT_OPENSSL.exists():
        return str(GIT_OPENSSL)
    sys.exit("openssl not found (install Git for Windows or add openssl to PATH)")


def ensure_cert(ip: str) -> tuple[Path, Path]:
    cert, key, stamp = CERTS / "cert.pem", CERTS / "key.pem", CERTS / "ip.txt"
    if cert.exists() and key.exists() and stamp.exists() and stamp.read_text() == ip:
        return cert, key
    CERTS.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        [find_openssl(), "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "365",
         "-keyout", str(key), "-out", str(cert), "-subj", "/CN=lastboss-dev",
         "-addext", f"subjectAltName=DNS:localhost,IP:127.0.0.1,IP:{ip}"],
        check=True, capture_output=True,
    )
    stamp.write_text(ip)
    return cert, key


class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(WEB), **kwargs)


def main() -> None:
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8443
    if not (WEB / "index.html").exists():
        sys.exit("build/web/index.html missing: run tools/export_web.sh first")
    ip = lan_ip()
    cert, key = ensure_cert(ip)
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain(str(cert), str(key))
    server = http.server.ThreadingHTTPServer(("0.0.0.0", port), Handler)
    server.socket = ctx.wrap_socket(server.socket, server_side=True)
    print(f"Serving build/web on https://{ip}:{port}  (Ctrl+C to stop)")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
