# Admin panel

The admin panel decides what learners see, and is where new problems are written. Open **Settings → Admin**, or go to `/admin`. Only admins see the button.

## What you can do

- **Show & hide:** Patterns (all, or one at a time), Courses (all, or one at a time), the quick interview check, and each practice path. Also choose whether new learners start with 3 or 5 steps, and write a short announcement for Today.
- **Problems:** search all problems, hide or show one or many, edit the text of any built-in problem, and write new ones. "Needs hints" lists the 135 problems that still use general guidance.
- **History:** the last 15 published versions. Restore copies one into your draft.

Every edit saves to a **draft**. Learners see nothing until you press **Publish**, which first lists what will change. Learners' devices look for a new version when the app opens, at most once every 6 hours, and keep the last one when offline. Your own device updates at once.

## What learners get when something is hidden

- Hidden problems leave Today, the paths, search, reviews and saved problems. Anyone who already has work on one can still open it from Progress.
- Links to a hidden section lead back to a visible page.
- A learner on a hidden path moves to the first visible one. At least one path must stay visible.
- A new problem that was never published stays private.

Version 1 of the app ships with **Courses hidden**, even before anything is published and without Firebase. The default is `Catalog.defaultHidden` in `apps/solveit/lib/data/catalog.dart`.

## Writing a problem

The editor lists what is still missing. A problem needs a title, pattern, summary, statement, example, limits, one hint, an explanation and at least one input. Starter code for C++, Python, JavaScript and TypeScript is made from the inputs. **Preview as a learner** opens the real practice screen; nothing typed there is saved.

Write in your own words. Statements on LeetCode and similar sites are copyrighted; link to them instead.

State the cost like "O(n) time" in the explanation. The coach compares it with the learner's answer.

### Animated dry runs

Without one, learners see the animation of the pattern. To give a problem its own, write one step per line:

```text
goal: Find two numbers that add to 9
row: 2, 7, 11, 15
Look at 2 | It needs a 7. We have not seen one, so save 2. | i=0 | saved: 2
Look at 7 | It needs a 2. That is saved. | i=1 | saved: 2
Return both places | 2 is at 0 and 7 is at 1. | done=0,1 | answer: [0, 1]
```

Each step is `title | what happens | marks | what is remembered`. Marks: `i=0` points at a place, `done=0,1` turns places green, `off=2` fades one. Places start at 0. Up to 10 values, 30 steps and 3 pointers. It suits lists and text, not trees or graphs.

## Become the first admin (once)

1. Finish the Firebase steps in [Accounts](ACCOUNTS.md#one-time-setup-in-the-firebase-console), including deploying the rules.
2. In the app, create an account and open `/admin`. It shows your user ID. Copy it.
3. In the Firebase console, open Firestore and start a collection named `admins`. Add a document whose ID is your user ID. It needs no fields.
4. Back in the app, press **Check again**.

To remove an admin, delete their document. It takes effect immediately.

## How it is protected

Hiding the button is only for tidiness. `firestore.rules` checks every request:

| Path | Read | Write |
|---|---|---|
| `admins/{uid}` | That person only | Nobody. Console only. |
| `catalog/draft` | Admins | Admins, one revision at a time |
| `catalog/live` | Everyone | Admins, one version at a time |
| `catalog/live/versions/{n}` | Everyone for the live version, admins for the rest | Admins can add. Nobody can change or delete. |

If two admins edit at once, the second one is told to load the latest instead of overwriting it. Rows are matched to learners' saved work by ID, so deleting a published problem makes that work unreadable. Hide it instead.

A catalog can hold about 850 KB of written text. That is enough to edit every built-in problem (measured at 720 KB) or to add a few hundred new ones. The Overview shows how much is used. Learners' apps first read a tiny version number and download the rest only when it changed, to stay inside Firebase's free tier. The 6-hour limit protects the free App Check quota, which sign-in needs too. It is `checkEvery` in `apps/solveit/lib/features/catalog/catalog_controller.dart`.

## Tests

`apps/solveit/test/catalog_test.dart` and `admin_panel_test.dart` cover the app. In `services/firestore_rules`, `npm test` checks the rules and `npm run test:admin` uses the real app from sign-up to publishing on local emulators. Build the test app first, as described in [Accounts](ACCOUNTS.md).
