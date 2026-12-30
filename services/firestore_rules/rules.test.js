import {readFileSync} from 'node:fs';
import {after, before, beforeEach, test} from 'node:test';
import {assertFails, assertSucceeds, initializeTestEnvironment} from '@firebase/rules-unit-testing';
import {
  collection, collectionGroup, deleteDoc, doc, getDoc, getDocs, serverTimestamp, setDoc, Timestamp,
  updateDoc, writeBatch,
} from 'firebase/firestore';

let env;
const attempt = (changes = {}) => ({
  data: '{}', deleted: false, updatedAt: 1, writtenAt: serverTimestamp(), ...changes,
});
const as = (uid) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();
const path = 'users/ari/attempts/one';

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-reasonmint',
    firestore: {
      host: '127.0.0.1', port: 8181,
      rules: readFileSync(new URL('../../firestore.rules', import.meta.url), 'utf8'),
    },
  });
});
after(() => env.cleanup());
beforeEach(() => env.clearFirestore());

test('a learner can save, list, change and delete their own work', async () => {
  const db = as('ari');
  await assertSucceeds(setDoc(doc(db, path), attempt()));
  await assertSucceeds(setDoc(doc(db, path), attempt({data: '', deleted: true, updatedAt: 2})));
  await assertSucceeds(getDocs(collection(db, 'users/ari/attempts')));
  await assertSucceeds(setDoc(doc(db, 'users/ari/state/preferences'), {data: '{}', writtenAt: serverTimestamp()}));
  await assertSucceeds(getDoc(doc(db, 'users/ari/state/preferences')));
  await assertSucceeds(deleteDoc(doc(db, path)));
  await assertSucceeds(deleteDoc(doc(db, 'users/ari/state/preferences')));
});

for (const who of ['sam', null]) {
  test(`${who ?? 'a signed-out visitor'} cannot reach another learner's work`, async () => {
    await assertSucceeds(setDoc(doc(as('ari'), path), attempt()));
    const db = as(who);
    await assertFails(getDoc(doc(db, path)));
    await assertFails(getDocs(collection(db, 'users/ari/attempts')));
    await assertFails(getDocs(collectionGroup(db, 'attempts')));
    await assertFails(setDoc(doc(db, path), attempt()));
    await assertFails(deleteDoc(doc(db, path)));
    await assertFails(getDoc(doc(db, 'users/ari/state/preferences')));
    await assertFails(setDoc(doc(db, 'users/ari/state/preferences'), {data: '{}', writtenAt: serverTimestamp()}));
  });
}

test('malformed or oversized records are refused', async () => {
  const db = as('ari');
  for (const bad of [
    {extra: true}, {data: 5}, {deleted: 'no'}, {deleted: true}, {updatedAt: 'now'},
    {writtenAt: Timestamp.fromMillis(1)}, {data: 'x'.repeat(900001)},
  ]) await assertFails(setDoc(doc(db, path), attempt(bad)));
  await assertFails(setDoc(doc(db, path), {data: '{}'}));
});

test('everything else is closed, even to the owner', async () => {
  const db = as('ari');
  await assertFails(setDoc(doc(db, 'users/ari'), {admin: true}));
  await assertFails(setDoc(doc(db, 'users/ari/state/other'), {data: '{}', writtenAt: serverTimestamp()}));
  await assertFails(getDoc(doc(db, 'settings/app')));
});

const makeAdmin = (uid) => env.withSecurityRulesDisabled(
  (context) => setDoc(doc(context.firestore(), `admins/${uid}`), {}),
);
const live = 'catalog/live';
const versionPath = (version) => `${live}/versions/${version}`;
const publish = (db, uid, version, changes = {}) => {
  const batch = writeBatch(db);
  batch.set(doc(db, live), {version, writtenAt: serverTimestamp()});
  batch.set(doc(db, versionPath(version)), {
    data: '{}', version, note: '', by: uid, writtenAt: serverTimestamp(), ...changes,
  });
  return batch.commit();
};
const draft = (uid, revision, changes = {}) => ({
  data: '{}', revision, by: uid, writtenAt: serverTimestamp(), ...changes,
});

test('an admin can publish, and everyone can read only the current version', async () => {
  await makeAdmin('boss');
  const db = as('boss');
  await assertSucceeds(getDoc(doc(db, versionPath(1))));
  await assertSucceeds(publish(db, 'boss', 1));
  await assertSucceeds(publish(db, 'boss', 2));
  await assertSucceeds(getDocs(collection(db, `${live}/versions`)));
  for (const who of ['ari', null]) {
    const reader = as(who);
    await assertSucceeds(getDoc(doc(reader, live)));
    await assertSucceeds(getDoc(doc(reader, versionPath(2))));
    await assertFails(getDoc(doc(reader, versionPath(1))));
    await assertFails(getDocs(collection(reader, `${live}/versions`)));
    await assertFails(getDocs(collection(reader, 'catalog')));
  }
});

test('nobody else can publish, edit the draft or read it', async () => {
  await makeAdmin('boss');
  await assertSucceeds(setDoc(doc(as('boss'), 'catalog/draft'), draft('boss', 1)));
  for (const who of ['ari', null]) {
    const db = as(who);
    await assertFails(publish(db, who ?? 'boss', 1));
    await assertFails(getDoc(doc(db, 'catalog/draft')));
    await assertFails(setDoc(doc(db, 'catalog/draft'), draft(who ?? 'boss', 2)));
    await assertFails(setDoc(doc(db, 'catalog/other'), {data: '{}'}));
  }
});

test('nobody can make themselves an admin or look up who is one', async () => {
  await makeAdmin('boss');
  for (const who of ['ari', 'boss', null]) {
    const db = as(who);
    await assertFails(setDoc(doc(db, 'admins/ari'), {}));
    await assertFails(getDocs(collection(db, 'admins')));
    if (who !== 'boss') await assertFails(getDoc(doc(db, 'admins/boss')));
  }
  await assertFails(deleteDoc(doc(as('boss'), 'admins/boss')));
  await assertSucceeds(getDoc(doc(as('boss'), 'admins/boss')));
  await assertSucceeds(getDoc(doc(as('ari'), 'admins/ari')));
});

test('published versions move one at a time and never change', async () => {
  await makeAdmin('boss');
  const db = as('boss');
  await assertFails(publish(db, 'boss', 2));
  await assertSucceeds(publish(db, 'boss', 1));
  await assertFails(publish(db, 'boss', 1));
  await assertFails(publish(db, 'boss', 3));
  await assertFails(updateDoc(doc(db, versionPath(1)), {data: 'changed'}));
  await assertFails(deleteDoc(doc(db, versionPath(1))));
  await assertFails(deleteDoc(doc(db, live)));
  // Neither half can be written alone.
  await assertFails(setDoc(doc(db, live), {version: 2, writtenAt: serverTimestamp()}));
  await assertFails(setDoc(doc(db, versionPath(2)), {
    data: '{}', version: 2, note: '', by: 'boss', writtenAt: serverTimestamp(),
  }));
  for (const bad of [
    {data: ''}, {data: 5}, {data: 'x'.repeat(900001)}, {by: 'ari'}, {extra: true},
    {note: 'x'.repeat(301)}, {writtenAt: Timestamp.fromMillis(1)},
  ]) await assertFails(publish(db, 'boss', 2, bad));
  await assertSucceeds(publish(db, 'boss', 2));
});

test('an old draft cannot replace a newer one', async () => {
  await makeAdmin('boss');
  const at = doc(as('boss'), 'catalog/draft');
  await assertSucceeds(setDoc(at, draft('boss', 1)));
  await assertSucceeds(setDoc(at, draft('boss', 2)));
  await assertFails(setDoc(at, draft('boss', 2)));
  await assertFails(setDoc(at, draft('boss', 4)));
  await assertFails(setDoc(at, draft('ari', 3)));
  await assertFails(setDoc(at, draft('boss', 3, {data: 'x'.repeat(900001)})));
  await assertFails(deleteDoc(at));
});
