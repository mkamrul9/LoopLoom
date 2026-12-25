# Accounts and sync

Signing in is optional. Guests never contact the account service. An account backs up the workbook and shares it between devices.

- **Sign-in:** Firebase Authentication with Google, or email and password.
- **Storage:** Cloud Firestore, `users/{uid}/attempts/{id}` and `users/{uid}/state/preferences`.
- **Access:** `firestore.rules` lets each learner reach only their own path, checks the shape and size of every write, and closes everything else. There is no admin role in the app.
- **Sync:** 10 seconds after a change, on resume, and on request. The most recent edit of an attempt wins. An attempt that is open on screen is not replaced. Deletions carry over.
- **Stays on the device:** code runner address and token, and the Gemini consent.
- **Sign out:** saves first, then removes the work from the device. If saving fails, the learner is warned.
- **Another account on the same device:** nothing is mixed; the learner chooses.
- **Delete account:** asks for identity again, removes the online copy, then the account. Work on the device stays.

Code: `apps/solveit/lib/features/account/`. Tests: `apps/solveit/test/account_test.dart` and `services/firestore_rules` (`npm install`, then `npm test`; needs Java).

## One-time setup in the Firebase console

These need the project owner:

1. Authentication → Sign-in method: enable **Google** and **Email/Password**. Under Settings, keep email enumeration protection on and require at least 8 characters.
2. Firestore Database: create the default database in production mode. The region cannot be changed later.
3. Project settings → Android app: add the SHA-1 and SHA-256 fingerprints of the Play App Signing key (and the debug key for local tests). Google sign-in on Android fails without them.
4. Deploy the rules **before** releasing a build with sign-in: `firebase deploy --only firestore`.
5. App Check: check the metrics for Authentication and Firestore, then enforce both.
