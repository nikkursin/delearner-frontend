"""Verify TLS and redirect handling on ephemeral IPv4 loopback listeners."""
import http.server
import os
import pathlib
import ssl
import subprocess
import sys
import tempfile
import threading
from contextlib import ExitStack
from urllib.parse import urlsplit


def serve(stack, context, handler, port=0):
    server = stack.enter_context(http.server.HTTPServer(("127.0.0.1", port), handler))
    server.socket = context.wrap_socket(server.socket, server_side=True)
    thread = threading.Thread(target=server.serve_forever)
    thread.start()
    stack.callback(thread.join)
    stack.callback(server.shutdown)
    return f"https://127.0.0.1:{server.server_port}"


def main():
    with tempfile.TemporaryDirectory() as directory, ExitStack() as stack:
        def openssl(*args):
            subprocess.run(["openssl", *args], cwd=directory, check=True,
                           stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)

        openssl("req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1",
                "-subj", "/CN=DELearner Test CA", "-keyout", "ca.key", "-out", "ca.pem",
                "-addext", "basicConstraints=critical,CA:TRUE", "-addext", "keyUsage=keyCertSign")
        openssl("req", "-new", "-newkey", "rsa:2048", "-nodes", "-subj", "/CN=127.0.0.1",
                "-keyout", "server.key", "-out", "server.csr")
        pathlib.Path(directory, "extensions").write_text(
            "basicConstraints=critical,CA:FALSE\nsubjectAltName=IP:127.0.0.1,DNS:localhost\n"
            "keyUsage=digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth\n")
        openssl("x509", "-req", "-in", "server.csr", "-CA", "ca.pem", "-CAkey", "ca.key",
                "-CAcreateserial", "-out", "server.pem", "-days", "1", "-extfile", "extensions")
        cert = pathlib.Path(directory, "ca.pem")
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.load_cert_chain(pathlib.Path(directory, "server.pem"), pathlib.Path(directory, "server.key"))
        received = []

        class Handler(http.server.BaseHTTPRequestHandler):
            def log_message(self, *args):
                pass

            def do_GET(self):
                received.append((self.server.server_port, self.headers.get("Authorization")))
                if self.path in ["/redirect", "/downgrade"]:
                    self.send_response(307)
                    target = other if self.path == "/redirect" else origin.replace("https:", "http:")
                    self.send_header("Location", target + "/private")
                    self.end_headers()
                else:
                    self.send_response(200)
                    self.end_headers()
                    self.wfile.write(b"ok")

        env = os.environ.copy()
        env.pop("DELEARNER_API_BASE_URL", None)

        def configured(environment):
            return subprocess.check_output([sys.argv[1], "--origin"], text=True, env=environment)

        approved = configured(env)
        for override in ["http://192.0.2.1", "https://unapproved.invalid", "https://user@elsewhere.invalid"]:
            assert not configured(dict(env, DELEARNER_API_BASE_URL=override)), override
        if approved:
            assert configured(dict(env, DELEARNER_API_BASE_URL=approved)) == approved
            wrong_port = 443 if urlsplit(approved).port == 8443 else 8443
            changed = f"https://{urlsplit(approved).hostname}:{wrong_port}"
            assert not configured(dict(env, DELEARNER_API_BASE_URL=changed))
        stage_release = "--stage-release" in sys.argv
        if stage_release:
            assert urlsplit(approved).hostname == "127.0.0.1" and urlsplit(approved).port
            assert not configured(dict(env, DELEARNER_API_BASE_URL="http://127.0.0.1"))
        local_override = dict(env, DELEARNER_API_BASE_URL="http://127.0.0.1:8080")
        if "--debug" in sys.argv:
            assert configured(local_override) == local_override["DELEARNER_API_BASE_URL"]
        else:
            assert not configured(local_override)
        other = serve(stack, context, Handler)
        origin = serve(stack, context, Handler, urlsplit(approved).port if stage_release else 0)
        for route, ca, expected in [("/private", "-", "tls-error"),
                                    ("/private", cert, "ok"), ("/redirect", cert, "redirect"),
                                    ("/downgrade", cert, "redirect")]:
            subprocess.run([sys.argv[1], "--configured" if stage_release else origin, route, ca, expected], check=True, env=env)
        assert received == [(urlsplit(origin).port, "Bearer synthetic")] * 3, received


if __name__ == "__main__":
    main()
