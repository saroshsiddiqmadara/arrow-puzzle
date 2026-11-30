// High-resolution store screenshots via Chrome DevTools Protocol.
// Headless Chrome at 390x844 CSS with deviceScaleFactor 3 -> 1170x2532 PNGs.
import { spawn } from 'node:child_process';
import fs from 'node:fs';

const CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const PORT = 9333;
const APP = 'http://127.0.0.1:8099/';
const OUT = process.argv[2] || '/tmp/shots';
fs.mkdirSync(OUT, { recursive: true });

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const chrome = spawn(CHROME, [
  '--headless=new',
  `--remote-debugging-port=${PORT}`,
  '--user-data-dir=/tmp/pw-chrome-profile',
  '--no-first-run', '--no-default-browser-check', '--hide-scrollbars',
  '--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader',
  '--force-color-profile=srgb',
  'about:blank',
], { stdio: 'ignore', detached: true });

let seq = 0;
const pending = new Map();

async function connect() {
  for (let i = 0; i < 60; i++) {
    try {
      const v = await (await fetch(`http://127.0.0.1:${PORT}/json/version`)).json();
      if (v.webSocketDebuggerUrl) return v.webSocketDebuggerUrl;
    } catch {}
    await sleep(250);
  }
  throw new Error('chrome did not start');
}

async function main() {
  const bws = await connect();
  const target = await (await fetch(`http://127.0.0.1:${PORT}/json/new?${encodeURIComponent(APP)}`, { method: 'PUT' })).json();
  const ws = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((res, rej) => { ws.addEventListener('open', res); ws.addEventListener('error', rej); });
  ws.addEventListener('message', (e) => {
    const m = JSON.parse(e.data);
    if (m.id && pending.has(m.id)) {
      const { res, rej } = pending.get(m.id);
      pending.delete(m.id);
      m.error ? rej(new Error(JSON.stringify(m.error))) : res(m.result);
    }
  });
  const send = (method, params = {}) => new Promise((res, rej) => {
    const id = ++seq;
    pending.set(id, { res, rej });
    ws.send(JSON.stringify({ id, method, params }));
  });

  await send('Page.enable');
  await send('Runtime.enable');
  await send('Emulation.setDeviceMetricsOverride', {
    width: 390, height: 844, deviceScaleFactor: 3, mobile: true,
  });
  await send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });

  const shot = async (name) => {
    const { data } = await send('Page.captureScreenshot', { format: 'png' });
    fs.writeFileSync(`${OUT}/${name}.png`, Buffer.from(data, 'base64'));
    console.log('shot', name);
  };
  const tap = async (x, y) => {
    await send('Input.dispatchMouseEvent', { type: 'mousePressed', x, y, button: 'left', buttons: 1, clickCount: 1 });
    await sleep(60);
    await send('Input.dispatchMouseEvent', { type: 'mouseReleased', x, y, button: 'left', buttons: 0, clickCount: 1 });
    await sleep(700);
  };
  const evalJs = async (expression) => {
    const r = await send('Runtime.evaluate', { expression, returnByValue: true });
    return r.result && r.result.value;
  };

  await send('Page.navigate', { url: APP });
  await sleep(5000);

  const haveState = await evalJs("!!localStorage.getItem('flutter.arrow_puzzle_state_v1')");
  if (!haveState) {
    await evalJs(`(() => {
      const rec = {};
      for (let i = 1; i <= 36; i++) rec[i] = { s: i % 7 === 0 ? 2 : 3, c: i % 9 === 0, t: 28000 + i * 1400, d: Date.now() - i * 3600000 };
      const pad = (n) => String(n).padStart(2, '0');
      const day = (d) => d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate());
      const daily = [];
      for (let i = 1; i <= 6; i++) { const d = new Date(); d.setDate(d.getDate() - i); daily.push(day(d)); }
      const state = { unlocked: 37, coins: 480, hints: 3, duelWins: 4, duelBest: 61000,
        onlineWins: 3, onlineLosses: 2, onlineBest: 52000, bestStreak: 6,
        sound: true, haptics: true, tutorial: true, records: rec, daily };
      localStorage.setItem('flutter.arrow_puzzle_state_v1', JSON.stringify(JSON.stringify(state)));
      return 'seeded';
    })()`);
    await send('Page.reload');
    await sleep(5000);
  }

  await shot('01-home');

  // World 1 card on the home screen.
  await tap(195, 645);
  await sleep(900);
  await shot('02-worlds');

  // Continue at level 37.
  await tap(195, 250);
  await sleep(1400);
  await shot('03-play-full');

  // Clear four arrows that already point at open edges.
  for (const [x, y] of [[59, 287], [127, 287], [263, 287], [59, 559]]) {
    await tap(x, y);
  }
  await sleep(900);
  await shot('03-play');

  // Back to the world, back to home.
  await tap(38, 28);
  await sleep(900);
  await tap(38, 28);
  await sleep(1200);
  await shot('04-check-home');

  // Daily.
  await tap(105, 415);
  await sleep(1500);
  await shot('05-daily');

  await tap(38, 28);
  await sleep(1200);

  // Duel hub.
  await tap(300, 415);
  await sleep(1500);
  await shot('06-duel');

  // Online lobby.
  await tap(195, 250);
  await sleep(1500);
  await shot('07-lobby');

  console.log('done');
  ws.close();
  process.exit(0);
}

main().catch((e) => { console.error('FAILED', e.message); try { process.kill(-chrome.pid); } catch {} process.exit(1); });
