// Checks the admin panel in the real app: who gets in, what learners see before
// and after publishing, and that the server refuses everyone else.
//   npm run test:admin   (after building apps/solveit/build/web-local-firebase)
import {check, Device, json, owner, password, run, signInDirectly, sleep, store, uidOf, until} from './harness.mjs';

const boss = {email: 'boss@example.test', password: password()};
const catalog = async () => (await json(`${store}/catalog/live`, {headers: owner})).body.fields;
const version = async () => Number((await catalog())?.version?.integerValue ?? 0);
const content = async (number) => (await json(`${store}/catalog/live/versions/${number}`, {headers: owner})).body.fields?.data?.stringValue ?? '';
const draft = async () => (await json(`${store}/catalog/draft`, {headers: owner})).body.fields?.data?.stringValue ?? '';

await run(async () => {
  const admin = await Device.open('admin'), learner = await Device.open('learner');

  // Before anything is published.
  await learner.go('/essentials');
  check('A guest starts without the courses', await learner.shows('Learn') && !(await learner.text()).includes('Courses'), await learner.text());
  await learner.shot('patterns-only');

  // Becoming an admin.
  await admin.go('/admin');
  check('A guest is asked to sign in', await admin.shows('Sign in with your admin account.'), await admin.text());
  await admin.account(boss.email, boss.password, {create: true});
  await admin.backedUp();
  const uid = await uidOf(boss.email);
  await admin.go('/admin');
  check('Any other account is kept out and sees its ID', await admin.shows('This account is not an admin.') && (await admin.text()).includes(uid), await admin.text());
  await admin.shot('not-admin');
  await json(`${store}/admins/${uid}`, {method: 'PATCH', headers: owner, body: '{"fields":{}}'});
  await admin.tap('Check again');
  check('The admin gets in', await admin.shows('Nothing published yet'), await admin.text());
  await admin.shot('overview');

  // Showing a section.
  await admin.tap('Show & hide');
  await admin.shot('sections');
  await admin.tap('Courses');
  check('An edit saves itself as a draft', await until(async () => {
    const saved = await draft();
    return saved && !saved.includes('section:courses');
  }), await draft());
  check('A draft is not public', await version() === 0);
  await learner.go('/essentials');
  await sleep(1500);
  check('Learners do not see a draft', !(await learner.text()).includes('Courses'));

  // Writing a problem.
  await admin.tap('Problems');
  await admin.shot('problems');
  await admin.tap('New');
  await admin.type('Title', 'Pair with a target');
  await admin.type('One-line summary', 'Find two numbers that add to a target.');
  await admin.type('What to solve', 'Return the places of two numbers that add to the target.');
  await admin.type('Example', 'nums = [2, 7], target = 9');
  await admin.type('Limits', 'There is exactly one answer.');
  await admin.shot('editor');
  for (const [label, value] of [
    ['Hint 1', 'What have you already seen?'],
    ['Solution explained', 'Save each number in a map while you read. This takes O(n) time.'],
  ]) {
    await admin.scrollTo(label);
    await admin.type(label, value);
  }
  await admin.scrollTo('Start from an example');
  await admin.tap('Start from an example');
  await sleep(600);
  await admin.shot('editor-dry-run');
  await admin.tap('Save');
  check('The new problem is in the draft', await until(async () => (await draft()).includes('Pair with a target')), await admin.text());

  // Publishing.
  await admin.tap('Publish');
  check('Publishing lists what will change', await admin.shows('Publish to all learners?') && (await admin.text()).includes('Pair with a target'), await admin.text());
  await admin.shot('publish');
  await admin.tapLast('Publish');
  check('Publishing makes version 1', await until(async () => await version() === 1), await admin.text());
  check('The published copy has the problem', (await content(1)).includes('Pair with a target'));
  await learner.go('/essentials');
  check('A guest now sees the courses', await learner.shows('Courses'), await learner.text());
  await learner.go('/practice');
  await learner.go('/roadmaps');
  await sleep(800);
  await learner.shot('practice');
  check('A guest’s device keeps the new problem', await learner.holds('Pair with a target'));

  // The server decides, not the app.
  const guest = (path, options) => fetch(`${store}/${path}`, options).then((r) => r.status);
  const other = (await json('http://127.0.0.1:9187/identitytoolkit.googleapis.com/v1/accounts:signUp?key=local-only', {
    method: 'POST', headers: {'Content-Type': 'application/json'},
    body: JSON.stringify({email: 'sam@example.test', password: password(), returnSecureToken: true}),
  })).body;
  const write = (token) => ({method: 'PATCH', body: '{"fields":{"version":{"integerValue":"2"}}}',
    headers: {'Content-Type': 'application/json', ...(token ? {Authorization: `Bearer ${token}`} : {})}});
  check('Guests can read the published catalog', await guest('catalog/live') === 200 && await guest('catalog/live/versions/1') === 200);
  check('Guests cannot read the draft or change anything', await guest('catalog/draft') === 403 && await guest('catalog/live', write()) === 403);
  check('Another account cannot publish or become an admin', await guest('catalog/live', write(other.idToken)) === 403
    && await guest(`admins/${other.localId}`, write(other.idToken)) === 403);

  // Hiding it again.
  await admin.tap('Show & hide');
  await admin.tap('Courses');
  await admin.tap('Publish');
  await admin.tapLast('Publish');
  check('Hiding publishes version 2', await until(async () => await version() === 2), await admin.text());
  await learner.go('/essentials');
  check('The courses disappear for guests', await until(async () => !(await learner.text()).includes('Courses')), await learner.text());
  check('Version 1 is no longer public', await guest('catalog/live/versions/1') === 403);
  await admin.tap('History');
  check('The history lists both versions', await admin.shows('Version 2 · live') && (await admin.text()).includes('Version 1'), await admin.text());
  await admin.shot('history');

  // Losing access takes effect at the server at once.
  await json(`${store}/admins/${uid}`, {method: 'DELETE', headers: owner});
  const {idToken} = await signInDirectly(boss.email, boss.password);
  check('A removed admin is refused straight away', await guest('catalog/draft', {headers: {Authorization: `Bearer ${idToken}`}}) === 403);
});
