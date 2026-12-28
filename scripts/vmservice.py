#!/usr/bin/env python3
"""Call a Dart VM service extension on the running debug app and print the result.

Usage: vmservice.py <port> <token> <method> [outfile]
Prints strings/returns JSON for other methods.
"""
import sys, json
import websocket

port, token, method = sys.argv[1], sys.argv[2], sys.argv[3]
out = sys.argv[4] if len(sys.argv) > 4 else None

ws = websocket.create_connection(f"ws://127.0.0.1:{port}/{token}/ws", timeout=30)

def rpc(m, params=None, _id=[0]):
    _id[0] += 1
    ws.send(json.dumps({"jsonrpc": "2.0", "id": _id[0], "method": m, "params": params or {}}))
    while True:
        msg = json.loads(ws.recv())
        if msg.get("id") == _id[0]:
            if "error" in msg:
                raise SystemExit(f"RPC error for {m}: {msg['error']}")
            return msg["result"]

vm = rpc("getVM")
isolates = vm.get("isolates") or []
if not isolates:
    raise SystemExit("no isolates")
iso = isolates[0]["id"]
res = rpc(method, {"isolateId": iso})
text = res.get("data") if isinstance(res, dict) else str(res)
if out:
    open(out, "w").write(text)
    print(f"wrote {len(text)} chars to {out}")
else:
    print(text[:4000])
