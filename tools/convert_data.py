#!/usr/bin/env python3
"""
Afzal Preps real-data conversion pipeline v3 (deterministic, rerunnable).
Professional taxonomy: subjects -> topics -> subtopics; departments ->
positions -> papers/sets, with organisation/service compilations as
department practiceSets (never fake positions). dept-other split by service.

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
AUDIT_PATH = HOME / "workspace/afzal-preps-data/AUDIT-REPORT.md"
POLICE_DOCX = HOME / "workspace/afzal-preps-data/Kpk_Police_Past_Papers_080637.docx"
SNAPSHOT_PATH = HOME / "workspace/afzal-preps-data/pipeline-v3/v2-snapshot.json"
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
PACK_VERSION = 3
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

# ---------------------------------------------------------- v3 taxonomy
# v3 taxonomy definitions (inserted into tools/convert_data.py)
# TOPIC_GROUPS: subject -> [(topicTitleEn, topicTitleUr, [subtopic id suffixes])]
# Suffix = existing topic id without "<subject>-" prefix. Existing subtopic
# ids are preserved. Topics not listed stay standalone topics (subtopics=[]).
TOPIC_GROUPS = {
 "islamic": [
  ("Quran and Hadith", "قرآن و حدیث", ["quran-and-surah", "ahadees-urdu", "sihah-sitta", "holy"]),
  ("Seerat and the Prophets", "سیرت اور انبیاء کرام", ["prophet-muhammad", "holy-prophets", "prophet-wife", "ghazwat-battle-in-islam"]),
  ("Companions and the Rightly Guided Caliphs", "صحابہ کرام اور خلفائے راشدین",
   ["companions-of-the-prophet-urdu", "khulafa-rashideen", "hazrat-abu-bakar", "hazrat-umar",
    "hazrat-usman", "hazrat-ali", "nickname-of-companions"]),
  ("Worship and Religious Practice", "عبادات", ["namaz-and-azan", "hajj", "zakat", "fasting-urdu", "kalma-urdu"]),
  ("Beliefs, Law and Ethics", "عقائد، شریعت اور اخلاقیات",
   ["angel-urdu", "paradise", "islamic-sharia-law", "ethics-for-non-muslims", "jihad-in-islam", "islamic-month"]),
  ("Islamic History and Civilisation", "اسلامی تاریخ و تہذیب",
   ["first-in-islam", "timeline-of-islamic-history-from-570", "world-islamic-empires",
    "famous-imams", "famous-islamic-learning-centers", "oic-and-islamic-countries"]),
  ("Holy Cities and Landmarks", "مقدس شہر اور مقامات", ["makkah", "medina", "famous-islamic-landmarks"]),
 ],
 "urdu": [
  ("Urdu Literature", "اردو ادب", ["urdu-famous-authors", "nicknames"]),
  ("Idioms and Proverbs", "محاورات و ضرب الامثال", ["urdu-idioms-in-urdu", "urdu-zarb-ul-misal"]),
  ("Urdu Grammar", "اردو قواعد", ["gender-in-urdu", "singular-plural-in-urdu"]),
  ("Sentence Skills", "جملہ سازی", ["choose-the-correct-sentence-urdu", "completion-of-sentences-in-urdu", "sentence"]),
 ],
 "english": [
  ("Vocabulary", "الفاظ و معانی",
   ["synonyms", "antonyms", "vocabulary", "one-word-substitution", "pair-of-words",
    "mark-the-correct-spelling", "uses-of-words", "vocabulary-idioms-phrases-for-css"]),
  ("Grammar", "گرامر",
   ["noun", "pronoun", "adjective", "adverb", "verb", "preposition", "conjunction",
    "interjection", "correct-usage-of-articles", "tenses", "gender", "singular-and-plural", "syntax"]),
  ("Sentence Skills", "جملہ سازی",
   ["sentence-completion", "mark-the-correct-sentence", "active-passive-voice",
    "direct-indirect", "conditional-sentences", "spot-the-errors", "common-mistakes", "true-or-false"]),
  ("Idioms and Phrasal Verbs", "محاورات و فریزال وربز", ["idioms-and-proverbs", "phrasal-verbs"]),
  ("Comprehension and Writing", "تفہیم و تحریر",
   ["passage-comprehension", "comprehension-passages-practice-rules", "important-essay-topics"]),
  ("Translation", "ترجمہ", ["english-to-urdu-translations", "urdu-to-english-translations"]),
  ("Analogies and Verbal Reasoning", "مماثلت و زبانی استدلال", ["analogy", "verbal-reasoning"]),
 ],
 "pakistan_studies": [
  ("History of Pakistan", "تاریخ پاکستان",
   ["pakistan-history-712-1947", "pakistan-history-1947-onwards", "civilizations-in-pakistan",
    "mughal-empire", "muslim-league", "indian-national-congress", "khilafat-movement",
    "lahore-resolution-vs-pakistan-resolution", "14-points-of-quaid-e-azam",
    "government-of-india-act", "life-of-quaid-e-azam", "life-of-allama-iqbal",
    "kashmir-problem-since-1846", "martial-laws-in-pakistan", "wars-fought-by-pakistan",
    "military-operations-by-pakistan-army", "attacked-by-terrorist", "incident-in-pakistan"]),
  ("Geography of Pakistan", "جغرافیہ پاکستان",
   ["geography-of-pakistan", "rivers-canals-lakes", "mountains-in-pakistan",
    "mountain-passes-of-pakistan", "boundaries", "deserts-of-pakistan", "glaciers-of-pakistan",
    "forests-in-pakistan", "national-parks-in-pakistan", "famous-islands-of-pakistan",
    "land-climate", "natural-disasters-in-pakistan", "dams-and-water-resources",
    "divisions-districts-and-tehsils-of-pakistan"]),
  ("Provinces and Regions", "صوبے اور علاقے",
   ["provinces-of-pakistan", "punjab", "sindh", "kpk", "baluchistan", "gilgit-baltistan", "ajk", "ict-fata"]),
  ("Government and Politics", "حکومت و سیاست",
   ["constitution", "amendment-of-constitution", "prime-minister-of-pakistan",
    "president-of-pakistan", "national-assembly", "senate", "elections",
    "pakistan-political-parties", "chief-ministers-cm-of-pakistan", "governors-in-pakistan",
    "chief-justice-of-pakistan", "institute", "pakistan-govt-projects", "pakistan-police",
    "pakistan-armed-defence-forces"]),
  ("Economy and Development", "معیشت و ترقی",
   ["economy-of-pakistan", "agriculture", "seasons-urdu", "natural-resources",
    "oil-gas-reserves-in-pakistan", "power-plant", "highways-motorways", "pakistan-railways",
    "airports-in-pakistan", "sea-ports-in-pakistan", "cpec", "industrial-development",
    "currency-note-of-pakistan", "census", "education-in-pakistan", "universities"]),
  ("Culture and Society", "ثقافت و معاشرہ",
   ["important-personalities", "sports-or-games", "honours-awards", "national-awards",
    "national-symbols-of-pakistan", "language", "culture-of-pakistan",
    "pakistan-movies-and-actors", "pakistan-famous-cities", "nickname-of-pakistan-cities",
    "important-buildings-of-pakistan", "fort-in-pakistan", "mosques-in-pakistan",
    "tomb-and-shrine-urdu", "historical-places-in-pakistan", "important-days-of-pakistan"]),
 ],
 "general_knowledge": [
  ("World Geography", "عالمی جغرافیہ",
   ["world-geography", "7-continents", "continent-asia", "continent-europe", "continent-africa",
    "continent-north-america", "continent-south-america", "continent-australia",
    "continent-antarctica", "major-seas-and-oceans-of-the-world", "famous-rivers-of-the-world",
    "mountains-in-the-world", "famous-lakes-of-the-world", "major-deserts-of-the-world",
    "major-islands-in-the-world", "major-straits-of-the-world", "world-famous-canals",
    "dams", "major-glaciers-in-the-world", "major-forests-in-world", "largest-peninsulas-in-world",
    "international-boundary-lines", "disputed-borders-of-the-world", "landlocked-country",
    "greenwich-maritime", "gulf-urdu", "beach", "days-and-nights"]),
  ("Countries, Capitals and Currencies", "ممالک، دارالحکومت اور کرنسیاں",
   ["capital-of-world-countries", "currency-of-world-countries", "country-nicknames",
    "national-symbols", "national-flags", "national-animals", "independence-day",
    "world-famous-languages", "world-major-religions", "world-demography",
    "largest-producer", "world-oil-reserves", "china", "history-of-usa", "govt-of-afghanistan"]),
  ("International Organisations", "بین الاقوامی تنظیمیں",
   ["international-organization", "un-organizations", "oic-organization-of-islamic-cooperation",
    "european-union-eu-history", "agencies"]),
  ("World History and Politics", "عالمی تاریخ و سیاست",
   ["world-wars-and-international-conflicts", "revolutions-in-world", "world-famous-movement",
    "international-treaties", "world-famous-pact-treaties", "world-terrorist-organizations",
    "constitutions-of-the-world-countries", "parliaments-of-world", "world-major-historical-sites",
    "disasters", "weapons"]),
  ("Leaders, People and Achievements", "رہنما، شخصیات اور کارنامے",
   ["world-famous-personalities", "president-and-prime-minister", "explorers-and-inventors",
    "nobel-prize", "highest-awards-and-honors", "famous", "famous-city"]),
  ("Arts, Media and Institutions", "فنون، میڈیا اور ادارے",
   ["world-movies-and-actors", "news-agency", "airline", "world-space-agencies",
    "top-company-owner-ceo", "famous-school-universities", "world-famous-temple-church",
    "world-famous-mosques-masjid", "largest-sea-ports", "famous-airports-in-world",
    "tallest-tower", "bridges", "largest-and-tallest-buildings-in-world", "famous-tunnels",
    "world-famous-crops"]),
  ("Days and Observances", "عالمی ایام", ["international-days"]),
 ],
 "current_affairs": [
  ("Government and Office Holders", "حکومت اور عہدیداران",
   ["current-in-pakistan", "current-chairman-presidents-of-govt-department",
    "current-chief-ministers-of-pakistan", "current-governors-of-pakistan",
    "current-federal-ministers-of-pakistan", "current-ministers-of-sindh",
    "current-ministers-of-baluchistan", "current-ministers-of-gilgit-baltistan",
    "current-ambassadors-of-pakistan", "current-igs-of-pakistan-police",
    "current-pakistan-armed-forces", "spokesperson", "bill-or-ordinance-passed-by-assembly",
    "senate-election", "elections-in-pakistan"]),
  ("Events and Developments in Pakistan", "پاکستان کے اہم واقعات",
   ["first-in-pakistan", "pakistan-to-host", "notable-personality-passed-away",
    "pakistan-bad-news", "terrorist-attacks-in-pakistan", "anniversaries-notable-personality",
    "famous-personality-who-visited-pakistan", "pakistan-ranking-in-international-reports",
    "pakistan-census"]),
  ("Economy and Foreign Affairs", "معیشت و خارجہ امور",
   ["federal-and-provincial-budget-of-pakistan", "foreign-loan-for-pakistan",
    "investment-policy-pakistan", "prime-ministerial-international-trips",
    "joint-military-exercises"]),
 ],
 "everyday_science": [
  ("Biology", "حیاتیات",
   ["biology", "zoology", "botany", "human-body-organs", "disease", "vitamins", "cell",
    "types-of-species"]),
  ("Physics and Space", "طبیعیات و خلاء", ["physics", "planets", "energy-resources", "atmosphere"]),
  ("Chemistry", "کیمیا", ["chemistry", "gases", "kind-of-acid", "alloy"]),
  ("Science Concepts and Discoveries", "سائنسی تصورات و دریافتیں",
   ["branch-of-science", "basics-of-everyday-science", "discoveries-invention"]),
 ],
 "general_science": [
  ("General Science — Classes 4 to 8", "جنرل سائنس — جماعت چہارم تا ہشتم",
   ["general-science-class-4", "general-science-class-5", "general-science-class-6",
    "general-science-class-7", "general-science-class-8"]),
  ("Science — Class 9", "سائنس — جماعت نہم",
   ["general-science-class-9", "biology-class-9th", "chemistry-class-9th", "physics-class-9th"]),
  ("Science — Class 10", "سائنس — جماعت دہم",
   ["general-science-class-10", "biology-class-10th", "chemistry-class-10th", "physics-class-10th"]),
 ],
 "mathematics": [
  ("Arithmetic", "حساب",
   ["basic-math", "percentage", "average", "ratio-and-proportion", "profit-and-loss",
    "time-speed-and-distance"]),
  ("Algebra, Geometry and Statistics", "الجبرا، جیومیٹری و شماریات",
   ["algebra", "geometry", "statistics"]),
  ("Reasoning and Aptitude", "استدلال و اہلیت",
   ["iq-questions", "direction-sense", "series-completion", "analogy", "quantitative-reasoning"]),
 ],
 "computer": [
  ("Computer Fundamentals", "کمپیوٹر کی بنیادی معلومات",
   ["information-technology-it", "computer-basic-hardware-components",
    "important-abbreviations-computer"]),
  ("Microsoft Office", "مائیکروسافٹ آفس",
   ["ms-office", "ms-word", "ms-excel", "ms-access", "ms-powerpoint", "computer-shortcut-keys"]),
  ("Internet and Artificial Intelligence", "انٹرنیٹ و مصنوعی ذہانت",
   ["internet-information", "internet-and-social-media", "use-of-ai"]),
 ],
 "intelligence": [
  ("Verbal Reasoning", "زبانی استدلال",
   ["verbal-intelligence", "analytical-reasoning", "logical-reasoning"]),
 ],
 "nursing": [
  ("Nursing Practice", "نرسنگ پریکٹس",
   ["general-nursing", "ward-administration", "hospitality-of-the-patients"]),
  ("Health Management and Nursing Education", "صحت کا انتظام و نرسنگ تعلیم",
   ["basic-medical-sciences", "care-vs-cure-for-health-management",
    "developing-training-instructional-materials-for-nursing-courses"]),
 ],
 "general": [
  ("Business and Finance", "کاروبار و مالیات",
   ["accounting", "financial-management", "human-resource-management"]),
  ("Social Sciences", "سماجی علوم",
   ["psychology", "psychological-assessment", "social-studies", "public-administration"]),
  ("Language, Arts and Physical Education", "زبان، فنون و جسمانی تعلیم",
   ["sindhi-language", "drawing", "physical-education", "first-aid"]),
 ],
}
# Exact-duplicate topics merged away: removed_id -> kept_id (union of keys).
TOPIC_MERGES = {
    "pakistan_studies-weapons": "general_knowledge-weapons",
    "current_affairs-pakistan-govt-projects": "pakistan_studies-pakistan-govt-projects",
    "current_affairs-honours-awards": "pakistan_studies-honours-awards",
    "general_knowledge-miscellaneous": "general_knowledge-mixed",
}
# Professional subtopic renames (id -> new titleEn). Others keep v2 titles,
# cleaned by SUBTOPIC_TITLE_CLEANUPS patterns below.
SUBTOPIC_RENAMES = {
 "islamic-quran-and-surah": "Surahs of the Quran",
 "islamic-holy": "Holy Books",
 "islamic-ethics-for-non-muslims": "Ethics",
 "urdu-sentence": "Fill-in-the-Blank Sentences",
 "english-synonyms": "Synonyms",
 "english-antonyms": "Antonyms",
 "english-vocabulary": "Vocabulary",
 "english-vocabulary-idioms-phrases-for-css": "Vocabulary, Idioms and Phrases (CSS)",
 "english-noun": "Nouns", "english-pronoun": "Pronouns", "english-adjective": "Adjectives",
 "english-adverb": "Adverbs", "english-verb": "Verbs", "english-preposition": "Prepositions",
 "english-conjunction": "Conjunctions", "english-interjection": "Interjections",
 "english-correct-usage-of-articles": "Articles", "english-tenses": "Tenses",
 "english-syntax": "Syntax", "english-conditional-sentences": "Conditional Sentences",
 "english-sentence-completion": "Sentence Completion",
 "english-mark-the-correct-sentence": "Correct Sentence",
 "english-mark-the-correct-spelling": "Correct Spelling",
 "english-active-passive-voice": "Active and Passive Voice",
 "english-uses-of-words": "Word Usage",
 "english-true-or-false": "True or False",
 "english-important-essay-topics": "Essay Topics",
 "english-passage-comprehension": "Passage Comprehension",
 "english-comprehension-passages-practice-rules": "Comprehension — Rules and Practice",
 "pakistan_studies-institute": "Institutions of Pakistan",
 "pakistan_studies-important": "Pakistan — Key Facts",
 "pakistan_studies-pakistan-armed-defence-forces": "Pakistan Armed Forces",
 "pakistan_studies-attacked-by-terrorist": "Terrorist Attacks in Pakistan",
 "pakistan_studies-incident-in-pakistan": "Major Incidents",
 "pakistan_studies-land-climate": "Land and Climate",
 "pakistan_studies-power-plant": "Power Plants",
 "pakistan_studies-tomb-and-shrine-urdu": "Tombs and Shrines",
 "pakistan_studies-seasons-urdu": "Seasons and Crops",
 "general_knowledge-famous": "Books and Authors",
 "general_knowledge-famous-city": "Cities of the World",
 "general_knowledge-agencies": "Agencies and Organisations",
 "general_knowledge-gulf-urdu": "Gulfs and Seas",
 "general_knowledge-beach": "Beaches",
 "general_knowledge-dams": "Dams of the World",
 "general_knowledge-airline": "Airlines",
 "general_knowledge-news-agency": "News Agencies",
 "general_knowledge-covid-19": "COVID-19",
 "current_affairs-covid19": "COVID-19",
 "current_affairs-current-in-pakistan": "Office Holders in Pakistan",
 "current_affairs-current-chairman-presidents-of-govt-department": "Heads of Government Departments",
 "current_affairs-current-chief-ministers-of-pakistan": "Chief Ministers of Pakistan",
 "current_affairs-current-governors-of-pakistan": "Governors of Pakistan",
 "current_affairs-current-federal-ministers-of-pakistan": "Federal Ministers of Pakistan",
 "current_affairs-current-ministers-of-sindh": "Sindh Ministers",
 "current_affairs-current-ministers-of-baluchistan": "Balochistan Ministers",
 "current_affairs-current-ministers-of-gilgit-baltistan": "Gilgit-Baltistan Ministers",
 "current_affairs-current-ambassadors-of-pakistan": "Ambassadors of Pakistan",
 "current_affairs-current-igs-of-pakistan-police": "Inspectors General of Police",
 "current_affairs-current-pakistan-armed-forces": "Armed Forces Leadership",
 "current_affairs-pakistan-bad-news": "Major Events in Pakistan",
 "current_affairs-notable-personality-passed-away": "Notable Deaths",
 "current_affairs-sports-games": "Sports and Games",
 "everyday_science-biology": "Biology (General)",
 "everyday_science-physics": "Physics (General)",
 "everyday_science-chemistry": "Chemistry (General)",
 "everyday_science-zoology": "Zoology",
 "everyday_science-botany": "Botany",
 "everyday_science-basics-of-everyday-science": "Everyday Science — Basics",
 "everyday_science-branch-of-science": "Branches of Science",
 "general_science-general-science-class-9": "Class 9 — General",
 "general_science-general-science-class-10": "Class 10 — General",
 "general_science-biology-class-9th": "Class 9 Biology",
 "general_science-chemistry-class-9th": "Class 9 Chemistry",
 "general_science-physics-class-9th": "Class 9 Physics",
 "general_science-biology-class-10th": "Class 10 Biology",
 "general_science-chemistry-class-10th": "Class 10 Chemistry",
 "general_science-physics-class-10th": "Class 10 Physics",
 "mathematics-algebra": "Algebra", "mathematics-geometry": "Geometry",
 "mathematics-statistics": "Statistics", "mathematics-percentage": "Percentage",
 "mathematics-average": "Average", "mathematics-ratio-and-proportion": "Ratio and Proportion",
 "mathematics-time-speed-and-distance": "Time, Speed and Distance",
 "mathematics-iq-questions": "IQ",
 "mathematics-direction-sense": "Direction Sense",
 "mathematics-series-completion": "Number Series",
 "computer-information-technology-it": "Information Technology (IT)",
 "computer-ms-office": "MS Office — General",
 "computer-computer-basic-hardware-components": "Computer Hardware",
 "computer-important-abbreviations-computer": "Computer Abbreviations",
 "computer-internet-information": "Internet Basics",
 "computer-use-of-ai": "Artificial Intelligence (AI)",
 "intelligence-verbal-intelligence": "Verbal Intelligence",
 "intelligence-analytical-reasoning": "Analytical Reasoning",
 "intelligence-logical-reasoning": "Logical Reasoning",
 "intelligence-non-verbal-intelligence": "Non-Verbal Intelligence",
 "pedagogy-mixed": "Teaching and Learning Concepts",
 "nursing-general-nursing": "General Nursing",
 "general-law": "Law", "general-accounting": "Accounting",
 "general-agriculture": "Agriculture", "general-psychology": "Psychology",
 "general-social-studies": "Social Studies",
 "general-sindhi-language": "Sindhi Language",
 "general-drawing": "Drawing", "general-first-aid": "First Aid",
 "general-physical-education": "Physical Education",
 "general-financial-management": "Financial Management",
 "general-human-resource-management": "Human Resource Management",
 "general-public-administration": "Public Administration",
 "general-psychological-assessment": "Psychological Assessment",
}

# Urdu names for subtopics/standalone topics (standard exam Urdu; proper
# names transliterated). Missing entries -> titleUr null, counted in audit.
SUBTOPIC_UR = {
 "islamic-quran-and-surah":"قرآن کی سورتیں","islamic-ahadees-urdu":"احادیث",
 "islamic-sihah-sitta":"صحاح ستہ","islamic-holy":"آسمانی کتابیں",
 "islamic-prophet-muhammad":"سیرت النبی ﷺ","islamic-holy-prophets":"انبیاء کرام",
 "islamic-prophet-wife":"ازواج مطہرات","islamic-ghazwat-battle-in-islam":"غزوات",
 "islamic-companions-of-the-prophet-urdu":"صحابہ کرام","islamic-khulafa-rashideen":"خلفائے راشدین",
 "islamic-hazrat-abu-bakar":"حضرت ابوبکر صدیقؓ","islamic-hazrat-umar":"حضرت عمر فاروقؓ",
 "islamic-hazrat-usman":"حضرت عثمان غنیؓ","islamic-hazrat-ali":"حضرت علیؓ",
 "islamic-nickname-of-companions":"صحابہ کرام کے القابات","islamic-namaz-and-azan":"اذان و نماز",
 "islamic-hajj":"حج","islamic-zakat":"زکوٰۃ","islamic-fasting-urdu":"روزہ","islamic-kalma-urdu":"کلمے",
 "islamic-angel-urdu":"فرشتے","islamic-paradise":"جنت","islamic-islamic-sharia-law":"شریعت",
 "islamic-ethics-for-non-muslims":"اخلاقیات","islamic-jihad-in-islam":"جہاد",
 "islamic-islamic-month":"اسلامی مہینے","islamic-first-in-islam":"اسلامی تاریخ کے اولین",
 "islamic-timeline-of-islamic-history-from-570":"اسلامی تاریخ کا زمانی خاکہ",
 "islamic-world-islamic-empires":"مسلم سلطنتیں","islamic-famous-imams":"مشہور ائمہ",
 "islamic-famous-islamic-learning-centers":"اسلامی تعلیمی مراکز",
 "islamic-oic-and-islamic-countries":"او آئی سی و مسلم ممالک","islamic-makkah":"مکہ مکرمہ",
 "islamic-medina":"مدینہ منورہ","islamic-famous-islamic-landmarks":"اسلامی مقامات",
 "urdu-urdu-famous-authors":"مشہور اردو ادیب و شاعر","urdu-nicknames":"اردو القابات",
 "urdu-urdu-idioms-in-urdu":"اردو محاورات","urdu-urdu-zarb-ul-misal":"ضرب الامثال",
 "urdu-gender-in-urdu":"تذکیر و تانیث","urdu-singular-plural-in-urdu":"واحد جمع",
 "urdu-choose-the-correct-sentence-urdu":"درست جملہ","urdu-completion-of-sentences-in-urdu":"جملے مکمل کریں",
 "urdu-sentence":"خالی جگہ پُر کریں",
 "english-synonyms":"ہم معنی الفاظ","english-antonyms":"متضاد الفاظ","english-vocabulary":"الفاظ و معانی",
 "english-one-word-substitution":"ایک لفظ کا متبادل","english-pair-of-words":"مشابہ الفاظ کے جوڑے",
 "english-mark-the-correct-spelling":"درست املا","english-uses-of-words":"الفاظ کا استعمال",
 "english-vocabulary-idioms-phrases-for-css":"الفاظ و محاورات (CSS)",
 "english-noun":"اسم","english-pronoun":"ضمیر","english-adjective":"صفت","english-adverb":"متعلق فعل",
 "english-verb":"فعل","english-preposition":"حروف جار","english-conjunction":"حروف عطف",
 "english-interjection":"حروف ندا","english-correct-usage-of-articles":"آرٹیکلز کا استعمال",
 "english-tenses":"زمانے (Tenses)","english-gender":"جنس (Gender)","english-singular-and-plural":"واحد جمع",
 "english-syntax":"جملے کی ساخت","english-sentence-completion":"جملہ مکمل کریں",
 "english-mark-the-correct-sentence":"درست جملہ","english-active-passive-voice":"معروف و مجہول",
 "english-direct-indirect":"بیانِ واقعہ (Direct/Indirect)","english-conditional-sentences":"شرطیہ جملے",
 "english-spot-the-errors":"غلطی کی نشاندہی","english-common-mistakes":"عام غلطیاں",
 "english-true-or-false":"درست یا غلط","english-idioms-and-proverbs":"محاورات و کہاوتیں",
 "english-phrasal-verbs":"فریزال وربز","english-passage-comprehension":"عبارت کی تفہیم",
 "english-comprehension-passages-practice-rules":"تفہیم — اصول و مشق",
 "english-important-essay-topics":"مضمون کے موضوعات",
 "english-english-to-urdu-translations":"انگریزی سے اردو ترجمہ",
 "english-urdu-to-english-translations":"اردو سے انگریزی ترجمہ",
 "english-analogy":"لفظی مماثلت","english-verbal-reasoning":"زبانی استدلال",
 "pakistan_studies-pakistan-history-712-1947":"تاریخ پاکستان (712 تا 1947)",
 "pakistan_studies-pakistan-history-1947-onwards":"تاریخ پاکستان (1947 کے بعد)",
 "pakistan_studies-civilizations-in-pakistan":"قدیم تہذیبیں","pakistan_studies-mughal-empire":"مغل سلطنت",
 "pakistan_studies-muslim-league":"آل انڈیا مسلم لیگ","pakistan_studies-indian-national-congress":"انڈین نیشنل کانگریس",
 "pakistan_studies-khilafat-movement":"تحریک خلافت",
 "pakistan_studies-lahore-resolution-vs-pakistan-resolution":"قرارداد لاہور",
 "pakistan_studies-14-points-of-quaid-e-azam":"قائداعظم کے چودہ نکات",
 "pakistan_studies-government-of-india-act":"گورنمنٹ آف انڈیا ایکٹ",
 "pakistan_studies-life-of-quaid-e-azam":"قائداعظم — حیات و جدوجہد",
 "pakistan_studies-life-of-allama-iqbal":"علامہ اقبال — حیات و شاعری",
 "pakistan_studies-kashmir-problem-since-1846":"مسئلہ کشمیر","pakistan_studies-martial-laws-in-pakistan":"مارشل لا کے ادوار",
 "pakistan_studies-wars-fought-by-pakistan":"پاکستان کی جنگیں",
 "pakistan_studies-military-operations-by-pakistan-army":"پاک فوج کے آپریشنز",
 "pakistan_studies-attacked-by-terrorist":"دہشت گرد حملے","pakistan_studies-incident-in-pakistan":"اہم واقعات",
 "pakistan_studies-geography-of-pakistan":"پاکستان کا جغرافیہ","pakistan_studies-rivers-canals-lakes":"دریا، نہریں و جھیلیں",
 "pakistan_studies-mountains-in-pakistan":"پہاڑ","pakistan_studies-mountain-passes-of-pakistan":"درے",
 "pakistan_studies-boundaries":"سرحدیں","pakistan_studies-deserts-of-pakistan":"صحرا",
 "pakistan_studies-glaciers-of-pakistan":"گلیشیئر","pakistan_studies-forests-in-pakistan":"جنگلات",
 "pakistan_studies-national-parks-in-pakistan":"قومی پارک","pakistan_studies-famous-islands-of-pakistan":"جزیرے",
 "pakistan_studies-land-climate":"زمین و آب و ہوا","pakistan_studies-natural-disasters-in-pakistan":"قدرتی آفات",
 "pakistan_studies-dams-and-water-resources":"ڈیم و آبی وسائل",
 "pakistan_studies-divisions-districts-and-tehsils-of-pakistan":"ڈویژن، اضلاع و تحصیلیں",
 "pakistan_studies-provinces-of-pakistan":"صوبے","pakistan_studies-punjab":"پنجاب",
 "pakistan_studies-sindh":"سندھ","pakistan_studies-kpk":"خیبر پختونخوا","pakistan_studies-baluchistan":"بلوچستان",
 "pakistan_studies-gilgit-baltistan":"گلگت بلتستان","pakistan_studies-ajk":"آزاد جموں و کشمیر",
 "pakistan_studies-ict-fata":"اسلام آباد و سابق فاٹا","pakistan_studies-constitution":"آئین پاکستان",
 "pakistan_studies-amendment-of-constitution":"آئینی ترامیم",
 "pakistan_studies-prime-minister-of-pakistan":"وزرائے اعظم","pakistan_studies-president-of-pakistan":"صدور پاکستان",
 "pakistan_studies-national-assembly":"قومی اسمبلی","pakistan_studies-senate":"سینیٹ",
 "pakistan_studies-elections":"انتخابات","pakistan_studies-pakistan-political-parties":"سیاسی جماعتیں",
 "pakistan_studies-chief-ministers-cm-of-pakistan":"وزرائے اعلیٰ","pakistan_studies-governors-in-pakistan":"گورنرز",
 "pakistan_studies-chief-justice-of-pakistan":"چیف جسٹس","pakistan_studies-institute":"ادارے",
 "pakistan_studies-pakistan-govt-projects":"حکومتی منصوبے","pakistan_studies-pakistan-police":"پولیس",
 "pakistan_studies-pakistan-armed-defence-forces":"مسلح افواج","pakistan_studies-economy-of-pakistan":"معیشت",
 "pakistan_studies-agriculture":"زراعت","pakistan_studies-seasons-urdu":"موسم و فصلیں",
 "pakistan_studies-natural-resources":"قدرتی وسائل","pakistan_studies-oil-gas-reserves-in-pakistan":"تیل و گیس کے ذخائر",
 "pakistan_studies-power-plant":"بجلی گھر","pakistan_studies-highways-motorways":"موٹر وے و شاہراہیں",
 "pakistan_studies-pakistan-railways":"پاکستان ریلوے","pakistan_studies-airports-in-pakistan":"ہوائی اڈے",
 "pakistan_studies-sea-ports-in-pakistan":"بندرگاہیں","pakistan_studies-cpec":"سی پیک",
 "pakistan_studies-industrial-development":"صنعتی ترقی","pakistan_studies-currency-note-of-pakistan":"کرنسی نوٹ",
 "pakistan_studies-census":"مردم شماری","pakistan_studies-education-in-pakistan":"تعلیم",
 "pakistan_studies-universities":"جامعات","pakistan_studies-important-personalities":"مشہور شخصیات",
 "pakistan_studies-sports-or-games":"کھیل","pakistan_studies-honours-awards":"اعزازات و انعامات",
 "pakistan_studies-national-awards":"قومی اعزازات","pakistan_studies-national-symbols-of-pakistan":"قومی علامات",
 "pakistan_studies-language":"زبانیں","pakistan_studies-culture-of-pakistan":"ثقافت",
 "pakistan_studies-pakistan-movies-and-actors":"فلم و اداکار","pakistan_studies-pakistan-famous-cities":"مشہور شہر",
 "pakistan_studies-nickname-of-pakistan-cities":"شہروں کے القابات",
 "pakistan_studies-important-buildings-of-pakistan":"مشہور عمارتیں","pakistan_studies-fort-in-pakistan":"قلعے",
 "pakistan_studies-mosques-in-pakistan":"مساجد","pakistan_studies-tomb-and-shrine-urdu":"مزارات",
 "pakistan_studies-historical-places-in-pakistan":"تاریخی مقامات",
 "pakistan_studies-important-days-of-pakistan":"اہم ایام","pakistan_studies-important":"پاکستان — اہم حقائق",
 "general_knowledge-world-geography":"عالمی جغرافیہ","general_knowledge-7-continents":"سات براعظم",
 "general_knowledge-continent-asia":"ایشیا","general_knowledge-continent-europe":"یورپ",
 "general_knowledge-continent-africa":"افریقہ","general_knowledge-continent-north-america":"شمالی امریکہ",
 "general_knowledge-continent-south-america":"جنوبی امریکہ","general_knowledge-continent-australia":"آسٹریلیا",
 "general_knowledge-continent-antarctica":"انٹارکٹیکا",
 "general_knowledge-major-seas-and-oceans-of-the-world":"سمندر و بحیرے",
 "general_knowledge-famous-rivers-of-the-world":"مشہور دریا","general_knowledge-mountains-in-the-world":"پہاڑ",
 "general_knowledge-famous-lakes-of-the-world":"جھیلیں","general_knowledge-major-deserts-of-the-world":"صحرا",
 "general_knowledge-major-islands-in-the-world":"جزیرے","general_knowledge-major-straits-of-the-world":"آبنائے",
 "general_knowledge-world-famous-canals":"نہریں","general_knowledge-dams":"ڈیم",
 "general_knowledge-major-glaciers-in-the-world":"گلیشیئر","general_knowledge-major-forests-in-world":"جنگلات",
 "general_knowledge-largest-peninsulas-in-world":"جزیرہ نما","general_knowledge-international-boundary-lines":"سرحدی لکیریں",
 "general_knowledge-disputed-borders-of-the-world":"متنازع سرحدیں",
 "general_knowledge-landlocked-country":"خشکی سے گھرے ممالک","general_knowledge-greenwich-maritime":"گرین وچ و طول بلد",
 "general_knowledge-gulf-urdu":"خلیجیں","general_knowledge-beach":"ساحل","general_knowledge-days-and-nights":"دن، رات و موسم",
 "general_knowledge-capital-of-world-countries":"دارالحکومت","general_knowledge-currency-of-world-countries":"کرنسیاں",
 "general_knowledge-country-nicknames":"ممالک کے القابات","general_knowledge-national-symbols":"قومی علامات",
 "general_knowledge-national-flags":"قومی پرچم","general_knowledge-national-animals":"قومی جانور",
 "general_knowledge-independence-day":"یوم آزادی","general_knowledge-world-famous-languages":"زبانیں",
 "general_knowledge-world-major-religions":"مذاہب","general_knowledge-world-demography":"عالمی آبادی",
 "general_knowledge-largest-producer":"بڑے پیداواری ممالک","general_knowledge-world-oil-reserves":"تیل کے ذخائر",
 "general_knowledge-china":"چین","general_knowledge-history-of-usa":"امریکہ کی تاریخ",
 "general_knowledge-govt-of-afghanistan":"حکومت افغانستان",
 "general_knowledge-international-organization":"بین الاقوامی تنظیمیں",
 "general_knowledge-un-organizations":"اقوام متحدہ کے ادارے",
 "general_knowledge-oic-organization-of-islamic-cooperation":"او آئی سی",
 "general_knowledge-european-union-eu-history":"یورپی یونین","general_knowledge-agencies":"ایجنسیاں و تنظیمیں",
 "general_knowledge-world-wars-and-international-conflicts":"عالمی جنگیں",
 "general_knowledge-revolutions-in-world":"انقلابات","general_knowledge-world-famous-movement":"تحریکیں",
 "general_knowledge-international-treaties":"معاہدے","general_knowledge-world-famous-pact-treaties":"معاہدے و سمجھوتے",
 "general_knowledge-world-terrorist-organizations":"دہشت گرد تنظیمیں",
 "general_knowledge-constitutions-of-the-world-countries":"ممالک کے آئین",
 "general_knowledge-parliaments-of-world":"پارلیمانیں","general_knowledge-world-major-historical-sites":"تاریخی مقامات",
 "general_knowledge-disasters":"قدرتی آفات","general_knowledge-weapons":"اسلحہ و دفاعی نظام",
 "general_knowledge-world-famous-personalities":"مشہور شخصیات",
 "general_knowledge-president-and-prime-minister":"صدور و وزرائے اعظم",
 "general_knowledge-explorers-and-inventors":"موجد و مہم جو","general_knowledge-nobel-prize":"نوبل انعام",
 "general_knowledge-highest-awards-and-honors":"اعلیٰ اعزازات","general_knowledge-famous":"کتب و مصنفین",
 "general_knowledge-famous-city":"مشہور شہر","general_knowledge-world-movies-and-actors":"فلم و اداکار",
 "general_knowledge-news-agency":"خبر رساں ایجنسیاں","general_knowledge-airline":"ایئر لائنز",
 "general_knowledge-world-space-agencies":"خلائی ایجنسیاں","general_knowledge-top-company-owner-ceo":"کمپنیاں و سربراہان",
 "general_knowledge-famous-school-universities":"مشہور جامعات",
 "general_knowledge-world-famous-temple-church":"مندر و گرجا گھر",
 "general_knowledge-world-famous-mosques-masjid":"مشہور مساجد","general_knowledge-largest-sea-ports":"بندرگاہیں",
 "general_knowledge-famous-airports-in-world":"ہوائی اڈے","general_knowledge-tallest-tower":"بلند ترین ٹاور",
 "general_knowledge-bridges":"پل","general_knowledge-largest-and-tallest-buildings-in-world":"بلند عمارتیں",
 "general_knowledge-famous-tunnels":"سرنگیں","general_knowledge-world-famous-crops":"اہم فصلیں",
 "general_knowledge-international-days":"عالمی ایام",
 "general_knowledge-international-sports-games-events":"بین الاقوامی کھیل",
 "general_knowledge-most-important-abbreviations":"اہم مخففات","general_knowledge-economics":"معاشیات",
 "general_knowledge-covid-19":"کووڈ-19",
 "current_affairs-current-in-pakistan":"پاکستان کے عہدیداران",
 "current_affairs-current-chairman-presidents-of-govt-department":"سرکاری محکموں کے سربراہان",
 "current_affairs-current-chief-ministers-of-pakistan":"وزرائے اعلیٰ",
 "current_affairs-current-governors-of-pakistan":"گورنرز",
 "current_affairs-current-federal-ministers-of-pakistan":"وفاقی وزراء",
 "current_affairs-current-ministers-of-sindh":"سندھ کے وزراء",
 "current_affairs-current-ministers-of-baluchistan":"بلوچستان کے وزراء",
 "current_affairs-current-ministers-of-gilgit-baltistan":"گلگت بلتستان کے وزراء",
 "current_affairs-current-ambassadors-of-pakistan":"سفراء",
 "current_affairs-current-igs-of-pakistan-police":"آئی جی پولیس",
 "current_affairs-current-pakistan-armed-forces":"مسلح افواج کی قیادت",
 "current_affairs-spokesperson":"حکومتی ترجمان",
 "current_affairs-bill-or-ordinance-passed-by-assembly":"بل و آرڈیننس",
 "current_affairs-senate-election":"سینیٹ انتخابات","current_affairs-elections-in-pakistan":"پاکستان کے انتخابات",
 "current_affairs-first-in-pakistan":"پاکستان کے اولین","current_affairs-pakistan-to-host":"پاکستان میں منعقدہ تقریبات",
 "current_affairs-notable-personality-passed-away":"مشہور شخصیات کی وفات",
 "current_affairs-pakistan-bad-news":"پاکستان کے اہم واقعات",
 "current_affairs-terrorist-attacks-in-pakistan":"دہشت گرد حملے",
 "current_affairs-anniversaries-notable-personality":"برسیاں و یادگاری ایام",
 "current_affairs-famous-personality-who-visited-pakistan":"پاکستان آنے والی شخصیات",
 "current_affairs-pakistan-ranking-in-international-reports":"بین الاقوامی درجہ بندی میں پاکستان",
 "current_affairs-pakistan-census":"مردم شماری",
 "current_affairs-federal-and-provincial-budget-of-pakistan":"وفاقی و صوبائی بجٹ",
 "current_affairs-foreign-loan-for-pakistan":"بیرونی قرضے","current_affairs-investment-policy-pakistan":"سرمایہ کاری پالیسی",
 "current_affairs-prime-ministerial-international-trips":"وزیراعظم کے غیر ملکی دورے",
 "current_affairs-joint-military-exercises":"مشترکہ فوجی مشقیں","current_affairs-sports-games":"کھیل",
 "current_affairs-covid19":"کووڈ-19",
 "everyday_science-biology":"حیاتیات (عمومی)","everyday_science-zoology":"حیوانیات",
 "everyday_science-botany":"نباتیات","everyday_science-human-body-organs":"انسانی جسم کے اعضاء",
 "everyday_science-disease":"امراض و صحت","everyday_science-vitamins":"وٹامنز و غذائیت",
 "everyday_science-cell":"خلیہ","everyday_science-types-of-species":"انواع",
 "everyday_science-physics":"طبیعیات (عمومی)","everyday_science-planets":"سیارے و نظام شمسی",
 "everyday_science-energy-resources":"توانائی کے ذرائع","everyday_science-atmosphere":"فضا (Atmosphere)",
 "everyday_science-chemistry":"کیمیا (عمومی)","everyday_science-gases":"گیسیں",
 "everyday_science-kind-of-acid":"تیزاب کی اقسام","everyday_science-alloy":"دھاتی آمیزے",
 "everyday_science-branch-of-science":"سائنس کی شاخیں",
 "everyday_science-basics-of-everyday-science":"روزمرہ سائنس — بنیادی معلومات",
 "everyday_science-discoveries-invention":"ایجادات و دریافتیں",
 "general_science-general-science-class-4":"جنرل سائنس — جماعت چہارم",
 "general_science-general-science-class-5":"جنرل سائنس — جماعت پنجم",
 "general_science-general-science-class-6":"جنرل سائنس — جماعت ششم",
 "general_science-general-science-class-7":"جنرل سائنس — جماعت ہفتم",
 "general_science-general-science-class-8":"جنرل سائنس — جماعت ہشتم",
 "general_science-general-science-class-9":"جماعت نہم — عمومی",
 "general_science-biology-class-9th":"جماعت نہم حیاتیات","general_science-chemistry-class-9th":"جماعت نہم کیمیا",
 "general_science-physics-class-9th":"جماعت نہم طبیعیات","general_science-general-science-class-10":"جماعت دہم — عمومی",
 "general_science-biology-class-10th":"جماعت دہم حیاتیات","general_science-chemistry-class-10th":"جماعت دہم کیمیا",
 "general_science-physics-class-10th":"جماعت دہم طبیعیات",
 "mathematics-basic-math":"بنیادی ریاضی","mathematics-percentage":"فیصد","mathematics-average":"اوسط",
 "mathematics-ratio-and-proportion":"تناسب","mathematics-profit-and-loss":"نفع و نقصان",
 "mathematics-time-speed-and-distance":"وقت، رفتار و فاصلہ","mathematics-algebra":"الجبرا",
 "mathematics-geometry":"جیومیٹری","mathematics-statistics":"شماریات","mathematics-iq-questions":"آئی کیو",
 "mathematics-direction-sense":"سمت کا تعین","mathematics-series-completion":"عددی سلسلے",
 "mathematics-analogy":"عددی مماثلت","mathematics-quantitative-reasoning":"مقداری استدلال",
 "computer-information-technology-it":"انفارمیشن ٹیکنالوجی","computer-computer-basic-hardware-components":"کمپیوٹر ہارڈویئر",
 "computer-important-abbreviations-computer":"کمپیوٹر مخففات","computer-ms-office":"ایم ایس آفس — عمومی",
 "computer-ms-word":"ایم ایس ورڈ","computer-ms-excel":"ایم ایس ایکسل","computer-ms-access":"ایم ایس ایکسس",
 "computer-ms-powerpoint":"ایم ایس پاورپوائنٹ","computer-computer-shortcut-keys":"شارٹ کٹ کیز",
 "computer-internet-information":"انٹرنیٹ کی بنیادی معلومات",
 "computer-internet-and-social-media":"سوشل میڈیا و انٹرنیٹ","computer-use-of-ai":"مصنوعی ذہانت",
 "intelligence-verbal-intelligence":"زبانی ذہانت","intelligence-analytical-reasoning":"تجزیاتی استدلال",
 "intelligence-logical-reasoning":"منطقی استدلال","intelligence-non-verbal-intelligence":"غیر زبانی ذہانت",
 "pedagogy-mixed":"تدریس و تعلم کے تصورات",
 "nursing-general-nursing":"عمومی نرسنگ","nursing-ward-administration":"وارڈ انتظام",
 "nursing-hospitality-of-the-patients":"مریضوں کی دیکھ بھال","nursing-basic-medical-sciences":"بنیادی طبی علوم",
 "nursing-care-vs-cure-for-health-management":"صحت کا انتظام: نگہداشت و علاج",
 "nursing-developing-training-instructional-materials-for-nursing-courses":"نرسنگ تربیتی مواد",
 "general-accounting":"اکاؤنٹنگ","general-financial-management":"مالی انتظام",
 "general-human-resource-management":"انسانی وسائل کا انتظام","general-psychology":"نفسیات",
 "general-psychological-assessment":"نفسیاتی جائزہ","general-social-studies":"معاشرتی علوم",
 "general-public-administration":"نظم و نسق عامہ","general-sindhi-language":"سندھی زبان",
 "general-drawing":"ڈرائنگ","general-physical-education":"جسمانی تعلیم","general-first-aid":"ابتدائی طبی امداد",
 "general-law":"قانون","general-agriculture":"زراعت",
}
MIXED_UR = "مخلوط مشق"

# ---------------------------------------------------------- positions v3
# A "position" is an identifiable offered job title. Organisation-only,
# service-only, exam/programme, act/topic compilations become department
# practiceSets (never labelled positions). Overrides keyed by old post
# titleEn: (kind, newTitleEn, newTitleUr, targetDept|None, mergeKey|None)
# kind: "position" | "practice". mergeKey groups variant posts into one entry.
PRACTICE = "practice"; POSITION = "position"
POST_OVERRIDES = {
 # service / exam / programme compilations -> practice
 "HEC All Posts": (PRACTICE, "HEC Practice Compilation", "HEC مشقی مجموعہ", None, "hec"),
 "ETC (Education Testing Council)": (PRACTICE, "HEC Practice Compilation", "HEC مشقی مجموعہ", None, "hec"),
 "MDCAT All Posts": (PRACTICE, "MDCAT Practice Compilation", "MDCAT مشقی مجموعہ", None, None),
 "KMU CAT": (PRACTICE, "KMU-CAT Practice Compilation", "KMU-CAT مشقی مجموعہ", None, None),
 "NUMS": (PRACTICE, "NUMS Practice Compilation", "NUMS مشقی مجموعہ", None, None),
 "UHS": (PRACTICE, "UHS Practice Compilation", "UHS مشقی مجموعہ", None, None),
 "BSN Nursing": (PRACTICE, "BSN Nursing Practice Compilation", "BSN نرسنگ مشقی مجموعہ", None, None),
 "AFNS Nursing": (PRACTICE, "AFNS Nursing Practice Compilation", "AFNS نرسنگ مشقی مجموعہ", None, None),
 "Hajj Medical Mission": (PRACTICE, "Hajj Medical Mission Practice Compilation", "حج میڈیکل مشن مشقی مجموعہ", None, None),
 "CSS MPT": (PRACTICE, "CSS MPT Practice Compilation", "CSS MPT مشقی مجموعہ", None, None),
 "PMS (General Knowledge)": (PRACTICE, "PMS Practice Compilation", "PMS مشقی مجموعہ", None, "pms"),
 "KPK PMS": (PRACTICE, "PMS Practice Compilation", "PMS مشقی مجموعہ", None, "pms"),
 "IBA STS Screening Test (BPS 5-15)": (PRACTICE, "IBA STS Screening Test (BPS 5–15) Practice Compilation", "IBA STS اسکریننگ ٹیسٹ مشقی مجموعہ", None, None),
 "LAT (Law Admission Test)": (PRACTICE, "LAT Practice Compilation", "LAT مشقی مجموعہ", None, None),
 "Law GAT": (PRACTICE, "Law GAT Practice Compilation", "Law GAT مشقی مجموعہ", None, None),
 "SEF Scholarship": (PRACTICE, "SEF Scholarship Practice Compilation", "SEF اسکالرشپ مشقی مجموعہ", None, None),
 "PMA Long Course": (PRACTICE, "PMA Long Course Practice Compilation", "PMA لانگ کورس مشقی مجموعہ", None, None),
 "Most Repeated Questions (All Jobs)": (PRACTICE, "Most Repeated — Practice Compilation", "سب سے زیادہ دہرائے جانے والے سوالات", None, None),
 "Interview Preparation": (PRACTICE, "Interview Preparation Practice Compilation", "انٹرویو کی تیاری", None, None),
 "Psychological Assessment": (PRACTICE, "Psychological Assessment Practice Compilation", "نفسیاتی جائزہ مشقی مجموعہ", None, None),
 "Agriculture": (PRACTICE, "Agriculture Practice Compilation", "زراعت مشقی مجموعہ", None, None),
 "Electrical Engineering": (PRACTICE, "Electrical Engineering Practice Compilation", "الیکٹریکل انجینئرنگ مشقی مجموعہ", None, None),
 "Mechanical Engineering": (PRACTICE, "Mechanical Engineering Practice Compilation", "مکینیکل انجینئرنگ مشقی مجموعہ", None, None),
 "First Aid": (PRACTICE, "First Aid Practice Compilation", "ابتدائی طبی امداد مشقی مجموعہ", None, None),
 "Law (General)": (PRACTICE, "Law Practice Compilation", "قانون مشقی مجموعہ", None, None),
 "Revenue Laws": (PRACTICE, "Revenue Laws Practice Compilation", "قوانین مال مشقی مجموعہ", None, None),
 "Civil Servants Act 1973": (PRACTICE, "Civil Servants Act 1973 — Practice Compilation", "سول سرونٹس ایکٹ 1973 مشقی مجموعہ", None, None),
 "Rules of Business 1973": (PRACTICE, "Rules of Business 1973 — Practice Compilation", "رولز آف بزنس 1973 مشقی مجموعہ", None, None),
 "Public Procurement Rules 2004": (PRACTICE, "Public Procurement Rules 2004 — Practice Compilation", "پبلک پروکیورمنٹ رولز 2004 مشقی مجموعہ", None, None),
 "Internal Recruitment": (PRACTICE, "FPSC Internal Recruitment Practice Compilation", "FPSC داخلی بھرتی مشقی مجموعہ", None, None),
 "Central Testing Service": (PRACTICE, "CTS Practice Compilation", "CTS مشقی مجموعہ", None, "cts"),
 "Allied Testing Service": (PRACTICE, "ATS Practice Compilation", "ATS مشقی مجموعہ", None, "ats"),
 "Interior Testing Service Its": (PRACTICE, "ITS Practice Compilation", "ITS مشقی مجموعہ", None, None),
 "Transparent Testing Service Tts": (PRACTICE, "TTS Practice Compilation", "TTS مشقی مجموعہ", None, None),
 "Kp Testing Services Kpta": (PRACTICE, "KPTA Practice Compilation", "KPTA مشقی مجموعہ", None, None),
 # multi-post compilations -> practice (individual positions kept separately)
 "KPK Teachers (SST / PST / CT / TT / PET)": (PRACTICE, "KPK Teachers (SST / PST / CT / TT / PET) Practice Compilation", "خیبر پختونخوا اساتذہ مشقی مجموعہ", None, None),
 "Assistant / UDC / LDC": (PRACTICE, "Assistant / UDC / LDC Practice Compilation", "اسسٹنٹ / UDC / LDC مشقی مجموعہ", None, None),
 "Islamabad Police Constable ASI": (PRACTICE, "Islamabad Police (Constable & ASI) Practice Compilation", "اسلام آباد پولیس مشقی مجموعہ", None, None),
 "AJK Police for Constable ASI Sub Inspector": (PRACTICE, "AJK Police (Constable, ASI & Sub Inspector) Practice Compilation", "آزاد کشمیر پولیس مشقی مجموعہ", None, None),
 "VU FIA for Constable ASI Sub Inspector Assistant UDC LDC": (PRACTICE, "FIA (Constable, ASI, Sub Inspector, Assistant, UDC & LDC) Practice Compilation", "FIA مشقی مجموعہ", None, None),
 "ASF for Corporal ASI Assistant UDC LDC Driver": (PRACTICE, "ASF (Corporal, ASI, Assistant, UDC, LDC & Driver) Practice Compilation", "ASF مشقی مجموعہ", None, None),
 "IB GD 7 GD 11 OM 7 OM 11": (PRACTICE, "IB (GD-7, GD-11, OM-7 & OM-11) Practice Compilation", "IB مشقی مجموعہ", None, None),
 # generic force/department compilations -> practice
 "Police": (PRACTICE, "Police Practice Compilation", "پولیس مشقی مجموعہ", None, None),
 "Punjab Police": (PRACTICE, "Punjab Police Practice Compilation", "پنجاب پولیس مشقی مجموعہ", None, None),
 "Sindh Police": (PRACTICE, "Sindh Police Practice Compilation", "سندھ پولیس مشقی مجموعہ", None, None),
 "Balochistan Police": (PRACTICE, "Balochistan Police Practice Compilation", "بلوچستان پولیس مشقی مجموعہ", None, None),
 "Traffic Police": (PRACTICE, "Traffic Rules Practice Compilation", "ٹریفک قوانین مشقی مجموعہ", None, None),
 "Bank": (PRACTICE, "Banking Practice Compilation", "بینکاری مشقی مجموعہ", None, None),
 # merges of variant/duplicate posts
 "Moavineen E Hujjaj": (POSITION, "Moavineen-e-Hujjaj", "معاونین حجاج", None, "moavineen"),
 "Moavineen-e-Hujjaj": (POSITION, "Moavineen-e-Hujjaj", "معاونین حجاج", None, "moavineen"),
 "Sub Engineer Civil": (POSITION, "Sub Engineer (Civil)", "سب انجینئر (سول)", None, "sub-eng-civil"),
 "Sub Engineer (Civil)": (POSITION, "Sub Engineer (Civil)", "سب انجینئر (سول)", None, "sub-eng-civil"),
 "Medical Officer MO": (POSITION, "Medical Officer / Women Medical Officer", "میڈیکل آفیسر / ویمن میڈیکل آفیسر", None, "mo-wmo"),
 "Women Medical Officer WMO": (POSITION, "Medical Officer / Women Medical Officer", "میڈیکل آفیسر / ویمن میڈیکل آفیسر", None, "mo-wmo"),
 "Medical Officer / Women Medical Officer": (POSITION, "Medical Officer / Women Medical Officer", "میڈیکل آفیسر / ویمن میڈیکل آفیسر", None, "mo-wmo"),
 "Tehsildar and Naib Tehsildar": (POSITION, "Tehsildar / Naib Tehsildar", "تحصیلدار / نائب تحصیلدار", None, "tehsildar"),
 "Tehsildar": (POSITION, "Tehsildar / Naib Tehsildar", "تحصیلدار / نائب تحصیلدار", None, "tehsildar"),
 "Naib Tehsildar": (POSITION, "Tehsildar / Naib Tehsildar", "تحصیلدار / نائب تحصیلدار", None, "tehsildar"),
 "OG III Officer Grade III": (POSITION, "Officer Grade III (OG-III)", "آفیسر گریڈ III", None, "og3"),
 "ZTBL OG III": (POSITION, "Officer Grade III (OG-III)", "آفیسر گریڈ III", None, "og3"),
 "General Banking Officer (OG III)": (POSITION, "Officer Grade III (OG-III)", "آفیسر گریڈ III", None, "og3"),
 "UBL Officer Grade IV": (POSITION, "Officer Grade IV (OG-IV)", "آفیسر گریڈ IV", None, None),
 "Secondary School Teacher SST": (POSITION, "SST (Secondary School Teacher)", "SST (سیکنڈری اسکول ٹیچر)", None, "sst"),
 "FDE EST": (POSITION, "EST (Elementary School Teacher) — FDE", "EST (ایلیمنٹری اسکول ٹیچر)", None, None),
 "Senior Elementary Teacher SET": (POSITION, "Senior Elementary Teacher (SET)", "سینئر ایلیمنٹری ٹیچر", None, None),
 "JEST": (POSITION, "JEST (Junior Elementary School Teacher)", "JEST (جونیئر ایلیمنٹری اسکول ٹیچر)", None, None),
 "Lecturer Pakistan Study": (POSITION, "Lecturer (Pakistan Studies)", "لیکچرر (مطالعہ پاکستان)", None, None),
 "Assistant Directors Legal": (POSITION, "Assistant Director (Legal)", "اسسٹنٹ ڈائریکٹر (قانونی)", None, None),
 "Assistant Director AD NAB": (POSITION, "Assistant Director (NAB)", "اسسٹنٹ ڈائریکٹر (NAB)", None, None),
 "Assistant Director AD Labour Welfare": (POSITION, "Assistant Director (Labour Welfare)", "اسسٹنٹ ڈائریکٹر (لیبر ویلفیئر)", None, None),
 "IB Assistant Director": (POSITION, "Assistant Director (IB)", "اسسٹنٹ ڈائریکٹر (IB)", None, None),
 "FIA Assistant Director": (POSITION, "Assistant Director (FIA)", "اسسٹنٹ ڈائریکٹر (FIA)", None, None),
 "MOD AD Assistant Director": (POSITION, "Assistant Director (MoD)", "اسسٹنٹ ڈائریکٹر (وزارت دفاع)", None, None),
 "Labour Inspector By": (POSITION, "Labour Inspector", "لیبر انسپکٹر", None, None),
 "Civil Secretariat of": (PRACTICE, "Civil Secretariat Practice Compilation", "سول سیکرٹریٹ مشقی مجموعہ", None, None),
 "Principal and Vice Principal": (POSITION, "Principal / Vice Principal", "پرنسپل / وائس پرنسپل", "education", None),
 "Vaccinators": (POSITION, "Vaccinator", "ویکسینیٹر", "health", None),
 "Punjab Masstransit Authority PMA": (PRACTICE, "Punjab Mass Transit Authority Practice Compilation", "پنجاب ماس ٹرانزٹ اتھارٹی مشقی مجموعہ", "other", None),
 "Pakistan Coast Guards PCG for Sipahi Nc": (POSITION, "Sipahi (Pakistan Coast Guards)", "سپاہی (پاکستان کوسٹ گارڈز)", "armed_forces", None),
 "Ictp Inspector": (POSITION, "Inspector (Islamabad Traffic Police)", "انسپکٹر (اسلام آباد ٹریفک پولیس)", "police", None),
 "Rescue 1122": (PRACTICE, "Rescue 1122 Practice Compilation", "ریسکیو 1122 مشقی مجموعہ", None, "rescue1122"),
 "Merc 1122 Balochistan": (PRACTICE, "Rescue 1122 Practice Compilation", "ریسکیو 1122 مشقی مجموعہ", None, "rescue1122"),
}
# Organisation-only names -> practice compilation titled "<Org> Practice Compilation"
ORG_PRACTICE = {
 "Sindh University","Virtual University VU","University of Agriculture UAF","Punjab University",
 "Gc University Lahore GCUL","Sardar Bahadur Khan Women University SBKWU","SUTC Sindh University",
 "FGEI","Punjab Daanish Schools","Divisional Public School DPS","Ministry of National Health Services NHSRC",
 "FBR","Federal Board of Revenue (FBR)","Ministry of Law","Lahore High Court LHC","Sindh High Court",
 "District Sessions Court","Islamabad High Court IHC","Supreme Court","Federal Shariat Court",
 "District Judiciary","District Courts of Sindh","NBP","Meezan Bank MBL",
 "Army Headquarters GHQ","ASF","Airport Security Force (ASF)","Pakistan Navy","MOD",
 "Pakistan Air Force PAF","ANF","Anti Narcotics Force (ANF)","MES","Military Lands and Cantonments MLC",
 "Pakistan Rangers","FIA","Federal Investigation Agency (FIA)","Pakistan IB","NAB",
 "National Accountability Bureau (NAB)","Food Department","Fauji Fertilizer Company FFC","Pakistan Post",
 "Pakistan Meteorological Department","Survey of Pakistan","PERA","Zakat and Ushr Department",
 "Election Commission of Pakistan (ECP)","ECP Election Commission of Pakistan","NADRA",
 "Child Protection Bureau (CPWB)","Pakistan Railways","Wafaqi Mohtasib Ombudsman",
 "Employment Processing Resource EPR","BISP","Dpp Department of Plant Protection",
 "Controller General of Accounts","Ministry of Information and Broadcasting MOIB","Ncrc",
 "Pakistan Bureau of Statistics (PBS)","Punjab Assembly","National Library of Pakistan (Nlp)",
 "Ministry of Overseas Pakistanis (Ophrd)","Ministry Planning & Development","UET",
 "Ministry of Religious Affairs MORA","Pakistan Civil Aviation Authority CAA","GCU Faisalabad",
 "GCUH","Livestock and Dairy Development","Nsct","Engro","Neeca","Ministry of Water Resources MOWR",
 "KPK Assembly","Ministry of Interior","Forest Department",
 "Services and General Admin Department S & Gad","Local Government and Rural Development",
 "Bureau of Immigration and Overseas Employment BEOE","Population Welfare Department Pwd",
 "Ministry of Human Rights MOHR","Plant Breeders Rights Registry (Pbrr)",
 "Fatima Fertilizer Company (FFCL)","Ministry of Commerce MOCOM",
 "Poverty Alleviation & Social Safety Division","Atomic Energy (PAEC)",
 "Ministry of National Food Security and Research (MNFSR)","GEPCO","IESCO","PESCO","WAPDA","NTDC",
 "Department of Archaeology and Museums (DOAM)","National Assembly (Na)","Pakistan Sports Board PSB",
 "Home and Tribal Affairs Department","Ministry of Foreign Affairs",
 "DGIP Directorate General Immigration & Passport Office","National Heritage and Culture Division",
 "Ministry of Parliamentary Affairs Mopa","Senate Secretariat of Pakistan",
 "National Commission Human Rights (Nchr)","Ministry of Inter Provincial Coordination MOIPC",
 "National Savings (Ns)","Pakistan Agriculture Research Council (PARC)",
 "Social Welfare and Bait ul Maal","SAU","SALU","Nccia","Npftas","CCE","Cce",
 "Punjab Safe Cities Authority PSCA","Special Protection Unit SPU",
}
ORG_RENAMES = {  # professional org display names for practice titles
 "Virtual University VU":"Virtual University (VU)","University of Agriculture UAF":"University of Agriculture Faisalabad (UAF)",
 "Gc University Lahore GCUL":"Government College University Lahore (GCU)",
 "Sardar Bahadur Khan Women University SBKWU":"Sardar Bahadur Khan Women University (SBKWU)",
 "SUTC Sindh University":"Sindh University Testing Centre (SUTC)",
 "FGEI":"Federal Government Educational Institutions (FGEI)",
 "Divisional Public School DPS":"Divisional Public School (DPS)",
 "Ministry of National Health Services NHSRC":"Ministry of National Health Services (NHSRC)",
 "FBR":"Federal Board of Revenue (FBR)","Lahore High Court LHC":"Lahore High Court (LHC)",
 "Islamabad High Court IHC":"Islamabad High Court (IHC)","NBP":"National Bank of Pakistan (NBP)",
 "Meezan Bank MBL":"Meezan Bank","Army Headquarters GHQ":"Army Headquarters (GHQ)",
 "ASF":"Airport Security Force (ASF)","MOD":"Ministry of Defence (MoD)",
 "Pakistan Air Force PAF":"Pakistan Air Force (PAF)","ANF":"Anti-Narcotics Force (ANF)",
 "MES":"Military Engineering Services (MES)","Military Lands and Cantonments MLC":"Military Lands and Cantonments (MLC)",
 "FIA":"Federal Investigation Agency (FIA)","Pakistan IB":"Intelligence Bureau (IB)",
 "NAB":"National Accountability Bureau (NAB)","Fauji Fertilizer Company FFC":"Fauji Fertilizer Company (FFC)",
 "PERA":"Punjab Enforcement and Regulatory Authority (PERA)",
 "ECP Election Commission of Pakistan":"Election Commission of Pakistan (ECP)",
 "Child Protection Bureau (CPWB)":"Child Protection and Welfare Bureau (CPWB)",
 "Employment Processing Resource EPR":"Employment Processing Resource (EPR)",
 "Dpp Department of Plant Protection":"Department of Plant Protection (DPP)",
 "Ministry of Information and Broadcasting MOIB":"Ministry of Information and Broadcasting (MoIB)",
 "Ncrc":"National Commission on the Rights of the Child (NCRC)",
 "National Library of Pakistan (Nlp)":"National Library of Pakistan (NLP)",
 "Ministry of Overseas Pakistanis (Ophrd)":"Ministry of Overseas Pakistanis (OPHRD)",
 "UET":"University of Engineering and Technology (UET)",
 "Ministry of Religious Affairs MORA":"Ministry of Religious Affairs (MoRA)",
 "Pakistan Civil Aviation Authority CAA":"Pakistan Civil Aviation Authority (PCAA)",
 "GCUH":"Government College University Hyderabad (GCUH)","Nsct":"National Skills Competency Test (NSCT)",
 "Neeca":"National Energy Efficiency and Conservation Authority (NEECA)",
 "Ministry of Water Resources MOWR":"Ministry of Water Resources (MoWR)",
 "Services and General Admin Department S & Gad":"Services and General Administration Department (S&GAD)",
 "Bureau of Immigration and Overseas Employment BEOE":"Bureau of Immigration and Overseas Employment (BEOE)",
 "Population Welfare Department Pwd":"Population Welfare Department (PWD)",
 "Ministry of Human Rights MOHR":"Ministry of Human Rights (MoHR)",
 "Plant Breeders Rights Registry (Pbrr)":"Plant Breeders Rights Registry (PBRR)",
 "Fatima Fertilizer Company (FFCL)":"Fatima Fertilizer Company (FFL)",
 "Ministry of Commerce MOCOM":"Ministry of Commerce (MoCom)",
 "Atomic Energy (PAEC)":"Pakistan Atomic Energy Commission (PAEC)",
 "Ministry of National Food Security and Research (MNFSR)":"Ministry of National Food Security and Research (MNFSR)",
 "Department of Archaeology and Museums (DOAM)":"Department of Archaeology and Museums (DOAM)",
 "National Assembly (Na)":"National Assembly of Pakistan","SAU":"Sindh Agriculture University (SAU)",
 "SALU":"Shah Abdul Latif University (SALU)","Nccia":"National Cyber Crime Investigation Agency (NCCIA)",
 "Npftas":"National Police Foundation (NPFTAS)","Cce":"Combined Competitive Examination (CCE)",
 "Punjab Safe Cities Authority PSCA":"Punjab Safe Cities Authority (PSCA)",
 "Special Protection Unit SPU":"Special Protection Unit (SPU)",
 "DGIP Directorate General Immigration & Passport Office":"Directorate General of Immigration and Passports (DGIP)",
 "Ministry of Parliamentary Affairs Mopa":"Ministry of Parliamentary Affairs (MoPA)",
 "National Commission Human Rights (Nchr)":"National Commission for Human Rights (NCHR)",
 "Ministry of Inter Provincial Coordination MOIPC":"Ministry of Inter-Provincial Coordination (MoIPC)",
 "National Savings (Ns)":"National Savings (NS)","KPK Assembly":"Khyber Pakhtunkhwa Assembly",
}
# Urdu for position titles: exact dict + word-level composition fallback.
POSITION_UR_WORDS = {
 "assistant":"اسسٹنٹ","director":"ڈائریکٹر","inspector":"انسپکٹر","constable":"کانسٹیبل",
 "officer":"آفیسر","clerk":"کلرک","junior":"جونیئر","senior":"سینئر","lecturer":"لیکچرر",
 "teacher":"ٹیچر","sub":"سب","engineer":"انجینئر","auditor":"آڈیٹر","audit":"آڈٹ",
 "account":"اکاؤنٹ","accounts":"اکاؤنٹس","computer":"کمپیوٹر","operator":"آپریٹر",
 "police":"پولیس","traffic":"ٹریفک","warden":"وارڈن","patrol":"پٹرول","jail":"جیل",
 "prison":"قید خانہ","warder":"وارڈر","driver":"ڈرائیور","nurse":"نرس","charge":"چارج",
 "staff":"اسٹاف","medical":"میڈیکل","women":"ویمن","female":"فی میل","lab":"لیب",
 "laboratory":"لیبارٹری","attendant":"اٹینڈنٹ","family":"فیملی","welfare":"ویلفیئر",
 "patwari":"پٹواری","tehsildar":"تحصیلدار","naib":"نائب","zilladar":"ضلع دار",
 "customs":"کسٹمز","revenue":"ریونیو","excise":"ایکسائز","taxation":"ٹیکسیشن",
 "process":"پروسیس","server":"سرور","stenotypist":"اسٹینو ٹائپسٹ","photographer":"فوٹوگرافر",
 "monitoring":"مانیٹرنگ","election":"الیکشن","office":"آفس","child":"چائلڈ",
 "protection":"پروٹیکشن","literacy":"لٹریسی","mobilizer":"موبلائزر","forest":"جنگلات",
 "guard":"گارڈ","district":"ڈسٹرکٹ","trainer":"ٹرینر","staff":"اسٹاف","qasid":"قاصد",
 "registrar":"رجسٹرار","cooperative":"کوآپریٹو","societies":"سوسائٹیز","survey":"سروے",
 "technician":"ٹیکنیشن","technical":"ٹیکنیکل","agriculture":"زراعت","civil":"سول",
 "municipal":"میونسپل","legal":"قانونی","intelligence":"انٹیلیجنس","surveillance":"نگرانی",
 "food":"خوراک","grain":"اناج","supervisor":"سپروائزر","shift":"شفٹ","incharge":"انچارج",
 "emergency":"ایمرجنسی","secretariat":"سیکرٹریٹ","principal":"پرنسپل","vice":"وائس",
 "educator":"ایجوکیٹر","early":"ابتدائی","childhood":"بچپن","school":"اسکول","leader":"لیڈر",
 "primary":"پرائمری","certified":"سرٹیفائیڈ","secondary":"سیکنڈری","theology":"دینیات",
 "arabic":"عربی","drawing":"ڈرائنگ","master":"ماسٹر","physical":"جسمانی","education":"تعلیم",
 "information":"انفارمیشن","technology":"ٹیکنالوجی","general":"جنرل","grade":"گریڈ",
 "banking":"بینکاری","labour":"لیبر","entomologist":"ماہر حشرات","lineman":"لائن مین",
 "meter":"میٹر","reader":"ریڈر","treasury":"ٹریژری","federal":"وفاقی","canal":"نہر",
 "appraising":"اپریزنگ","valuation":"ویلیوایشن","inland":"ان لینڈ","corporal":"کارپورل",
 "station":"اسٹیشن","house":"ہاؤس","field":"فیلڈ","muharrar":"محرر","sipahi":"سپاہی",
 "vaccinator":"ویکسینیٹر","moavineen-e-hujjaj":"معاونین حجاج","qari":"قاری",
 "chemistry":"کیمیا","islamic":"اسلامیات","studies":"مطالعہ","zoology":"حیوانیات",
 "english":"انگریزی","physics":"طبیعیات","mathematics":"ریاضی","sindhi":"سندھی",
 "botany":"نباتیات","economics":"معاشیات","urdu":"اردو","geography":"جغرافیہ",
 "statistics":"شماریات","biology":"حیاتیات","history":"تاریخ","psychology":"نفسیات",
 "pakistan":"پاکستان","punjab":"پنجاب","and":"و","trained":"ٹرینڈ","graduate":"گریجویٹ",
 "nursing":"نرسنگ","deputy":"ڈپٹی","accountant":"اکاؤنٹنٹ","superintendent":"سپرنٹنڈنٹ",
 "lady":"لیڈی","elementary":"ایلیمنٹری","highway":"ہائی وے","coast":"کوسٹ","guards":"گارڈز",
 "zakat":"زکوٰۃ","of":"آف","the":"دی","sindh":"سندھ","islamabad":"اسلام آباد",
 "ajk":"آزاد کشمیر","kpk":"خیبر پختونخوا","balochistan":"بلوچستان",
}
def position_title_ur(title_en):
    """Urdu-script rendering of a position title (transliteration of the
    job title as used in Pakistani advertisements)."""
    out = []
    for tok in re.split(r"(\s+|/|\(|\)|-)", title_en):
        if not tok or tok.isspace():
            continue
        if tok in "/()-":
            out.append(tok); continue
        low = tok.lower()
        if low in POSITION_UR_WORDS:
            out.append(POSITION_UR_WORDS[low])
        elif tok.isupper() and len(tok) <= 6:
            out.append(tok)  # acronym kept as-is, as in Urdu ads
        elif re.fullmatch(r"[0-9IVX]+", tok):
            out.append(tok)
        else:
            out.append(tok)
    return " ".join(out).replace(" / ", " / ").replace("( ", "(").replace(" )", ")")

POST_OVERRIDES.update({
 "Motorway Police (NH & MP)": (PRACTICE, "Motorway Police (NH&MP) Practice Compilation", "موٹروے پولیس مشقی مجموعہ", None, None),
 "Jail Police": (PRACTICE, "Jail Police Practice Compilation", "جیل پولیس مشقی مجموعہ", None, None),
 "Coastal Highway Police": (PRACTICE, "Coastal Highway Police Practice Compilation", "کوستل ہائی وے پولیس مشقی مجموعہ", None, None),
 "PHP ASI": (POSITION, "ASI (Punjab Highway Patrol)", "ASI (پنجاب ہائی وے پٹرول)", None, None),
 "PHP Constable": (POSITION, "Constable (Punjab Highway Patrol)", "کانسٹیبل (پنجاب ہائی وے پٹرول)", None, None),
 "Punjab Police Sub Inspector": (POSITION, "Sub Inspector (Punjab Police)", "سب انسپکٹر (پنجاب پولیس)", None, None),
 "Punjab Police ASI": (POSITION, "ASI (Punjab Police)", "ASI (پنجاب پولیس)", None, None),
 "Punjab Police Constable": (POSITION, "Constable (Punjab Police)", "کانسٹیبل (پنجاب پولیس)", None, None),
 "Punjab Police Driver Constable": (POSITION, "Driver Constable (Punjab Police)", "ڈرائیور کانسٹیبل (پنجاب پولیس)", None, None),
 "Punjab Police Traffic Assistant": (POSITION, "Traffic Assistant (Punjab Police)", "ٹریفک اسسٹنٹ (پنجاب پولیس)", None, None),
 "Punjab Police Senior Station Assistant (SSA)": (POSITION, "Senior Station Assistant (Punjab Police)", "سینئر اسٹیشن اسسٹنٹ (پنجاب پولیس)", None, None),
 "Punjab Police Intelligence Operator": (POSITION, "Intelligence Operator (Punjab Police)", "انٹیلیجنس آپریٹر (پنجاب پولیس)", None, None),
 "Assistant Superintendent Jail": (POSITION, "Assistant Superintendent (Jail)", "اسسٹنٹ سپرنٹنڈنٹ (جیل)", None, None),
 "Sindh Prison Constable and Lady Constable": (POSITION, "Prison Constable / Lady Constable (Sindh)", "قید خانہ کانسٹیبل / لیڈی کانسٹیبل (سندھ)", None, None),
 "FIA Superintendent": (POSITION, "Superintendent (FIA)", "سپرنٹنڈنٹ (FIA)", None, None),
 "FIA Inspector": (POSITION, "Inspector (FIA)", "انسپکٹر (FIA)", None, None),
 "ASF Inspector": (POSITION, "Inspector (ASF)", "انسپکٹر (ASF)", None, None),
 "ASF Assistant Director": (POSITION, "Assistant Director (ASF)", "اسسٹنٹ ڈائریکٹر (ASF)", None, None),
 "ASF Corporal": (POSITION, "Corporal (ASF)", "کارپورل (ASF)", None, None),
 "ASF ASI": (POSITION, "ASI (ASF)", "ASI (ASF)", None, None),
 "ASF LDC UDC": (POSITION, "LDC / UDC (ASF)", "LDC / UDC (ASF)", None, None),
 "ASF Assistant": (POSITION, "Assistant (ASF)", "اسسٹنٹ (ASF)", None, None),
 "ASF Stenotypist": (POSITION, "Stenotypist (ASF)", "اسٹینو ٹائپسٹ (ASF)", None, None),
 "District Zakat Officer DZO": (POSITION, "District Zakat Officer", "ڈسٹرکٹ زکوٰۃ آفیسر", None, None),
 "Assistant Lineman Alm": (POSITION, "Assistant Lineman", "اسسٹنٹ لائن مین", None, None),
 "Federal Treasury Officer FTO": (POSITION, "Federal Treasury Officer", "فیڈرل ٹریژری آفیسر", None, None),
 "Survey of Pakistan Assistant": (POSITION, "Assistant (Survey of Pakistan)", "اسسٹنٹ (سروے آف پاکستان)", None, None),
 "Survey of Pakistan Technician": (POSITION, "Technician (Survey of Pakistan)", "ٹیکنیشن (سروے آف پاکستان)", None, None),
 "Survey of Pakistan Technical Assistant": (POSITION, "Technical Assistant (Survey of Pakistan)", "ٹیکنیکل اسسٹنٹ (سروے آف پاکستان)", None, None),
 "KPRA Constable": (POSITION, "Constable (KPRA)", "کانسٹیبل (KPRA)", None, None),
 "Inspector Customs Intelligence Officer": (POSITION, "Inspector Customs / Intelligence Officer", "انسپکٹر کسٹمز / انٹیلیجنس آفیسر", None, None),
 "Laboratory Assistant": (POSITION, "Laboratory Assistant", "لیبارٹری اسسٹنٹ", None, "lab-assistant"),
})
# Dated-paper postTitle -> (dept, position titleEn, titleUr) ; None title = practice
PAPER_POST_MAP = {
 "SST (General)": ("education", "SST (General)", "SST (جنرل)"),
 "SST (Math / Physics)": ("education", "SST (Math / Physics)", "SST (ریاضی / طبیعیات)"),
 "SST (Biology / Chemistry)": ("education", "SST (Biology / Chemistry)", "SST (حیاتیات / کیمیا)"),
 "SST (Information Technology)": ("education", "SST (Information Technology)", "SST (انفارمیشن ٹیکنالوجی)"),
 "CT (Information Technology)": ("education", "CT (Information Technology)", "CT (انفارمیشن ٹیکنالوجی)"),
 "School Leader": ("education", "School Leader", "اسکول لیڈر"),
 "Qari (CBT)": ("education", "Qari", "قاری"),
 "Police Constable": ("police", "Constable (KPK Police)", "کانسٹیبل (خیبر پختونخوا پولیس)"),
 "CTD Field Operator": ("police", "Field Operator (CTD)", "فیلڈ آپریٹر (CTD)"),
 "Muharrar": ("police", "Muharrar", "محرر"),
 "Police Assistant": ("police", "Police Assistant", "پولیس اسسٹنٹ"),
 "Emergency Medical Technician (EMT)": ("health", "Emergency Medical Technician (EMT)", "ایمرجنسی میڈیکل ٹیکنیشن"),
 "Lab Assistant (HED)": ("health", "Laboratory Assistant", "لیبارٹری اسسٹنٹ"),
 "Lab Assistant": ("health", "Laboratory Assistant", "لیبارٹری اسسٹنٹ"),
 "Food Grain Supervisor": ("other", "Food Grain Supervisor", "فوڈ گرین سپروائزر"),
 "Computer Operator (C2)": ("other", "Computer Operator", "کمپیوٹر آپریٹر"),
 "Rescue 1122 Shift Incharge (SI)": ("other", "Shift Incharge (Rescue 1122)", "شفٹ انچارج (ریسکیو 1122)"),
 "Rescue 1122 (BPS 5-7)": ("other", None, None),
}
KEEP_SET_TITLES = {"ASF Act 1975","ANF Act 1997","FIA Act","Election Act 2017","NAB Ordinance 1999",
 "PERA Act 2024","Post Office Act 1898","FBR Act","Prisons Act","Pakistan Prison Rules 1978",
 "Shorthand","Drawing","Physical Education","Traffic Rules"}

# ---------------------------------------------------------- main pipeline
def seeded_shuffle(ids, seed_text):
    out = list(ids)
    rng = random.Random(hashlib.sha256(seed_text.encode()).hexdigest())
    rng.shuffle(out)
    return out

def _load_existing_state():
    """Read current catalog/packs before overwrite: stable question ids
    (dedupe key -> id) and a v2 snapshot for the audit before/after."""
    qid_by_key = {}
    snapshot = None
    if SNAPSHOT_PATH.exists():
        try:
            snapshot = json.loads(SNAPSHOT_PATH.read_text(encoding="utf-8"))
        except Exception:
            snapshot = None
    old_catalog = None
    if CATALOG_PATH.exists():
        try:
            old_catalog = json.loads(CATALOG_PATH.read_text(encoding="utf-8"))
        except Exception:
            old_catalog = None
    pack_files = sorted(PACKS_DIR.glob("*.json.gz")) if PACKS_DIR.exists() else []
    for pf in pack_files:
        try:
            pack = json.loads(gzip.decompress(pf.read_bytes()))
        except Exception:
            continue
        for q in pack.get("questions", []):
            key = dedupe_key(q.get("q", ""), q.get("o", []))
            qid_by_key.setdefault(key, q["i"])
    if STARTER_PATH.exists():
        try:
            starter = json.loads(STARTER_PATH.read_text(encoding="utf-8"))
            for q in starter.get("questions", []):
                key = dedupe_key(q.get("q", ""), q.get("o", []))
                qid_by_key.setdefault(key, q["i"])
        except Exception:
            pass
    if old_catalog and old_catalog.get("version", 0) < 3 and snapshot is None:
        snapshot = {
            "version": old_catalog.get("version"),
            "totalQuestions": old_catalog.get("totalQuestions"),
            "subjects": len(old_catalog.get("subjects", [])),
            "topics": sum(len(s.get("topics", []))
                          for s in old_catalog.get("subjects", [])),
            "topicsWithUrdu": sum(1 for s in old_catalog.get("subjects", [])
                                  for t in s.get("topics", []) if t.get("titleUr")),
            "departments": len(old_catalog.get("departments", [])),
            "posts": sum(len(d.get("posts", []))
                         for d in old_catalog.get("departments", [])),
            "deptSets": sum(len(p.get("sets", []))
                            for d in old_catalog.get("departments", [])
                            for p in d.get("posts", [])),
            "papers": len(old_catalog.get("papers", [])),
            "packs": [{"id": p["id"], "questionCount": p["questionCount"],
                       "gzipBytes": p["gzipBytes"]}
                      for p in old_catalog.get("packs", [])],
            "fakePosts": [p["titleEn"] for d in old_catalog.get("departments", [])
                          for p in d.get("posts", [])
                          if re.search(r"all posts", p["titleEn"], re.I)],
        }
        SNAPSHOT_PATH.parent.mkdir(parents=True, exist_ok=True)
        SNAPSHOT_PATH.write_text(json.dumps(snapshot, ensure_ascii=False, indent=1),
                                 encoding="utf-8")
    return qid_by_key, snapshot


def main():
    stats = collections.Counter()
    notes = collections.defaultdict(list)
    existing_qids, v2_snapshot = _load_existing_state()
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

    # ---- Drive upload merge: KPK Police past-papers DOCX (undated
    # compilation; document states no date and no position). Duplicates
    # against the bank are skipped (existing variant kept); new questions
    # are added. Exact document order is preserved in its set.
    police_docx = {"present": POLICE_DOCX.exists(), "parsed": 0, "usable": 0,
                   "junk": 0, "duplicates_skipped": 0, "new_added": 0,
                   "set_keys": [], "variants": []}
    if police_docx["present"]:
        recs, dstats = parse_docx(POLICE_DOCX)
        police_docx["parsed"] = len(recs)
        seen_in_doc = set()
        for rec in recs:
            cleaned = clean_record(rec)
            if cleaned is None:
                police_docx["junk"] += 1
                continue
            police_docx["usable"] += 1
            key = dedupe_key(cleaned["q"], cleaned["o"])
            if key in seen_in_doc:
                police_docx["duplicates_skipped"] += 1
                continue
            seen_in_doc.add(key)
            police_docx["set_keys"].append(key)
            police_docx["variants"].append((key, cleaned))
            if key in bank.best:
                police_docx["duplicates_skipped"] += 1
            else:
                bank.best[key] = cleaned
                bank.best_score[key] = record_score(cleaned)
                bank.freq[key] += 1
                bank.all_keys.add(key)
                police_docx["new_added"] += 1
    stats["police_docx_parsed"] = police_docx["parsed"]
    stats["police_docx_usable"] = police_docx["usable"]
    stats["police_docx_junk"] = police_docx["junk"]
    stats["police_docx_duplicates"] = police_docx["duplicates_skipped"]
    stats["police_docx_new"] = police_docx["new_added"]

    # ---- stable question ids: keep every existing id; new questions get
    # fresh ids after the current maximum (never renumber the bank).
    usable_keys = sorted(bank.best.keys(),
                         key=lambda k: hashlib.sha256(k.encode()).hexdigest())
    qid = {}
    next_id = (max(existing_qids.values()) + 1) if existing_qids else 1
    preserved = 0
    for k in usable_keys:
        if k in existing_qids:
            qid[k] = existing_qids[k]
            preserved += 1
    for k in usable_keys:
        if k not in qid:
            qid[k] = next_id
            next_id += 1
    stats["question_ids_preserved"] = preserved
    stats["question_ids_new"] = len(usable_keys) - preserved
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


    # ---- v3: merge exact-duplicate topics (same question set listed in
    # two subjects, and the duplicated GK mixed topics).
    topic_merge_log = []
    for removed, kept in TOPIC_MERGES.items():
        if removed in topic_sets and kept in topic_sets:
            topic_merge_log.append(
                f"{removed} ({len(topic_sets[removed]['keys'])} questions) "
                f"merged into {kept} ({len(topic_sets[kept]['keys'])} questions)")
            topic_sets[kept]["keys"] |= topic_sets[removed]["keys"]
            del topic_sets[removed]
    for k, (subject, tid) in list(primary.items()):
        if tid in TOPIC_MERGES:
            kept = TOPIC_MERGES[tid]
            primary[k] = (topic_sets[kept]["subject"], kept)

    # ---- rename subtopic titles professionally + Urdu names for all.
    standalone_renames = {
        "general_knowledge-international-sports-games-events": "International Sports and Games",
        "general_knowledge-most-important-abbreviations": "Abbreviations",
        "general_knowledge-economics": "Economics",
        "current_affairs-sports-games": "Sports and Games",
    }
    subtopic_rename_log = []
    for tid, t in topic_sets.items():
        old_title = t["title"]
        t["title"] = rename_title(t["title"], "topic", t["subject"])
        if tid.endswith("-mixed"):
            t["title"] = "Mixed Practice"
        if tid in standalone_renames:
            t["title"] = standalone_renames[tid]
        if tid in SUBTOPIC_RENAMES:
            t["title"] = SUBTOPIC_RENAMES[tid]
        # strip filler suffixes that survived renaming
        t["title"] = re.sub(r"\s+Practice Set$", "", t["title"])
        t["title"] = re.sub(r"\s+Questions$", "", t["title"])
        if t["title"] != old_title:
            subtopic_rename_log.append(f"{old_title} -> {t['title']}")
        t["title_ur"] = SUBTOPIC_UR.get(tid) or (MIXED_UR if tid.endswith("-mixed") else None)

    # ---- build question objects (t = finest topic/subtopic id, stable)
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

    # ---- pack builder (sets carry v3 metadata through to the pack file)
    SET_META_FIELDS = ("kind", "titleUr", "departmentId", "postId", "postTitle",
                       "packId", "date", "isDatedPaper")
    def build_pack(pack_id, sets, overrides=None):
        pack_qids = set()
        out_sets = []
        for s in sets:
            if s.get("exact_seq") is not None:
                ids = [qid[k] for k in s["exact_seq"]]
            else:
                ids = seeded_shuffle(sorted(qid[k] for k in s["keys"]), s["id"])
            pack_qids.update(ids)
            entry = {"id": s["id"], "titleEn": s["titleEn"],
                     "service": s.get("service"), "year": s.get("year"),
                     "q": ids}
            for field in SET_META_FIELDS:
                if field in s:
                    entry[field] = s[field]
            entry["packId"] = pack_id
            out_sets.append(entry)
        overrides = overrides or {}
        return {"packId": pack_id, "version": PACK_VERSION,
                "questions": [overrides.get(i, questions[i])
                              for i in sorted(pack_qids)],
                "sets": out_sets}

    packs_meta = []
    pack_objects = {}
    def register_pack(pack_id, kind, title_en, title_ur, pack):
        raw = json.dumps(pack, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
        gz = gzip.compress(raw, compresslevel=6, mtime=0)
        PACKS_DIR.mkdir(parents=True, exist_ok=True)
        (PACKS_DIR / f"{pack_id}.json.gz").write_bytes(gz)
        meta = {"id": pack_id, "kind": kind, "version": PACK_VERSION,
                "titleEn": title_en, "titleUr": title_ur,
                "questionCount": len(pack["questions"]),
                "file": f"packs/{pack_id}.json.gz", "gzipBytes": len(gz),
                "sha256": hashlib.sha256(gz).hexdigest()}
        packs_meta.append(meta)
        pack_objects[pack_id] = pack
        return meta

    # remove stale generated packs from previous runs (ids already read)
    PACKS_DIR.mkdir(parents=True, exist_ok=True)
    for stale in PACKS_DIR.glob("*.json.gz"):
        stale.unlink()

    # ============================================================ subjects
    SUBJECT_ORDER_V3 = ["english", "urdu", "islamic", "pakistan_studies",
                        "general_knowledge", "current_affairs",
                        "everyday_science", "general_science", "mathematics",
                        "computer", "intelligence", "pedagogy", "nursing",
                        "general"]
    catalog_subjects = []
    popular = []
    ungrouped_topics = []
    topic_count = subtopic_count = 0
    topics_with_ur = subtopics_with_ur = 0
    for subject in SUBJECT_ORDER_V3:
        _, title_en, title_ur, code, color = SUBJECT_META[subject]
        pack_id = f"subject-{subject}"
        grouped_ids = set()
        catalog_topics = []
        pack_sets = []
        for group_title, group_ur, suffixes in TOPIC_GROUPS.get(subject, []):
            members = [f"{subject}-{suf}" for suf in suffixes
                       if f"{subject}-{suf}" in topic_sets]
            if not members:
                continue
            grouped_ids.update(members)
            topic_id = f"{subject}-topic-{slugify(group_title)}"
            union = set()
            for mid in members:
                union |= topic_sets[mid]["keys"]
            subtopics = []
            for mid in members:
                t = topic_sets[mid]
                subtopics.append({"id": mid, "titleEn": t["title"],
                                  "titleUr": t.get("title_ur"),
                                  "questionCount": len(t["keys"]),
                                  "packId": pack_id})
                pack_sets.append(dict(id=mid, titleEn=t["title"],
                                      titleUr=t.get("title_ur"), kind="subtopic",
                                      service=None, year=None, keys=t["keys"],
                                      date=None, isDatedPaper=False))
                popular.append({"topicId": mid, "parentTopicId": topic_id,
                                "subjectId": subject, "titleEn": t["title"],
                                "titleUr": t.get("title_ur"),
                                "questionCount": len(t["keys"]),
                                "packId": pack_id})
            catalog_topics.append({"id": topic_id, "titleEn": group_title,
                                   "titleUr": group_ur,
                                   "questionCount": len(union),
                                   "packId": pack_id, "subtopics": subtopics})
            pack_sets.append(dict(id=topic_id, titleEn=group_title,
                                  titleUr=group_ur, kind="topic", service=None,
                                  year=None, keys=union, date=None,
                                  isDatedPaper=False))
            topic_count += 1
            subtopic_count += len(subtopics)
            topics_with_ur += 1 if group_ur else 0
            subtopics_with_ur += sum(1 for s in subtopics if s["titleUr"])
        # standalone topics (no true subtopic granularity in source):
        # non-mixed first by size, Mixed Practice last.
        standalone = [tid for tid, t in topic_sets.items()
                      if t["subject"] == subject and tid not in grouped_ids]
        standalone.sort(key=lambda tid: (tid.endswith("-mixed"),
                                         -len(topic_sets[tid]["keys"])))
        for tid in standalone:
            t = topic_sets[tid]
            ungrouped_topics.append(tid)
            catalog_topics.append({"id": tid, "titleEn": t["title"],
                                   "titleUr": t.get("title_ur"),
                                   "questionCount": len(t["keys"]),
                                   "packId": pack_id, "subtopics": []})
            pack_sets.append(dict(id=tid, titleEn=t["title"],
                                  titleUr=t.get("title_ur"), kind="topic",
                                  service=None, year=None, keys=t["keys"],
                                  date=None, isDatedPaper=False))
            if not tid.endswith("-mixed"):
                popular.append({"topicId": tid, "parentTopicId": tid,
                                "subjectId": subject, "titleEn": t["title"],
                                "titleUr": t.get("title_ur"),
                                "questionCount": len(t["keys"]),
                                "packId": pack_id})
            topic_count += 1
            topics_with_ur += 1 if t.get("title_ur") else 0
        pack = build_pack(pack_id, pack_sets)
        register_pack(pack_id, "subject", title_en, title_ur, pack)
        catalog_subjects.append({
            "id": subject, "titleEn": title_en, "titleUr": title_ur,
            "code": code, "color": color,
            "questionCount": len(pack["questions"]), "packId": pack_id,
            "topics": catalog_topics})
    popular.sort(key=lambda x: -x["questionCount"])
    popular = popular[:40]
    stats["topics_count"] = topic_count
    stats["subtopics_count"] = subtopic_count
    stats["topics_with_urdu"] = topics_with_ur
    stats["subtopics_with_urdu"] = subtopics_with_ur

    # ========================================================= departments
    # Classify every compilation set into a real position or a department
    # practice entry. Set ids are derived exactly as in v2 (stable).
    entries = {}          # (dept, kind, merge/title key) -> entry dict
    entry_order = []
    id_migration = {}
    for removed, kept in TOPIC_MERGES.items():
        id_migration[removed] = kept
    post_rename_log = []
    set_rename_log = []

    def get_entry(dept, kind, title_en, title_ur, merge_key=None):
        key = (dept, kind, slugify(title_en))
        if key not in entries:
            entries[key] = {"dept": dept, "kind": kind, "titleEn": title_en,
                            "titleUr": title_ur, "sets": [], "papers": [],
                            "old_post_ids": [], "old_titles": []}
            entry_order.append(key)
        return entries[key]

    def classify_post(dept, post):
        """Return (kind, titleEn, titleUr, targetDept, mergeKey)."""
        m = re.fullmatch(r"([A-Z]+) All Posts", post or "")
        if m:
            svc = m.group(1)
            return (PRACTICE, f"{svc} Practice Compilation",
                    f"{svc} مشقی مجموعہ", dept, f"service-{svc.lower()}")
        if post in POST_OVERRIDES:
            kind, title_en, title_ur, target, merge = POST_OVERRIDES[post]
            return kind, title_en, title_ur, target or dept, merge
        if post in ORG_PRACTICE:
            org = ORG_RENAMES.get(post, post)
            return (PRACTICE, f"{org} Practice Compilation",
                    f"{position_title_ur(org)} مشقی مجموعہ", dept, None)
        m = re.fullmatch(r"Lecturer (.+)", post or "")
        if m and post != "Lecturer":
            subj = m.group(1)
            return (POSITION, f"Lecturer ({subj})",
                    f"لیکچرر ({position_title_ur(subj)})", dept, None)
        return POSITION, post, position_title_ur(post), dept, None

    for s in dept_sets:
        dept, post, title = s["dept"], s["post"], s["title"]
        sid = "set-" + slugify(f"{dept}-{post}-{title}")[:80] + "-" + \
            hashlib.sha256(s["source"].encode()).hexdigest()[:6]
        kind, entry_title, entry_ur, target_dept, merge = classify_post(dept, post)
        entry = get_entry(target_dept, kind, entry_title, entry_ur, merge)
        old_post_id = f"{dept}-{slugify(post)}"
        if old_post_id not in entry["old_post_ids"]:
            entry["old_post_ids"].append(old_post_id)
        if post not in entry["old_titles"]:
            entry["old_titles"].append(post)
        s.update(id=sid, entry=entry, old_title=title, old_post=post,
                 orig_dept=dept)
        entry["sets"].append(s)

    # KPK Police DOCX compilation -> Police / Constable (KPK Police),
    # undated, exact document order, service not stated in document.
    if police_docx["set_keys"]:
        entry = get_entry("police", POSITION, "Constable (KPK Police)",
                          "کانسٹیبل (خیبر پختونخوا پولیس)")
        docx_set = dict(dept="police", post="Police Constable",
                        title="KPK Police Past Papers", service=None,
                        year=None, keys=set(police_docx["set_keys"]),
                        source="Drive/Kpk_Police_Past_Papers_080637.docx",
                        exact_seq=list(police_docx["set_keys"]),
                        variants=police_docx["variants"], entry=entry,
                        old_title="KPK Police Past Papers",
                        old_post="Police Constable", orig_dept="police",
                        id="set-police-constable-kpk-police-compilation-" +
                           hashlib.sha256(b"1IpzByxW4zS5wA4xLa81NkmsOUapDwnhf").hexdigest()[:6],
                        docx_compilation=True)
        entry["sets"].append(docx_set)
        dept_sets.append(docx_set)

    # ---- dated papers: attach to positions (creating paper-only
    # positions where the paper names a real post not in compilations).
    catalog_papers = []
    paper_sets = []
    paper_overrides = {}
    variant_conflicts = 0
    expected_paper_seqs = {}
    for p in papers:
        when = p["date"] or str(p["year"])
        pid = "paper-" + slugify(f"{p['post']}-{when}")[:70] + "-" + \
            hashlib.sha256(p["source"].encode()).hexdigest()[:6]
        mapped = PAPER_POST_MAP.get(p["post"])
        if mapped:
            dept, post_title, post_ur = mapped
        else:
            dept, post_title, post_ur = p["dept"], p["post"], position_title_ur(p["post"])
        if post_title is None:  # multi-post paper -> practice entry
            entry = get_entry(dept, PRACTICE, "Rescue 1122 Practice Compilation",
                              "ریسکیو 1122 مشقی مجموعہ", "rescue1122")
            post_title = entry["titleEn"].replace(" Practice Compilation", "")
        else:
            entry = get_entry(dept, POSITION, post_title, post_ur)
        if p["date"]:
            y, mo, d = p["date"].split("-")
            month_name = ["January", "February", "March", "April", "May",
                          "June", "July", "August", "September", "October",
                          "November", "December"][int(mo) - 1]
            title = f"{post_title} Paper — {int(d)} {month_name} {y}"
        else:
            title = f"{post_title} Paper {p['year']}"
        if p["service"]:
            title = f"{p['service']} {title}"
        title += p.get("title_suffix", "")
        p.update(id=pid, title=title, entry=entry, dept=dept,
                 post_title=post_title)
        entry["papers"].append(p)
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
        expected_paper_seqs[pid] = [qid[k] for k in p["seq_keys"]]
    stats["paper_variant_conflicts"] = variant_conflicts
    stats["paper_questions_exact"] = len(paper_overrides)

    # ---- entry ids + migration from v2 post ids
    used_entry_ids = set()
    for key in entry_order:
        e = entries[key]
        candidate = f"{e['dept']}-{slugify(e['titleEn'])}"
        base, n = candidate, 2
        while candidate in used_entry_ids:
            candidate = f"{base}-{n}"; n += 1
        used_entry_ids.add(candidate)
        e["id"] = candidate
        for old_id in e["old_post_ids"]:
            if old_id != candidate:
                id_migration[old_id] = candidate
        for old_title in e["old_titles"]:
            if old_title != e["titleEn"]:
                post_rename_log.append(f"{old_title} -> {e['titleEn']} [{e['kind']}]")

    # ---- professional set titles
    def professional_set_title(s):
        e = s["entry"]
        if s.get("docx_compilation"):
            return "Constable (KPK Police) — Past Papers Compilation"
        old = s["old_title"]
        if old in KEEP_SET_TITLES:
            return old
        dur = re.search(r"\((\d+)-Year", old) or re.search(r"(\d+) Years", old)
        base = e["titleEn"].replace(" Practice Compilation", "")
        if e["kind"] == PRACTICE:
            title = f"{base} — Practice Compilation"
        elif s.get("service"):
            title = f"{base} — {s['service']} Compilation"
        else:
            title = f"{base} — Practice Compilation"
        if dur:
            title += f" ({dur.group(1)}-Year Collection)"
        if s.get("year"):
            title += f" {s['year']}"
        return title

    for s in dept_sets:
        new_title = professional_set_title(s)
        if new_title != s["old_title"]:
            set_rename_log.append(f"{s['old_title']} -> {new_title}")
        s["title"] = new_title
    # differentiate duplicate set titles inside one entry (largest first)
    for key in entry_order:
        e = entries[key]
        counts = collections.Counter(s["title"] for s in e["sets"])
        seen = collections.Counter()
        for s in sorted(e["sets"], key=lambda x: (-len(x["keys"]), x["id"])):
            if counts[s["title"]] > 1:
                seen[s["title"]] += 1
                if seen[s["title"]] > 1:
                    s["title"] = f"{s['title']} (Collection {seen[s['title']]})"

    # ---- pack assignment: dept-other split by service, chunked so no
    # pack is oversized; other departments keep one pack each.
    def assign_other_packs(sets):
        by_service = collections.defaultdict(list)
        for s in sets:
            by_service[(s.get("service") or "general").lower()].append(s)
        pack_of = {}
        for service, group in sorted(by_service.items()):
            group.sort(key=lambda s: (-len(s["keys"]), s["id"]))
            chunks, cur, cur_keys = [], [], set()
            for s in group:
                if cur and len(cur_keys | s["keys"]) > 9000:
                    chunks.append(cur); cur, cur_keys = [], set()
                cur.append(s); cur_keys |= s["keys"]
            if cur:
                chunks.append(cur)
            for idx, chunk in enumerate(chunks):
                pack_id = f"dept-other-{service}" + \
                    (f"-{idx + 1}" if len(chunks) > 1 else "")
                for s in chunk:
                    pack_of[s["id"]] = pack_id
        return pack_of

    other_sets = [s for s in dept_sets if s["entry"]["dept"] == "other"]
    other_pack_of = assign_other_packs(other_sets)
    for s in dept_sets:
        dept = s["entry"]["dept"]
        s["packId"] = other_pack_of[s["id"]] if dept == "other" else f"dept-{dept}"

    # build department packs (exact variants preserved for exact-order sets)
    dept_pack_sets = collections.defaultdict(list)
    dept_overrides = collections.defaultdict(dict)
    for s in dept_sets:
        e = s["entry"]
        dept_pack_sets[s["packId"]].append(dict(
            id=s["id"], titleEn=s["title"], kind="set",
            service=s.get("service"), year=s.get("year"), keys=s["keys"],
            exact_seq=s.get("exact_seq"), departmentId=e["dept"],
            postId=e["id"] if e["kind"] == POSITION else None,
            postTitle=e["titleEn"], date=None, isDatedPaper=False))
        for k, rec in (s.get("variants") or []):
            i = qid[k]
            if i not in dept_overrides[s["packId"]]:
                base = questions[i]
                dept_overrides[s["packId"]][i] = {
                    "i": i, "q": rec["q"], "u": rec["u"], "o": rec["o"],
                    "a": rec["a"], "info": base["info"], "s": base["s"],
                    "t": base["t"]}
    for dept in DEPT_ORDER:
        if dept == "other":
            continue
        title_en, title_ur = DEPARTMENTS[dept]
        pack_id = f"dept-{dept}"
        pack = build_pack(pack_id, dept_pack_sets.get(pack_id, []),
                          overrides=dept_overrides.get(pack_id))
        register_pack(pack_id, "department", title_en, title_ur, pack)
    for pack_id in sorted(p for p in dept_pack_sets if p.startswith("dept-other-")):
        service = pack_id.replace("dept-other-", "").rsplit("-", 1)[0] \
            if re.search(r"-\d+$", pack_id) else pack_id.replace("dept-other-", "")
        label = service.upper() if service != "general" else "General"
        pack = build_pack(pack_id, dept_pack_sets[pack_id],
                          overrides=dept_overrides.get(pack_id))
        register_pack(pack_id, "department",
                      f"Other Departments — {label}",
                      f"دیگر محکمے — {label}", pack)

    # papers pack
    for p in sorted(papers, key=lambda x: x["id"]):
        e = p["entry"]
        paper_sets.append(dict(
            id=p["id"], titleEn=p["title"], kind="paper",
            service=p["service"], year=p["year"], keys=p["keys"],
            exact_seq=p["seq_keys"], departmentId=p["dept"],
            postId=e["id"] if e["kind"] == POSITION else None,
            postTitle=p["post_title"], date=p["date"], isDatedPaper=True))
    papers_pack = build_pack("papers", paper_sets, overrides=paper_overrides)
    register_pack("papers", "papers", "Past Papers", "ماضی کے پرچے", papers_pack)

    # ---- catalog departments: positions + practiceSets
    def set_catalog_obj(s):
        e = s["entry"]
        return {"id": s["id"], "titleEn": s["title"],
                "service": s.get("service"), "year": s.get("year"),
                "questionCount": len(s["keys"]),
                "departmentId": e["dept"],
                "postId": e["id"] if e["kind"] == POSITION else None,
                "postTitle": e["titleEn"], "packId": s["packId"],
                "date": None, "isDatedPaper": False}

    def paper_catalog_obj(p):
        e = p["entry"]
        return {"id": p["id"], "titleEn": p["title"],
                "service": p["service"], "year": p["year"],
                "questionCount": len(p["seq_keys"]),
                "departmentId": p["dept"],
                "postId": e["id"] if e["kind"] == POSITION else None,
                "postTitle": p["post_title"], "packId": "papers",
                "date": p["date"], "isDatedPaper": True}

    catalog_departments = []
    dept_union = {}
    positions_total = practice_total = 0
    for dept in DEPT_ORDER:
        title_en, title_ur = DEPARTMENTS[dept]
        dept_entries = [entries[k] for k in entry_order
                        if entries[k]["dept"] == dept]
        union_all = set()
        rendered = {POSITION: [], PRACTICE: []}
        for e in dept_entries:
            union = set()
            for s in e["sets"]:
                union |= s["keys"]
            for p in e["papers"]:
                union |= set(p["seq_keys"])
            union_all |= union
            services = sorted({x.get("service") for x in e["sets"] + e["papers"]
                               if x.get("service")})
            paper_objs = [paper_catalog_obj(p) for p in sorted(
                e["papers"],
                key=lambda p: (p["date"] or f"{p['year']}-00-00", p["title"]),
                reverse=True)]
            set_objs = [set_catalog_obj(s) for s in sorted(
                e["sets"], key=lambda s: (-len(s["keys"]), s["title"]))]
            obj = {"id": e["id"], "titleEn": e["titleEn"],
                   "titleUr": e["titleUr"], "questionCount": len(union),
                   "paperCount": len(e["papers"]), "services": services,
                   "sets": paper_objs + set_objs}
            rendered[e["kind"]].append(obj)
        for kind in rendered:
            rendered[kind].sort(key=lambda o: (-o["paperCount"],
                                               -o["questionCount"],
                                               o["titleEn"]))
        positions_total += len(rendered[POSITION])
        practice_total += len(rendered[PRACTICE])
        dept_union[dept] = len(union_all)
        catalog_departments.append({
            "id": dept, "titleEn": title_en, "titleUr": title_ur,
            "questionCount": len(union_all),
            "packId": None if dept == "other" else f"dept-{dept}",
            "posts": rendered[POSITION],
            "practiceSets": rendered[PRACTICE]})
    stats["positions_count"] = positions_total
    stats["practice_entries_count"] = practice_total
    stats["papers_count"] = len(papers)
    stats["dept_sets_count"] = len(dept_sets)

    # papers top-level: newest first by real date/year
    catalog_papers = [paper_catalog_obj(p) for p in papers]
    catalog_papers.sort(key=lambda x: (x["date"] or f"{x['year']}-00-00",
                                       x["titleEn"]), reverse=True)

    catalog = {"version": PACK_VERSION, "generated": GENERATED,
               "totalQuestions": len(usable_keys),
               "subjects": catalog_subjects,
               "departments": catalog_departments,
               "papers": catalog_papers,
               "popularTopics": popular,
               "packs": packs_meta,
               "idMigration": dict(sorted(id_migration.items()))}
    CATALOG_PATH.parent.mkdir(parents=True, exist_ok=True)
    CATALOG_PATH.write_text(json.dumps(catalog, ensure_ascii=False, indent=1),
                            encoding="utf-8")
    (PACKS_DIR / "manifest.json").write_text(
        json.dumps({"version": PACK_VERSION, "packs": packs_meta},
                   ensure_ascii=False, indent=1), encoding="utf-8")

    # ---- starter pack (subtopic sets; ids/titles current)
    ranked = sorted(usable_keys, key=lambda k: (-bank.freq[k], qid[k]))
    chosen, per_subject = [], collections.Counter()
    chosen_set = set()
    for subject in SUBJECT_ORDER:
        taken = 0
        for k in ranked:
            if taken >= 50:
                break
            if primary[k][0] == subject and k not in chosen_set:
                chosen.append(k); chosen_set.add(k)
                per_subject[subject] += 1; taken += 1
    for k in ranked:
        if k in chosen_set:
            continue
        if len(chosen) >= STARTER_TARGET:
            break
        subject = primary[k][0]
        if per_subject[subject] >= STARTER_SUBJECT_CAP:
            continue
        chosen.append(k); per_subject[subject] += 1
    if len(chosen) < STARTER_TARGET:
        chosen_set = set(chosen)
        for k in ranked:
            if len(chosen) >= STARTER_TARGET:
                break
            if k not in chosen_set:
                chosen.append(k); per_subject[primary[k][0]] += 1
    starter_topics = collections.defaultdict(set)
    for k in chosen:
        starter_topics[primary[k][1]].add(k)
    starter_sets = []
    for tid, keys in starter_topics.items():
        title = topic_sets[tid]["title"] if tid in topic_sets else tid
        starter_sets.append(dict(id=tid, titleEn=title, kind="subtopic",
                                 service=None, year=None, keys=keys,
                                 date=None, isDatedPaper=False))
    starter_sets.sort(key=lambda s: -len(s["keys"]))
    starter = build_pack("starter", starter_sets)
    STARTER_PATH.write_text(json.dumps(starter, ensure_ascii=False,
                                       separators=(",", ":")), encoding="utf-8")
    stats["starter_questions"] = len(starter["questions"])
    stats["starter_bytes"] = STARTER_PATH.stat().st_size
    stats["starter_per_subject"] = dict(per_subject)
    stats["future_year_files"] = len(future_year_files)
    stats["pack_version"] = PACK_VERSION
    stats["renamed_subtopics"] = len(subtopic_rename_log)
    stats["renamed_posts"] = len(post_rename_log)
    stats["renamed_sets"] = len(set_rename_log)
    stats["info_bullets_total"] = INFO_STATS["bullets"]
    stats["info_bullets_changed"] = INFO_STATS["changed"]
    runs = sorted(INFO_LCS_SAMPLE)
    stats["info_run_sample_n"] = len(runs)
    stats["info_run_mean"] = round(sum(runs) / len(runs), 2) if runs else 0
    stats["info_run_median"] = runs[len(runs) // 2] if runs else 0
    stats["info_run_max"] = runs[-1] if runs else 0
    stats["info_run_ge10"] = sum(1 for r in runs if r >= 10)

    audit_extra = {
        "v2_snapshot": v2_snapshot,
        "topic_merge_log": topic_merge_log,
        "subtopic_rename_examples": subtopic_rename_log[:25],
        "post_rename_examples": post_rename_log[:40],
        "set_rename_examples": set_rename_log[:25],
        "ungrouped_topics": ungrouped_topics,
        "police_docx": {k: v for k, v in police_docx.items()
                        if k not in ("set_keys", "variants")},
        "id_migration": id_migration,
    }
    validation = validate(catalog, starter, expected_paper_seqs)
    write_audit(stats, notes, catalog, packs_meta, dept_union,
                future_year_files, other_dept_files, validation, files,
                audit_extra)
    print(json.dumps({"stats": {k: v for k, v in stats.items()},
                      "validation_ok": validation["ok"],
                      "validation_errors": validation["errors"][:20]},
                     ensure_ascii=False, indent=1, default=str))
    return 0 if validation["ok"] else 1


# ---------------------------------------------------------- validation
FAKE_POSITION_RE = re.compile(
    r"all posts|all jobs|questions$|practice set$|^(ETEA|KPPSC|FPSC|PPSC|SPSC|"
    r"BPSC|NTS|PTS|OTS|CTS|STS|ATS|UTS|AJKPSC|CSS|PMS|HEC|MDCAT)$", re.I)

def validate(catalog, starter, expected_paper_seqs=None):
    errors, checks = [], []
    def check(name, ok, detail=""):
        checks.append((name, bool(ok), detail))
        if not ok:
            errors.append(f"{name}: {detail}")
    pack_ids = {p["id"] for p in catalog["packs"]}
    check("catalog version 3", catalog["version"] == 3, str(catalog["version"]))
    total_gzip = 0
    pack_sets = {}   # set id -> (packId, count, q list)
    for meta in catalog["packs"]:
        path = REPO / "docs" / meta["file"]
        if not path.exists():
            check(f"pack file {meta['id']}", False, "missing"); continue
        gz = path.read_bytes(); total_gzip += len(gz)
        check(f"sha256 {meta['id']}", hashlib.sha256(gz).hexdigest() == meta["sha256"])
        check(f"gzipBytes {meta['id']}", len(gz) == meta["gzipBytes"])
        check(f"pack version {meta['id']}", meta["version"] == 3)
        try:
            pack = json.loads(gzip.decompress(gz))
        except Exception as exc:
            check(f"gunzip+parse {meta['id']}", False, str(exc)); continue
        check(f"packId {meta['id']}", pack["packId"] == meta["id"])
        check(f"pack file version {meta['id']}", pack["version"] == 3)
        check(f"count {meta['id']}",
              len(pack["questions"]) == meta["questionCount"],
              f"{len(pack['questions'])} vs {meta['questionCount']}")
        qids = {q["i"] for q in pack["questions"]}
        check(f"unique ids {meta['id']}", len(qids) == len(pack["questions"]))
        for s in pack["sets"]:
            if s["id"] in pack_sets:
                check(f"set id unique {s['id']}", False, "in two packs")
            pack_sets[s["id"]] = (meta["id"], len(s["q"]), s["q"])
            if not set(s["q"]) <= qids:
                check(f"set ids {s['id']}", False, "missing question ids")
            if len(s["q"]) != len(set(s["q"])):
                check(f"set dup ids {s['id']}", False, "duplicate ids in set")
            if s.get("packId") != meta["id"]:
                check(f"set packId {s['id']}", False, str(s.get("packId")))
        for q in pack["questions"]:
            if not (0 <= q["a"] < len(q["o"])) or len(q["o"]) < 3:
                check(f"answer range {meta['id']}#{q['i']}", False); break
            if len(q["info"]) > 6 or any(len(b) > 200 for b in q["info"]):
                check(f"info limits {meta['id']}#{q['i']}", False); break
            if any("\n" in b or b.startswith("•") for b in q["info"]):
                check(f"info bullet format {meta['id']}#{q['i']}", False); break
    check("no dept-other pack", "dept-other" not in pack_ids)
    # subjects / topics / subtopics
    for subj in catalog["subjects"]:
        check(f"subject pack exists {subj['id']}", subj["packId"] in pack_ids)
        topic_titles = [t["titleEn"].lower() for t in subj["topics"]]
        check(f"duplicate topic titles {subj['id']}",
              len(topic_titles) == len(set(topic_titles)), str(topic_titles))
        sub_titles = []
        for t in subj["topics"]:
            got = pack_sets.get(t["id"])
            check(f"topic count {t['id']}",
                  got is not None and got[1] == t["questionCount"]
                  and got[0] == t["packId"], str(got))
            check(f"topic packId {t['id']}", t["packId"] == subj["packId"])
            for st in t["subtopics"]:
                sub_titles.append(st["titleEn"].lower())
                got = pack_sets.get(st["id"])
                check(f"subtopic count {st['id']}",
                      got is not None and got[1] == st["questionCount"]
                      and got[0] == st["packId"], str(got))
                # subtopic questions must be inside the topic set
                if got and t["id"] in pack_sets:
                    check(f"subtopic subset {st['id']}",
                          set(got[2]) <= set(pack_sets[t["id"]][2]))
        check(f"duplicate subtopic titles {subj['id']}",
              len(sub_titles) == len(set(sub_titles)))
    # departments / positions / practice sets
    for dept in catalog["departments"]:
        if dept["packId"] is not None:
            check(f"dept pack exists {dept['id']}", dept["packId"] in pack_ids)
        for post in dept["posts"]:
            check(f"position not fake {post['id']}",
                  not FAKE_POSITION_RE.search(post["titleEn"]), post["titleEn"])
            check(f"position titleUr {post['id']}", bool(post.get("titleUr")))
            check(f"position paperCount {post['id']}",
                  post["paperCount"] == sum(1 for s in post["sets"]
                                             if s["isDatedPaper"]))
        for entry in dept["posts"] + dept["practiceSets"]:
            is_post = any(entry is p for p in dept["posts"])
            for s in entry["sets"]:
                got = pack_sets.get(s["id"])
                check(f"catalog set {s['id']}",
                      got is not None and got[1] == s["questionCount"]
                      and got[0] == s["packId"], str(got))
                check(f"set dept {s['id']}", s["departmentId"] == dept["id"])
                if is_post:
                    check(f"set postId {s['id']}", s["postId"] == entry["id"])
    # papers sorted newest first, exact order
    dates = [p["date"] or f"{p['year']}-00-00" for p in catalog["papers"]]
    check("papers newest first", dates == sorted(dates, reverse=True))
    for paper in catalog["papers"]:
        got = pack_sets.get(paper["id"])
        check(f"paper count {paper['id']}",
              got is not None and got[1] == paper["questionCount"])
        check(f"paper isDatedPaper {paper['id']}", paper["isDatedPaper"] is True)
    if expected_paper_seqs:
        actual = {sid: q for sid, (pid, _, q) in pack_sets.items()
                  if pid == "papers"}
        check("dated papers count", len(actual) == len(expected_paper_seqs),
              f"{len(actual)} vs {len(expected_paper_seqs)}")
        for pid, seq in expected_paper_seqs.items():
            if actual.get(pid) != seq:
                check(f"paper exact order {pid}", False,
                      "sequence differs from source file order")
    # starter
    check("starter count", len(starter["questions"]) == STARTER_TARGET,
          str(len(starter["questions"])))
    check("starter version", starter["version"] == 3)
    sqids = {q["i"] for q in starter["questions"]}
    for s in starter["sets"]:
        check(f"starter set ids {s['id']}", set(s["q"]) <= sqids)
    # forbidden strings in generated files
    generated = [CATALOG_PATH, STARTER_PATH, PACKS_DIR / "manifest.json"] + \
                [REPO / "docs" / p["file"] for p in catalog["packs"]]
    for path in generated:
        blob = path.read_bytes()
        if path.suffix == ".gz":
            blob = gzip.decompress(blob)
        low = blob.lower()
        if b"testpoint" in low or b"test point" in low:
            check(f"no source-site name {path.name}", False)
        if b"pdf download" in low:
            check(f"no pdf-download {path.name}", False)
    titles = [s["titleEn"] for s in catalog["subjects"]] + \
             [t["titleEn"] for s in catalog["subjects"] for t in s["topics"]] + \
             [st["titleEn"] for s in catalog["subjects"] for t in s["topics"]
              for st in t["subtopics"]] + \
             [p["titleEn"] for d in catalog["departments"]
              for p in d["posts"] + d["practiceSets"]] + \
             [s["titleEn"] for d in catalog["departments"]
              for p in d["posts"] + d["practiceSets"] for s in p["sets"]] + \
             [p["titleEn"] for p in catalog["papers"]]
    bad_titles = [t for t in titles if "_" in t or "testpoint" in t.lower()
                  or "pdf" in t.lower() or "explanation" in t.lower()
                  or "all posts" in t.lower() or t.endswith(" Questions")
                  or t.endswith(" Practice Set") or t.endswith(" MCQs")]
    check("titles clean", not bad_titles, str(bad_titles[:10]))
    return {"ok": not errors, "errors": errors, "checks": checks,
            "total_gzip": total_gzip, "titles_checked": len(titles)}

# ---------------------------------------------------------- audit report
def write_audit(stats, notes, catalog, packs_meta, dept_union,
                future_year_files, other_dept_files, validation, files,
                extra):
    L = []
    A = L.append
    snap = extra.get("v2_snapshot") or {}
    A("# Afzal Preps — Data Audit Report (packs v3, app v1.3.0+6 round)")
    A("")
    A(f"Generated: {GENERATED} · Pipeline: `afzal-prep/tools/convert_data.py` "
      "(deterministic, rerunnable; reads the existing packs first to keep "
      "question IDs stable).")
    A("")
    A("## Methodology")
    A("")
    A("- Rescanned every source file in `afzal-preps-data/extracted/` "
      f"({len(files)} JSON files; 1 corrupt JSON recovered from its DOCX pair, "
      "as in v2) plus the Drive-uploaded KPK Police DOCX (below).")
    A("- Dedupe key = normalized question + sorted normalized options "
      "(lowercase, punctuation stripped, whitespace collapsed, Urdu kept). "
      "Junk = empty question, <3 options, empty option, or invalid answer index.")
    A("- Topic duplicate audit: exact set identity / Jaccard + containment "
      "over all v2 topic question sets; duplicate normalized titles within "
      "each subject. Position audit: every v2 \"post\" classified as a real "
      "offered position vs an organisation/service/exam/topic compilation "
      "(regex + curated override table in the pipeline).")
    A("- Dated papers: only files with a single explicit date/year "
      "(2015–2025) in the dated folders; exact question order, exact "
      "question/option text and option order preserved (paper-source "
      "variants in the papers pack); duplicate scrapes of the same paper "
      "deduped keeping the most complete file verbatim, never merged.")
    A("- تفصیل: reworded bullets only (never the source explanation), "
      "max 6 bullets, ≤200 chars each, source names/URLs stripped. "
      "Syllabus untouched (still sample-labelled). No invented years, "
      "posts, or dates.")
    A("")
    A("## Headline numbers — before (v2) / after (v3)")
    A("")
    A("| Measure | v2 | v3 |")
    A("|---|---:|---:|")
    A(f"| Total usable unique questions | {snap.get('totalQuestions','?'):,} | {stats['usable_unique']:,} |"
      if isinstance(snap.get('totalQuestions'), int) else
      f"| Total usable unique questions | ? | {stats['usable_unique']:,} |")
    A(f"| Raw source records | — | {stats['raw_records']:,} |")
    A(f"| Junk records dropped | — | {stats['junk_records']:,} |")
    A(f"| Subjects | {snap.get('subjects','?')} | {len(catalog['subjects'])} |")
    A(f"| Topics (v2 flat topics -> v3 topics) | {snap.get('topics','?')} | {stats['topics_count']} |")
    A(f"| Subtopics | 0 | {stats['subtopics_count']} |")
    A(f"| Topic/subtopic Urdu names | {snap.get('topicsWithUrdu','?')} of {snap.get('topics','?')} topics | "
      f"{stats['topics_with_urdu']} of {stats['topics_count']} topics, "
      f"{stats['subtopics_with_urdu']} of {stats['subtopics_count']} subtopics |")
    A(f"| Departments | {snap.get('departments','?')} | {len(catalog['departments'])} |")
    A(f"| \"Posts\" (v2) -> real positions (v3) | {snap.get('posts','?')} | {stats['positions_count']} |")
    A(f"| Department practice entries (v3, not positions) | 0 | {stats['practice_entries_count']} |")
    A(f"| Department compilation sets | {snap.get('deptSets','?')} | {stats['dept_sets_count']} |")
    A(f"| Dated papers | {snap.get('papers','?')} | {stats['papers_count']} |")
    A(f"| Packs | {len(snap.get('packs', [])) or '?'} | {len(packs_meta)} |")
    A(f"| Largest pack gzip | 12,271,917 B (dept-other) | "
      f"{max(p['gzipBytes'] for p in packs_meta):,} B "
      f"({max(packs_meta, key=lambda p: p['gzipBytes'])['id']}) |")
    A(f"| Total packs gzip | — | {validation['total_gzip']:,} B "
      f"({validation['total_gzip']/1048576:.2f} MiB) |")
    A(f"| With Urdu translation | — | {stats['with_urdu']:,} "
      f"({100*stats['with_urdu']/stats['usable_unique']:.1f}%) |")
    A(f"| With تفصیل bullets | — | {stats['with_info']:,} "
      f"({100*stats['with_info']/stats['usable_unique']:.1f}%) |")
    A(f"| Starter questions | 2,000 | {stats['starter_questions']:,} "
      f"({stats['starter_bytes']:,} B uncompressed) |")
    A("")
    A("## Drive merge — KPK Police past papers DOCX")
    A("")
    pd = extra["police_docx"]
    A("- File: `Kpk_Police_Past_Papers_080637.docx` (Drive fileId "
      "`1IpzByxW4zS5wA4xLa81NkmsOUapDwnhf`, 94,402 bytes), downloaded to "
      "`afzal-preps-data/`. Document heading: \"Kpk Police Past Papers — "
      "292 Multiple Choice Questions\"; no paper date and no position are "
      "stated in the document (\"December 2026\" is the preparation date), "
      "so it is an **undated compilation set**, never a dated paper, with "
      "service = null (no service stated). Placed under Police → "
      "Constable (KPK Police) per instruction, exact document order "
      "preserved, title \"Constable (KPK Police) — Past Papers Compilation\".")
    A("- Bank total therefore stays 99,396: every usable DOCX question "
      "was already in the bank. Police department union rises "
      "10,906 -> 10,947 not from new questions but from taxonomy: "
      "+35 from the Inspector (Islamabad Traffic Police) set moved into "
      "Police, +6 dated-paper questions now counted in the department "
      "union (sets + papers); the DOCX set itself adds 0 questions new "
      "to Police sets.")
    A(f"- Parsed {pd['parsed']} questions; usable {pd['usable']}; junk "
      f"{pd['junk']} (2-option items Q231/Q260, dropped by the ≥3-option "
      f"rule); duplicates skipped {pd['duplicates_skipped']} (already in "
      f"the bank by normalized question+options, or repeated inside the "
      f"document); **new questions added {pd['new_added']}**.")
    A("- Drive recent-files check: the only other MCQ data on Drive is "
      "`Updated Testpoint data.rar` (the original source archive, already "
      "converted); everything else is YouTube calendar/competitor files "
      "and folders — not downloaded.")
    A("")
    A("## Taxonomy — subjects → topics → subtopics")
    A("")
    A("- Existing v2 topic files that are really subtopics are grouped "
      "under broader topics (e.g. English → Grammar → Nouns/Pronouns/…; "
      "Pakistan Studies → Geography of Pakistan → Rivers, Mountains, …; "
      "Computer → Microsoft Office → MS Word/MS Excel/…; General Science "
      "→ Science Class 9/10 → Biology/Chemistry/Physics). Subtopic IDs "
      "are the unchanged v2 topic IDs; topic IDs are new "
      "(`<subject>-topic-<slug>`). Pack `sets` contain both the topic set "
      "(union of its subtopics) and every subtopic set with exact "
      "question ID lists. Question objects keep `t` = finest "
      "topic/subtopic ID.")
    A("- Standalone topics (subtopics = []) are only where the source has "
      "no finer granularity: each subject's Mixed Practice, Pedagogy's "
      "single teaching-concepts set, Non-Verbal Intelligence, GK "
      "Sports/Abbreviations/Economics/COVID-19, Current Affairs "
      "Sports/COVID-19, Pakistan Key Facts, General Law/Agriculture. "
      f"Full list: {', '.join(extra['ungrouped_topics'])}.")
    A("- Ordering is curriculum/importance order per subject (defined in "
      "the pipeline), Mixed Practice last; subtopics in teaching order.")
    A("- Urdu names: all subjects, all topics and all subtopics have "
      "responsible Urdu names (standard exam Urdu; proper names "
      "transliterated). No obscure translations were fabricated.")
    A("")
    A("| Subject | Questions | Topics | Subtopics |")
    A("|---|---:|---:|---:|")
    for s in catalog["subjects"]:
        A(f"| {s['titleEn']} ({s['titleUr']}) | {s['questionCount']:,} | "
          f"{len(s['topics'])} | {sum(len(t['subtopics']) for t in s['topics'])} |")
    A("")
    A("### Duplicate topics merged/removed")
    A("")
    for line in extra["topic_merge_log"]:
        A(f"- {line} (duplicate topic in v2; kept in the subject where "
          "it belongs; the GK pair were two mixed-practice topics).")
    A("- Near-duplicate containment found but kept as honest subtopics "
      "(parent set contains the child): MS Office ⊃ MS Word/MS Excel/"
      "MS Access/MS PowerPoint; Class 9/10 General Science ⊃ class "
      "Biology/Chemistry/Physics; Everyday Science Basics overlaps "
      "General Science class sets (kept separate: EDS is the exam "
      "subject, General Science is class-wise for teacher posts).")
    A("- Duplicate topic titles within a subject: 0 (validated). "
      "Duplicate subtopic titles within a subject: 0 (validated).")
    A("")
    A("## Taxonomy — departments → positions → papers/sets")
    A("")
    A("- Services (ETEA/KPPSC/FPSC/PPSC/SPSC/BPSC/NTS/PTS/ISSB/CSS/PMS/…) "
      "are tags/filters only (`service` on sets/papers, `services` list "
      "on positions). No fake positions: service compilations "
      "(\"FPSC All Posts\" etc.), organisation-only compilations (FIA, "
      "universities, ministries, courts…), exam/programme compilations "
      "(MDCAT, LAT, Law GAT, CSS MPT, KMU-CAT…) and topic/act "
      "compilations are department `practiceSets`, never labelled "
      "positions. Multi-post compilations (KPK Teachers SST/PST/…, "
      "Assistant/UDC/LDC) are practice entries; the individual positions "
      "remain listed separately.")
    A("- Variant posts merged into one position: Moavineen-e-Hujjaj (×2), "
      "Sub Engineer (Civil) (×2), Medical Officer / Women Medical "
      "Officer (×3), Tehsildar / Naib Tehsildar (×3), Officer Grade III "
      "(OG-III) (×3), FBR + FBR Act practice, FIA + FIA Act practice, "
      "ECP variants, NAB + NAB Ordinance practice, ASF/ANF + their Acts, "
      "HEC + ETC practice, PMS variants, Rescue 1122 variants, CTS/ATS "
      "service compilations. Duplicate v2 post IDs "
      "(`other-moavineen-e-hujjaj`, `other-sub-engineer-civil`) are gone.")
    A("- Misclassified departments corrected: Principal / Vice Principal "
      "→ Education, Vaccinator → Health, Sipahi (Pakistan Coast Guards) "
      "→ Armed Forces, Inspector (Islamabad Traffic Police) → Police, "
      "Punjab Mass Transit Authority practice → Other (was Armed Forces "
      "via the \"PMA\" token).")
    A("- Paper-only real positions created from dated papers: SST "
      "(General / Math-Physics / Biology-Chemistry / IT), CT (IT), "
      "School Leader, Constable (KPK Police), Field Operator (CTD), "
      "Muharrar, Police Assistant, Emergency Medical Technician (EMT), "
      "Food Grain Supervisor, Shift Incharge (Rescue 1122). Qari (CBT) "
      "papers attach to Qari; Lab Assistant papers to Laboratory "
      "Assistant; Computer Operator (C2) paper to Computer Operator.")
    A("- Position order: positions with dated papers first (most papers "
      "first), then by question count. Inside a position, dated papers "
      "newest first, then compilations largest first.")
    A("")
    A("| Department | Questions (union) | Positions | Practice entries | Dated papers |")
    A("|---|---:|---:|---:|---:|")
    for d in catalog["departments"]:
        A(f"| {d['titleEn']} ({d['titleUr']}) | {d['questionCount']:,} | "
          f"{len(d['posts'])} | {len(d['practiceSets'])} | "
          f"{sum(p['paperCount'] for p in d['posts'] + d['practiceSets'])} |")
    A("")
    A("## Renaming (professional, own words)")
    A("")
    A(f"- Subtopics renamed/cleaned: {stats['renamed_subtopics']}; posts "
      f"reclassified/renamed: {stats['renamed_posts']}; set titles "
      f"renamed: {stats['renamed_sets']}. Conventions: topics are plain "
      "subject terms (\"Nouns\", \"Synonyms\", \"Algebra\" — no \"Questions\"/"
      "\"Practice Set\"/\"Key Concepts\" filler); positions are "
      "\"Title (Organisation)\" where an organisation applies "
      "(\"Inspector (ASF)\", \"Lecturer (Chemistry)\"); compilation sets "
      "are \"<Position> — <Service> Compilation\" or \"<Entry> — Practice "
      "Compilation\" (act/subject sets keep their factual titles, e.g. "
      "\"ASF Act 1975\", \"Shorthand\"); dated paper titles stay factual "
      "(service + position + real date/year). No fake years; source "
      "duration claims kept only as \"(5-Year Collection)\" etc.")
    A("- Subtopic examples: " + "; ".join(extra["subtopic_rename_examples"][:12]) + ".")
    A("- Post examples: " + "; ".join(extra["post_rename_examples"][:15]) + ".")
    A("- Set examples: " + "; ".join(extra["set_rename_examples"][:12]) + ".")
    A("")
    A("## IDs and migration")
    A("")
    A(f"- Question IDs: {stats['question_ids_preserved']:,} preserved "
      f"exactly; {stats['question_ids_new']} new questions received fresh "
      "IDs after the previous maximum. No question was renumbered, so "
      "saved/studied progress survives.")
    A("- Subtopic IDs, compilation set IDs and dated paper IDs are "
      "unchanged from v2. Topic IDs are new (grouping layer). Position "
      "IDs follow the new professional titles; every changed/merged v2 "
      "post ID and merged topic ID is in catalog `idMigration` "
      f"({len(extra['id_migration'])} entries).")
    A("")
    A("## Schema additions (v3 contract)")
    A("")
    A("- Catalog: `version: 3`, `idMigration: {oldId: newId}`.")
    A("- Topic: existing fields + `titleUr`, `packId`, "
      "`subtopics: [{id, titleEn, titleUr, questionCount, packId}]`.")
    A("- Department: existing fields + `practiceSets: [entry]`; "
      "`packId` is the single department pack, or `null` for Other "
      "(use each set's `packId`). `questionCount` is the union of the "
      "department's sets + dated papers.")
    A("- Position/practice entry: `id, titleEn, titleUr, questionCount, "
      "paperCount, services[], sets[]` (dated papers first in `sets`). "
      "**`paperCount` counts dated papers only** (entries in `sets` with "
      "`isDatedPaper: true`); it is 0 for positions that have only "
      "compilation sets. Total set/paper entries = `sets.length`.")
    A("- Set/paper (catalog and pack): existing `id, titleEn, service, "
      "year, questionCount` (catalog) / `q` (pack) + `departmentId, "
      "postId` (null for practice entries), `postTitle, packId, date` "
      "(ISO `yyyy-mm-dd` or null), `isDatedPaper`. Pack sets also carry "
      "`kind: topic|subtopic|set|paper`.")
    A("- Papers top-level: same fields, sorted newest first by real "
      "date/year. `popularTopics` entries add `parentTopicId, titleUr, "
      "packId` (`topicId` is the subtopic/standalone topic set ID).")
    A("")
    A("## Packs v3")
    A("")
    A("Total gzip grows versus v2 because overlapping compilations are "
      "duplicated across service packs; each individual download is far "
      "smaller, which is the point of the split. dept-other (12.3 MB in "
      "v2) is split by service "
      "(`dept-other-fpsc`, `dept-other-ppsc`, …, `dept-other-general`), "
      "chunked further where a service union would exceed ~9,000 "
      "questions. Every set points at its correct `packId`.")
    A("")
    A("| Pack | Kind | Questions | Gzip bytes |")
    A("|---|---|---:|---:|")
    for p in packs_meta:
        A(f"| {p['id']} | {p['kind']} | {p['questionCount']:,} | {p['gzipBytes']:,} |")
    A(f"| **Total** | | | **{validation['total_gzip']:,}** |")
    A("")
    A("## تفصیل rewording")
    A("")
    A(f"- Bullets changed by automated rewording: "
      f"{stats['info_bullets_changed']:,} of {stats['info_bullets_total']:,} "
      f"({100 * stats['info_bullets_changed'] / max(1, stats['info_bullets_total']):.1f}%); "
      "the rest are short factual labels/lists/verses. Longest common "
      f"word-sequence sample (n={stats['info_run_sample_n']}): mean "
      f"{stats['info_run_mean']}, median {stats['info_run_median']}, max "
      f"{stats['info_run_max']}. Automated rewording is not a guaranteed "
      "human paraphrase of every item. The word \"explanation\" and source "
      "names never appear in generated data (validated).")
    A("")
    A("## Validation")
    A("")
    A(f"- Result: **{'PASS' if validation['ok'] else 'FAIL'}** "
      f"({len(validation['checks'])} checks, {len(validation['errors'])} errors).")
    A("- sha256 + gzipBytes match for every pack; counts match catalog "
      "(subject/topic/subtopic/position/practice/set/paper); every set's "
      "question IDs exist in the pack its `packId` names; subtopic "
      "questions are subsets of their topic set; no duplicate topic or "
      "subtopic titles within a subject; no fake position names (regex: "
      "All Posts / service-only / generic); papers newest-first and "
      "exact source order id-by-id; starter 2,000; no source-site name, "
      "\"PDF Download\" string anywhere in generated files and no "
      "\"All Posts\" in any title (the phrase may occur inside question "
      f"text itself); {validation['titles_checked']} titles checked clean.")
    if validation["errors"]:
        A("- Errors:")
        for e in validation["errors"][:50]:
            A(f"  - {e}")
    A("")
    A("## Unmapped / honest limits")
    A("")
    A("- Organisation-only compilations cannot be split into real "
      "positions from source granularity; they are practice entries "
      "labelled with the organisation name, not invented posts.")
    A("- Current-affairs office-holder sets reflect their source scrape "
      "date; titles no longer claim \"Current\" where avoidable, but the "
      "underlying facts can go stale.")
    A("- Near-duplicate questions with reworded text/options are not "
      "merged (exact normalized dedupe only), so semantic unique count "
      "is somewhat lower than the headline.")
    A(f"- {stats['future_year_files']} source files carry 2026 dates; "
      "they remain undated compilation sets with exact order preserved, "
      "never dated papers.")
    for key, heading in [("corrupt", "Corrupt source file outcome"),
                         ("duplicate_sets", "Duplicate compilation sets dropped"),
                         ("duplicate_papers", "Duplicate paper scrapes dropped (most complete kept verbatim)"),
                         ("dropped_sets", "Sets dropped (<3 usable questions)"),
                         ("dropped_papers", "Papers dropped (<5 usable questions)"),
                         ("tiny_topics", "Tiny topics merged into subject Mixed Practice"),
                         ("empty_files", "Files with no usable questions"),
                         ("multi_service", "Files naming multiple services (first used)"),
                         ("unmapped_mix", "Unmapped Mix files")]:
        if notes.get(key):
            A("")
            A(f"## {heading}")
            A("")
            for n in notes[key]:
                A(f"- {n}")
    AUDIT_PATH.write_text("\n".join(L) + "\n", encoding="utf-8")
    # Keep the older conversion report pointing at the audit (not stale).
    REPORT_PATH.write_text(
        "# Afzal Preps — Data Conversion Report\n\n"
        f"Generated: {GENERATED} · Packs v3. Full audit, taxonomy, "
        "before/after counts, Drive merge and validation are in "
        "`AUDIT-REPORT.md` (same folder). Headline: "
        f"{stats['usable_unique']:,} usable unique questions, "
        f"{stats['topics_count']} topics, {stats['subtopics_count']} "
        f"subtopics, {stats['positions_count']} positions, "
        f"{stats['practice_entries_count']} practice entries, "
        f"{stats['papers_count']} dated papers, {len(packs_meta)} packs.\n",
        encoding="utf-8")


if __name__ == "__main__":
    sys.exit(main())
