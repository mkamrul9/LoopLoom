# Reasonmint Play listing draft

This copy describes the current Android app. Review it in Play Console before submission and keep screenshots consistent with the actual build.

- App name: **Reasonmint** (pending name clearance)
- Short description: **Learn to think through coding interviews, one clear step at a time.**
- Category: **Education**
- Support and privacy contact: **cdkamrul9@gmail.com**
- Privacy policy: **https://looploom-coach-2026.web.app/privacy.html**

## Full description

Freeze when you see a coding problem? Reasonmint helps you work out an approach, one step at a time.

Each problem has three short steps: understand it, plan it, code it. A coach built into the app reads your answer, points out what it can spot, and asks about what's missing. It runs on your phone, so it works offline.

Pick a path that fits: start from the basics, follow Blind 75, prepare for an interview this week, or go through all 300 problems. Learn 18 patterns with animated dry runs, and guess each step before you see it.

Finished problems come back for review so the ideas stick. Write code drafts in C++, Python, JavaScript or TypeScript.

No account needed. Sign in only if you want your work backed up and on your other devices. No ads.

The coach gives guidance, not a verdict. Full statements for some problems open on LeetCode, which is not affiliated with Reasonmint.

## Screenshot plan

Real Android screens at phone size: Today, a problem with the coach's reply, a pattern visual, the path chooser, Progress.

## Play Console declarations to verify

- **Hidden courses:** the first release hides the database, backend and frontend courses. Add them to the description only when they are turned on.
- **Data safety:** optional email address, user ID and user-generated content (answers, code, notes) are collected for account management and app functionality, encrypted in transit, and can be deleted. Google sign-in may also share name and photo. Firebase and App Check process device identifiers and integrity signals, also for guests, because the app checks for new problems. Check this against the final build.
- **Account deletion URL:** `https://looploom-coach-2026.web.app/privacy.html#delete-account`
- **App access:** nothing is locked behind sign-in.
- No purchases, ads, analytics or public code judge.
- Enter the privacy URL above in Play Console's privacy field. The same page is linked from Settings.
- Complete the app access, ads, content rating, target audience, news/health/financial and other applicable App content declarations with the account owner. The intended audience is developers preparing for interviews, not children.
- Internal testing must verify the Play App Signing SHA-256 fingerprint with Firebase App Check. Sideloaded debug-signed APKs do not prove that sign-in works in the Play-installed app.

Google's [Play review preparation](https://support.google.com/googleplay/android-developer/answer/9859455) requires a public in-app and store privacy link. Its [Data safety guide](https://support.google.com/googleplay/android-developer/answer/10787469) describes device identifiers and user-generated content. Check those policies again in Play Console at submission time.
