// Drives the real web app in a headless browser against Firebase emulators on
// this computer. Nothing here can reach the live project.
import {spawn} from 'node:child_process';
import {randomBytes} from 'node:crypto';
import {existsSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync} from 'node:fs';
import {createServer} from 'node:http';
import {tmpdir} from 'node:os';
import {extname, join, normalize} from 'node:path';
import {fileURLToPath} from 'node:url';

export const project = 'demo-reasonmint';
const root = fileURLToPath(new URL('../../apps/solveit/build/web-local-firebase', import.meta.url));
const shots = process.env.SHOTS;
export const auth = 'http://127.0.0.1:9187';
export const store = `http://127.0.0.1:8181/v1/projects/${project}/databases/(default)/documents`;
const app = 'http://127.0.0.1:8124';
const browserPath = process.env.BROWSER_PATH
  ?? 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe';
if (!existsSync(join(root, 'main.dart.js'))) throw new Error(`Build the test app first: ${root}`);
if (process.env.GCLOUD_PROJECT !== project) throw new Error('Run this through npm, so it uses the emulators.');

export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const results = [];
export const check = (name, ok, detail = '') => {
  results.push(ok);
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${ok || !detail ? '' : `  (${detail})`}`);
};
export async function until(read, accept = Boolean, ms = 15000) {
  const end = Date.now() + ms;
  let value;
  do {
    value = await read();
    if (accept(value)) return value;
    await sleep(200);
  } while (Date.now() < end);
  return value;
}

// ---- What the server holds, read as the emulator's owner.
export const owner = {Authorization: 'Bearer owner', 'Content-Type': 'application/json'};
export const json = async (url, options) => {
  const response = await fetch(url, options);
  return {status: response.status, body: await response.json().catch(() => ({}))};
};
export const users = async () => (await json(
  `${auth}/identitytoolkit.googleapis.com/v1/projects/${project}/accounts:query`,
  {method: 'POST', headers: owner, body: '{}'})).body.userInfo ?? [];
export const uidOf = async (email) => (await users()).find((u) => u.email === email)?.localId;
export const signInDirectly = async (email, password) => (await json(
  `${auth}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=local-only`,
  {method: 'POST', headers: {'Content-Type': 'application/json'},
    body: JSON.stringify({email, password, returnSecureToken: true})})).body;

// ---- The app's files.
const types = {'.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.wasm': 'application/wasm', '.svg': 'image/svg+xml', '.png': 'image/png'};
const server = createServer((request, response) => {
  const path = normalize(decodeURIComponent(new URL(request.url, app).pathname));
  let file = join(root, path);
  if (path.includes('looploom-sw')) return response.writeHead(404).end();
  if (!extname(path)) file = join(root, 'index.html');
  if (!file.startsWith(root) || !existsSync(file)) return response.writeHead(404).end();
  response.writeHead(200, {'Content-Type': types[extname(file)] ?? 'application/octet-stream', 'Cache-Control': 'no-store'});
  response.end(readFileSync(file));
});
await new Promise((r) => server.listen(8124, '127.0.0.1', r));

// ---- The browser. Each device is a separate, empty browser profile.
const edge = spawn(browserPath, ['--headless=new', '--remote-debugging-port=9334',
  `--user-data-dir=${mkdtempSync(join(tmpdir(), 'reasonmint-edge-'))}`, '--no-first-run', 'about:blank'], {stdio: 'ignore'});
let socket, messageId = 0;
const waiting = new Map(), hosts = new Map();
const send = (method, params = {}, sessionId) => new Promise((resolve, reject) => {
  waiting.set(++messageId, (m) => (m.error ? reject(new Error(`${method}: ${m.error.message}`)) : resolve(m.result)));
  socket.send(JSON.stringify({id: messageId, method, params, sessionId}));
});

export class Device {
  static async open(name) {
    const device = new Device();
    device.name = name;
    const {browserContextId} = await send('Target.createBrowserContext');
    const {targetId} = await send('Target.createTarget', {url: 'about:blank', browserContextId});
    device.session = (await send('Target.attachToTarget', {targetId, flatten: true})).sessionId;
    for (const domain of ['Page', 'Network', 'Runtime']) await device.send(`${domain}.enable`);
    await device.send('Emulation.setDeviceMetricsOverride', {width: 900, height: 1500, deviceScaleFactor: 1, mobile: false});
    return device;
  }
  send(method, params) { return send(method, params, this.session); }
  async run(expression) {
    const {result} = await this.send('Runtime.evaluate', {expression, awaitPromise: true, returnByValue: true});
    return result.value;
  }
  async go(path) {
    await this.send('Page.navigate', {url: app + path});
    await sleep(300);
    // Turns on the labels that screen readers use, so controls can be found by name.
    await until(() => this.run("(() => { const p = document.querySelector('flt-semantics-placeholder'); if (p) p.click(); return !!document.querySelector('flt-semantics'); })()"), Boolean, 30000);
  }
  find(label) {
    return this.run(`(() => {
      const wanted = ${JSON.stringify(label)}; let best;
      for (const e of document.querySelectorAll('flt-semantics, flt-semantics input, flt-semantics textarea, flt-semantics span')) {
        const text = (e.getAttribute('aria-label') ?? e.textContent ?? '').trim();
        if (text !== wanted && !text.startsWith(wanted + '\\n')) continue;
        const r = e.getBoundingClientRect();
        if (!r.width || !r.height) continue;
        const input = /INPUT|TEXTAREA/.test(e.tagName) ? 0 : 1;
        const rank = input * 1e9 + r.width * r.height;
        if (!best || rank < best.rank) best = {rank, x: r.x + r.width / 2, y: r.y + r.height / 2};
      }
      return best ?? null; })()`);
  }
  text() {
    return this.run("[...document.querySelectorAll('flt-semantics-host, flt-announcement-host')].map(h => h.textContent + ' ' + [...h.querySelectorAll('[aria-label]')].map(e => e.getAttribute('aria-label')).join(' ') + ' ' + [...h.querySelectorAll('input,textarea')].map(e => e.value).join(' ')).join(' ')");
  }
  shows(text, ms = 15000) { return until(async () => (await this.text())?.includes(text), Boolean, ms); }
  async tap(label) {
    const at = await until(() => this.find(label));
    if (!at) {
      await this.shot('not-found');
      throw new Error(`${this.name}: cannot find "${label}" on screen: ${(await this.text())?.slice(0, 500)}`);
    }
    await sleep(350); // Let page and dialog animations settle.
    const spot = await this.find(label) ?? at;
    for (const type of ['mouseMoved', 'mousePressed', 'mouseReleased']) {
      await this.send('Input.dispatchMouseEvent', {type, x: spot.x, y: spot.y, button: type === 'mouseMoved' ? 'none' : 'left', clickCount: 1});
    }
    await sleep(250);
  }
  // Taps the newest match: a dialog button that shares its name with the page.
  async tapLast(label) {
    await sleep(500);
    const spot = await until(() => this.run(`(() => {
      const found = [...document.querySelectorAll('flt-semantics')].filter((e) => (e.getAttribute('aria-label') ?? e.textContent ?? '').trim() === ${JSON.stringify(label)});
      const r = found.at(-1)?.getBoundingClientRect();
      return r ? {x: r.x + r.width / 2, y: r.y + r.height / 2} : null; })()`));
    if (!spot) throw new Error(`${this.name}: cannot find "${label}"`);
    for (const type of ['mouseMoved', 'mousePressed', 'mouseReleased']) {
      await this.send('Input.dispatchMouseEvent', {type, x: spot.x, y: spot.y, button: type === 'mouseMoved' ? 'none' : 'left', clickCount: 1});
    }
    await sleep(250);
  }
  // Turns the wheel until the label is well inside the window.
  async scrollTo(label, height = 1500) {
    for (let i = 0; i < 40; i++) {
      const at = await this.find(label);
      if (at && at.y > 120 && at.y < height - 200) return;
      await this.send('Input.dispatchMouseEvent', {type: 'mouseWheel', x: 200, y: height / 2, deltaX: 0, deltaY: at && at.y < 120 ? -200 : 200});
      await sleep(250);
    }
  }
  async type(label, value) {
    await this.tap(label);
    await this.run('document.activeElement?.select?.()');
    await this.send('Input.insertText', {text: value});
    await sleep(200);
  }
  async shot(name) {
    if (!shots) return;
    mkdirSync(shots, {recursive: true});
    writeFileSync(join(shots, `${this.name}-${name}.png`), Buffer.from((await this.send('Page.captureScreenshot')).data, 'base64'));
  }
  // Whether this device's own saved work contains the text.
  holds(text) {
    return this.run(`(async () => { const db = await new Promise((r, j) => { const q = indexedDB.open('solveit-workbook'); q.onsuccess = () => r(q.result); q.onerror = () => j(q.error); });
      let found = false; for (const s of db.objectStoreNames) found ||= JSON.stringify(await new Promise((r) => { const q = db.transaction(s).objectStore(s).getAll(); q.onsuccess = () => r(q.result); })).includes(${JSON.stringify(text)});
      db.close(); return found; })()`);
  }
  async write(text) {
    await this.go('/');
    await this.tap((await until(() => this.find('Continue'), Boolean, 1500)) ? 'Continue' : 'Start');
    await this.type('Your answer', text);
    await until(() => this.holds(text));
  }
  async account(email, password, {create = false} = {}) {
    await this.go('/account');
    if (create) await this.tap('New here? Create an account');
    await this.submit(email, password, create);
  }
  async submit(email, password, create) {
    await this.type('Email', email);
    await this.type('Password', password);
    await this.tap(create ? 'Create account' : 'Sign in');
  }
  backedUp() { return this.shows('Backed up at', 25000); }
}

export const password = () => randomBytes(12).toString('base64url');

// Runs the steps, then closes everything and reports.
export async function run(steps) {
  try {
    const version = await until(() => fetch('http://127.0.0.1:9334/json/version').then((r) => r.json()).catch(() => null));
    socket = new WebSocket(version.webSocketDebuggerUrl);
    await new Promise((r) => (socket.onopen = r));
    socket.onmessage = ({data}) => {
      const m = JSON.parse(data);
      if (m.method === 'Network.requestWillBeSent' && /^http/.test(m.params.request.url)) hosts.set(new URL(m.params.request.url).host, m.params.request.url);
      if (m.method === 'Runtime.exceptionThrown') console.log('  page error:', m.params.exceptionDetails.exception?.description?.slice(0, 200));
      if (m.id) { waiting.get(m.id)?.(m); waiting.delete(m.id); }
    };
    await steps();
    const outside = [...hosts].filter(([host]) => !host.startsWith('127.0.0.1') && host !== 'www.gstatic.com').map(([, url]) => url);
    check('No live Firebase service was contacted', outside.length === 0, outside.join(', '));
  } catch (error) {
    check('The run finished', false, error.message);
  } finally {
    await Promise.race([send('Browser.close').catch(() => {}), sleep(2000)]).catch(() => {});
    edge.kill();
    server.close();
  }
  const failed = results.filter((ok) => !ok).length;
  console.log(`\n${results.length - failed} passed, ${failed} failed`);
  process.exit(failed ? 1 : 0);
}
