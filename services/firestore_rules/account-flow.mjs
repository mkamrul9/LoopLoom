// Uses the real app like a person would, with made-up accounts on Firebase
// emulators on this computer. Nothing here can reach the live project.
//   npm run test:accounts   (after building apps/solveit/build/web-local-firebase)
import {auth, check, Device, json, owner, password, project, run, signInDirectly, sleep, store, uidOf, until} from './harness.mjs';

const attempts = async (uid) => ((await json(`${store}/users/${uid}/attempts`, {headers: owner})).body.documents ?? []);
const savedText = async (uid) => JSON.stringify(await attempts(uid));
const hasPreferences = async (uid) =>
  (await json(`${store}/users/${uid}/state/preferences`, {headers: owner})).status === 200;

const ari = {email: 'ari@example.test', password: password()};
const bo = {email: 'bo@example.test', password: password()};

await run(async () => {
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
});
