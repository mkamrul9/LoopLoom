// Uses the real app like a person would, with made-up accounts on Firebase
// emulators on this computer. Nothing here can reach the live project.
//   npm run test:accounts   (after building apps/solveit/build/web-local-firebase)
import {spawn} from 'node:child_process';
import {randomBytes} from 'node:crypto';
import {existsSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync} from 'node:fs';
import {createServer} from 'node:http';
import {tmpdir} from 'node:os';
import {extname, join, normalize} from 'node:path';
import {fileURLToPath} from 'node:url';

const project = 'demo-reasonmint';
const root = fileURLToPath(new URL('../../apps/solveit/build/web-local-firebase', import.meta.url));
const shots = process.env.SHOTS;
const auth = 'http://127.0.0.1:9187';
const store = `http://127.0.0.1:8181/v1/projects/${project}/databases/(default)/documents`;
const app = 'http://127.0.0.1:8124';
const browserPath = process.env.BROWSER_PATH
  ?? 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe';
if (!existsSync(join(root, 'main.dart.js'))) throw new Error(`Build the test app first: ${root}`);
if (process.env.GCLOUD_PROJECT !== project) throw new Error('Run this with: npm run test:accounts');

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const results = [];
const check = (name, ok, detail = '') => {
  results.push(ok);
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${ok || !detail ? '' : `  (${detail})`}`);
};
async function until(read, accept = Boolean, ms = 15000) {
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
const owner = {Authorization: 'Bearer owner', 'Content-Type': 'application/json'};
const json = async (url, options) => {
  const response = await fetch(url, options);
  return {status: response.status, body: await response.json().catch(() => ({}))};
};
const users = async () => (await json(
  `${auth}/identitytoolkit.googleapis.com/v1/projects/${project}/accounts:query`,
  {method: 'POST', headers: owner, body: '{}'})).body.userInfo ?? [];
const uidOf = async (email) => (await users()).find((u) => u.email === email)?.localId;
const attempts = async (uid) => ((await json(`${store}/users/${uid}/attempts`, {headers: owner})).body.documents ?? []);
const savedText = async (uid) => JSON.stringify(await attempts(uid));
const hasPreferences = async (uid) =>
  (await json(`${store}/users/${uid}/state/preferences`, {headers: owner})).status === 200;
const signInDirectly = async (email, password) => (await json(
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
const waiting = new Map(), hosts = new Set();
const send = (method, params = {}, sessionId) => new Promise((resolve, reject) => {
  waiting.set(++messageId, (m) => (m.error ? reject(new Error(`${method}: ${m.error.message}`)) : resolve(m.result)));
  socket.send(JSON.stringify({id: messageId, method, params, sessionId}));
});

class Device {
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

const password = () => randomBytes(12).toString('base64url');
const ari = {email: 'ari@example.test', password: password()};
const bo = {email: 'bo@example.test', password: password()};

try {
  const version = await until(() => fetch('http://127.0.0.1:9334/json/version').then((r) => r.json()).catch(() => null));
  socket = new WebSocket(version.webSocketDebuggerUrl);
  await new Promise((r) => (socket.onopen = r));
  socket.onmessage = ({data}) => {
    const m = JSON.parse(data);
    if (m.method === 'Network.requestWillBeSent' && /^http/.test(m.params.request.url)) hosts.add(new URL(m.params.request.url).host);
    if (m.method === 'Runtime.exceptionThrown') console.log('  page error:', m.params.exceptionDetails.exception?.description?.slice(0, 200));
    if (m.id) { waiting.get(m.id)?.(m); waiting.delete(m.id); }
  };

  const phone = await Device.open('phone'), laptop = await Device.open('laptop');

  // Creating an account.
  await phone.write('Work Ari did as a guest');
  await phone.account(ari.email, 'short7!', {create: true});
  check('A 7-character password is refused', await phone.shows('Use at least 8 characters.', 4000) && !(await uidOf(ari.email)));
  await phone.submit(ari.email, ari.password, true);
  check('An email account can be created', await phone.shows('You’re signed in'), await phone.text());
  check('The app says the work is backed up', await phone.backedUp());
  await phone.shot('signed-in');
  const ariId = await uidOf(ari.email);
  check('Guest work comes along and is saved online', (await savedText(ariId)).includes('Work Ari did as a guest'));

  // Signing out and back in.
  await phone.tap('Sign out');
  check('Signing out returns to the sign-in form', await phone.shows('Continue with Google'));
  check('Signing out removes the work from the device', !(await phone.holds('Work Ari did as a guest')));
  await phone.go('/');
  check('Today starts fresh after signing out', await phone.shows('Your next problem') && !(await phone.text()).includes('Pick up where you left off'));
  await phone.account(ari.email, 'wrong-password');
  check('A wrong password is refused with a clear message', await phone.shows('That email and password don’t match.'), await phone.text());
  await phone.submit(ari.email, ari.password);
  check('Signing in again works', await phone.backedUp(), await phone.text());
  check('The work is restored from the online copy', await phone.holds('Work Ari did as a guest'));
  await phone.go('/');
  check('Today offers to continue it', await phone.shows('Pick up where you left off'));

  // A second device.
  await laptop.account(ari.email, ari.password);
  await laptop.backedUp();
  check('A second device gets the work', await laptop.holds('Work Ari did as a guest'));
  await laptop.write('Changed by Ari on the laptop');
  check('A change backs up without pressing anything', await until(async () => (await savedText(ariId)).includes('Changed by Ari on the laptop'), Boolean, 25000));
  await phone.go('/account');
  await phone.backedUp();
  check('The first device receives that change', await until(() => phone.holds('Changed by Ari on the laptop')));

  // Two people on one device.
  await phone.tap('Sign out');
  await phone.shows('Continue with Google');
  await phone.account(ari.email, bo.password, {create: true});
  check('An email cannot be registered twice', await phone.shows('This email may already have an account.'), await phone.text());
  await phone.submit(bo.email, bo.password, true);
  check('A second person can create an account', await phone.backedUp(), await phone.text());
  const boId = await uidOf(bo.email);
  check('The second person sees none of the first person’s work', !(await phone.holds('Ari')));
  await phone.write('Work Bo did');
  await until(async () => (await savedText(boId)).includes('Work Bo did'), Boolean, 25000);
  check('Each person’s work is stored separately', (await savedText(boId)).includes('Work Bo did')
    && !(await savedText(boId)).includes('Ari') && !(await savedText(ariId)).includes('Bo'));
  const tokens = {[ariId]: (await signInDirectly(ari.email, ari.password)).idToken, [boId]: (await signInDirectly(bo.email, bo.password)).idToken};
  const as = (who, whose, options = {}) => fetch(`${store}/users/${whose}/${options.method ? 'state/preferences' : 'attempts'}`,
    {...options, headers: {Authorization: `Bearer ${tokens[who]}`, 'Content-Type': 'application/json'}}).then((r) => r.status);
  check('Each person can read their own work', await as(ariId, ariId) === 200 && await as(boId, boId) === 200);
  check('Neither can read the other’s work', await as(ariId, boId) === 403 && await as(boId, ariId) === 403);
  check('Neither can change or delete the other’s work', await as(boId, ariId, {method: 'PATCH', body: '{"fields":{}}'}) === 403
    && await as(boId, ariId, {method: 'DELETE'}) === 403);

  // Deleting an account.
  await phone.go('/account');
  await phone.backedUp();
  await phone.tap('Delete my account');
  await phone.shot('delete-dialog');
  await phone.type('Your password', 'wrong-password');
  await phone.tap('Delete account');
  check('Deleting needs the right password', await phone.shows('That email and password don’t match.') && !!(await uidOf(bo.email)) && (await attempts(boId)).length > 0, await phone.text());
  await phone.tap('Delete my account');
  await phone.type('Your password', bo.password);
  await phone.tap('Delete account');
  check('Deleting returns to the sign-in form', await phone.shows('Continue with Google'), await phone.text());
  check('The account is gone', !(await uidOf(bo.email)));
  check('All of its online work is gone', (await attempts(boId)).length === 0 && !(await hasPreferences(boId)));
  check('Work on the device stays, as promised', await phone.holds('Work Bo did'));
  check('The other person’s account and work are untouched', !!(await uidOf(ari.email)) && (await savedText(ariId)).includes('Changed by Ari on the laptop'));
  await phone.submit(bo.email, bo.password);
  check('A deleted account cannot sign in', await phone.shows('That email and password don’t match.'), await phone.text());

  // Resetting a password.
  const tablet = await Device.open('tablet');
  await tablet.go('/account');
  await tablet.type('Email', ari.email);
  await tablet.tap('Forgot your password?');
  await tablet.shows('a reset link is on its way');
  const codes = (await json(`${auth}/emulator/v1/projects/${project}/oobCodes`)).body.oobCodes ?? [];
  const reset = codes.findLast((c) => c.requestType === 'PASSWORD_RESET' && c.email === ari.email);
  check('A reset link is made for a real account', !!reset);
  check('A confirmation email is made for new accounts', codes.some((c) => c.requestType === 'VERIFY_EMAIL'));
  ari.password = password();
  if (reset) await fetch(`${reset.oobLink}&newPassword=${ari.password}`);
  await tablet.type('Password', ari.password);
  await tablet.tap('Sign in');
  check('The new password works and restores the work', await tablet.backedUp() && await tablet.holds('Changed by Ari on the laptop'), await tablet.text());

  // Deleting while another device is still signed in.
  await laptop.go('/account');
  // A password reset may sign other devices out.
  if (await laptop.shows('Continue with Google', 6000)) await laptop.submit(ari.email, ari.password);
  const signedInElsewhere = await laptop.backedUp();
  await tablet.tap('Delete my account');
  await tablet.type('Your password', ari.password);
  await tablet.tap('Delete account');
  await tablet.shows('Continue with Google');
  check('An account in use on two devices can be deleted', signedInElsewhere && !(await uidOf(ari.email)) && (await attempts(ariId)).length === 0);
  await laptop.tap('Back up now');
  await sleep(4000);
  check('Another signed-in device cannot bring deleted work back', (await attempts(ariId)).length === 0 && !(await hasPreferences(ariId)), await laptop.text());
  check('That device explains it was signed out and keeps its work', await laptop.shows('You’ve been signed out') && await laptop.holds('Changed by Ari on the laptop'), await laptop.text());
  await laptop.shot('after-delete-elsewhere');

  const outside = [...hosts].filter((h) => !h.startsWith('127.0.0.1') && h !== 'www.gstatic.com');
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
