#!/usr/bin/env node
// Call a Dart VM service method/extension on the running debug app.
// Usage: vmservice.mjs <port> <token> <method> [outfile]
// Node's built-in WebSocket avoids the proxy problems of python's client.
import { writeFileSync } from 'node:fs';

const [port, token, method, outfile] = process.argv.slice(2);
const url = `ws://127.0.0.1:${port}/${token}/ws`;
const ws = new WebSocket(url);
let id = 0;
const pending = new Map();

function rpc(m, params = {}) {
  return new Promise((resolve, reject) => {
    const myId = ++id;
    pending.set(myId, { resolve, reject });
    const req = { jsonrpc: '2.0', id: myId, method: m };
    if (Object.keys(params).length) req.params = params;
    ws.send(JSON.stringify(req));
  });
}

ws.addEventListener('message', (ev) => {
  const msg = JSON.parse(ev.data);
  const p = pending.get(msg.id);
  if (!p) return;
  pending.delete(msg.id);
  if (msg.error) p.reject(new Error(`${msg.error.code}: ${msg.error.message}`));
  else p.resolve(msg.result);
});

ws.addEventListener('open', async () => {
  try {
    const vm = await rpc('getVM');
    const iso = (vm.isolates || [])[0];
    if (!iso) throw new Error('no isolates');
    const res = await rpc(method, { isolateId: iso.id });
    const text = typeof res === 'string' ? res : (res.data ?? JSON.stringify(res));
    if (outfile) {
      writeFileSync(outfile, text);
      console.log(`wrote ${text.length} chars to ${outfile}`);
    } else {
      console.log(text.slice(0, 4000));
    }
  } catch (e) {
    console.error('FAIL', e.message);
    process.exitCode = 1;
  } finally {
    ws.close();
  }
});

ws.addEventListener('error', (e) => {
  console.error('WS error', e.message ?? e);
  process.exitCode = 1;
});
