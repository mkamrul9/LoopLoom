import {readFileSync} from 'node:fs';
import {after, before, beforeEach, test} from 'node:test';
import {assertFails, assertSucceeds, initializeTestEnvironment} from '@firebase/rules-unit-testing';
import {
  collection, collectionGroup, deleteDoc, doc, getDoc, getDocs, serverTimestamp, setDoc, Timestamp,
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
