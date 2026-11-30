// Race screenshot: create a friend room in the running headless session, read
// the code from the accessibility tree, pair a real opponent, capture at 3x.
import { spawn } from 'node:child_process';
import fs from 'node:fs';

const PORT = 9333;
const OUT = process.argv[2] || '/tmp/shots';
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

let seq = 0;
const pending = new Map();

async function main() {
  const targets = await (await fetch(`http://127.0.0.1:${PORT}/json/list`)).json();
  const page = targets.find((t) => t.type === 'page' && t.url.includes('8099'));
  if (!page) throw new Error('no app target');

  const ws = new WebSocket(page.webSocketDebuggerUrl);
  await new Promise((res, rej) => { ws.addEventListener('open', res); ws.addEventListener('error', rej); });
  ws.addEventListener('message', (e) => {
    const m = JSON.parse(e.data);
    const p = pending.get(m.id);
    if (p) { pending.delete(m.id); m.error ? p.rej(new Error(JSON.stringify(m.error))) : p.res(m.result); }
  });
  const send = (method, params = {}) => new Promise((res, rej) => {
    const id = ++seq; pending.set(id, { res, rej });
    ws.send(JSON.stringify({ id, method, params }));
  });
  const evalJs = async (expression) =>
    (await send('Runtime.evaluate', { expression, returnByValue: true })).result?.value;
  const tap = async (x, y) => {
    await send('Input.dispatchMouseEvent', { type: 'mousePressed', x, y, button: 'left', buttons: 1, clickCount: 1 });
    await sleep(60);
    await send('Input.dispatchMouseEvent', { type: 'mouseReleased', x, y, button: 'left', buttons: 0, clickCount: 1 });
    await sleep(700);
  };
  const shot = async (name) => {
    const { data } = await send('Page.captureScreenshot', { format: 'png' });
    fs.writeFileSync(`${OUT}/${name}.png`, Buffer.from(data, 'base64'));
    console.log('shot', name);
  };

  await send('Page.enable');
  await send('Runtime.enable');
  await send('Emulation.setDeviceMetricsOverride', { width: 390, height: 844, deviceScaleFactor: 3, mobile: true });

  // FRIEND ROOM card in the lobby.
  await tap(195, 480);
  await sleep(1800);
  await shot('08-room');

  // Turn on Flutter's accessibility tree so the room code is readable text.
  await evalJs("(() => { const p = document.querySelector('flt-semantics-placeholder'); if (p) p.click(); return 'ok'; })()");
  await sleep(900);
  const text = await evalJs('document.body.innerText');
  const code = (String(text).match(/\b(\d{6})\b/) || [])[1];
  console.log('room code', code, '| text:', String(text).replace(/\s+/g, ' ').slice(0, 120));

  if (code) {
    const child = spawn('node', ['/tmp/duel_opponent.mjs', code], { stdio: 'ignore', detached: true });
    child.unref();
    await sleep(5000);
    await shot('09-race');
  }
  ws.close();
  process.exit(0);
}

main().catch((e) => { console.error('FAILED', e.message); process.exit(1); });
