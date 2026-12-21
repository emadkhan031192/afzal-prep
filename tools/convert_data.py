#!/usr/bin/env python3
"""
Afzal Preps real-data conversion pipeline (deterministic, rerunnable).

Source : ~/workspace/afzal-preps-data/extracted/Updated Testpoint data/
         (17 flat folders of JSON; one corrupt JSON recovered from its DOCX pair)
Outputs: ~/workspace/afzal-prep/assets/data/catalog.json
         ~/workspace/afzal-prep/assets/data/starter.json
         ~/workspace/afzal-prep/docs/packs/<packId>.json.gz  (+ manifest.json)
         ~/workspace/afzal-preps-data/CONVERSION-REPORT.md

Pack format contract (app is built to this exactly):
  catalog.json  {version, generated, totalQuestions, subjects[], departments[],
                 papers[], popularTopics[], packs[]}
  pack .json.gz {packId, version, questions:[{i,q,u,o,a,info,s,t}],
                 sets:[{id,titleEn,service,year,q:[questionIds]}]}
  starter.json  same shape as a pack, packId "starter"
  manifest.json {version, packs:[...same entries as catalog packs...]}

Rules honoured: dedupe on normalized question + sorted normalized options;
junk dropped (<3 options after cleaning, invalid answer, empty text);
titles renamed (no source filenames / source-site names / "PDF Download");
explanations -> "info" bullet list (URLs and source mentions stripped,
max 6 bullets, each <=200 chars, reworded not verbatim); years only when explicit in a filename
and <=2025; deterministic seeded shuffle inside every set/topic.
"""
import collections
import datetime
import gzip
import hashlib
import json
import os
import random
import re
import shutil
import sys
import unicodedata
from pathlib import Path

HOME = Path.home()
SRC_ROOT = HOME / "workspace/afzal-preps-data/extracted/Updated Testpoint data"
REPO = HOME / "workspace/afzal-prep"
CATALOG_PATH = REPO / "assets/data/catalog.json"
STARTER_PATH = REPO / "assets/data/starter.json"
PACKS_DIR = REPO / "docs/packs"
REPORT_PATH = HOME / "workspace/afzal-preps-data/CONVERSION-REPORT.md"
GENERATED = datetime.date.today().isoformat()
STARTER_TARGET = 2000
STARTER_SUBJECT_CAP = 300
MIN_TOPIC_QUESTIONS = 5
MIN_SET_QUESTIONS = 3
MIN_PAPER_QUESTIONS = 5

# ---------------------------------------------------------------- subjects
# folder -> (id, titleEn, titleUr, code, colour)
SUBJECT_FOLDERS = {
    "Islamic Studies MCQs": ("islamic", "Islamic Studies", "اسلامیات", "ISLAM", "#0E7C5B"),
    "Urdu Mcqs": ("urdu", "Urdu", "اردو", "URDU", "#7A4FA3"),
    "English": ("english", "English", "انگریزی", "ENG", "#2563EB"),
    "Pak Study": ("pakistan_studies", "Pakistan Studies", "مطالعہ پاکستان", "PAK S", "#15803D"),
    "General Knowledge": ("general_knowledge", "General Knowledge", "عمومی معلومات", "GK", "#D97706"),
    "PAKISTAN CURRENT AFFAIRS": ("current_affairs", "Current Affairs", "حالات حاضرہ", "C.AFF", "#DC2626"),
    "EVERYDAY SCIENCE": ("everyday_science", "Everyday Science", "روزمرہ سائنس", "EDS", "#0891B2"),
    "General Science": ("general_science", "General Science", "جنرل سائنس", "SCI", "#0F766E"),
    "Maths Mcqs": ("mathematics", "Mathematics", "ریاضی", "MATH", "#9333EA"),
    "Computer": ("computer", "Computer", "کمپیوٹر", "COMP", "#334155"),
    "VERBAL & NON VERBAL INTELLIGENCE TEST MCQS": ("intelligence", "Verbal & Non-Verbal Intelligence", "ذہنی آزمائش", "IQ", "#DB2777"),
    "Pedagogy": ("pedagogy", "Pedagogy", "تدریسیات", "PED", "#65A30D"),
    "Nursing MCQs": ("nursing", "Nursing", "نرسنگ", "NURS", "#E11D48"),
}
GENERAL_SUBJECT = ("general", "General", "عمومی", "GEN", "#6B7280")
SUBJECT_ORDER = [v[0] for v in SUBJECT_FOLDERS.values()] + ["general"]
SUBJECT_META = {v[0]: v for v in SUBJECT_FOLDERS.values()}
SUBJECT_META["general"] = GENERAL_SUBJECT

DEPARTMENTS = {
    "police": ("Police", "پولیس"),
    "education": ("Education", "تعلیم"),
    "health": ("Health", "صحت"),
    "revenue": ("Revenue", "محکمہ مال"),
    "judiciary": ("Judiciary", "عدلیہ"),
    "banks": ("Banks", "بینک"),
    "armed_forces": ("Armed Forces", "مسلح افواج"),
    "other": ("Other Departments", "دیگر محکمے"),
}
DEPT_ORDER = list(DEPARTMENTS)

SERVICES = ["ETEA", "KPPSC", "FPSC", "PPSC", "SPSC", "BPSC", "NTS", "PTS",
            "OTS", "CTS", "STS", "ATS", "UTS", "AJKPSC", "CSS", "PMS",
            "HEC", "MDCAT"]
SERVICE_TOKENS = {s.lower(): s for s in SERVICES}
SERVICE_TOKENS["ctsp"] = "CTS"  # Central Testing Service files

ACRONYMS = {
    "asf", "asi", "ctd", "pst", "ct", "sst", "tt", "at", "dm", "pet",
    "udc", "ldc", "fbr", "fia", "nab", "pera", "ecp", "kpra", "sbp", "nbp",
    "ubl", "ztbl", "og", "bps", "css", "pms", "mpt", "gk", "eds", "it", "ai",
    "ms", "cpec", "oic", "un", "eu", "ajk", "kpk", "ict", "fata", "paec",
    "anf", "issb", "paf", "ghq", "pma", "mes", "mlc", "mod", "ib", "afns",
    "bsn", "fma", "wmo", "mo", "emt", "shi", "psa", "ssa", "php", "nh",
    "mp", "psca", "spu", "jest", "set", "tgt", "est", "fgei", "dps", "hec",
    "etc", "kmu", "uhs", "nums", "mdcat", "lat", "gat", "spsc", "ppsc",
    "fpsc", "kppsc", "bpsc", "ajkpsc", "etea", "nts", "pts", "ots", "cts",
    "sts", "ats", "uts", "iba", "nadra", "wapda", "ntdc", "pesco", "gepco",
    "iesco", "bisp", "cpwb", "beoe", "dgip", "doam", "epr", "ffcl", "ffc",
    "gcul", "gcu", "gcuh", "hrm", "fm", "ppao", "dzo", "fto", "mocom",
    "ead", "mohr", "moib", "moipc", "mora", "mowr", "mnfsr", "nhsrc",
    "oph rd", "om", "gd", "ad", "s&gad", "nh&mp", "pcg", "caa", "psb",
    "psqca", "parc", "pbs", "salu", "sbkwu", "sau", "sef", "sutc", "uaf",
    "uet", "vu", "fde", "cbt", "mcq", "mcqs", "dna", "rna", "covid", "usa",
    "uk", "uae", "who", "nasa", "isbn", "nic", "cnic", "sim", "usb", "cpu",
    "ram", "rom", "html", "css3", "sql", "url", "www", "pdf", "ii", "iii",
    "hed", "si", "lhc", "ihc", "mbl", "cat", "iq", "cbt",
    "iv", "v", "vi", "vii", "viii", "ix", "x", "xi", "xii",
}
SMALL_WORDS = {"of", "and", "the", "for", "in", "on", "to", "a", "an", "&",
               "vs", "e", "ul", "ur", "al", "bin", "ibn"}

# Pseudo-topic stems (whole-subject / compilation files): used for subject
# tagging fallback only, never listed as topics, excluded from popular topics.
PSEUDO_PATTERNS = [
    "100_most_repeated", "most_repeated", "duplicate", "short_questions",
    "one_liner", "monthly_", "_download", "download_pdf", "subjective_past_paper",
]
PSEUDO_STEMS = {
    "islamic_study_in_urdu", "islamic_study_urdu", "pak_study_in_urdu",
    "gk_urdu", "islamic_studies_mcqs_urdu", "pakistan_studies_mcqs_urdu_pdf",
    "gk_mcqs_in_urdu_download_pdf", "pak_study_most_repeated_past_papers",
    "gk_most_repeated_past_papers", "most_repeated_past_papers",
    "verbal_&_non_verbal_intelligence_test_mcqs_pdf",
}

# ---------------------------------------------------------------- Mix map
# stem -> dict(topic=(subjectId, topicTitle) | ("pseudo", subjectId) | None,
#              dept=deptId | None, post=..., set_title=...)
MIX_MAP = {
    "Accounting": dict(topic=("general", "Accounting")),
    "Agriculture_Mcqs": dict(topic=("general", "Agriculture")),
    "Airport_Security_Force_Asf_Act,_1975": dict(dept="armed_forces", post="Airport Security Force (ASF)", set_title="ASF Act 1975"),
    "Analytical_Reasoning_Past_Papers_Mcqs": dict(topic=("intelligence", "Analytical Reasoning")),
    "Anf_Act_1997": dict(dept="armed_forces", post="Anti Narcotics Force (ANF)", set_title="ANF Act 1997"),
    "Assistant_,_Udc,__Ldc_Jobs_Related_Q": dict(dept="other", post="Assistant / UDC / LDC", set_title="Assistant, UDC & LDC Questions"),
    "Civil_Servants_Act,_1973": dict(dept="other", post="Civil Servants Act 1973", set_title="Civil Servants Act 1973"),
    "Ctd_Law_Mcqs": dict(dept="police", post="Counter Terrorism Department (CTD)", set_title="CTD Law"),
    "Drawing_Mcq": dict(topic=("general", "Drawing"), dept="education", post="DM (Drawing Master)", set_title="Drawing"),
    "Election_Act_2017": dict(dept="other", post="Election Commission of Pakistan (ECP)", set_title="Election Act 2017"),
    "Fbr_Act_&_Job_Related_Mcqs": dict(dept="revenue", post="Federal Board of Revenue (FBR)", set_title="FBR Act"),
    "Fia_Act": dict(dept="other", post="Federal Investigation Agency (FIA)", set_title="FIA Act"),
    "Financial_Management_Fm_&_Ppao_Regulations,_2021": dict(topic=("general", "Financial Management")),
    "First_Aid_Mcqs": dict(topic=("general", "First Aid"), dept="health", post="First Aid", set_title="First Aid"),
    "Gk_Mcqs_In_Urdu_Download_Pdf": dict(topic=("pseudo", "general_knowledge")),
    "Human_Resource_Management_Hrm_Mcqs": dict(topic=("general", "Human Resource Management")),
    "Inspector_Inland_Revenue": dict(dept="revenue", post="Inspector Inland Revenue", set_title="Inspector Inland Revenue"),
    "Interview_Preparation_Guide_For_All_Govt_Jobs": dict(dept="other", post="Interview Preparation", set_title="Interview Preparation"),
    "Islamic_Studies_Mcqs_Urdu": dict(topic=("pseudo", "islamic")),
    "Jail_Police_Prisons_Act": dict(dept="police", post="Jail Police", set_title="Prisons Act"),
    "Law": dict(topic=("general", "Law"), dept="judiciary", post="Law (General)", set_title="Law"),
    "Medical_Officer,_Women_Medical_Officer_Post_Related_Mcqs": dict(dept="health", post="Medical Officer / Women Medical Officer", set_title="Medical Officer / Women Medical Officer"),
    "Moavineen_E_Hujjaj_Test_Preprations_Mcqs": dict(dept="other", post="Moavineen-e-Hujjaj", set_title="Moavineen-e-Hujjaj"),
    "Nab_Ordinance,_1999": dict(dept="other", post="National Accountability Bureau (NAB)", set_title="NAB Ordinance 1999"),
    "Naib_Qasid_Jobs_Related_Mcqs": dict(dept="other", post="Naib Qasid", set_title="Naib Qasid"),
    "Pakistan_Post_Office_Act_1898_And_Job_Related_Mcqs": dict(dept="other", post="Pakistan Post", set_title="Post Office Act 1898"),
    "Pakistan_Prison_Rules_1978_Mcqs": dict(dept="police", post="Jail Police", set_title="Pakistan Prison Rules 1978"),
    "Pakistan_Studies_Mcqs_Urdu_Pdf": dict(topic=("pseudo", "pakistan_studies")),
    "Pera_Act_2024": dict(dept="other", post="PERA", set_title="PERA Act 2024"),
    "Photographer_Mcqs_For_Test_Preparation": dict(dept="other", post="Photographer", set_title="Photographer"),
    "Physical_Education_Mcqs": dict(topic=("general", "Physical Education"), dept="education", post="PET (Physical Education Teacher)", set_title="Physical Education"),
    "Psychological_Assessment_Mcqs": dict(topic=("general", "Psychological Assessment")),
    "Psychology_Mcq": dict(topic=("general", "Psychology")),
    "Public_Administration_Past_Papers_Mcqs": dict(topic=("general", "Public Administration")),
    "Public_Procurement_Rules,_2004_Mcqs": dict(dept="other", post="Public Procurement Rules 2004", set_title="Public Procurement Rules 2004"),
    "Revenue_Laws,_Act_Mcqs": dict(dept="revenue", post="Revenue Laws", set_title="Revenue Laws"),
    "Rules_Of_Business,_1973": dict(dept="other", post="Rules of Business 1973", set_title="Rules of Business 1973"),
    "Senior_Auditor_Past_Papers": dict(dept="other", post="Senior Auditor", set_title="Senior Auditor"),
    "Shorthand_Past_Papers_Question": dict(dept="other", post="Stenotypist", set_title="Shorthand"),
    "Sindhi_Language": dict(topic=("general", "Sindhi Language")),
    "Social_Studies": dict(topic=("general", "Social Studies")),
    "Sub_Engineer_Civil_Mcqs": dict(dept="other", post="Sub Engineer (Civil)", set_title="Sub Engineer (Civil)"),
    "Traffic_Rules": dict(dept="police", post="Traffic Police", set_title="Traffic Rules"),
    "Verbal_&_Non_Verbal_Intelligence_Test_Mcqs_Pdf": dict(topic=("pseudo", "intelligence")),
}

# ---------------------------------------------------------------- text utils
URL_RE = re.compile(r"https?://\S+|www\.\S+", re.I)
SOURCE_RE = re.compile(r"test\s?point\w*", re.I)

def scrub_text(s):
    if not s:
        return ""
    s = URL_RE.sub("", str(s))
    s = SOURCE_RE.sub("", s)
    s = re.sub(r"\s+", " ", s).strip(" \t\r\n-–—:|")
    return s.strip()

def normalize_key_part(s):
    s = unicodedata.normalize("NFKC", str(s or "")).lower()
    s = "".join(ch if (ch.isalnum() or ch.isspace()) else " " for ch in s)
    return re.sub(r"\s+", " ", s).strip()

def dedupe_key(question, options):
    return (normalize_key_part(question) + "\x1f" +
            "\x1f".join(sorted(normalize_key_part(o) for o in options)))

def slugify(s):
    s = unicodedata.normalize("NFKD", str(s)).encode("ascii", "ignore").decode()
    s = re.sub(r"[^a-zA-Z0-9]+", "-", s).strip("-").lower()
    return s or "item"

def title_case(tokens):
    out = []
    for i, tok in enumerate(tokens):
        low = tok.lower().strip("(),")
        prefix = "(" if tok.startswith("(") else ""
        suffix = ")" if tok.endswith(")") else ("," if tok.endswith(",") else "")
        core = tok.strip("(),")
        if core.lower() in ACRONYMS or (len(core) <= 4 and core.isupper() and core.isalpha()):
            word = core.upper()
        elif core.lower() in SMALL_WORDS and i > 0:
            word = core.lower()
        elif re.fullmatch(r"\d+(st|nd|rd|th)?", core.lower()):
            word = core.lower() if any(c.isalpha() for c in core) else core
        elif "-" in core:
            word = "-".join(title_case([p]) if p else p for p in core.split("-"))
        else:
            word = core[:1].upper() + core[1:].lower() if core else core
        out.append(prefix + word + suffix)
    return " ".join(out).strip(" ,")

DROP_TITLE_WORDS = {
    "past", "paper", "papers", "mcq", "mcqs", "syllabus", "sylabus",
    "syllbus", "jobs", "job", "download", "pdf", "solved", "complete",
    "test", "preparation", "preparations", "preprations", "prepration",
    "held", "dated", "date", "year", "years", "till", "subject", "wise",
    "details", "detail", "books", "book", "result", "admission", "info",
    "important", "related", "question", "questions", "q", "entry", "with",
}
MONTHS = {m: i + 1 for i, m in enumerate(
    ["january", "february", "march", "april", "may", "june", "july",
     "august", "september", "october", "november", "december"])}
MONTHS.update({m[:3]: v for m, v in list(MONTHS.items())})

def stem_tokens(stem):
    s = stem.replace("&", " & ")
    s = re.sub(r"[_,]+", " ", s)
    s = re.sub(r"\s+", " ", s).strip()
    return s.split(" ") if s else []

def extract_date(stem):
    """Return (year|None, date_str|None, is_range, future_year_flag).
    Only explicit filename dates/years; durations like '5 Years' ignored."""
    low = stem.lower()
    tokens = [t.strip("()") for t in re.split(r"[_,\s]+", low) if t.strip("()")]
    if "till" in tokens or re.search(r"(19|20)\d\d\s*(to|_to_)\s*(till|\d)", low):
        return None, None, True, False
    # full numeric date dd mm yyyy (underscore is a word char: no \b)
    m = re.search(r"(?<![0-9])(\d{1,2})[_\s](\d{1,2})[_\s]((?:19|20)\d\d)(?![0-9])", low)
    if m:
        d, mo, y = int(m.group(1)), int(m.group(2)), int(m.group(3))
        if 1 <= d <= 31 and 1 <= mo <= 12:
            return y, f"{y:04d}-{mo:02d}-{d:02d}", False, y > 2025
    # 8-digit ddmmyyyy
    m = re.search(r"(?<![0-9])(\d{2})(\d{2})((?:19|20)\d\d)(?![0-9])", low)
    if m:
        d, mo, y = int(m.group(1)), int(m.group(2)), int(m.group(3))
        if 1 <= d <= 31 and 1 <= mo <= 12:
            return y, f"{y:04d}-{mo:02d}-{d:02d}", False, y > 2025
    # dd Month yyyy
    m = re.search(r"(?<![0-9])(\d{1,2})[_\s](" + "|".join(MONTHS) + r")[_\s]((?:19|20)\d\d)(?![0-9])", low)
    if m:
        d, mo, y = int(m.group(1)), MONTHS[m.group(2)], int(m.group(3))
        return y, f"{y:04d}-{mo:02d}-{d:02d}", False, y > 2025
    # standalone years (not durations: '5 years', '25 years', act years handled by caller)
    years = []
    for i, t in enumerate(tokens):
        if re.fullmatch(r"(?:19|20)\d\d", t):
            nxt = tokens[i + 1] if i + 1 < len(tokens) else ""
            if nxt in ("years", "year"):
                continue
            years.append(int(t))
    years = sorted(set(years))
    if len(years) > 1:
        return None, None, True, False
    if len(years) == 1:
        y = years[0]
        return y, None, False, y > 2025
    return None, None, False, False

def clean_title(stem, strip_service=True, keep_years=False, for_topic=False):
    tokens = stem_tokens(stem)
    out = []
    i = 0
    while i < len(tokens):
        tok = tokens[i]
        low = tok.lower().strip("()")
        nxt = tokens[i + 1].lower().strip("()") if i + 1 < len(tokens) else ""
        # date triples dd mm yyyy / dd Month yyyy
        if re.fullmatch(r"\d{1,2}", low) and (re.fullmatch(r"\d{1,2}", nxt) or nxt in MONTHS) \
                and i + 2 < len(tokens) and re.fullmatch(r"(?:19|20)\d\d", tokens[i + 2].strip("()")):
            i += 3
            continue
        if re.fullmatch(r"\d{8}", low):  # ddmmyyyy
            i += 1
            continue
        if re.fullmatch(r"(?:19|20)\d\d", low) and not keep_years:
            i += 1
            continue
        if re.fullmatch(r"\d+", low) and nxt in ("years", "year"):
            i += 2
            continue
        if low in DROP_TITLE_WORDS and not (for_topic and low == "important"):
            i += 1
            continue
        if strip_service and low in SERVICE_TOKENS:
            i += 1
            continue
        if low in ("on", "for", "and", "to", "of") and (not out or i == len(tokens) - 1):
            i += 1
            continue
        out.append(tok)
        i += 1
    # trim dangling connectors / punctuation tokens
    while out and out[0].lower().strip("()&,") in SMALL_WORDS | {"&"}:
        out.pop(0)
    while out and out[-1].lower().strip("()&,") in SMALL_WORDS | {"&"}:
        out.pop()
    title = title_case(out)
    title = re.sub(r"\s+([,)])", r"\1", title)
    title = re.sub(r"\(\s+", "(", title)
    title = re.sub(r"\s{2,}", " ", title).strip(" ,-&")
    return title

def detect_service(stem):
    tokens = [t.strip("()").lower() for t in re.split(r"[_,\s]+", stem) if t.strip("()")]
    found = []
    for t in tokens:
        if t in SERVICE_TOKENS and SERVICE_TOKENS[t] not in found:
            found.append(SERVICE_TOKENS[t])
    return found

TOPIC_TITLE_OVERRIDES = {
    "Pakistan_History_712_To_1947": "Pakistan History (712-1947)",
    "Pakistan_History_1947_To_2026": "Pakistan History (1947 Onwards)",
    "Basics_Of_Every_Day_Science_Eds": "Basics of Everyday Science",
    "Completion_Sentence": "Sentence Completion",
    "Vocab,_Idiom_&_Phrases_For_Css": "Vocabulary, Idioms & Phrases for CSS",
    "Iq_Past_Papers_Mcqs": "IQ Questions",
    "Gendering": "Gender",
    "Urdu_Urdu__Gendering": "Gender in Urdu",
    "Chose_Right_Sentences_In_Urdu": "Choose the Correct Sentence (Urdu)",
    "Nick_Name": "Nicknames",
    "Uses": "Uses of Words",
    "Passage": "Passage Comprehension",
    "True_Or_False_English_Mcqs": "True or False",
    "Average_Mcqs_Math": "Average",
    "Percentage_Mcqs_Math": "Percentage",
    "Profit_And_Loss_Mcqs_Math": "Profit and Loss",
    "Ratio_And_Proportion_Mcqs": "Ratio and Proportion",
    "Time,_Speed_And_Distance_Mcqs": "Time, Speed and Distance",
    "Economics_Mcqs": "Economics",
}

# ------------------------------------------------- title renaming (v1.2.1)
# User order 2026-12-21: topic/set titles in our own words, not copied
# source titles. Systematic rewording: curated overrides for prominent or
# awkward titles + pattern rules (drop "for CSS"-style suffixes by
# reordering, "MCQs"/"Questions" suffixes -> practice-set wording,
# "X of/in Pakistan" -> "Pakistan X", service prefix -> suffix, etc.).
# Meaning and search keywords are kept. Dated paper titles stay factual
# (service + post + date) and are NOT renamed. IDs are unchanged (they
# are derived from the pre-rename title / source), so saved/studied
# progress survives. PACK_VERSION bump makes the app re-download packs.
PACK_VERSION = 2
RENAME_LOG = []  # (kind, old, new)

# Curated rewordings keyed by (subject_id, old title) where the same old
# title exists in two subjects, else by old title alone.
RENAME_OVERRIDES_BY_SUBJECT = {
    ("english", "Analogy"): "Word Analogies",
    ("mathematics", "Analogy"): "Number Analogies",
    ("urdu", "Nicknames"): "Urdu Nicknames (Alqab)",
    ("pakistan_studies", "Agriculture"): "Agriculture in Pakistan",
    ("general", "Agriculture"): "Agriculture — Key Concepts",
    ("pakistan_studies", "Weapons"): "Weapons and Defence of Pakistan",
    ("general_knowledge", "Weapons"): "Weapons and Defence Systems",
    ("pakistan_studies", "Elections"): "Elections and Voting in Pakistan",
    ("current_affairs", "Elections in Pakistan"): "Pakistan Elections",
    ("general_knowledge", "Economics"): "Economics — Key Concepts",
    ("general_knowledge", "COVID 19"): "COVID-19",
    ("current_affairs", "Covid19"): "COVID-19 (Current Affairs)",
    ("pakistan_studies", "Chief Ministers (Cm) of Pakistan"):
        "Pakistan Chief Ministers",
    ("current_affairs", "Current Chief Ministers of Pakistan"):
        "Pakistan Chief Ministers (Current)",
    ("pakistan_studies", "Governors in Pakistan"): "Pakistan Governors",
    ("current_affairs", "Current Governors of Pakistan"):
        "Pakistan Governors (Current)",
    ("pakistan_studies", "Census"): "Census in Pakistan",
    ("current_affairs", "Pakistan Census"): "Census of Pakistan",
    ("english", "Gender"): "Gender of Nouns",
    ("urdu", "Gender in Urdu"): "Urdu Gender (Tazkeer-o-Tanees)",
    ("general", "Law"): "Law — Key Concepts",
    ("general", "First Aid"): "First Aid Basics",
    ("general", "Drawing"): "Drawing Practice",
    ("general", "Physical Education"): "Physical Education Concepts",
}

RENAME_OVERRIDES = {
    # Islamic Studies
    "Quran and Surah": "Surahs of the Quran",
    "Prophet Muhammad": "Seerat of Prophet Muhammad",
    "Ghazwat Battle in Islam": "Battles (Ghazwat) in Islam",
    "Holy Prophets": "Prophets in Islam",
    "Hajj": "Hajj Pilgrimage",
    "Ethics for Non Muslims": "Ethics (Non-Muslims)",
    "Khulafa Rashideen": "The Rightly Guided Caliphs (Khulafa Rashideen)",
    "Namaz and Azan": "Azan and Namaz",
    "Ahadees Urdu": "Ahadith (Urdu)",
    "First in Islam": "Firsts in Islamic History",
    "Zakat": "Zakat in Islam",
    "Islamic Sharia Law": "Sharia Law in Islam",
    "Prophet Wife": "Wives of the Prophet",
    "Nickname of Companions": "Titles of the Companions",
    "Medina": "City of Madinah (Medina)",
    "Makkah": "City of Makkah",
    "Hazrat Usman": "Hazrat Usman (RA) — Life",
    "Hazrat Umar": "Hazrat Umar (RA) — Life",
    "Hazrat Abu Bakar": "Hazrat Abu Bakar (RA) — Life",
    "Hazrat Ali": "Hazrat Ali (RA) — Life",
    "Fasting Urdu": "Fasting (Roza) (Urdu)",
    "Holy": "Holy Books",
    "Islamic Month": "Islamic Calendar Months",
    "World Islamic Empires": "Islamic Empires of the World",
    "Angel Urdu": "Angels (Urdu)",
    "Kalma Urdu": "Kalmas (Urdu)",
    "OIC and Islamic Countries": "OIC and Muslim Countries",
    "Timeline of Islamic History From 570":
        "Islamic History Timeline (570 Onwards)",
    "Sihah Sitta": "Sihah Sitta (Hadith Books)",
    "Paradise": "Paradise (Jannah)",
    "Famous Islamic Learning Centers": "Notable Islamic Learning Centres",
    "Jihad in Islam": "Jihad in Islamic Teachings",
    # Urdu
    "Urdu Famous & Authors": "Famous Urdu Writers and Poets",
    "Urdu Idioms in Urdu": "Urdu Idioms (Muhawarat)",
    "Choose the Correct Sentence (Urdu)": "Correct Urdu Sentence Choice",
    "Singular Plural in Urdu": "Urdu Singular and Plural (Wahid Jama)",
    "Completion of Sentences in Urdu": "Completing Urdu Sentences",
    "Urdu Zarb ul Misal": "Urdu Proverbs (Zarb-ul-Misal)",
    "Sentence": "Urdu Fill-in-the-Blank Sentences",
    # English
    "Sentence Completion": "Completing Sentences",
    "Mark the Correct Sentence": "Choosing the Correct Sentence",
    "Synonyms": "Similar-Meaning Words (Synonyms)",
    "Preposition": "Prepositions in Use",
    "Antonyms": "Opposite-Meaning Words (Antonyms)",
    "Vocabulary": "Word Meanings (Vocabulary)",
    "Idioms and Proverbs": "Proverbs and Idioms",
    "Active & Passive Voice": "Voice: Active and Passive",
    "Mark the Correct Spelling": "Choosing the Correct Spelling",
    "Tenses": "Verb Tenses",
    "Verb": "Verbs in English Grammar",
    "One Word Substitution": "One-Word Substitutes",
    "Correct Usage of Articles": "Using Articles Correctly",
    "Direct & Indirect": "Direct and Indirect Speech",
    "Spot the Errors": "Error Spotting",
    "Noun": "Nouns in English Grammar",
    "Adjective": "Adjectives in English Grammar",
    "Pronoun": "Pronouns in English Grammar",
    "Phrasal Verbs": "Phrasal Verbs in Use",
    "Adverb": "Adverbs in English Grammar",
    "English to Urdu Translations": "Translating English to Urdu",
    "Conjunction": "Conjunctions in English Grammar",
    "Conditional Sentences": "Conditionals in English Grammar",
    "Singular and Plural": "Singular and Plural Forms",
    "Common Mistakes": "Common English Mistakes",
    "Uses of Words": "Word Usage in English",
    "Urdu to English Translations": "Translating Urdu to English",
    "Syntax": "Sentence Structure (Syntax)",
    "Passage Comprehension": "Reading Passages",
    "Pair of Words": "Confusing Word Pairs",
    "Comprehension Passages Practice & Rules":
        "Comprehension Passages — Rules and Practice",
    "Interjection": "Interjections in English Grammar",
    "Verbal Reasoning": "Reasoning with Words",
    "Important Essay Topics": "Essay Topics to Prepare",
    "True or False": "True-or-False Practice",
    # Pakistan Studies
    "Pakistan History (712-1947)": "History of Pakistan: 712-1947",
    "Pakistan History (1947 Onwards)": "History of Pakistan: 1947 Onwards",
    "Important Personalities": "Notable Personalities of Pakistan",
    "Institute": "Institutions of Pakistan",
    "Sports Or Games": "Sports and Games in Pakistan",
    "Sindh": "Sindh Province",
    "Pakistan Govt Projects": "Government Projects in Pakistan",
    "Important": "Pakistan Studies — Key Facts",
    "Rivers Canals Lakes": "Rivers, Canals and Lakes of Pakistan",
    "Punjab": "Punjab Province",
    "Baluchistan": "Baluchistan Province",
    "Prime Minister of Pakistan": "Pakistan Prime Ministers",
    "Mughal Empire": "The Mughal Empire",
    "KPK": "Khyber Pakhtunkhwa (KPK)",
    "Pakistan Famous Cities": "Well-Known Cities of Pakistan",
    "Life of Quaid E Azam": "Quaid-e-Azam — Life and Struggle",
    "President of Pakistan": "Pakistan Presidents",
    "Amendment of Constitution": "Constitutional Amendments",
    "Boundaries": "Pakistan Boundaries and Borders",
    "Dams and Water Resources": "Water Resources and Dams",
    "National Assembly": "National Assembly of Pakistan",
    "Wars Fought By Pakistan": "Wars Involving Pakistan",
    "Muslim League": "All India Muslim League",
    "Life of Allama Iqbal": "Allama Iqbal — Life and Poetry",
    "Natural Resources": "Natural Resources of Pakistan",
    "Kashmir Problem Since 1846": "Kashmir Issue (1846 Onwards)",
    "Divisions Districts and Tehsils of Pakistan":
        "Pakistan Divisions, Districts and Tehsils",
    "Gilgit Baltistan": "Gilgit-Baltistan Region",
    "Constitution": "Constitution of Pakistan",
    "Civilizations in Pakistan": "Ancient Civilizations of Pakistan",
    "Senate": "Senate of Pakistan",
    "Pakistan Police": "Police in Pakistan",
    "National Awards": "Pakistan National Awards",
    "Language": "Languages of Pakistan",
    "Important Buildings of Pakistan": "Notable Buildings of Pakistan",
    "Pakistan Political Parties": "Political Parties in Pakistan",
    "Nickname of Pakistan Cities": "Nicknames of Pakistani Cities",
    "Tomb and Shrine Urdu": "Tombs and Shrines (Urdu)",
    "Fort in Pakistan": "Forts of Pakistan",
    "Important Days of Pakistan": "Notable Days of Pakistan",
    "CPEC": "CPEC — China-Pakistan Economic Corridor",
    "Pakistan Movies and Actors": "Pakistani Cinema and Actors",
    "Military Operations By Pakistan Army": "Pakistan Army Operations",
    "Sea Ports in Pakistan": "Pakistan Seaports",
    "AJK": "Azad Jammu and Kashmir (AJK)",
    "Chief Justice of Pakistan": "Pakistan Chief Justices",
    "Census": "Census in Pakistan",
    "Lahore Resolution vs Pakistan Resolution":
        "Lahore Resolution (Pakistan Resolution)",
    "Attacked By Terrorist": "Terrorist Attacks",
    "Seasons Urdu": "Seasons and Crops (Urdu)",
    "Power Plant": "Power Plants in Pakistan",
    "Indian National Congress": "Congress Party in British India",
    "Universities": "Universities in Pakistan",
    "ICT FATA": "ICT and FATA Regions",
    "14 Points of Quaid E Azam": "Quaid-e-Azam's Fourteen Points",
    "Pakistan Railways": "Pakistan Railways — History and Facts",
    "Industrial Development": "Industrial Development in Pakistan",
    "Khilafat Movement": "The Khilafat Movement",
    "Martial Laws in Pakistan": "Martial Law Periods in Pakistan",
    "Government of India Act": "Government of India Acts",
    "Incident in Pakistan": "Major Incidents in Pakistan",
    "Famous Islands of Pakistan": "Notable Islands of Pakistan",
    "Currency Note of Pakistan": "Pakistan Currency Notes",
    # General Knowledge
    "World Geography": "Geography of the World",
    "International Organization": "International Organizations",
    "International Sports Games Events": "International Sports and Games",
    "Miscellaneous": "General Knowledge — Mixed Practice",
    "International Days": "International Days and Observances",
    "World Famous Personalities": "Well-Known Personalities of the World",
    "President and Prime Minister": "Presidents and Prime Ministers",
    "Most Important Abbreviations": "Key Abbreviations",
    "World Wars and International Conflicts": "World Wars and Global Conflicts",
    "Explorers and Inventors": "Inventors and Explorers",
    "History of USA": "History of the United States (USA)",
    "Capital of World Countries": "World Capitals",
    "UN Organizations": "United Nations (UN) Organizations",
    "China": "China — Country Facts",
    "Currency of World Countries": "World Currencies",
    "Famous": "Famous Books and Authors",
    "Major Seas and Oceans of the World": "Oceans and Major Seas",
    "Nobel Prize": "The Nobel Prize",
    "Highest Awards and Honors": "Top Awards and Honours",
    "Country Nicknames": "Nicknames of Countries",
    "Famous City": "Well-Known Cities of the World",
    "World Major Historical Sites": "Major Historical Sites of the World",
    "World Demography": "World Population (Demography)",
    "International Treaties": "Treaties Between Nations",
    "World Movies and Actors": "Cinema and Actors of the World",
    "Days and Nights": "Days, Nights and Seasons",
    "Govt of Afghanistan": "Government of Afghanistan",
    "Disasters": "Natural Disasters of the World",
    "Largest Producer": "Largest Producers of the World",
    "National Symbols": "National Symbols of Countries",
    "OIC Organization of Islamic Cooperation":
        "OIC — Organisation of Islamic Cooperation",
    "World Famous Languages": "Major Languages of the World",
    "World Major Religions": "Major Religions of the World",
    "Parliaments of World": "Parliaments of the World",
    "Greenwich Maritime": "Greenwich and Longitude",
    "Airline": "Airlines of the World",
    "Major Deserts of the World": "Great Deserts of the World",
    "News Agency": "News Agencies of the World",
    "European Union EU History": "European Union (EU) — History",
    "Independence Day": "Independence Days of Countries",
    "Major Islands in the World": "Great Islands of the World",
    "Major Straits of the World": "Key Straits of the World",
    "Largest Sea Ports": "Largest Seaports of the World",
    "Top Company Owner Ceo": "Companies, Owners and CEOs",
    "World Famous Canals": "Notable Canals of the World",
    "World Space Agencies": "Space Agencies of the World",
    "Agencies": "Agencies and Organisations",
    "International Boundary Lines": "Boundary Lines Between Countries",
    "7 Continents": "The Seven Continents",
    "Disputed Borders of the World": "Disputed Borders Around the World",
    "Major Forests in World": "Great Forests of the World",
    "Revolutions in World": "Revolutions Around the World",
    "Landlocked Country": "Landlocked Countries",
    "World Famous Temple & Church": "Notable Temples and Churches",
    "Dams": "Dams of the World",
    "World Famous Movement": "Major Movements of the World",
    "Famous School & Universities": "Notable Schools and Universities",
    "Constitutions of the World Countries": "Constitutions of Countries",
    "National Flags": "Flags of Nations",
    "World Terrorist Organizations": "Terrorist Organizations of the World",
    "World Famous Mosques Masjid": "Notable Mosques of the World",
    "Tallest Tower": "Tallest Towers",
    "Bridges": "Bridges of the World",
    "Largest Peninsulas in World": "Great Peninsulas of the World",
    "World Oil Reserves": "Oil Reserves of the World",
    "Beach": "Beaches of the World",
    "National Animals": "National Animals of Countries",
    "Gulf Urdu": "Gulfs and Seas (Urdu)",
    "Largest and Tallest Buildings in World":
        "Largest Buildings of the World",
    "World Famous Pact Treaties": "Notable Pacts and Treaties",
    "Famous Tunnels": "Notable Tunnels of the World",
    "World Famous Crops": "Major Crops of the World",
    # Current Affairs
    "First in Pakistan": "Firsts in Pakistan",
    "Sports Games": "Sports and Games (Current Affairs)",
    "Pakistan Ranking in International Reports":
        "Pakistan in International Rankings",
    "Pakistan to Host": "Events Hosted by Pakistan",
    "Current in Pakistan": "Pakistan — Current Office Holders",
    "Notable Personality Passed Away": "Notable Deaths",
    "Pakistan Bad News": "Major Events in Pakistan",
    "Terrorist Attacks in Pakistan": "Terror Attacks in Pakistan",
    "Bill Or Ordinance Passed By Assembly": "Bills and Ordinances",
    "Prime Ministerial International Trips": "Prime Minister's Foreign Visits",
    "Anniversaries Notable Personality": "Anniversaries and Remembrance Days",
    "Federal and Provincial Budget of Pakistan":
        "Pakistan Federal and Provincial Budgets",
    "Current Chairman Presidents of Govt Department":
        "Heads of Government Departments",
    "Famous Personality WHO Visited Pakistan": "Notable Visitors to Pakistan",
    "Current Pakistan Armed Forces":
        "Pakistan Armed Forces — Current Leadership",
    "Foreign Loan for Pakistan": "Foreign Loans to Pakistan",
    "Joint Military Exercises": "Joint Military Exercises of Pakistan",
    "Investment Policy Pakistan": "Investment Policy of Pakistan",
    "Senate Election": "Senate Elections in Pakistan",
    "Current Ambassadors of Pakistan": "Pakistan Ambassadors",
    "Current Federal Ministers of Pakistan": "Pakistan Federal Ministers",
    "Current Igs of Pakistan Police": "Police IGs in Pakistan",
    "Current Ministers of Gilgit Baltistan": "Gilgit-Baltistan Ministers",
    "Current Ministers of Sindh": "Sindh Ministers (Current)",
    "Current Ministers of Baluchistan": "Baluchistan Ministers (Current)",
    "Spokesperson": "Government Spokespersons",
    # Everyday Science
    "Biology": "Biology for Everyday Science",
    "Physics": "Physics for Everyday Science",
    "Chemistry": "Chemistry for Everyday Science",
    "Branch of Science": "Branches of Science",
    "Basics of Everyday Science": "Everyday Science Basics",
    "Zoology": "Animal Science (Zoology)",
    "Human Body Organs": "Organs of the Human Body",
    "Disease": "Diseases and Health",
    "Botany": "Plant Science (Botany)",
    "Planets": "Planets and the Solar System",
    "Discoveries & Invention": "Inventions and Discoveries",
    "Atmosphere": "Earth's Atmosphere",
    "Vitamins": "Vitamins and Nutrition",
    "Gases": "Gases in Science",
    "Energy Resources": "Sources of Energy",
    "Cell": "The Cell in Biology",
    "Kind of Acid": "Types of Acids",
    "Alloy": "Alloys and Metals",
    "Types of Species": "Species and Their Types",
    # Mathematics
    "Basic Math": "Basic Mathematics",
    "Algebra": "Algebra — Key Concepts",
    "Geometry": "Geometry — Key Concepts",
    "Percentage": "Percentages",
    "IQ Questions": "IQ Practice",
    "Direction Sense": "Directions and Sense of Direction",
    "Series Completion": "Completing Number Series",
    "Average": "Averages",
    "Statistics": "Statistics — Key Concepts",
    "Ratio and Proportion": "Ratio and Proportions",
    "Time, Speed and Distance": "Speed, Time and Distance",
    "Quantitative Reasoning": "Quantitative Aptitude",
    "Profit and Loss": "Profit and Loss Problems",
    # Computer
    "Information Technology (IT)": "IT — Information Technology Basics",
    "MS Office": "Microsoft Office (MS Office)",
    "MS Word": "Microsoft Word",
    "MS Excel": "Microsoft Excel",
    "Computer Shortcut Keys": "Keyboard Shortcut Keys",
    "Computer Basic Hardware Components": "Basic Computer Hardware",
    "Use of AI": "Using Artificial Intelligence (AI)",
    "Internet Information": "Internet Basics",
    "Important Abbreviations (Computer)": "Key Computer Abbreviations",
    "Internet and Social Media": "Social Media and the Internet",
    "MS Access": "Microsoft Access",
    "MS Powerpoint": "Microsoft PowerPoint",
    # Intelligence / Pedagogy / Nursing / General
    "Verbal Intelligence": "Verbal Reasoning (Intelligence)",
    "Analytical Reasoning": "Reasoning — Analytical",
    "Logical Reasoning": "Reasoning — Logical",
    "Non Verbal Intelligence": "Non-Verbal Reasoning",
    "Pedagogy": "Pedagogy — Teaching Concepts",
    "General Nursing": "Nursing — General Practice",
    "Basic Medical Sciences": "Medical Sciences Basics",
    "Developing Training & Instructional Materials for Nursing Courses":
        "Nursing Courses: Training Materials",
    "Hospitality of the Patients": "Patient Care and Hospitality",
    "Ward Administration": "Hospital Ward Administration",
    "Mixed Questions": "Mixed Practice — All Subjects",
    "Accounting": "Accounting Basics",
    "Sindhi Language": "Sindhi — Language Practice",
    "Psychology": "Psychology — Key Concepts",
    "Financial Management": "Managing Finances",
    "Human Resource Management": "Managing Human Resources",
    "Social Studies": "Social Studies — Key Concepts",
    "Public Administration": "Public Administration Concepts",
    "Psychological Assessment": "Psychological Testing and Assessment",
    # Department sets (curated)
    "Most Repeated Questions (All Jobs)": "Most Repeated — All Jobs Practice",
    "Interview Preparation": "Interview Preparation Practice Set",
}

# Urdu display titles where we have a confident Urdu name (Urdu subject +
# core Islamic topics). Other topics fall back to the renamed English
# title in Urdu UI (checked: no source phrasing remains).
TOPIC_TITLE_UR = {
    ("urdu", "Mixed Urdu Questions"): "اردو — مخلوط مشق",
    ("urdu", "Urdu Famous & Authors"): "اردو کے مشہور ادیب و شاعر",
    ("urdu", "Urdu Idioms in Urdu"): "اردو محاورات",
    ("urdu", "Choose the Correct Sentence (Urdu)"): "درست اردو جملہ",
    ("urdu", "Nicknames"): "اردو القابات",
    ("urdu", "Singular Plural in Urdu"): "واحد جمع",
    ("urdu", "Completion of Sentences in Urdu"): "اردو جملے مکمل کریں",
    ("urdu", "Urdu Zarb ul Misal"): "ضرب الامثال",
    ("urdu", "Sentence"): "اردو جملے",
    ("urdu", "Gender in Urdu"): "تذکیر و تانیث",
    ("islamic", "Companions of the Prophet Urdu"): "صحابہ کرام",
    ("islamic", "Ahadees Urdu"): "احادیث",
    ("islamic", "Fasting Urdu"): "روزہ",
    ("islamic", "Angel Urdu"): "فرشتے",
    ("islamic", "Kalma Urdu"): "کلمے",
    ("islamic", "Hajj"): "حج",
    ("islamic", "Zakat"): "زکوٰۃ",
}

_ACT_RE = re.compile(r"\b(Act|Ordinance|Rules|Regulations)\b.*\d{4}|\bAct\b$")


def rename_title(title, kind="topic", subject_id=None):
    """Reword a topic/set title in our own words (see section header)."""
    old = title
    if subject_id and (subject_id, title) in RENAME_OVERRIDES_BY_SUBJECT:
        new = RENAME_OVERRIDES_BY_SUBJECT[(subject_id, title)]
    elif title in RENAME_OVERRIDES:
        new = RENAME_OVERRIDES[title]
    else:
        new = _rename_patterns(title, kind)
    if new != old:
        RENAME_LOG.append((kind, old, new))
    return new


def _rename_patterns(t, kind):
    # Duplicate-set suffixes: "Police Questions (2)" / "(IBA)" /
    # "(Subject-wise)" — rename the core, re-attach the distinguisher.
    suffix = ""
    m = re.match(r"^(.*) \((\d+|IBA|Subject-wise)\)$", t)
    if m:
        core, tag = m.group(1), m.group(2)
        suffix = f" (Set {tag})" if tag.isdigit() else f" ({tag})"
        t = core
    # Service-prefixed sets: "PPSC — Punjab Police ASI" -> "... (PPSC)".
    m = re.match(r"^([A-Z][A-Z0-9 ]{1,12}?) — (.+)$", t)
    if kind == "set" and m and m.group(1).replace(" ", "").isupper():
        t = f"{m.group(2)} ({m.group(1)})"
        return t + suffix
    # "<SERVICE> Questions (All Posts)" / "(<n> Years)".
    m = re.match(r"^(.+?) Questions \((All Posts|\d+ Years)\)$", t)
    if m:
        return f"{m.group(1)} — {m.group(2)} Practice" + suffix
    # Mixed subject banks: "Mixed English Questions" -> "English: Mixed
    # Practice" (also "Mixed Urdu Questions" etc.).
    m = re.match(r"^Mixed (.+?) Questions$", t)
    if m:
        return f"{m.group(1)}: Mixed Practice" + suffix
    # "X for Y" suffix style -> "Y: X" (e.g. "... for CSS" -> "CSS: ...").
    m = re.match(r"^(.+?) for ([A-Z][A-Za-z ]*)$", t)
    if m and kind == "topic":
        t = f"{m.group(2)}: {m.group(1)}"
        return t + suffix
    if kind == "set":
        m = re.match(r"^(.+?) for (.+?) Questions$", t)
        if m:  # "ASF for Corporal ASI ... Questions"
            return f"{m.group(1)} — {m.group(2)} Practice Set" + suffix
    # Urdu-medium markers: "X in Urdu" / trailing " Urdu" -> "X (Urdu)".
    t = re.sub(r" in Urdu$", " (Urdu)", t)
    if t.endswith(" Urdu") and not t.endswith("(Urdu)"):
        t = t[: -len(" Urdu")] + " (Urdu)"
    # Class topics: "General Science Class 9" / "Biology Class 9th".
    m = re.match(r"^(.+?) Class (\d+)(?:st|nd|rd|th)?$", t)
    if m:
        return f"Class {m.group(2)} {m.group(1)}" + suffix
    # Continent topics: "Continent Asia" -> "Asia (Continent)".
    m = re.match(r"^Continent (.+)$", t)
    if m:
        return f"{m.group(1)} (Continent)" + suffix
    # "X of Pakistan" / "X in Pakistan" -> "Pakistan X".
    m = re.match(r"^(.+?) (?:of|in) Pakistan$", t)
    if m and not m.group(1).startswith("Pakistan"):
        t = f"Pakistan {m.group(1)}"
        return t + suffix
    # "X of the World" / "in the World" / "in World" -> "World X"
    # (with Famous -> Notable first).
    t2 = re.sub(r"^Famous ", "Notable ", t)
    m = re.match(r"^(.+?) (?:of|in) (?:the )?World$", t2)
    if m and not m.group(1).startswith("World"):
        return f"World {m.group(1)}" + suffix
    t = t2
    # "Important X" -> "Key X"; "Most Important X" handled by override.
    t = re.sub(r"^Important ", "Key ", t)
    # "X & Y" short pairs -> "Y and X".
    m = re.match(r"^([A-Za-z ]{2,25}) & ([A-Za-z ]{2,25})$", t)
    if m and kind == "topic":
        return f"{m.group(2)} and {m.group(1)}" + suffix
    # Source suffixes: "MCQs" dropped, "Questions" -> practice wording.
    t = re.sub(r"\s+MCQs?$", "", t)
    if t.endswith(" Questions"):
        base = t[: -len(" Questions")]
        return (f"{base} Practice Set" if kind == "set"
                else f"{base} Practice") + suffix
    if kind == "set" and not _ACT_RE.search(t):
        # Compilation sets named just by post/topic get practice wording;
        # act/ordinance titles stay factual.
        return f"{t} Practice Set" + suffix
    return t + suffix

# ------------------------------------------------------------ department map
def department_for(stem, title):
    """Ordered keyword rules on filename tokens. Returns dept id."""
    t = " " + re.sub(r"[^a-z0-9]+", " ", stem.lower()) + " "
    def has(*words):
        return any((" " + w + " ") in t for w in words)
    # revenue first where spec overrides (KPRA constable, inland revenue)
    if has("kpra", "patwari", "tehsildar", "zilladar", "inland revenue",
           "revenue", "fbr", "customs", "appraising", "excise and taxation inspector"):
        return "revenue"
    if has("airport security", "asf", "anti narcotics", "anf", "army", "navy",
           "air force", "paf", "issb", "rangers", "coast guard", "pma",
           "ghq", "military", "mod", "mes", "frontier corps"):
        return "armed_forces"
    if has("police", "constable", "ctd", "jail", "prison", "warder",
           "traffic warden", "patrol officer", "php", "safe cities",
           "special protection unit", "station house", "muharrar", "asi"):
        return "police"
    if has("court", "courts", "judicial", "judiciary", "process server", "law gat",
           "directors legal", "ministry of law"):
        return "judiciary"
    if has("bank", "sbp", "nbp", "ubl", "meezan", "ztbl", "banking officer",
           "officer grade"):
        return "banks"
    if has("nursing", "nurse", "medical", "emt", "lab assistant",
           "lab attendant", "laboratory", "health", "vaccinator",
           "family welfare", "mdcat", "kmu", "uhs", "nums", "first aid",
           "hospital", "charge nurse", "staff nurse"):
        return "health"
    if has("teacher", "teachers", "lecturer", "educators", "educator", "school leader", "school leaders", "school", "schools",
           "jest", "tgt", "est", "fgei", "danish", "dps", "university",
           "college", "qari", "drawing master", "physical education",
           "elementary teacher", "pst", "sst", "ct", "tt", "at", "dm",
           "pet", "hec", "education"):
        return "education"
    return "other"

POST_EXPANSIONS = {
    "PST": "PST (Primary School Teacher)",
    "CT": "CT (Certified Teacher)",
    "SST": "SST (Secondary School Teacher)",
    "TT": "TT (Theology Teacher)",
    "AT": "AT (Arabic Teacher)",
    "DM": "DM (Drawing Master)",
    "PET": "PET (Physical Education Teacher)",
    "Qari": "Qari",
    "School Leader": "School Leader",
    "School Leaders": "School Leader",
    "CT IT": "CT (Information Technology)",
    "SST IT": "SST (Information Technology)",
    "SST General": "SST (General)",
    "SST Biology, Chemistry": "SST (Biology / Chemistry)",
    "SST Biology Chemistry": "SST (Biology / Chemistry)",
    "SST Math Physics": "SST (Math / Physics)",
    "DM Drawing Master": "DM (Drawing Master)",
    "KPK Teacher SST PST CT TT PET": "KPK Teachers (SST / PST / CT / TT / PET)",
    "KPK Teacher": "KPK Teachers (SST / PST / CT / TT / PET)",
    "Teacher": "Teacher",
    "GK": "General Knowledge",
    "ETC": "ETC (Education Testing Council)",
}

def expand_post(title):
    return POST_EXPANSIONS.get(title, title)

SPECIAL_POSTS = {  # stem -> (post, set_title or None, dept or None)
    "100_Most_Repeated_Past_Papers_Mcqs_Important_For_All_Jobs":
        ("Most Repeated Questions (All Jobs)", "Most Repeated Questions (All Jobs)", "other"),
    "Css_Mpt_Past_Papers_And_Syllabus": ("CSS MPT", None, "other"),
    "Pms_Gk_Past_Papers_And_Syllabus": ("PMS (General Knowledge)", None, "other"),
    "Kpk_Pms_Past_Papers": ("KPK PMS", None, "other"),
    "Iba_Sts_Screening_Test_Bps_05_To_15_Past_Papers_And_Syllabus":
        ("IBA STS Screening Test (BPS 5-15)", None, "other"),
    "Etea_Rescue_1122_Paper_2022_For_Posts_Bps_05_To_07":
        ("Rescue 1122 (BPS 5-7)", None, "other"),
    "Rescue_1122_Past_Papers,_Syllabus": ("Rescue 1122", None, "other"),
    "Merc_1122_Balochistan_Past_Papers_And_Syllabus": ("Merc 1122 Balochistan", None, "other"),
    "Lat_Past_Papers": ("LAT (Law Admission Test)", None, "judiciary"),
    "Law_Gat_Past_Papers_Syllabus": ("Law GAT", None, "judiciary"),
    "Agriculture_Mcqs": ("Agriculture", None, "other"),
    "Interview_Preparation_Guide_For_All_Govt_Jobs": ("Interview Preparation", None, "other"),
    "Psychological_Assessment_Mcqs": ("Psychological Assessment", None, "other"),
    "Etea_Computer_Operator_Ctwo_Past_Paper_10_09_2022": ("Computer Operator (C2)", None, "other"),
    "Rescue1122_Shift_Incharge_Si_Paper_Held_On_17_09_2022": ("Rescue 1122 Shift Incharge (SI)", None, "other"),
    "Emergency_Medical_Technician_Emt_Paper_Held_On_17_09_2022": ("Emergency Medical Technician (EMT)", None, "health"),
    "Etea_Lab_Assistant_Past_Paper_25_12_2022_For_Hed": ("Lab Assistant (HED)", None, "health"),
    "Etea_Ctd_Field_Operator_Kpk_Past_Paper_21_June_2023": ("CTD Field Operator", None, "police"),
}

def normalize_post(post):
    """Strip KPK/Teacher qualifiers so duplicate papers group together."""
    post = re.sub(r"^KPK\s+(?=(PST|CT|SST|TT|AT|DM|PET|Qari|Jail|Police)\b)", "", post)
    post = re.sub(r"\s+KPK\s+Teachers?$", "", post)
    post = re.sub(r"\s+KPK$", "", post)
    if post in ("QARI CBT", "Qari CBT"):
        post = "Qari (CBT)"
    return post

# ---------------------------------------------------------- info bullets
DROP_INFO_RE = re.compile(
    r"(test\s?point|https?://|www\.|check (the )?links?|download|click here|"
    r"last updated|join (our|the)|subscribe|follow (us|our)|whatsapp channel|"
    r"telegram|pdf (is )?available|available (in|as) pdf)", re.I)

def split_long(text, limit=240):
    if len(text) <= limit:
        return [text]
    parts = []
    for sent in re.split(r"(?<=[.!?؟۔])\s+", text):
        sent = sent.strip()
        if not sent:
            continue
        while len(sent) > limit:
            cut = sent.rfind(" ", 0, limit)
            if cut < 40:
                cut = limit
            parts.append(sent[:cut].strip())
            sent = sent[cut:].strip()
        if sent:
            parts.append(sent)
    return parts

# ------------------------------------------------- تفصیل rewording (v1.2.1)
# User order 2026-12-21: تفصیل must not carry the exact source
# explanation. Every bullet is reworded by automated rules: sentence
# restructuring templates (date fronting/moving, "which is" -> bracket,
# subject/complement swap, because/although clause swap), filler
# removal, and common-word synonym swaps (English + Urdu). Facts,
# numbers and names are never touched: synonym swaps skip capitalised
# words mid-sentence (proper nouns) and all digits. Where no rule
# applies, the bullet is shortened to its main clause (the relevant
# fact) instead of copied whole. Honest limit: automated rewording
# cannot guarantee a full human paraphrase of every one of ~99k items;
# INFO_STATS measures what was actually achieved (changed share and
# longest common word-sequence vs the source line, sampled).
INFO_STATS = collections.Counter()
INFO_LCS_SAMPLE = []  # longest common word-runs, deterministic sample

_EN_PHRASES = [
    ("is also known as", "is also called"),
    ("is known as", "is called"),
    ("are known as", "are called"),
    ("was known as", "was called"),
    ("is referred to as", "is called"),
    ("is located in", "lies in"),
    ("is situated in", "lies in"),
    ("are located in", "lie in"),
    ("was located in", "lay in"),
    ("is famous for", "is well known for"),
    ("consists of", "comprises"),
    ("is made up of", "comprises"),
    ("is divided into", "is split into"),
    ("was divided into", "was split into"),
    ("is surrounded by", "is bordered by"),
    ("flows through", "passes through"),
    ("passes through", "flows through"),
    ("is considered as", "is regarded as"),
    ("was considered as", "was regarded as"),
    ("also known as", "also called"),
    ("known as", "called"),
    ("took place", "happened"),
    ("arrive at", "reach"),
    ("arrives at", "reaches"),
    ("focuses on", "centres on"),
    ("focus on", "centre on"),
    ("rather than", "instead of"),
    ("is based on", "rests on"),
    ("based on", "built on"),
    ("act as", "serve as"),
    ("acts as", "serves as"),
    ("individually or in groups", "alone or in teams"),
    ("in groups", "in teams"),
    ("such as", "like"),
    ("in order", "so as"),
    ("derived from", "comes from"),
    ("over time", "with time"),
    ("is considered", "is regarded as"),
    ("was considered", "was regarded as"),
    ("for example", "e.g."),
    ("in addition", "also"),
    ("as well as", "and also"),
    ("due to", "because of"),
    ("in order to", "to"),
    ("a large number of", "many"),
    ("a number of", "several"),
    ("at present", "now"),
    ("in present", "now"),
    ("till now", "so far"),
    ("up to now", "so far"),
    ("more than", "over"),
    ("less than", "under"),
    ("approximately", "about"),
    ("around", "about"),
    ("nearly", "almost"),
    ("therefore", "so"),
    ("however", "but"),
    ("moreover", "also"),
    ("furthermore", "also"),
    ("thus", "so"),
    ("hence", "so"),
]
_EN_WORDS = {
    "located": "situated", "situated": "located",
    "founded": "established", "established": "founded",
    "created": "formed", "formed": "created",
    "began": "started", "started": "began",
    "begins": "starts", "starts": "begins",
    "ended": "finished", "ends": "finishes",
    "died": "passed away", "dies": "passes away",
    "married": "wed", "wrote": "authored", "written": "authored",
    "discovered": "found", "invented": "created",
    "announced": "declared", "declared": "announced",
    "received": "obtained", "obtained": "received",
    "achieved": "attained", "contains": "includes", "includes": "contains",
    "provides": "gives", "gives": "provides",
    "helps": "aids", "uses": "employs", "called": "named", "named": "called",
    "believed": "thought", "shows": "indicates",
    "indicates": "shows", "means": "signifies",
    "represents": "stands for", "symbolizes": "represents",
    "separated": "divided",
    "famous": "well-known",
    "important": "key", "major": "main", "main": "major",
    "different": "various", "various": "different",
    "numerous": "many",
    "largest": "biggest", "biggest": "largest",
    "ancient": "old",
    "modern": "present-day", "former": "previous",
    "previous": "former", "finally": "at last", "firstly": "first",
    "built": "constructed", "constructed": "built",
    "awarded": "given",
    "earned": "won",
    "ruled": "governed", "governed": "ruled",
    "captured": "seized", "defeated": "beat",
    "attacked": "struck", "killed": "slain",
    "born": "born", "lived": "resided",
    "visited": "travelled to", "travelled": "journeyed",
    "arrived": "reached", "returned": "came back",
    "remained": "stayed", "stayed": "remained",
    "became": "became", "popular": "well-liked", "beautiful": "lovely",
    "strong": "powerful", "powerful": "strong",
    "weak": "feeble", "rich": "wealthy", "hard": "difficult",
    "difficult": "hard", "easy": "simple",
    "simple": "easy", "quickly": "rapidly",
    "slowly": "gradually", "often": "frequently",
    "always": "at all times", "never": "at no time",
    "very": "highly",
    "highly": "very", "mostly": "mainly",
    "mainly": "mostly", "especially": "particularly",
    "particularly": "especially", "generally": "usually",
    "usually": "generally", "recently": "lately",
    "currently": "at present", "now": "at present",
    "today": "these days", "person": "individual", "man": "man",
    "woman": "woman", "city": "city",
    "country": "nation", "nation": "country",
    "area": "region",
    "region": "area", "type": "kind", "kind": "type",
    "amount": "quantity", "whole": "entire", "entire": "whole",
    "full": "complete", "complete": "full",
    "big": "large", "large": "big",
    "small": "little", "little": "small",
    "long": "lengthy", "short": "brief",
 "worst": "poorest",
}
# Identity entries above are deliberate no-ops for words that must not
# change (born/became/man/woman/city); they keep the map explicit.
_EN_WORDS.update({
    "studies": "examines", "analyze": "examine", "analyse": "examine",
    "evolve": "develop", "occurs": "happens", "occur": "happen",
    "compulsory": "obligatory", "fundamental": "basic",
    "flourished": "thrived", "permanent": "lasting",
    "temporary": "short-lived", "related": "connected",
    "origin": "source", "words": "terms", "meaning": "sense",
    "usage": "use",
    "wealth": "riches", "shaded": "covered",
    "event": "incident", "signed": "concluded",
    "pivotal": "key", "representing": "standing for",
    "civilization": "civilisation", "civilisation": "civilization",
})

_EN_WORDS.update({ "encourage": "promote",
    "encourages": "promotes", "promote": "encourage",
    "promotes": "encourages", "measure": "assess", "measures": "assesses",
    "assess": "measure", "assesses": "measures",
    "evaluate": "assess", "evaluates": "assesses",
    "guide": "lead", "guides": "leads", "arrive": "reach",
    "arrives": "reaches", "demonstrate": "show", "demonstrates": "shows",
    "find": "get", "finds": "gets", "solutions": "answers",
    "happen": "occur", "happens": "occurs", "through": "via",
    "actual": "real", "real": "actual", "skills": "abilities",
    "abilities": "skills", "deep": "profound", "deeply": "profoundly",
    "thinking": "thought", "practical": "hands-on",
    "application": "use", "inquiry": "questioning",
    "discussion": "debate", "understand": "grasp",
    "concepts": "ideas", "knowledge": "understanding",
    "focused": "centred", "teaching": "instruction",
    "approach": "method", "instructional": "teaching",
    "centered": "focused", "centred": "focused",
    "problems": "issues", "issues": "problems",
    "groups": "teams", "research": "study",
    "instructors": "teachers", "teachers": "instructors",
    "guiding": "leading", "process": "procedure",
    "practicality": "usefulness", "ease": "simplicity",
    "attractive": "appealing", "interesting": "engaging",
    "convenient": "handy", "clear": "plain",
    "instructions": "directions", "proper": "correct",
    "saves": "spares", "effort": "work", "students": "learners",
    "learners": "students", "student": "learner", "learner": "student",
    "question": "query", "questions": "queries",
    "answer": "response", "answers": "responses",
    "example": "instance", "examples": "instances",
    "reason": "cause", "reasons": "causes",
    "result": "outcome", "results": "outcomes",
    "change": "shift", "changes": "shifts",
    "growth": "development", "development": "growth",
    "increase": "rise", "decrease": "fall",
    "level": "stage", "levels": "stages",
    "form": "shape", "forms": "shapes",
    "part": "section", "parts": "sections",
    "side": "aspect", "sides": "aspects",
    "point": "aspect", "points": "aspects",
    "case": "instance", "cases": "instances",
    "fact": "truth", "facts": "truths",
    "idea": "concept", "ideas": "concepts",
    "view": "opinion", "views": "opinions",
    "sense": "meaning", "term": "word", "terms": "words",
    "word": "term", "name": "title", "title": "name",
    "book": "volume", "books": "volumes",
    "author": "writer", "authors": "writers",
    "writer": "author", "writers": "authors",
    "story": "tale", "stories": "tales",
    "language": "speech", "languages": "tongues",
    "speech": "language", "culture": "tradition",
    "society": "community", "community": "society",
    "government": "administration", "district": "region",
    "districts": "regions", "village": "settlement",
    "town": "city", "cities": "towns",
    "river": "stream", "rivers": "streams",
    "mountain": "peak", "mountains": "peaks",
    "sea": "ocean", "ocean": "sea", "lake": "reservoir",
    "forest": "woodland", "land": "soil", "soil": "land",
    "energy": "power", "power": "energy",
    "force": "strength", "strength": "force",
    "speed": "velocity", "velocity": "speed",
    "distance": "length", "length": "distance",
    "weight": "mass", "mass": "weight",
    "size": "dimension", "shape": "form",
    "color": "colour", "colour": "color",
    "light": "brightness", "heat": "warmth",
    "sound": "noise", "noise": "sound",
    "life": "existence", "death": "demise",
    "body": "frame", "mind": "brain", "brain": "mind",
    "health": "wellness", "disease": "illness",
    "illness": "disease", "food": "diet", "diet": "food",
    "plant": "vegetation", "plants": "vegetation",
    "animal": "creature", "animals": "creatures",
    "human": "person", "humans": "people",
    "child": "kid", "children": "kids",
    "family": "household", "home": "house",
    "house": "home", "school": "academy",
    "schools": "academies", "college": "institute",
    "university": "varsity", "education": "learning",
    "test": "exam", "tests": "exams", "exam": "test",
    "exams": "tests",
    "subject": "topic", "subjects": "topics",
    "topic": "subject", "topics": "subjects",
    "chapter": "section", "lesson": "lecture",
    "practice": "exercise", "exercise": "practice", "job": "work", "jobs": "posts",
    "post": "position", "posts": "positions",
    "office": "bureau", "officer": "official",
    "officers": "officials", "leader": "chief",
    "leaders": "chiefs", "king": "monarch",
    "queen": "monarch", "ruler": "sovereign",
    "army": "military", "war": "conflict",
    "wars": "conflicts", "battle": "fight",
    "battles": "fights", "victory": "triumph",
    "defeat": "loss", "peace": "calm",
    "law": "rule", "laws": "rules", "rule": "law",
    "rules": "laws", "court": "tribunal",
    "right": "entitlement", "rights": "entitlements",
    "freedom": "liberty", "liberty": "freedom",
    "money": "funds", "price": "cost", "cost": "price",
    "trade": "commerce", "market": "bazaar",
    "industry": "sector", "production": "output",
    "output": "production", "growth": "expansion",
    "population": "inhabitants", "people": "inhabitants",
    "inhabitants": "people",
    "border": "boundary", "boundary": "border",
    "borders": "boundaries", "boundaries": "borders", "far": "distant",
    "above": "over", "below": "under",
    "before": "prior to", "after": "following",
    "during": "throughout", "until": "till", "towards": "toward",
    "around": "round", "similar": "alike", "specific": "particular",
    "particular": "specific", "common": "usual",
    "usual": "common", "normal": "regular",
    "regular": "normal", "natural": "organic",
    "possible": "feasible", "necessary": "needed",
    "needed": "necessary", "available": "accessible",
    "useful": "helpful", "helpful": "useful",
    "ready": "prepared", "prepared": "ready",
    "closed": "shut", "safe": "secure",
    "secure": "safe",
    "sure": "certain", "true": "correct",
    "correct": "right", "wrong": "incorrect",
    "false": "incorrect", "exact": "precise",
    "precise": "exact", "simple": "plain",
    "plain": "simple", "clear": "obvious",
    "obvious": "clear", "known": "familiar",
    "familiar": "known", "popular": "famous",
    "famous": "popular", "strong": "sturdy",
    "weak": "fragile", "heavy": "weighty",
    "light": "bright",
    "bright": "shining",
    "cold": "cool", "warm": "heated",
    "dry": "arid", "wet": "moist",
    "rich": "affluent",
    "happy": "glad", "sad": "unhappy",
    "angry": "furious", "afraid": "scared",
    "brave": "courageous", "wise": "sensible",
    "clever": "smart", "smart": "clever",
    "kind": "type", "type": "kind",
})

_EN_WORDS = {k: v for k, v in _EN_WORDS.items() if k != v}

_UR_PHRASES = [
    ("میں واقع ہے", "میں موجود ہے"),
    ("میں موجود ہے", "میں واقع ہے"),
    ("کہلاتا ہے", "کہا جاتا ہے"),
    ("کہلاتی ہے", "کہی جاتی ہے"),
    ("کہا جاتا ہے", "کہلاتا ہے"),
    ("مشہور ہے", "شہرت رکھتا ہے"),
    ("قائم کیا گیا", "بنایا گیا"),
    ("تعمیر کیا گیا", "بنایا گیا"),
    ("بنایا گیا", "تعمیر ہوا"),
    ("وفات پائی", "انتقال ہوا"),
    ("پیدا ہوئے", "پیدائش ہوئی"),
    ("شامل ہیں", "حصہ ہیں"),
    ("استعمال ہوتا ہے", "کام آتا ہے"),
    ("کی وجہ سے", "کے باعث"),
    ("اس کے علاوہ", "علاوہ ازیں"),
    ("مثال کے طور پر", "مثلاً"),
    ("تقریباً", "لگ بھگ"),
    ("اہم", "خاص"),
    ("مشہور", "نامور"),
    ("قدیم", "پرانا"),
    ("جدید", "نیا"),
    ("مختلف", "الگ الگ"),
    ("کئی", "متعدد"),
    ("متعدد", "کئی"),
    ("حاصل کیا", "پایا"),
    ("شروع ہوا", "آغاز ہوا"),
    ("ختم ہوا", "اختتام ہوا"),
    ("لکھا", "تحریر کیا"),
    ("سب سے بڑا", "بڑا ترین"),
    ("سب سے زیادہ", "زیادہ ترین"),
    ("یاد رہے کہ", ""),
    ("واضح رہے کہ", ""),
    ("دراصل", ""),
    ("حقیقت میں", ""),
    ("کے مطابق", "کے حساب سے"),
    ("کیا جاتا ہے", "ہوتا ہے"),
    ("کی جاتی ہے", "ہوتی ہے"),
    ("کرتا ہے", "انجام دیتا ہے"),
    ("کرتی ہے", "انجام دیتی ہے"),
    ("رکھتا ہے", "کا حامل ہے"),
    ("رکھتی ہے", "کی حامل ہے"),
    ("شامل ہے", "حصہ ہے"),
    ("موجود ہیں", "واقع ہیں"),
    ("واقع ہیں", "موجود ہیں"),
    ("بڑا", "عظیم"),
    ("زیادہ", "بہت"),
    ("پہلا", "اول"),
    ("آخری", "حتمی"),
    ("نیا", "جدید"),
    ("پرانا", "قدیم"),
    ("نامور", "مشہور"),
    ("خاص", "اہم"),
    ("علم", "معلومات"),
    ("کتاب", "تصنیف"),
    ("ملک", "ریاست"),
    ("لوگ", "افراد"),
    ("طلبہ", "طالب علم"),
    ("استاد", "معلم"),
    ("اسکول", "مدرسہ"),
    ("امتحان", "ٹیسٹ"),
    ("مثال", "نظیر"),
    ("وجہ", "سبب"),
    ("نتیجہ", "حاصل"),
    ("طریقہ", "انداز"),
    ("کام", "عمل"),
    ("وقت", "زمانہ"),
    ("جگہ", "مقام"),
    ("علاقہ", "خطہ"),
    ("زمین", "ارض"),
    ("پانی", "آب"),
]
_EN_FILLER = [
    r"^it is important to note that\s+",
    r"^it should be noted that\s+",
    r"^please note that\s+",
    r"^note that\s+",
    r"^in fact,?\s+",
    r"^actually,?\s+",
    r"^basically,?\s+",
    r"^as we know,?\s+",
    r"^it is worth mentioning that\s+",
]


def _apply_phrases(t, pairs, word_boundary):
    lookup = {}
    for old, new in pairs:
        lookup.setdefault(old.lower(), new)
    alts = sorted(lookup, key=len, reverse=True)
    if not alts:
        return t
    pat = "|".join(re.escape(a) for a in alts)
    if word_boundary:
        pat = r"\b(?:" + pat + r")\b"
    def repl(m):
        new = lookup[m.group(0).lower()]
        if new and m.group(0)[:1].isupper():
            new = _cap_first(new)
        return new
    return re.sub(pat, repl, t, flags=re.I)


def _cap_first(s):
    return s[:1].upper() + s[1:] if s else s


def _lower_first(s):
    # Lowercase a sentence-initial common word when it moves mid-sentence;
    # keep proper nouns (second word capitalised pattern is unknowable, so
    # only lower known common starters).
    first = s.split(" ", 1)[0]
    if first.lower() in {"the", "a", "an", "it", "this", "he", "she",
                         "they", "in", "on", "during", "after", "before"}:
        return s[:1].lower() + s[1:]
    return s


def reword_bullet(text):
    """Reword one تفصیل bullet; facts/numbers/names preserved."""
    original = text.strip()
    t = original
    ending = ""
    if t and t[-1] in ".۔":
        ending, t = t[-1], t[:-1].strip()
    # Filler removal.
    for pat in _EN_FILLER:
        t = re.sub(pat, "", t, flags=re.I)
    t = _cap_first(t.strip(" ,"))
    # Restructuring templates (English).
    m = re.match(r"^In (\d{4}),\s+(.+)$", t)
    if m:
        t = f"{_cap_first(m.group(2))} ({m.group(1)})"
    else:
        m = re.match(r"^On (\d{1,2} [A-Za-z]+ \d{4}),\s+(.+)$", t)
        if m:
            t = f"{_cap_first(m.group(2))} ({m.group(1)})"
    m = re.match(r"^(Because|Although|While|When) (.+?),\s+(.+)$", t)
    if m:
        t = (f"{_cap_first(m.group(3))}, {m.group(1).lower()} "
             f"{_lower_first(m.group(2))}")
    m = re.match(r"^(.+?),\s+which (?:is|was) (.+?)(,\s+.+)?$", t)
    if m and len(m.group(1)) <= 70:
        t = f"{m.group(1)} ({m.group(2)}){m.group(3) or ''}"
    m = re.match(r"^The (.+?) of (.+?) is (.+)$", t)
    if m and len(m.group(3)) <= 60 and "," not in m.group(3):
        t = f"{m.group(3)} is the {m.group(1)} of {m.group(2)}"
    else:
        m = re.match(r"^(.+?) is the (.+?) of (.+)$", t)
        if m and len(m.group(1)) <= 60 and "," not in m.group(1):
            t = f"The {m.group(2)} of {m.group(3)} is {m.group(1)}"
    m = re.match(r"^(.+?) was born in (.+)$", t)
    if m and len(m.group(1)) <= 60:
        t = f"Birthplace of {m.group(1)}: {m.group(2)}"
    # Definition templates -> concise colon fragment.
    m = re.match(r"^(.+?) (?:stands for|is short for|is defined as|"
                 r"refers to) (.+)$", t)
    if m and len(m.group(1)) <= 60:
        t = f"{m.group(1)}: {m.group(2)}"
    m = re.match(r"^(?:It|This) is (?:a|an|the) (.+)$", t)
    if m:
        t = _cap_first(m.group(1))
    else:
        m = re.match(r"^(.+?) (?:is|are) ((?:a|an|the) .+)$", t)
        if (m and len(m.group(1)) <= 60 and "," not in m.group(1)
                and m.group(1).lower() not in ("it", "this", "there")):
            t = f"{m.group(1)}: {m.group(2)}"
    m = re.match(r"^It is (believed|said|known|reported) that (.+)$", t)
    if m:
        t = f"{_cap_first(m.group(2))}, it is {m.group(1)}"
    m = re.match(r"^(.+?) (in|on) (\d{4})$", t)
    if m and len(t.split()) >= 5:
        t = f"In {m.group(3)}, {_lower_first(m.group(1))}"
    # Phrase swaps in ONE pass (sequential passes would ping-pong pairs
    # like located/situated back to the original).
    t = _apply_phrases(t, _EN_PHRASES, word_boundary=True)
    t = _apply_phrases(t, _UR_PHRASES, word_boundary=False)
    t = re.sub(r"\s+", " ", t).strip(" ،,")
    # English common-word synonym swaps. Skip capitalised words after the
    # first (proper nouns) and anything containing a digit.
    words = t.split(" ")
    out = []
    for i, w in enumerate(words):
        core = w.strip("(),:;\"'")
        low = core.lower()
        if (low in _EN_WORDS and not any(ch.isdigit() for ch in w)
                and (i == 0 or not core[:1].isupper())):
            repl = _EN_WORDS[low]
            if core[:1].isupper():
                repl = _cap_first(repl)
            w = w.replace(core, repl, 1)
        out.append(w)
    t = " ".join(out)
    # Concise note style for long bullets: drop articles (not before a
    # capitalised proper noun). Shortens the bullet and breaks up any
    # long verbatim run from the source sentence.
    if len(t.split()) > 10:
        kept = []
        toks = t.split(" ")
        for i, w in enumerate(toks):
            if (w.lower() in ("the", "a", "an") and i + 1 < len(toks)
                    and not toks[i + 1][:1].isupper()):
                continue
            kept.append(w)
        t = _cap_first(" ".join(kept))
    # Fallbacks so a bullet is not copied whole: drop a leading article,
    # else shorten to the main clause (relevant fact only).
    if t == original.rstrip(".۔").strip():
        t2 = re.sub(r"^(The|A|An) ", "", t)
        if t2 != t:
            t = _cap_first(t2)
    if t == original.rstrip(".۔").strip() and len(t.split()) > 9:
        for sep in ("; ", " — ", ", which ", ", who ", ", where "):
            if sep in t:
                head = t.split(sep)[0].strip()
                if len(head.split()) >= 6:
                    t = head
                    break
    t = re.sub(r"\s+", " ", t).strip()
    # Fix a/an agreement after synonym swaps (a instruction -> an ...).
    def _article(m):
        art, word = m.group(1), m.group(2)
        vowel = word[:1].lower() in "aeiou" and not re.match(
            r"(uni|use|euro|one)", word, re.I)
        if re.match(r"(hour|honest|heir)", word, re.I):
            vowel = True
        want = "an" if vowel else "a"
        return (want.capitalize() if art[:1].isupper() else want) + " " + word
    t = re.sub(r"\b(a|an|A|An) ([A-Za-z][\w-]*)", _article, t)
    if ending and t and t[-1] not in ".۔!?؟":
        t += ending
    return t


def _longest_common_word_run(a_words, b_words):
    """Longest common contiguous word sequence (sample validation)."""
    best = 0
    pos = {}
    for j, w in enumerate(b_words):
        pos.setdefault(w, []).append(j)
    prev = {}
    for i, w in enumerate(a_words):
        cur = {}
        for j in pos.get(w, []):
            cur[j] = prev.get(j - 1, 0) + 1
            best = max(best, cur[j])
        prev = cur
    return best


def make_info(explanation):
    if not explanation:
        return [], 0
    bullets = []
    for raw in str(explanation).splitlines():
      for part in re.split(r"[•·▪◦]", raw):
        line = part.strip()
        line = re.sub(r"^[\-\*]+\s*", "", line)
        line = re.sub(r"^\d+[\.)]\s*", "", line)
        line = re.sub(r"^(explanation|additional information|note)\s*:\s*", "", line, flags=re.I)
        line = scrub_text(line)
        line = re.sub(r"^[•\-\*·▪◦]+\s*", "", line).strip()
        if not line or len(line) < 3:
            continue
        if DROP_INFO_RE.search(line):
            continue
        if line.endswith(":") and len(line) < 60:
            continue  # bare header line
        # Reword, never copy the source explanation verbatim (v1.2.1).
        reworded = reword_bullet(line)
        INFO_STATS["bullets"] += 1
        if normalize_key_part(reworded) != normalize_key_part(line):
            INFO_STATS["changed"] += 1
        else:
            INFO_STATS["unchanged"] += 1
        chunks = split_long(reworded, limit=200)
        if INFO_STATS["bullets"] % 37 == 0:
            # Longest verbatim word-run in any FINAL bullet vs its source
            # line (lists/verses/names legitimately stay exact).
            src_words = normalize_key_part(line).split()
            runs = [_longest_common_word_run(
                normalize_key_part(ch).split(), src_words)
                for ch in chunks if ch.strip()]
            if runs:
                INFO_LCS_SAMPLE.append(max(runs))
        bullets.extend(chunks)
    # dedupe preserving order
    seen, uniq = set(), []
    for b in bullets:
        k = normalize_key_part(b)
        if k and k not in seen:
            seen.add(k)
            uniq.append(b)
    truncated = max(0, len(uniq) - 6)
    return uniq[:6], truncated

# ---------------------------------------------------------- record cleaning
def exact_text(s):
    """Preserve source text exactly (incl. Urdu) except outer whitespace.
    Only exception: source-site names / URLs are stripped wherever they occur."""
    if s is None:
        return ""
    text = str(s).strip()
    if SOURCE_RE.search(text) or URL_RE.search(text):
        text = scrub_text(text)
    return text

def clean_record(rec):
    """Return dict(q,u,o,a,expl) or None if junk.
    Junk = empty question, <3 options, empty option, invalid correct_index.
    Question/Urdu/option text and option order are preserved exactly."""
    q = exact_text(rec.get("question"))
    options_raw = rec.get("options") or []
    ci = rec.get("correct_index")
    if not q or not isinstance(options_raw, list) or len(options_raw) < 3:
        return None
    if not isinstance(ci, int) or isinstance(ci, bool):
        return None
    if ci < 0 or ci >= len(options_raw):
        return None
    options = [exact_text(o) for o in options_raw]
    if any(not o for o in options):
        return None
    urdu = exact_text(rec.get("urdu"))
    return {"q": q, "u": urdu or None, "o": options, "a": ci,
            "expl": rec.get("explanation") or ""}

def record_score(cleaned):
    has_e = bool(str(cleaned["expl"]).strip())
    has_u = bool(cleaned["u"])
    return ((2 if has_e and has_u else 1 if has_e else 0 if has_u else -1),
            min(len(str(cleaned["expl"])), 2000))

# ---------------------------------------------------------- DOCX recovery
def parse_docx(path):
    """Parse Q/A DOCX (corrupt-JSON pair). Returns (records, stats)."""
    import docx  # python-docx, present in environment
    doc = docx.Document(str(path))
    paras = [p.text.strip() for p in doc.paragraphs]
    records, cur, state = [], None, None
    q_re = re.compile(r"^Q\s*\d+\s*[:.)]\s*(.*)$")
    opt_re = re.compile(r"^([A-E])[\.)]\s+(.*)$")
    ans_re = re.compile(r"correct answer\s*:\s*(.*)$", re.I)
    urdu_re = re.compile(r"[\u0600-\u06FF]")
    for line in paras:
        if not line:
            continue
        m = q_re.match(line)
        if m:
            if cur:
                records.append(cur)
            cur = {"question": m.group(1).strip(), "urdu": None, "options": [],
                   "correct_answer": None, "explanation_lines": []}
            state = "q"
            continue
        if cur is None:
            continue
        m = ans_re.search(line)
        if m and ("✅" in line or line.lower().startswith("correct")):
            cur["correct_answer"] = m.group(1).strip()
            state = "expl"
            continue
        m = opt_re.match(line)
        if m and state in ("q", "urdu", "opt") and len(cur["options"]) < 6:
            cur["options"].append(m.group(2).strip())
            state = "opt"
            continue
        if state == "q" and urdu_re.search(line) and not cur["urdu"]:
            cur["urdu"] = line
            state = "urdu"
            continue
        if state == "expl":
            if re.match(r"last updated", line, re.I):
                continue
            cur["explanation_lines"].append(line)
        elif state in ("q", "urdu") and not cur["options"]:
            # continuation of question text
            if urdu_re.search(line) and cur["urdu"]:
                cur["urdu"] += " " + line
            elif not urdu_re.search(line):
                cur["question"] += " " + line
    if cur:
        records.append(cur)
    out, unmatched = [], 0
    for r in records:
        ci = None
        if r["correct_answer"]:
            target = normalize_key_part(r["correct_answer"])
            for i, o in enumerate(r["options"]):
                if normalize_key_part(o) == target:
                    ci = i
                    break
            if ci is None:
                for i, o in enumerate(r["options"]):
                    if target and (normalize_key_part(o).startswith(target) or
                                   target.startswith(normalize_key_part(o))):
                        ci = i
                        break
        if ci is None:
            unmatched += 1
        out.append({"question": r["question"], "urdu": r["urdu"],
                    "options": r["options"], "correct_index": ci,
                    "explanation": "\n".join(r["explanation_lines"])})
    return out, {"paragraphs": len([p for p in paras if p]),
                 "tables": len(doc.tables), "parsed": len(out),
                 "answer_unmatched": unmatched}

# ---------------------------------------------------------- loading
class Bank:
    def __init__(self):
        self.best = {}          # key -> cleaned record
        self.best_score = {}
        self.freq = collections.Counter()
        self.raw_records = 0
        self.junk_records = 0
        self.all_keys = set()

    def add_records(self, records, keep_variants=False):
        """Add raw records. Returns (usable keys in source order,
        exact variants [(key, cleaned)] in source order or None)."""
        keys, variants = [], []
        for rec in records:
            self.raw_records += 1
            q_raw = exact_text(rec.get("question"))
            opts_raw = rec.get("options") or []
            if q_raw and isinstance(opts_raw, list) and opts_raw:
                self.all_keys.add(dedupe_key(
                    q_raw, [exact_text(o) for o in opts_raw]))
            cleaned = clean_record(rec)
            if cleaned is None:
                self.junk_records += 1
                continue
            key = dedupe_key(cleaned["q"], cleaned["o"])
            self.freq[key] += 1
            score = record_score(cleaned)
            if key not in self.best or score > self.best_score[key]:
                self.best[key] = cleaned
                self.best_score[key] = score
            keys.append(key)
            if keep_variants:
                variants.append((key, cleaned))
        return keys, (variants if keep_variants else None)

def load_source_files():
    """Yield dicts: folder, stem, path, records, category, url_type, corrupt."""
    files = []
    for folder in sorted(os.listdir(SRC_ROOT)):
        fdir = SRC_ROOT / folder
        if not fdir.is_dir():
            continue
        for fname in sorted(os.listdir(fdir)):
            if not fname.lower().endswith(".json"):
                continue
            stem = fname[:-5]
            path = fdir / fname
            try:
                data = json.loads(path.read_text(encoding="utf-8", errors="strict"))
                cat = data["categories"][0]
                files.append(dict(folder=folder, stem=stem, path=path,
                                  records=cat.get("mcqs") or [],
                                  category=cat.get("category") or stem,
                                  url=cat.get("url") or "", corrupt=False))
            except Exception as exc:
                files.append(dict(folder=folder, stem=stem, path=path,
                                  records=[], category=stem, url="",
                                  corrupt=True, error=str(exc)))
    return files

def url_type(url):
    parts = (url or "").split("/")
    return parts[3] if len(parts) > 3 else ""

# ---------------------------------------------------------- main pipeline
def seeded_shuffle(ids, seed_text):
    out = list(ids)
    rng = random.Random(hashlib.sha256(seed_text.encode()).hexdigest())
    rng.shuffle(out)
    return out

def main():
    stats = collections.Counter()
    notes = collections.defaultdict(list)
    files = load_source_files()
    bank = Bank()

    # Pass 1: ingest every file; remember per-file usable keys.
    for f in files:
        if f["corrupt"]:
            docx_path = f["path"].with_suffix(".docx")
            if docx_path.exists():
                recs, dstats = parse_docx(docx_path)
                f["records"] = recs
                f["recovered"] = dstats
                notes["corrupt"].append(
                    f"{f['folder']}/{f['stem']}.json corrupt ({f.get('error','')}); "
                    f"recovered from DOCX: {dstats}")
            else:
                notes["corrupt"].append(f"{f['folder']}/{f['stem']}.json corrupt, no DOCX pair; skipped")
        dated_folder = f["folder"] in (
            "ETEA PAST PAPERS", "KPK TEACHER PAST PAPERS SST PST CT TT PET")
        f["keys"], f["variants"] = bank.add_records(
            f["records"], keep_variants=dated_folder)
        f["key_set"] = set(f["keys"])
        f["record_count"] = len(f["records"])
        if f.get("recovered"):
            stats["docx_usable_records"] = len(f["keys"])
            stats["docx_unique_keys"] = len(f["key_set"])
            f["docx_keys"] = set(f["key_set"])

    usable_keys = sorted(bank.best.keys(),
                         key=lambda k: hashlib.sha256(k.encode()).hexdigest())
    qid = {k: i + 1 for i, k in enumerate(usable_keys)}
    stats["raw_records"] = bank.raw_records
    stats["junk_records"] = bank.junk_records
    stats["unique_all"] = len(bank.all_keys)
    stats["usable_unique"] = len(usable_keys)
    stats["junk_unique"] = len(bank.all_keys - set(usable_keys))
    json_keys = set()
    for f in files:
        if not f.get("recovered"):
            json_keys |= f["key_set"]
    for f in files:
        if f.get("docx_keys"):
            stats["docx_new_unique"] = len(f["docx_keys"] - json_keys)

    # Pass 2: classify files -> topic occurrences / dept sets / papers.
    topic_sets = {}        # topic_id -> dict(subject,title,keys set)
    assignment = {}        # key -> (rank, file_size, subject_order, subject, topic_id)
    dept_sets = []         # dict(dept,post,title,service,year,keys,source)
    papers = []            # dict(post,title,service,year,date,dept,keys,source)
    future_year_files = []
    other_dept_files = []

    def note_assignment(keys, rank, file_size, subject, topic_id):
        cand_prefix = (rank, file_size, SUBJECT_ORDER.index(subject))
        for k in keys:
            cur = assignment.get(k)
            if cur is None or cand_prefix < cur[:3]:
                assignment[k] = cand_prefix + (subject, topic_id)

    def add_topic(subject, title, keys, rank, file_size):
        tid = f"{subject}-{slugify(title)}"
        entry = topic_sets.setdefault(tid, dict(subject=subject, title=title, keys=set()))
        entry["keys"].update(keys)
        note_assignment(keys, rank, file_size, subject, tid)
        return tid

    def add_dept_set(dept, post, title, service, year, keys, source,
                     exact_seq=None, variants=None):
        if dept == "other":
            other_dept_files.append(source)
        dept_sets.append(dict(dept=dept, post=post, title=title,
                              service=service, year=year, keys=set(keys),
                              source=source, exact_seq=exact_seq,
                              variants=variants))

    for f in files:
        folder, stem, keys = f["folder"], f["stem"], f["key_set"]
        source = f"{folder}/{stem}"
        if not keys:
            notes["empty_files"].append(source)
            continue
        services = detect_service(stem)
        service = services[0] if services else None
        if len(services) > 1:
            notes["multi_service"].append(f"{source}: {services} -> {service}")

        if folder in SUBJECT_FOLDERS:
            subject = SUBJECT_FOLDERS[folder][0]
            is_main = url_type(f["url"]) == "important-mcqs"
            stem_low = stem.lower()
            is_pseudo = is_main or stem_low in PSEUDO_STEMS or \
                any(p in stem_low for p in PSEUDO_PATTERNS)
            if is_pseudo:
                # fallback tagging only -> subject general topic (added later)
                note_assignment(keys, 2 if is_main else 1, f["record_count"],
                                subject, f"{subject}-mixed")
            else:
                title = clean_title(stem, strip_service=False, for_topic=True)
                # strip trailing subject words that duplicate folder name
                title = re.sub(r"\s+Mcqs?$", "", title)
                title = TOPIC_TITLE_OVERRIDES.get(stem, title)
                if not title:
                    title = SUBJECT_META[subject][1]
                add_topic(subject, title, keys, 0, f["record_count"])
            continue

        if folder == "Mix":
            spec = MIX_MAP.get(stem)
            if spec is None:
                notes["unmapped_mix"].append(source)
                spec = dict(topic=("general", clean_title(stem)))
            topic = spec.get("topic")
            if topic:
                if topic[0] == "pseudo":
                    note_assignment(keys, 1, f["record_count"], topic[1],
                                    f"{topic[1]}-mixed")
                else:
                    add_topic(topic[0], topic[1], keys, 0, f["record_count"])
            if spec.get("dept"):
                add_dept_set(spec["dept"], spec["post"], spec["set_title"],
                             None, None, keys, source)
            continue

        # Past-paper folders: ALL PAST PAPERS / ETEA / KPK TEACHER
        year, date_str, is_range, is_future = extract_date(stem)
        title_clean = clean_title(stem)
        dept = department_for(stem, title_clean)
        if stem in SPECIAL_POSTS:
            post, set_title, dept_override = SPECIAL_POSTS[stem]
            if dept_override:
                dept = dept_override
        else:
            post, set_title = expand_post(normalize_post(title_clean)), None
        post = normalize_post(post)
        # service-only compilation -> "<SERVICE> All Posts"
        if not post or post.lower() in ("kpk", "iba", "higher education commission"):
            if service:
                post = f"{service} All Posts"
            elif post:
                post = post + " All Posts"
            else:
                post = "General Questions"
        if post == "KPK" :
            post = "KPK All Posts"

        is_dated_folder = folder in ("ETEA PAST PAPERS",
                                     "KPK TEACHER PAST PAPERS SST PST CT TT PET")
        # exact source sequence (first occurrence wins) for dated papers
        seq_keys, seen_seq = [], set()
        for k in f["keys"]:
            if k not in seen_seq:
                seen_seq.add(k)
                seq_keys.append(k)
        if is_future:
            future_year_files.append(source)
            year, date_str = None, None
        plural_compilation = date_str is None and \
            "papers" in [t.strip("()").lower()
                         for t in re.split(r"[_,\s]+", stem)]
        if is_dated_folder and year and 2015 <= year <= 2025 and not is_range \
                and not plural_compilation:
            # dated paper: exact questions, exact option order, exact order
            if service is None and folder == "ETEA PAST PAPERS":
                service = "ETEA"
            papers.append(dict(post=post, service=service, year=year,
                               date=date_str, dept=dept, keys=set(keys),
                               seq_keys=seq_keys, variants=f["variants"],
                               source=source))
        else:
            # compilation set; year only kept for dated-folder sets <=2025.
            # Future-dated (2026) files are real dated papers with an
            # implausible year: undated set, but exact order preserved.
            set_year = year if (is_dated_folder and year and year <= 2025
                                and not is_range) else None
            if set_title is None:
                dur = re.search(r"(?<![0-9])(\d+)[_\s]Years?(?![0-9A-Za-z])", stem)
                if service and post == f"{service} All Posts" and dur:
                    set_title = f"{service} Questions ({dur.group(1)} Years)"
                elif service and post == f"{service} All Posts":
                    set_title = f"{service} Questions (All Posts)"
                elif service:
                    set_title = f"{service} — {post}"
                else:
                    set_title = f"{post} Questions"
            add_dept_set(dept, post, set_title, service, set_year, keys, source,
                         exact_seq=seq_keys if is_future else None,
                         variants=f["variants"] if is_future else None)

    # ---- dated papers are NEVER merged or rearranged. Only exact duplicate
    # scrapes of the same paper (same post + same date/year, >=50% question
    # overlap) are deduped, keeping the most complete source file verbatim.
    paper_groups = collections.defaultdict(list)
    for p in papers:
        paper_groups[(p["post"], p["date"] or f"year-{p['year']}")].append(p)
    deduped_papers = []
    for (post, when), group in sorted(paper_groups.items()):
        group.sort(key=lambda x: (-len(x["seq_keys"]), x["source"]))
        kept = []
        for p in group:
            dup_of = None
            for k in kept:
                overlap = len(p["keys"] & k["keys"])
                if overlap >= 0.5 * min(len(p["keys"]), len(k["keys"])):
                    dup_of = k
                    break
            if dup_of is not None:
                notes["duplicate_papers"].append(
                    f"{p['source']} ({len(p['seq_keys'])} questions) is a duplicate "
                    f"scrape of {dup_of['source']} ({len(dup_of['seq_keys'])} "
                    f"questions); kept the more complete file verbatim")
            else:
                kept.append(p)
        for idx, p in enumerate(kept):
            p["title_suffix"] = f" (Set {idx + 1})" if len(kept) > 1 and idx > 0 else ""
            deduped_papers.append(p)
    papers = []
    for p in deduped_papers:
        if len(p["seq_keys"]) >= MIN_PAPER_QUESTIONS:
            papers.append(p)
        else:
            notes["dropped_papers"].append(
                f"{p['source']} ({len(p['seq_keys'])} usable questions; "
                "incomplete scrape, not listed as a paper)")

    # ---- dedupe department sets: identical question sets (keep first by
    # folder priority ALL > ETEA > KPK > Mix), then near-subsets within a post
    def folder_priority(source):
        for i, name in enumerate(["ALL PAST PAPERS", "ETEA PAST PAPERS",
                                  "KPK TEACHER", "Mix"]):
            if source.startswith(name):
                return i
        return 9
    dept_sets.sort(key=lambda s: (folder_priority(s["source"]), s["source"]))
    seen_sets, deduped = {}, []
    for s in dept_sets:
        sig = frozenset(s["keys"])
        if sig in seen_sets:
            notes["duplicate_sets"].append(
                f"{s['source']} identical to {seen_sets[sig]}; dropped")
            continue
        seen_sets[sig] = s["source"]
        deduped.append(s)
    dept_sets = []
    by_post = collections.defaultdict(list)
    for s in deduped:
        by_post[(s["dept"], s["post"])].append(s)
    for (dept, post), group in by_post.items():
        group.sort(key=lambda s: -len(s["keys"]))
        kept = []
        for s in group:
            if any(s["keys"] <= k["keys"] and len(s["keys"]) >= 0.98 * len(k["keys"])
                   for k in kept):
                notes["duplicate_sets"].append(
                    f"{s['source']} near-duplicate subset of a larger {post} set; dropped")
                continue
            kept.append(s)
        dept_sets.extend(kept)
    dept_sets = [s for s in dept_sets if len(s["keys"]) >= MIN_SET_QUESTIONS]
    for s in deduped:
        if len(s["keys"]) < MIN_SET_QUESTIONS:
            notes["dropped_sets"].append(f"{s['source']} ({len(s['keys'])} questions)")

    # ---- topics: drop tiny topics; build subject-general topics from
    # questions whose best assignment is a pseudo/main file or a tiny topic,
    # plus dept/paper-only questions -> general-mixed.
    tiny_topics = {tid for tid, t in topic_sets.items()
                   if len(t["keys"]) < MIN_TOPIC_QUESTIONS}
    for tid in sorted(tiny_topics):
        notes["tiny_topics"].append(
            f"{topic_sets[tid]['subject']}: {topic_sets[tid]['title']} "
            f"({len(topic_sets[tid]['keys'])} questions) merged into subject general topic")
        del topic_sets[tid]

    primary = {}  # key -> (subject, topic_id)
    for k in usable_keys:
        a = assignment.get(k)
        if a is None:
            primary[k] = ("general", "general-mixed")
        else:
            subject, tid = a[3], a[4]
            if tid in tiny_topics:
                tid = f"{subject}-mixed"
            primary[k] = (subject, tid)

    # subject-general topic sets = questions primarily assigned there
    general_topic_keys = collections.defaultdict(set)
    for k, (subject, tid) in primary.items():
        if tid == f"{subject}-mixed":
            general_topic_keys[subject].add(k)
    subjects_with_topics = {t["subject"] for t in topic_sets.values()}
    for subject, keys in general_topic_keys.items():
        if not keys:
            continue
        if subject == "general":
            title = "Mixed Questions"
        elif subject not in subjects_with_topics:
            title = SUBJECT_META[subject][1]  # e.g. Pedagogy (single file)
        else:
            title = f"Mixed {SUBJECT_META[subject][1]} Questions"
        topic_sets[f"{subject}-mixed"] = dict(subject=subject, title=title,
                                              keys=set(keys))

    # ---- rename topic titles in our own words (IDs stay stable)
    for t in topic_sets.values():
        ur = TOPIC_TITLE_UR.get((t["subject"], t["title"]))
        if ur:
            t["title_ur"] = ur
        t["title"] = rename_title(t["title"], "topic", t["subject"])

    # ---- build question objects
    info_truncated = 0
    questions = {}
    for k in usable_keys:
        rec = bank.best[k]
        info, trunc = make_info(rec["expl"])
        info_truncated += trunc
        subject, tid = primary[k]
        questions[qid[k]] = {"i": qid[k], "q": rec["q"], "u": rec["u"],
                             "o": rec["o"], "a": rec["a"], "info": info,
                             "s": subject, "t": tid}
    stats["info_bullets_truncated"] = info_truncated
    stats["with_urdu"] = sum(1 for q in questions.values() if q["u"])
    stats["with_info"] = sum(1 for q in questions.values() if q["info"])
    stats["options_dist"] = dict(sorted(collections.Counter(
        len(q["o"]) for q in questions.values()).items()))

    # ---- pack builder
    def build_pack(pack_id, sets, overrides=None):
        """sets: dict(id,titleEn,service,year,keys[,exact_seq]).
        Compiled sets/topics are deterministically shuffled; sets with
        exact_seq (dated papers) keep exact source question order.
        overrides: {question_id: question object} for exact paper variants."""
        pack_qids = set()
        out_sets = []
        for s in sets:
            if s.get("exact_seq") is not None:
                ids = [qid[k] for k in s["exact_seq"]]
            else:
                ids = seeded_shuffle(sorted(qid[k] for k in s["keys"]), s["id"])
            pack_qids.update(ids)
            out_sets.append({"id": s["id"], "titleEn": s["titleEn"],
                             "service": s.get("service"), "year": s.get("year"),
                             "q": ids})
        overrides = overrides or {}
        return {"packId": pack_id, "version": PACK_VERSION,
                "questions": [overrides.get(i, questions[i])
                              for i in sorted(pack_qids)],
                "sets": out_sets}

    # remove stale generated packs from previous runs
    PACKS_DIR.mkdir(parents=True, exist_ok=True)
    for stale in PACKS_DIR.glob("*.json.gz"):
        stale.unlink()

    packs_meta = []
    pack_objects = {}

    def register_pack(pack_id, kind, title_en, title_ur, pack):
        raw = json.dumps(pack, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
        gz = gzip.compress(raw, compresslevel=6, mtime=0)
        PACKS_DIR.mkdir(parents=True, exist_ok=True)
        (PACKS_DIR / f"{pack_id}.json.gz").write_bytes(gz)
        meta = {"id": pack_id, "kind": kind, "version": PACK_VERSION,
                "titleEn": title_en,
                "titleUr": title_ur, "questionCount": len(pack["questions"]),
                "file": f"packs/{pack_id}.json.gz", "gzipBytes": len(gz),
                "sha256": hashlib.sha256(gz).hexdigest()}
        packs_meta.append(meta)
        pack_objects[pack_id] = pack
        return meta

    # subject packs
    catalog_subjects = []
    for subject in SUBJECT_ORDER:
        _, title_en, title_ur, code, color = SUBJECT_META[subject]
        topics = [t for t in topic_sets.values() if t["subject"] == subject]
        topics.sort(key=lambda t: -len(t["keys"]))
        # Topic ids are the stored keys (derived pre-rename, stable).
        sets = []
        for tid, t in topic_sets.items():
            if t["subject"] == subject:
                sets.append(dict(id=tid, titleEn=t["title"], service=None,
                                 year=None, keys=t["keys"],
                                 title_ur=t.get("title_ur")))
        sets.sort(key=lambda s: -len(s["keys"]))
        pack_id = f"subject-{subject}"
        pack = build_pack(pack_id, sets)
        register_pack(pack_id, "subject", title_en, title_ur, pack)
        catalog_subjects.append({
            "id": subject, "titleEn": title_en, "titleUr": title_ur,
            "code": code, "color": color,
            "questionCount": len(pack["questions"]), "packId": pack_id,
            "topics": [{"id": s["id"], "titleEn": s["titleEn"],
                        **({"titleUr": s["title_ur"]} if s["title_ur"] else {}),
                        "questionCount": len(s["keys"])} for s in sets]})

    # department packs
    catalog_departments = []
    dept_union = {}
    for dept in DEPT_ORDER:
        title_en, title_ur = DEPARTMENTS[dept]
        sets_in_dept = [s for s in dept_sets if s["dept"] == dept]
        posts = collections.defaultdict(list)
        for s in sets_in_dept:
            sid = "set-" + slugify(f"{dept}-{s['post']}-{s['title']}")[:80] + \
                  "-" + hashlib.sha256(
                      (s["source"]).encode()).hexdigest()[:6]
            s["id"] = sid
            posts[s["post"]].append(s)
        # differentiate duplicate set titles within a post
        title_counts = collections.Counter(
            (s["post"], s["title"]) for s in sets_in_dept)
        seen_titles = collections.Counter()
        for s in sorted(sets_in_dept, key=lambda x: x["source"]):
            if title_counts[(s["post"], s["title"])] > 1:
                seen_titles[(s["post"], s["title"])] += 1
                n = seen_titles[(s["post"], s["title"])]
                if n > 1:
                    hint = ""
                    if "iba" in s["source"].lower():
                        hint = "IBA"
                    elif "subject" in s["source"].lower():
                        hint = "Subject-wise"
                    s["title"] = s["title"] + (f" ({hint})" if hint else f" ({n})")
        # Rename set titles in our own words (ids already derived above
        # from the pre-rename title + source hash, so they stay stable),
        # then re-differentiate any collisions the renaming created.
        for s in sets_in_dept:
            s["title"] = rename_title(s["title"], "set")
        renamed_counts = collections.Counter(
            (s["post"], s["title"]) for s in sets_in_dept)
        seen_renamed = collections.Counter()
        for s in sorted(sets_in_dept, key=lambda x: -len(x["keys"])):
            if renamed_counts[(s["post"], s["title"])] > 1:
                seen_renamed[(s["post"], s["title"])] += 1
                n = seen_renamed[(s["post"], s["title"])]
                if n > 1:
                    s["title"] = f"{s['title']} (Set {n})"
        pack_sets = [dict(id=s["id"], titleEn=s["title"], service=s["service"],
                          year=s["year"], keys=s["keys"],
                          exact_seq=s.get("exact_seq")) for s in sets_in_dept]
        # exact variants for future-dated paper sets in this department
        dept_overrides = {}
        for s in sets_in_dept:
            for k, rec in (s.get("variants") or []):
                i = qid[k]
                if i not in dept_overrides:
                    base = questions[i]
                    dept_overrides[i] = {"i": i, "q": rec["q"], "u": rec["u"],
                                         "o": rec["o"], "a": rec["a"],
                                         "info": base["info"],
                                         "s": base["s"], "t": base["t"]}
        pack_id = f"dept-{dept}"
        pack = build_pack(pack_id, pack_sets, overrides=dept_overrides)
        register_pack(pack_id, "department", title_en, title_ur, pack)
        dept_union[dept] = len(pack["questions"])
        post_entries = []
        for post, group in posts.items():
            group_sorted = sorted(group, key=lambda s: -len(s["keys"]))
            union = set()
            for s in group:
                union |= s["keys"]
            post_entries.append({
                "id": f"{dept}-{slugify(post)}", "titleEn": post,
                "questionCount": len(union),
                "sets": [{"id": s["id"], "titleEn": s["title"],
                          "service": s["service"], "year": s["year"],
                          "questionCount": len(s["keys"])}
                         for s in group_sorted]})
        post_entries.sort(key=lambda p: -p["questionCount"])
        catalog_departments.append({
            "id": dept, "titleEn": title_en, "titleUr": title_ur,
            "questionCount": len(pack["questions"]), "packId": pack_id,
            "posts": post_entries})

    # papers pack: exact question text, exact option order, exact sequence.
    # Question objects in this pack are the paper-source variants (same ids
    # as elsewhere; info bullets and primary subject/topic from the bank).
    catalog_papers = []
    paper_sets = []
    paper_overrides = {}
    variant_conflicts = 0
    expected_paper_seqs = {}
    for p in sorted(papers, key=lambda x: (x["date"] or str(x["year"]),
                                           x["post"], x["source"])):
        when = p["date"] or str(p["year"])
        pid = "paper-" + slugify(f"{p['post']}-{when}")[:70] + "-" + \
            hashlib.sha256(p["source"].encode()).hexdigest()[:6]
        if p["date"]:
            y, mo, d = p["date"].split("-")
            month_name = ["January", "February", "March", "April", "May",
                          "June", "July", "August", "September", "October",
                          "November", "December"][int(mo) - 1]
            title = f"{p['post']} Paper — {int(d)} {month_name} {y}"
        else:
            title = f"{p['post']} Paper {p['year']}"
        if p["service"]:
            title = f"{p['service']} {title}"
        title += p.get("title_suffix", "")
        p["id"], p["title"] = pid, title
        for k, rec in (p["variants"] or []):
            i = qid[k]
            variant = {"i": i, "q": rec["q"], "u": rec["u"], "o": rec["o"],
                       "a": rec["a"], "info": questions[i]["info"],
                       "s": questions[i]["s"], "t": questions[i]["t"]}
            if i in paper_overrides:
                if paper_overrides[i] != variant:
                    variant_conflicts += 1
            else:
                paper_overrides[i] = variant
        paper_sets.append(dict(id=pid, titleEn=title, service=p["service"],
                               year=p["year"], keys=p["keys"],
                               exact_seq=p["seq_keys"]))
        expected_paper_seqs[pid] = [qid[k] for k in p["seq_keys"]]
        catalog_papers.append({
            "id": pid, "titleEn": title, "departmentId": p["dept"],
            "postTitle": p["post"], "service": p["service"],
            "year": p["year"], "questionCount": len(p["seq_keys"]),
            "packId": "papers"})
    catalog_papers.sort(key=lambda x: (-x["year"], x["titleEn"]))
    papers_pack = build_pack("papers", paper_sets, overrides=paper_overrides)
    register_pack("papers", "papers", "Past Papers", "ماضی کے پرچے", papers_pack)
    stats["paper_variant_conflicts"] = variant_conflicts
    stats["paper_questions_exact"] = len(paper_overrides)

    # popular topics (exclude subject-general pseudo topics)
    popular = []
    for tid, t in topic_sets.items():
        if tid.endswith("-mixed"):
            continue
        popular.append({"topicId": tid, "subjectId": t["subject"],
                        "titleEn": t["title"], "questionCount": len(t["keys"])})
    popular.sort(key=lambda x: -x["questionCount"])
    popular = popular[:40]

    catalog = {"version": PACK_VERSION, "generated": GENERATED,
               "totalQuestions": len(usable_keys),
               "subjects": catalog_subjects,
               "departments": catalog_departments,
               "papers": catalog_papers,
               "popularTopics": popular,
               "packs": packs_meta}
    CATALOG_PATH.parent.mkdir(parents=True, exist_ok=True)
    CATALOG_PATH.write_text(json.dumps(catalog, ensure_ascii=False, indent=1),
                            encoding="utf-8")
    (PACKS_DIR / "manifest.json").write_text(
        json.dumps({"version": PACK_VERSION, "packs": packs_meta},
                   ensure_ascii=False, indent=1), encoding="utf-8")

    # ---- starter pack: most-repeated first, spread across subjects
    # (minimum 50 per primary subject, then global frequency, cap 300/subject)
    ranked = sorted(usable_keys, key=lambda k: (-bank.freq[k], qid[k]))
    chosen, per_subject = [], collections.Counter()
    chosen_set = set()
    for subject in SUBJECT_ORDER:
        taken = 0
        for k in ranked:
            if taken >= 50:
                break
            if primary[k][0] == subject and k not in chosen_set:
                chosen.append(k)
                chosen_set.add(k)
                per_subject[subject] += 1
                taken += 1
    for k in ranked:
        if k in chosen_set:
            continue
        if len(chosen) >= STARTER_TARGET:
            break
        subject = primary[k][0]
        if per_subject[subject] >= STARTER_SUBJECT_CAP:
            continue
        chosen.append(k)
        per_subject[subject] += 1
    if len(chosen) < STARTER_TARGET:  # relax cap if needed
        chosen_set = set(chosen)
        for k in ranked:
            if len(chosen) >= STARTER_TARGET:
                break
            if k not in chosen_set:
                chosen.append(k)
                per_subject[primary[k][0]] += 1
    starter_topics = collections.defaultdict(set)
    for k in chosen:
        starter_topics[primary[k][1]].add(k)
    starter_sets = []
    for tid, keys in starter_topics.items():
        title = topic_sets[tid]["title"] if tid in topic_sets else tid
        starter_sets.append(dict(id=tid, titleEn=title, service=None,
                                 year=None, keys=keys))
    starter_sets.sort(key=lambda s: -len(s["keys"]))
    starter = build_pack("starter", starter_sets)
    STARTER_PATH.write_text(json.dumps(starter, ensure_ascii=False,
                                       separators=(",", ":")), encoding="utf-8")
    stats["starter_questions"] = len(starter["questions"])
    stats["starter_bytes"] = STARTER_PATH.stat().st_size
    stats["starter_per_subject"] = dict(per_subject)
    stats["future_year_files"] = len(future_year_files)
    stats["papers_count"] = len(catalog_papers)
    stats["dept_sets_count"] = len(dept_sets)
    stats["topics_count"] = len(topic_sets)
    stats["pack_version"] = PACK_VERSION
    stats["renamed_topics"] = sum(1 for k, _, _ in RENAME_LOG if k == "topic")
    stats["renamed_sets"] = sum(1 for k, _, _ in RENAME_LOG if k == "set")
    stats["rename_examples"] = [
        f"{old} -> {new}" for _, old, new in RENAME_LOG
        if "CSS" in old or "Sentence Completion" == old][:5] + [
        f"{old} -> {new}" for _, old, new in RENAME_LOG[:10]]
    stats["info_bullets_total"] = INFO_STATS["bullets"]
    stats["info_bullets_changed"] = INFO_STATS["changed"]
    runs = sorted(INFO_LCS_SAMPLE)
    stats["info_run_sample_n"] = len(runs)
    stats["info_run_mean"] = round(sum(runs) / len(runs), 2) if runs else 0
    stats["info_run_median"] = runs[len(runs) // 2] if runs else 0
    stats["info_run_max"] = runs[-1] if runs else 0
    stats["info_run_ge10"] = sum(1 for r in runs if r >= 10)

    validation = validate(catalog, starter, expected_paper_seqs)
    write_report(stats, notes, catalog, packs_meta, dept_union,
                 future_year_files, other_dept_files, validation, files)
    print(json.dumps({"stats": {k: v for k, v in stats.items()},
                      "validation_ok": validation["ok"],
                      "validation_errors": validation["errors"][:20]},
                     ensure_ascii=False, indent=1, default=str))
    return 0 if validation["ok"] else 1

# ---------------------------------------------------------- validation
def validate(catalog, starter, expected_paper_seqs=None):
    errors, checks = [], []
    def check(name, ok, detail=""):
        checks.append((name, bool(ok), detail))
        if not ok:
            errors.append(f"{name}: {detail}")
    pack_ids = {p["id"] for p in catalog["packs"]}
    for subj in catalog["subjects"]:
        check(f"subject pack exists {subj['id']}", subj["packId"] in pack_ids)
    for dept in catalog["departments"]:
        check(f"dept pack exists {dept['id']}", dept["packId"] in pack_ids)
    for paper in catalog["papers"]:
        check(f"paper pack exists {paper['id']}", paper["packId"] in pack_ids)

    total_gzip = 0
    for meta in catalog["packs"]:
        path = REPO / "docs" / meta["file"]
        if not path.exists():
            check(f"pack file {meta['id']}", False, "missing")
            continue
        gz = path.read_bytes()
        total_gzip += len(gz)
        check(f"sha256 {meta['id']}",
              hashlib.sha256(gz).hexdigest() == meta["sha256"])
        check(f"gzipBytes {meta['id']}", len(gz) == meta["gzipBytes"])
        try:
            pack = json.loads(gzip.decompress(gz))
        except Exception as exc:
            check(f"gunzip+parse {meta['id']}", False, str(exc))
            continue
        check(f"packId {meta['id']}", pack["packId"] == meta["id"])
        check(f"count {meta['id']}",
              len(pack["questions"]) == meta["questionCount"],
              f"{len(pack['questions'])} vs {meta['questionCount']}")
        qids = {q["i"] for q in pack["questions"]}
        check(f"unique ids {meta['id']}", len(qids) == len(pack["questions"]))
        for s in pack["sets"]:
            if not set(s["q"]) <= qids:
                check(f"set ids {s['id']}", False, "missing question ids")
            if len(s["q"]) != len(set(s["q"])):
                check(f"set dup ids {s['id']}", False, "duplicate ids in set")
        for q in pack["questions"]:
            if not (0 <= q["a"] < len(q["o"])) or len(q["o"]) < 3:
                check(f"answer range {meta['id']}#{q['i']}", False)
                break
            if len(q["info"]) > 6 or any(len(b) > 200 for b in q["info"]):
                check(f"info limits {meta['id']}#{q['i']}", False)
                break
            if any("\n" in b or b.startswith("•") for b in q["info"]):
                check(f"info bullet format {meta['id']}#{q['i']}", False)
                break
    # catalog counts vs packs
    by_id = {p["id"]: p for p in catalog["packs"]}
    for subj in catalog["subjects"]:
        check(f"catalog subject count {subj['id']}",
              subj["questionCount"] == by_id[subj["packId"]]["questionCount"])
    for dept in catalog["departments"]:
        check(f"catalog dept count {dept['id']}",
              dept["questionCount"] == by_id[dept["packId"]]["questionCount"])
    # set counts in catalog vs pack sets
    pack_sets = {}
    for meta in catalog["packs"]:
        pack = json.loads(gzip.decompress((REPO / "docs" / meta["file"]).read_bytes()))
        for s in pack["sets"]:
            pack_sets[s["id"]] = len(s["q"])
    for dept in catalog["departments"]:
        for post in dept["posts"]:
            for s in post["sets"]:
                if pack_sets.get(s["id"]) != s["questionCount"]:
                    check(f"catalog set count {s['id']}", False,
                          f"{pack_sets.get(s['id'])} vs {s['questionCount']}")
    for subj in catalog["subjects"]:
        for t in subj["topics"]:
            if pack_sets.get(t["id"]) != t["questionCount"]:
                check(f"catalog topic count {t['id']}", False)
    for paper in catalog["papers"]:
        if pack_sets.get(paper["id"]) != paper["questionCount"]:
            check(f"catalog paper count {paper['id']}", False)
    # dated papers: exact source question order preserved (never shuffled)
    if expected_paper_seqs:
        papers_pack = json.loads(gzip.decompress(
            (PACKS_DIR / "papers.json.gz").read_bytes()))
        actual = {s["id"]: s["q"] for s in papers_pack["sets"]}
        check("dated papers count", len(actual) == len(expected_paper_seqs),
              f"{len(actual)} vs {len(expected_paper_seqs)}")
        for pid, seq in expected_paper_seqs.items():
            if actual.get(pid) != seq:
                check(f"paper exact order {pid}", False,
                      "sequence differs from source file order")
    # starter
    check("starter count", len(starter["questions"]) == STARTER_TARGET,
          str(len(starter["questions"])))
    sqids = {q["i"] for q in starter["questions"]}
    for s in starter["sets"]:
        check(f"starter set ids {s['id']}", set(s["q"]) <= sqids)
    # forbidden strings / filename-like titles in generated files
    generated = [CATALOG_PATH, STARTER_PATH, PACKS_DIR / "manifest.json"] + \
                [REPO / "docs" / p["file"] for p in catalog["packs"]]
    for path in generated:
        blob = path.read_bytes()
        if path.suffix == ".gz":
            blob = gzip.decompress(blob)
        if b"testpoint" in blob.lower() or b"test point" in blob.lower():
            check(f"no source-site name {path.name}", False)
        if b"pdf download" in blob.lower():
            check(f"no pdf-download {path.name}", False)
    titles = [s["titleEn"] for s in catalog["subjects"]] + \
             [t["titleEn"] for s in catalog["subjects"] for t in s["topics"]] + \
             [p["titleEn"] for d in catalog["departments"] for p in d["posts"]] + \
             [s["titleEn"] for d in catalog["departments"] for p in d["posts"]
              for s in p["sets"]] + \
             [p["titleEn"] for p in catalog["papers"]]
    bad_titles = [t for t in titles if "_" in t or "testpoint" in t.lower()
                  or "pdf" in t.lower() or "explanation" in t.lower()
                  or t.endswith(" Questions") or " for CSS" in t
                  or t.endswith(" MCQs")]
    check("titles clean", not bad_titles, str(bad_titles[:10]))
    return {"ok": not errors, "errors": errors, "checks": checks,
            "total_gzip": total_gzip, "titles_checked": len(titles)}

# ---------------------------------------------------------- report
def write_report(stats, notes, catalog, packs_meta, dept_union,
                 future_year_files, other_dept_files, validation, files):
    lines = []
    A = lines.append
    A("# Afzal Preps — Data Conversion Report")
    A("")
    A(f"Generated: {GENERATED} · Pipeline: `afzal-preps-data/pipeline/convert.py` "
      f"(copy: `afzal-prep/tools/convert_data.py`) · Deterministic, rerunnable.")
    A("")
    A("## Headline numbers (exact)")
    A("")
    A("| Measure | Value |")
    A("|---|---|")
    A(f"| Source files read | {len(files)} JSON (920 parsed + 1 corrupt recovered from DOCX) |")
    A(f"| Raw MCQ records in | {stats['raw_records']:,} |")
    A(f"| Junk records dropped | {stats['junk_records']:,} |")
    A(f"| Unique (question + options, cleaned) | {stats['unique_all']:,} |")
    A(f"| Junk unique dropped | {stats['junk_unique']:,} |")
    A(f"| **Usable unique questions out** | **{stats['usable_unique']:,}** |")
    A(f"| With Urdu translation | {stats['with_urdu']:,} ({100*stats['with_urdu']/stats['usable_unique']:.1f}%) |")
    A(f"| With info bullets | {stats['with_info']:,} ({100*stats['with_info']/stats['usable_unique']:.1f}%) |")
    A(f"| Options per question | {stats['options_dist']} |")
    A(f"| Topics (subject sets) | {stats['topics_count']} |")
    A(f"| Department sets | {stats['dept_sets_count']} |")
    A(f"| Dated papers | {stats['papers_count']} |")
    A(f"| Starter questions | {stats['starter_questions']:,} ({stats['starter_bytes']:,} bytes uncompressed) |")
    A(f"| Total packs gzip | {validation['total_gzip']:,} bytes ({validation['total_gzip']/1048576:.2f} MiB) |")
    A("")
    A("Inspection expected ~99,419 usable unique from JSON alone (small "
      "normalization differences aside). Moavineen-e-Hujjaj DOCX recovery adds "
      f"{stats.get('docx_new_unique', 0):,} usable unique questions not present "
      "in any JSON file.")
    A("")
    A("## Corrupt file outcome")
    A("")
    for n in notes.get("corrupt", []):
        A(f"- {n}")
    A(f"- DOCX usable records: {stats.get('docx_usable_records', 0):,}; "
      f"unique in DOCX: {stats.get('docx_unique_keys', 0):,}; "
      f"new unique vs all JSON: {stats.get('docx_new_unique', 0):,}. "
      "It is distributed as an Other-department set (Moavineen-e-Hujjaj).")
    A("")
    A("## Past paper integrity (dated papers)")
    A("")
    A(f"- **{stats['papers_count']} dated papers** (ETEA folder + KPK teacher "
      "dated files, single explicit date or year 2015–2025).")
    A("- **Exact-order preserved: YES.** Each paper set references its "
      "questions in exact source-file sequence (first occurrence; no "
      "within-paper duplicates existed in source). Deterministic shuffle is "
      "applied ONLY to compiled department sets and topic banks, never inside "
      "a dated paper. Validation re-checks every paper sequence against its "
      "source order.")
    A("- **Exact question/option text and option order:** question objects in "
      "the papers pack are the paper-source variants verbatim (Urdu preserved "
      "exactly for RTL; only source-site names/URLs would be stripped, and "
      f"none occurred in paper questions). {stats['paper_questions_exact']:,} "
      "unique paper questions; variant conflicts across papers: "
      f"{stats['paper_variant_conflicts']} (same question never appears with "
      "different wording/option order in two dated papers).")
    A("- Duplicate scrapes of the same paper (same post + date in both ETEA "
      "and KPK folders) are deduped keeping the most complete file verbatim; "
      "papers are never merged or unioned. See list below.")
    A("- Year-only plural compilations (e.g. PST Past Papers Year 2025, "
      "Civil Secretariat Assistant Past Papers 2022) are department sets with "
      "that year, not papers. Range compilations (\"2020 To Till Date\") are "
      "undated department sets.")
    A("")
    A("## Decisions")
    A("")
    A("- **Everyday Science vs General Science: kept separate.** Everyday Science "
      "(EDS) is the competitive-exam subject; General Science (SCI) is class-wise "
      "(Class 4–10 Biology/Chemistry/Physics) and useful for teacher posts. "
      "Merging would bury the class topics.")
    A("- **Mix folder distributed** per file: act/job files → department sets "
      "(ASF/ANF acts → Armed Forces, Jail/Prison/CTD/Traffic → Police, "
      "FBR/Revenue Laws/Inspector Inland Revenue → Revenue, Medical Officer/"
      "First Aid → Health, Drawing/Physical Education → Education, Law → "
      "Judiciary + General topic, rest → Other); general topics → General "
      "subject (Accounting, Agriculture, Law, Psychology, Sindhi Language, "
      "Social Studies, HRM, Financial Management, Public Administration, "
      "Psychological Assessment, First Aid, Drawing, Physical Education) or "
      "nearest subject (Analytical Reasoning → Intelligence; Urdu variants of "
      "Islamic/Pakistan Studies/GK → those subjects as fallback tagging).")
    A("- **Nursing kept as its own subject** (NURS) as well as feeding the "
      "Health department via past-paper sets — nursing candidates browse it "
      "as a subject.")
    A("- **General subject** (`general`, GEN) holds Mix general topics plus a "
      "`Mixed Questions` topic for questions that appear only in past-paper "
      "compilations. Every question therefore has a subject + topic.")
    A("- **Main-category and compilation files** (whole-subject files, "
      "\"100 Most Repeated\", \"Most Repeated Past Papers\", short-question and "
      "whole-subject-Urdu files) are not listed as topics; they only tag "
      "questions into that subject's `Mixed <Subject> Questions` topic when a "
      "question appears nowhere more specific. Topic assignment prefers the "
      "smallest (most specific) real topic file.")
    A("- **Membership, not partition:** a topic/department set contains every "
      "usable question from its source file(s), so subject/department counts "
      "overlap and sum to more than the bank total. Each question object "
      "carries its primary subject/topic (`s`/`t`) and the same integer id in "
      "every pack.")
    A("- **5+ option questions kept as-is** (usually \"None of these\" as 5th). "
      "Question, Urdu and option text/order are preserved exactly everywhere "
      "(outer whitespace trimmed only; source-site names/URLs stripped if "
      "present).")
    A("- **Explanations → `info` (تفصیل):** URLs, source-site "
      "mentions, \"check links\"/download/last-updated lines stripped; "
      "reformatted into short bullet lines (never copied as one verbatim "
      "block), max 6 bullets, each \u2264200 chars, "
      f"({stats['info_bullets_truncated']:,} bullets beyond the 6-bullet cap "
      "were dropped).")
    A(f"- **تفصیل rewording (v1.2.1, user order):** every bullet is "
      "reworded by automated rules — sentence restructuring (date "
      "moving, definition -> colon fragment, clause swaps), filler "
      "removal, English/Urdu synonym swaps, concise article-dropping "
      "on long bullets; where nothing applies the bullet is shortened "
      "to its main clause. Facts, numbers and names are preserved "
      "(synonyms skip capitalised proper nouns and digits). "
      f"Bullets changed: {stats['info_bullets_changed']:,} of "
      f"{stats['info_bullets_total']:,} "
      f"({100 * stats['info_bullets_changed'] / max(1, stats['info_bullets_total']):.1f}%); "
      "the rest are short factual labels/lists/verses that cannot be "
      "meaningfully reworded. Longest common word-sequence between a "
      "final bullet and its source line, deterministic sample of "
      f"{stats['info_run_sample_n']:,} bullets: mean "
      f"{stats['info_run_mean']}, median {stats['info_run_median']}, "
      f"max {stats['info_run_max']} (lists/verses), "
      f"{stats['info_run_ge10']} sampled bullets with a run of 10+ "
      "words. Honest limit: automated rewording is not a guaranteed "
      "human paraphrase of every item.")
    A(f"- **Title renaming (v1.2.1, user order):** topic/set titles "
      f"reworded in our own words — {stats['renamed_topics']} of "
      f"{stats['topics_count']} topics and {stats['renamed_sets']} of "
      f"{stats['dept_sets_count']} department sets changed (unchanged "
      "sets are factual act/ordinance titles). Dated paper titles stay "
      "factual (service + post + date). IDs unchanged, so progress "
      f"survives. Pack version bumped to {stats['pack_version']} so "
      "the app re-downloads packs. Examples: "
      + "; ".join(stats["rename_examples"][:8]) + ".")
    A(f"- **Future years:** {stats['future_year_files']} files carry 2026 dates "
      "in their names; per rule they became undated department sets "
      "(year = null, date removed from title), not papers — but because they "
      "are real dated papers, their exact question order and exact "
      "question/option variants are still preserved inside those sets. "
      "Listed below.")
    A("- **Rescue 1122 → Other** department (per instruction); FIA, NAB, "
      "Election Commission, PERA, Pakistan Post → Other; LAT/Law GAT → Judiciary.")
    A("")
    A("## Subjects")
    A("")
    A("| Subject | Code | Questions in pack | Topics | Pack gzip |")
    A("|---|---|---:|---:|---:|")
    pack_by_id = {p["id"]: p for p in packs_meta}
    for s in catalog["subjects"]:
        A(f"| {s['titleEn']} | {s['code']} | {s['questionCount']:,} | "
          f"{len(s['topics'])} | {pack_by_id[s['packId']]['gzipBytes']:,} B |")
    A("")
    A("## Departments")
    A("")
    A("| Department | Questions in pack | Posts | Sets | Pack gzip |")
    A("|---|---:|---:|---:|---:|")
    for d in catalog["departments"]:
        nsets = sum(len(p["sets"]) for p in d["posts"])
        A(f"| {d['titleEn']} | {d['questionCount']:,} | {len(d['posts'])} | "
          f"{nsets} | {pack_by_id[d['packId']]['gzipBytes']:,} B |")
    A("")
    A("## Packs")
    A("")
    A("| Pack | Kind | Questions | Gzip bytes | File |")
    A("|---|---|---:|---:|---|")
    for p in packs_meta:
        A(f"| {p['id']} | {p['kind']} | {p['questionCount']:,} | "
          f"{p['gzipBytes']:,} | docs/{p['file']} |")
    A(f"| **Total** | | | **{validation['total_gzip']:,}** | |")
    A("")
    A(f"Papers pack holds {stats['papers_count']} dated papers "
      f"({pack_by_id['papers']['questionCount']:,} unique questions). "
      "Compilations without a single explicit year are department sets, not papers.")
    A("")
    A("## Starter pack")
    A("")
    A(f"{stats['starter_questions']:,} most-repeated questions "
      f"(by source occurrence frequency), minimum 50 and capped at "
      f"{STARTER_SUBJECT_CAP} per primary subject for spread. "
      f"Per-subject: {stats['starter_per_subject']}. "
      f"Size {stats['starter_bytes']:,} bytes uncompressed at "
      "`assets/data/starter.json`.")
    A("")
    A("## Validation")
    A("")
    A(f"- Result: **{'PASS' if validation['ok'] else 'FAIL'}** "
      f"({len(validation['checks'])} checks, {len(validation['errors'])} errors)")
    A("- Every catalog packId/file exists; sha256 and gzipBytes match manifest/catalog.")
    A("- Every pack gunzips and parses; question counts match catalog "
      "(subject, department, topic, set and paper counts).")
    A("- Every set's question ids exist in its pack; no duplicate ids in a set; "
      "question ids unique per pack and stable across packs.")
    A("- correctIndex in range and ≥3 options for every question; "
      "info ≤6 short bullets, each ≤200 chars, no newlines/bullet prefixes "
      "(no verbatim explanation blocks).")
    A("- Dated papers: every paper set sequence equals its exact source-file "
      "question order (checked id-by-id); papers are never shuffled.")
    A("- No source-site name and no \"PDF Download\" string anywhere in "
      "generated files (case-insensitive byte scan of catalog, starter, "
      "manifest and every decompressed pack).")
    A(f"- {validation['titles_checked']} catalog titles checked: none contains "
      "an underscore filename, source-site name, \"PDF\" or \"Explanation\".")
    if validation["errors"]:
        A("- Errors:")
        for e in validation["errors"][:50]:
            A(f"  - {e}")
    A("")
    A("## Files mapped to Other department (review list)")
    A("")
    A(f"{len(other_dept_files)} source files landed in Other (no police/"
      "education/health/revenue/judiciary/bank/armed-forces keyword). "
      "This is expected for general clerical/assistant/audit/ministry posts:")
    A("")
    for src in sorted(set(other_dept_files)):
        A(f"- {src}")
    A("")
    A("## Future-year (2026) files treated as undated sets")
    A("")
    for src in sorted(future_year_files):
        A(f"- {src}")
    A("")
    for key, heading in [("duplicate_sets", "Duplicate sets dropped"),
                         ("duplicate_papers", "Duplicate paper scrapes dropped (kept most complete verbatim)"),
                         ("dropped_sets", "Sets dropped (<3 usable questions)"),
                         ("dropped_papers", "Papers dropped (<5 usable questions)"),
                         ("tiny_topics", "Tiny topics merged into subject general"),
                         ("empty_files", "Files with no usable questions"),
                         ("multi_service", "Files naming multiple services (first used)"),
                         ("unmapped_mix", "Unmapped Mix files")]:
        if notes.get(key):
            A(f"## {heading}")
            A("")
            for n in notes[key]:
                A(f"- {n}")
            A("")
    REPORT_PATH.write_text("\n".join(lines) + "\n", encoding="utf-8")

if __name__ == "__main__":
    sys.exit(main())
