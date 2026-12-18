#!/bin/sh
# Fork entrypoint: read MQTT broker credentials from the Supervisor Unix socket
# while still root (the socket is 0600 root and mounted read-only; EOS drops to
# the "eos" user afterwards and could not read it). Values are passed via the
# EOS_ADAPTER__MQTT__* environment, which the MQTT adapter picks up as settings.
if [ -S /run/supervisor/api/supervisor.sock ]; then
  eval "$(python3 - <<'PY'
import json
import shlex
import socket

try:
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.settimeout(5)
    s.connect("/run/supervisor/api/supervisor.sock")
    s.sendall(b"GET /services/mqtt HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n")
    data = b""
    while True:
        chunk = s.recv(65536)
        if not chunk:
            break
        data += chunk
    body = data.split(b"\r\n\r\n", 1)[1]
    d = json.loads(body)["data"]
    print(f"export EOS_ADAPTER__MQTT__BROKER_HOST={shlex.quote(str(d['host']))}")
    print(f"export EOS_ADAPTER__MQTT__BROKER_PORT={shlex.quote(str(d['port']))}")
    print(f"export EOS_ADAPTER__MQTT__BROKER_USERNAME={shlex.quote(str(d['username']))}")
    print(f"export EOS_ADAPTER__MQTT__BROKER_PASSWORD={shlex.quote(str(d['password']))}")
except Exception:
    pass
PY
)"
fi
exec python -m akkudoktoreos.server.eos --host 0.0.0.0 --run_as_user eos
