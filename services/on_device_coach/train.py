"""Train Reasonmint's on-device answer reader.

It labels each sentence of an answer with a technique and an answer part. Input
features are the mean of pretrained potion-base-2M word vectors (frozen) plus
stemmed words and neighbouring word pairs; two linear heads are trained on
examples.py and, weakly, on authored lesson text. Everything is stored as int8.
Only numpy is needed.

  dart run tool/export_coach_corpus.dart corpus.json     (from apps/solveit)
  python services/on_device_coach/train.py --base <potion dir> --corpus corpus.json
Add --cv for 4-fold cross-validation without touching the holdout.
"""
import argparse, hashlib, json, re, struct
from pathlib import Path
import numpy as np
from examples import (INTENT_DEV, INTENT_MORE, INTENT_TRAIN, TECHNIQUE_DEV,
                      TECHNIQUE_MORE, TECHNIQUE_TRAIN)

HERE = Path(__file__).resolve().parent
OUT = HERE.parent.parent / "apps" / "solveit" / "assets" / "coach" / "model.bin"
TECH, PARTS = list(TECHNIQUE_TRAIN), list(INTENT_TRAIN)
L2, WEAK, STEPS, BIAS = 1e-4, .1, 120, .3
PATTERN_LABELS = [  # first match wins; mirrors techniqueForPattern in Dart
    ("trie", "trie"), ("sliding", "sliding_window"), ("window", "sliding_window"), ("prefix", "prefix_sum"),
    ("two pointer", "two_pointers"), ("binary search", "binary_search"), ("stack", "stack"), ("linked", "linked_list"),
    ("tree", "tree"), ("heap", "heap"), ("backtrack", "backtracking"), ("interval", "intervals"), ("graph", "graph"),
    ("grid", "graph"), ("dynamic", "dp"), ("greedy", "greedy"), ("bit", "bits"), ("math", "math"), ("hash", "hashing"),
    ("map", "hashing"),
]
PIECE = re.compile(r"[a-z0-9]+|[!-/:-@\[-`{-~]")
WORD = re.compile(r"[a-z]+|[0-9]+|[!-/:-@\[-`{-~]")
SUFFIX = re.compile(r"(ing|ed|es|s)$")


def load_base(folder):
    raw = (folder / "model.safetensors").read_bytes()
    size = struct.unpack("<Q", raw[:8])[0]
    meta = json.loads(raw[8:8 + size])["embeddings"]
    a, b = meta["data_offsets"]
    vectors = np.frombuffer(raw[8 + size + a:8 + size + b], "<f4").reshape(meta["shape"])
    vocab = json.loads((folder / "tokenizer.json").read_text(encoding="utf-8"))["model"]["vocab"]
    kept = [t for t in sorted(vocab, key=vocab.get) if re.fullmatch(r"(##)?[a-z0-9]+|[!-/:-@\[-`{-~]", t)]
    vectors = vectors[[vocab[t] for t in kept]]
    peak = np.quantile(np.abs(vectors), .9999)  # one scale, so pooling is unchanged
    return kept, np.clip(np.round(vectors / peak * 127), -127, 127).astype(np.int8)


def tokenize(text, index):
    """WordPiece on lower-cased ASCII; must match on_device_coach.dart."""
    ids = []
    for word in PIECE.findall(text.lower()):
        start, pieces = 0, []
        while start < len(word):
            end = len(word)
            while end > start and ("##" if start else "") + word[start:end] not in index:
                end -= 1
            if end == start:
                pieces = []
                break
            pieces.append(index[("##" if start else "") + word[start:end]])
            start = end
        ids += pieces
    return ids


def phrases(text):
    words = ["#" if w.isdigit() else w for w in WORD.findall(text.lower())]
    stems = [SUFFIX.sub("", w) if len(w) > 4 else w for w in words]
    out = {"u" + s for s in stems} | {f"b{a}_{b}" for a, b in zip(stems, stems[1:])}
    if stems:
        out |= {"s" + stems[0], f"len{min(6, len(words) // 4)}"}
    if words.count("#") >= 3:
        out.add("many#")
    return out


def rows(*tables, labels):
    seen = {}
    for table in tables:
        for name, block in table.items():
            for text in (block.strip().split("\n") if isinstance(block, str) else block):
                seen[text] = labels.index(name)
    return list(seen.items())


def softmax(z):
    e = np.exp(z - z.max(1, keepdims=True))
    return e / e.sum(1, keepdims=True)


class Reader:
    def __init__(self, tokens, vectors):
        self.index, self.vectors = {t: i for i, t in enumerate(tokens)}, vectors.astype(np.float32)

    def matrix(self, texts, vocab):
        m = np.zeros((len(texts), len(vocab) + self.vectors.shape[1] + 1), np.float32)
        for i, text in enumerate(texts):
            hit = [vocab[p] for p in phrases(text) if p in vocab]
            if hit:
                m[i, hit] = 1 / np.sqrt(len(hit))
            ids = tokenize(text, self.index)
            if ids:
                mean = self.vectors[ids].mean(0)
                m[i, len(vocab):-1] = mean / max(np.linalg.norm(mean), 1e-6)
        m[:, -1] = BIAS
        return m

    def fit(self, data, classes, weak=()):
        count = {}
        for text, _ in [*data, *weak]:
            for p in phrases(text):
                count[p] = count.get(p, 0) + 1
        vocab = {p: i for i, p in enumerate(sorted(p for p, n in count.items() if n >= (2 if weak else 1)))}
        x = self.matrix([t for t, _ in [*data, *weak]], vocab)
        y = np.eye(classes, dtype=np.float32)[[label for _, label in [*data, *weak]]]
        w = np.array([1.0] * len(data) + [WEAK] * len(weak), np.float32)[:, None]
        w /= w.sum()
        head = np.zeros((x.shape[1], classes), np.float32)
        m, v = head.copy(), head.copy()
        for i in range(1, STEPS + 1):
            g = x.T @ ((softmax(x @ head) - y) * w) + L2 * head
            m, v = .9 * m + .1 * g, .999 * v + .001 * g * g
            head -= .05 * (m / (1 - .9 ** i)) / (np.sqrt(v / (1 - .999 ** i)) + 1e-8)
        return vocab, head

    def predict(self, texts, vocab, head):
        return softmax(self.matrix(texts, vocab) @ head)


def summary(data, prob):
    ok = prob.argmax(1) == [label for _, label in data]
    out = {"n": len(data), "top1": round(float(ok.mean()), 3)}
    for t in (.4, .5, .6, .7, .8):
        sure = prob.max(1) >= t
        out[f"at_{t}"] = {"answered": round(float(sure.mean()), 3), "precision": round(float(ok[sure].mean()), 3) if sure.any() else None}
    return out


def quantized(head):
    unit = float(np.abs(head).max()) / 127
    return np.round(head / unit).astype(np.int8), unit


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--base", type=Path, required=True)
    ap.add_argument("--corpus", type=Path, required=True)
    ap.add_argument("--cv", action="store_true")
    args = ap.parse_args()
    tokens, vectors = load_base(args.base)
    reader = Reader(tokens, vectors)
    tech = rows(TECHNIQUE_TRAIN, TECHNIQUE_DEV, TECHNIQUE_MORE, labels=TECH)
    parts = rows(INTENT_TRAIN, INTENT_DEV, INTENT_MORE, labels=PARTS)
    weak = []
    for lesson in json.loads(args.corpus.read_text(encoding="utf-8")):
        label = next((t for k, t in PATTERN_LABELS if k in lesson["pattern"].lower()), None)
        text = " ".join([lesson["summary"], lesson["explanation"], *lesson["hints"]])
        if label:
            weak += [(s, TECH.index(label)) for s in sorted(set(re.split(r"(?<=[.?!;])\s+", text))) if len(s) > 25]

    if args.cv:
        for name, data, classes, extra in (("technique", tech, len(TECH), weak), ("parts", parts, len(PARTS), [])):
            fold = np.random.default_rng(1).permutation(len(data)) % 4
            prob = np.zeros((len(data), classes))
            for k in range(4):
                model = reader.fit([d for d, f in zip(data, fold) if f != k], classes, extra)
                prob[fold == k] = reader.predict([d[0] for d, f in zip(data, fold) if f == k], *model)
            print(name, json.dumps(summary(data, prob)))
        return

    from holdout import INTENT_HOLDOUT, TECHNIQUE_HOLDOUT
    held = {"technique": rows(TECHNIQUE_HOLDOUT, labels=TECH), "parts": rows(INTENT_HOLDOUT, labels=PARTS)}
    report = {"base_model": "minishlab/potion-base-2M (MIT)", "train_technique": len(tech), "train_technique_weak": len(weak), "train_parts": len(parts)}
    meta = {"version": 1, "dims": vectors.shape[1], "bias": BIAS, "tokens": tokens}
    body, models = vectors.tobytes(), {}
    for name, data, labels, extra in (("technique", tech, TECH, weak), ("parts", parts, PARTS, [])):
        vocab, head = reader.fit(data, len(labels), extra)
        q, unit = quantized(head)
        models[name] = vocab, q.astype(np.float32) * unit
        meta[name] = {"labels": labels, "unit": unit, "phrases": list(vocab)}
        body += q.tobytes()
        prob = reader.predict([t for t, _ in held[name]], *models[name])
        report[f"holdout_{name}"] = summary(held[name], prob)
        report[f"holdout_{name}"]["misses"] = [f"{t} -> {labels[i]} ({p:.2f})" for (t, y), i, p in zip(held[name], prob.argmax(1), prob.max(1)) if i != y]
    header = json.dumps(meta, separators=(",", ":")).encode("ascii")
    blob = b"RMC1" + struct.pack("<I", len(header)) + header + body
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_bytes(blob)
    report["bytes"], report["sha256"] = len(blob), hashlib.sha256(blob).hexdigest()
    probes = [t for t, _ in held["technique"][::9] + held["parts"][::7]]
    scored = {n: reader.predict(probes, *models[n]) for n in models}
    # Fixed cases the Dart implementation must reproduce.
    (HERE / "parity.json").write_text(json.dumps([{"text": t, **{n: [round(float(v), 4) for v in scored[n][i]] for n in models}} for i, t in enumerate(probes)], indent=1), encoding="utf-8")
    (HERE / "report.json").write_text(json.dumps(report, indent=1), encoding="utf-8")
    print(json.dumps(report, indent=1))


if __name__ == "__main__":
    main()
