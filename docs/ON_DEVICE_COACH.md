# The in-app coach

A small text model ships inside the app (`apps/solveit/assets/coach/model.bin`, 2.2 MB) and runs in plain Dart on Android and the web. It needs no server and no connection.

It reads an answer, says which parts it can spot (for example the input, the output, the technique or the cost), and asks one question about what is missing. Questions come from written lesson content. It does not write free text, does not judge whether an answer is right, and never blocks the next step.

It also compares the time cost the learner states, like O(n²), with the cost in the written solution, and asks a question when they differ. This is plain text matching, not the model. It stays quiet when either cost is unclear or uses more than one variable.

**How it is made:** the word vectors of `minishlab/potion-base-2M` (MIT) are reduced and quantised, then small classifiers are trained on written examples plus lesson text. See `services/on_device_coach/`.

**Measured with 4-fold cross-validation** (each fold is tested on examples it did not train on):

| Task | Answers when confident | Right when it answers |
| --- | --- | --- |
| Which technique | 51% | 92% |
| Which parts are present | 68% | 89% |

When it is not confident it says less. A separate hold-out set scores higher (96% and 100%), but the same author wrote it, so the numbers above are the fair ones.

**Known limit:** no real learner answers were used, in training or testing. Before relying on it widely, collect answers from consenting learners and measure again. English only.

Retrain: `python services/on_device_coach/train.py --base <potion folder> --corpus corpus.json`, with the corpus from `apps/solveit/tool/export_coach_corpus.dart`.

Gemini is off in normal builds. `--dart-define=REASONMINT_GEMINI=true` adds an optional second opinion; the privacy policy must be updated before shipping that.
