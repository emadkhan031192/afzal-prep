#!/usr/bin/env python3
"""Most Repeated MCQs.

Tab 1 (v1.3.3): repetition frequency of each unique question across
arranged collections (papers/sets/topic collections, each collection
id counted once even if duplicated across packs). Top 1000 with
embedded question records:
assets/data/most_repeated.json + docs/packs/most_repeated.json

Tab 2 (v1.3.4): Subject-wise Sets from the subject most-repeated
source files in the user's data (e.g. "100 Most Repeated MCQs of
English", which the scraper collected in full). Each source question
is matched to the shipped bank by normalized question+options (so
تفصیل/Urdu/subject come from the shipped record), deduped within the
set in source-file order, capped at 1000. Tile counts are the honest
deduped matched counts; a subject with no source file gets no tile.
Output (gzip, questions embedded for offline use):
assets/data/most_repeated_subjects.json.gz
+ docs/packs/most_repeated_subjects.json.gz

Source data root defaults to
~/workspace/afzal-preps-data/extracted/Updated Testpoint data
(override with AFZAL_PREPS_SOURCE env var). The generated assets are
committed, so CI never needs the source data.
"""
import collections
import glob
import gzip
import json
import os
import re
import unicodedata

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOP_N = 1000
SET_CAP = 1000
SOURCE_ROOT = os.environ.get(
    "AFZAL_PREPS_SOURCE",
    os.path.expanduser(
        "~/workspace/afzal-preps-data/extracted/Updated Testpoint data"),
)

# subjectId -> (titleEn, titleUr, [source files in order])
SUBJECT_SETS = {
    "english_language": (
        "English Most Repeated", "انگریزی — سب سے زیادہ دہرائے گئے",
        ["English/100_Most_Repeated_Mcqs_Of_English_Pdf.json"]),
    "islamic_studies": (
        "Islamiat Most Repeated", "اسلامیات — سب سے زیادہ دہرائے گئے",
        ["Islamic Studies MCQs/100_Most_Repeated_Islamic_Study_Mcqs.json",
         "Islamic Studies MCQs/Most_Repeated_Past_Papers.json"]),
    "pakistan_studies": (
        "Pak Studies Most Repeated", "مطالعہ پاکستان — سب سے زیادہ دہرائے گئے",
        ["Pak Study/100_Most_Repeated_Mcqs_Of_Pakistan_Study_Pdf.json",
         "Pak Study/Pak_Study_Most_Repeated_Past_Papers.json"]),
    "world_knowledge": (
        "General Knowledge Most Repeated",
        "عمومی معلومات — سب سے زیادہ دہرائے گئے",
        ["General Knowledge/100_Most_Repeated_Gk_Mcqs.json",
         "General Knowledge/Gk_Most_Repeated_Past_Papers.json"]),
    "mathematics": (
        "Maths Most Repeated", "ریاضی — سب سے زیادہ دہرائے گئے",
        ["Maths Mcqs/100_Most_Repeated_Mcqs_Of_Math.json"]),
    "computer_it": (
        "Computer Most Repeated", "کمپیوٹر — سب سے زیادہ دہرائے گئے",
        ["Computer/100_Most_Repeated_Computer_Mcqs.json"]),
    "general_everyday_science": (
        "Everyday Science Most Repeated",
        "روزمرہ سائنس — سب سے زیادہ دہرائے گئے",
        ["EVERYDAY SCIENCE/100_Most_Repeated_Mcqs_Of_Eds_Pdf.json"]),
    "urdu_language": (
        "Urdu Most Repeated", "اردو — سب سے زیادہ دہرائے گئے",
        ["Urdu Mcqs/100_Most_Repeated_Mcqs_Of_Urdu_With_Pdf.json"]),
    "current_affairs": (
        "Current Affairs Most Repeated",
        "حالات حاضرہ — سب سے زیادہ دہرائے گئے",
        ["PAKISTAN CURRENT AFFAIRS/"
         "100_Most_Repeated_Mcqs_Of_Pakistan_Current_Affairs.json"]),
}


def normalize_key_part(s):
    s = unicodedata.normalize("NFKC", str(s or "")).lower()
    s = "".join(ch if (ch.isalnum() or ch.isspace()) else " " for ch in s)
    return re.sub(r"\s+", " ", s).strip()


def dedupe_key(question, options):
    return (normalize_key_part(question) + "\x1f" +
            "\x1f".join(sorted(normalize_key_part(o) for o in options)))


def load_bank():
    collections_by_id = {}
    questions = {}
    for path in sorted(glob.glob(os.path.join(ROOT, "docs/packs/*.json.gz"))):
        data = json.loads(gzip.decompress(open(path, "rb").read()))
        for q in data.get("questions", []):
            questions.setdefault(str(q["i"]), q)
        for s in data.get("sets", []):
            collections_by_id.setdefault(s["id"], s)
    return collections_by_id, questions


def build_frequency(collections_by_id, questions):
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


def build_subject_sets(questions):
    bank = {}
    for q in questions.values():
        bank.setdefault(dedupe_key(q["q"], q["o"]), q)
    sets = []
    for subject_id, (title_en, title_ur, files) in SUBJECT_SETS.items():
        seen_keys = set()
        seen_ids = set()
        matched = []
        source_total = 0
        for rel in files:
            path = os.path.join(SOURCE_ROOT, rel)
            if not os.path.exists(path):
                print("MISSING source file:", rel)
                continue
            data = json.load(open(path))
            for cat in data.get("categories", []):
                for mcq in cat.get("mcqs", []):
                    source_total += 1
                    key = dedupe_key(mcq.get("question", ""),
                                     mcq.get("options", []))
                    if key in seen_keys:
                        continue
                    seen_keys.add(key)
                    q = bank.get(key)
                    if q is None or str(q["i"]) in seen_ids:
                        continue
                    seen_ids.add(str(q["i"]))
                    matched.append(q)
        capped = matched[:SET_CAP]
        print(subject_id, "source", source_total, "unique-source",
              len(seen_keys), "matched", len(matched), "shipped",
              len(capped))
        if not capped:
            continue
        sets.append({
            "id": f"subject-repeated-{subject_id}",
            "subjectId": subject_id,
            "titleEn": title_en,
            "titleUr": title_ur,
            "questionCount": len(capped),
            "matchedCount": len(matched),
            "questions": capped,
        })
    payload = {"version": 1, "cap": SET_CAP, "sets": sets}
    raw = json.dumps(payload, ensure_ascii=False,
                     separators=(",", ":")).encode()
    for out in ("assets/data/most_repeated_subjects.json.gz",
                "docs/packs/most_repeated_subjects.json.gz"):
        with open(os.path.join(ROOT, out), "wb") as fh:
            fh.write(gzip.compress(raw, compresslevel=9, mtime=0))
    print("subject sets:", [(s["subjectId"], s["questionCount"])
                            for s in sets],
          "raw KB", len(raw) // 1024)


def main():
    collections_by_id, questions = load_bank()
    build_frequency(collections_by_id, questions)
    build_subject_sets(questions)


if __name__ == "__main__":
    main()
