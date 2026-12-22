#!/usr/bin/env python3
"""Most Repeated MCQs (v1.3.3): repetition frequency of each unique
question across arranged collections (papers/sets/topic collections,
each collection id counted once even if duplicated across packs).
Output top 1000 with embedded question records so the section works
offline without pack downloads:
assets/data/most_repeated.json + docs/packs/most_repeated.json
"""
import collections
import glob
import gzip
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOP_N = 1000


def main():
    collections_by_id = {}
    questions = {}
    for path in sorted(glob.glob(os.path.join(ROOT, "docs/packs/*.json.gz"))):
        data = json.loads(gzip.decompress(open(path, "rb").read()))
        for q in data.get("questions", []):
            questions.setdefault(str(q["i"]), q)
        for s in data.get("sets", []):
            collections_by_id.setdefault(s["id"], s)
    freq = collections.Counter()
    for s in collections_by_id.values():
        for qid in set(str(x) for x in s.get("q", [])):
            freq[qid] += 1
    ranked = sorted(freq.items(), key=lambda kv: (-kv[1], kv[0]))
    top = [
        {"repeats": n, "question": questions[qid]}
        for qid, n in ranked[:TOP_N]
        if qid in questions
    ]
    payload = {
        "version": 1,
        "collectionsCounted": len(collections_by_id),
        "uniqueQuestions": len(freq),
        "topCount": len(top),
        "maxRepeats": top[0]["repeats"] if top else 0,
        "items": top,
    }
    for out in ("assets/data/most_repeated.json",
                "docs/packs/most_repeated.json"):
        with open(os.path.join(ROOT, out), "w") as fh:
            json.dump(payload, fh, ensure_ascii=False, separators=(",", ":"))
            fh.write("\n")
    print({k: payload[k] for k in
           ("collectionsCounted", "uniqueQuestions", "topCount",
            "maxRepeats")})
    print("repeat distribution top1000:",
          collections.Counter(i["repeats"] for i in top).most_common(5))
    print("subjects top1000:", collections.Counter(
        i["question"].get("s") for i in top).most_common(8))


if __name__ == "__main__":
    main()
