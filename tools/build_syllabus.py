#!/usr/bin/env python3
"""Build Afzal Preps syllabus.json from ETEA syllabus OCR extraction.

Input : ~/workspace/etea-syllabus/extracted/ETEA Adv/<code>_*/syllabus.json|txt
Output: assets/data/syllabus.json + docs/packs/syllabus.json (identical,
        remote-updatable copy) and an excluded-items report for human verify.

Rules (user-approved 2026-12-22):
- Syllabus ONLY from the archive; no official links/URLs anywhere.
- Publish only syllabi whose subject weights total exactly 100 and whose
  subjects are readable after normalization to standard subject names.
- Garbled rows / invalid totals are excluded and listed, never guessed.
- Curated entries already in syllabus.json (non-OCR ids) are kept, with
  their links stripped.
"""
import json
import os
import re
import sys
from collections import Counter
from datetime import date, datetime

BASE = os.path.expanduser(
    sys.argv[1] if len(sys.argv) > 1
    else "~/workspace/etea-syllabus/extracted/ETEA Adv")
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EXCLUDED_OUT = os.path.expanduser(
    sys.argv[2] if len(sys.argv) > 2
    else "~/workspace/your_files/Afzal-Preps-Syllabus-Excluded-v1.3.3.md")
TODAY = date(2026, 12, 22)

# Popular departments first, exact user order: (id, display name)
POPULAR = [
    ("police", "Police"),
    ("education", "Education / Teaching"),
    ("health", "Health"),
    ("judiciary", "Judiciary / Courts"),
    ("revenue", "Revenue"),
    ("bise", "BISE / Boards"),
    ("universities", "Universities & Colleges"),
    ("agriculture", "Agriculture & Livestock"),
    ("cw", "C&W / Roads"),
    ("local_govt", "Local Government"),
    ("excise", "Excise & Taxation"),
    ("prisons", "Prisons"),
    ("rescue1122", "Rescue 1122"),
    ("forest", "Forest & Wildlife"),
]
POPULAR_IDS = [p[0] for p in POPULAR]

DEPT_RULES = [
    ("rescue1122", r"rescue[-\s]*1122|emergency rescue"),
    ("prisons", r"prison|jail"),
    ("excise", r"excise|taxation|narcotics control"),
    ("bise", r"\bbise\b|board of intermediate|education board"),
    ("police", r"police|constable|\basi\b|sub.?inspector|levies|levy force"),
    ("judiciary", r"judge|judiciary|court|sessions|district & sessions|"
                  r"peshawar high court|judicial"),
    ("revenue", r"revenue|patwari|tehsildar|settlement|land record|"
                r"deputy commissioner|assistant commissioner|board of revenue|"
                  r"^dc\b|\bdc office\b|commissioner office"),
    ("forest", r"forest|wildlife|environment.*forest"),
    ("agriculture", r"agriculture|livestock|veterinary|fisheries|soil & water|"
                    r"soil conservation|on.?farm|dairy|poultry"),
    ("cw", r"c&w|communication & works|communications? and works|"
           r"highway|roads|pakhtunkhwa highways"),
    ("local_govt", r"local government|tehsil municipal|municipal|"
                   r"water.*sanitation|wssc|local council"),
    ("health", r"health|hospital|medical|dental|nursing|pharmacy|\bdho\b|\bmti\b|"
               r"clinical|dhq|thq|rural health|basic health|"
               r"institute of.*medical|college of dentistry|"
               r"healthcare|paramedic|vaccinator|lady health"),
    ("universities", r"university|college|institute of management|"
                     r"higher education|archives (&|and) libraries|\buet\b|"
                     r"public library"),
    ("education", r"education|elementary|secondary|school|teacher|"
                  r"\bpst\b|\bct\b|\bsst\b|\bpet\b|\bdm\b|"
                  r"directorate of education|esed"),
]

# Standard subjects: (regex, nameEn, nameUr, practice category id or '')
SUBJECT_RULES = [
    (r"english.*translation|translation.*english", "English Translation",
     "انگریزی ترجمہ", "english_language"),
    (r"urdu.*(sentence|formation|essay)|sentence formation",
     "Urdu Sentence Formation", "اردو جملے بنانا", "urdu_language"),
    (r"general knowledge.*(pak|islam)|gk\s*\(|gk/|general knowledge islamiyat|"
     r"knowledge area.*general",
     "General Knowledge (incl. Pakistan Studies & Islamiyat)",
     "عمومی معلومات", "world_knowledge"),
    (r"general knowledge|g\.?\s*knowledge|gen\.?\s*knowledge|^gk$|"
     r"general awareness", "General Knowledge", "عمومی معلومات",
     "world_knowledge"),
    (r"pak(istan)?\s*(study|studies|stdy)|pakistan affairs",
     "Pakistan Studies", "مطالعہ پاکستان", "pakistan_studies"),
    (r"islamiyat|islamic studies|islamiat|islamic",
     "Islamiyat", "اسلامیات", "islamic_studies"),
    (r"computer|information technology|\bit skills\b|basic it|"
     r"computer science|ms office|operating system|networking|"
     r"database|programming|software|hardware|auto ?cad",
     "Computer / IT", "کمپیوٹر / آئی ٹی", "computer_it"),
    (r"basic math|mathematics|maths|quantitative|mensuration|arithmetic",
     "Basic Mathematics", "بنیادی ریاضی", "mathematics"),
    (r"analytical|reasoning|\biq\b|intelligence|verbal reasoning|"
     r"logical", "Analytical Reasoning / IQ", "تجزیاتی استدلال",
     "reasoning_iq"),
    (r"pedagogy|teaching method|education.*teaching|child psychology.*"
     r"education|classroom", "Pedagogy", "تدریسیات", "education_teaching"),
    (r"current affairs", "Current Affairs", "حالاتِ حاضرہ",
     "current_affairs"),
    (r"english|verbal ability|grammar.*comprehension|communication skill.*"
     r"english", "English", "انگریزی", "english_language"),
    (r"urdu", "Urdu", "اردو", "urdu_language"),
    (r"general science|everyday science|basic science|science \(bio|"
     r"science \(biology|^science$|general & everyday",
     "General Science", "عمومی سائنس", "general_everyday_science"),
    (r"biology|botany|zoology", "Biology", "حیاتیات", "biology"),
    (r"chemistry", "Chemistry", "کیمیا", "chemistry"),
    (r"physics", "Physics", "طبیعیات", "physics"),
    (r"accounting|finance|auditing|book.?keeping|commerce",
     "Accounting & Finance", "اکاؤنٹنگ و فنانس", "accounting_finance"),
    (r"shorthand|typing|stenography|clerical|office procedure|"
     r"filing|record keeping|inventory|store keeping",
     "Clerical / Office Skills", "دفتری مہارت", "clerical_office"),
    (r"land revenue|settlement manual|land record|revenue act|"
     r"patwar|qanungo|girdawar", "Revenue / Land Records",
     "محکمہ مال", "law_constitution"),
    (r"law|constitution|legal|sharia|fiqh|jurisprudence|criminal procedure|"
     r"civil procedure|penal code|qanoon", "Law", "قانون",
     "law_constitution"),
    (r"anatomy|physiology", "Anatomy & Physiology", "تشریح و فعلیات",
     "anatomy_physiology"),
    (r"pharmacy|pharmacology|pharmaceutics", "Pharmacy", "فارمیسی",
     "pharmacy"),
    (r"nursing|midwifery|lady health|patient care", "Nursing", "نرسنگ",
     "nursing"),
    (r"blood bank|pathology|hematology|microbiology|biochemistry|"
     r"laboratory|lab technology|phlebotomy|clinical technician|"
     r"medical laboratory", "Laboratory / Pathology", "لیبارٹری",
     "laboratory_technology"),
    (r"radiology|x-?ray|ultrasound|imaging", "Radiology & Imaging",
     "ریڈیالوجی", "radiology_imaging"),
    (r"dental|dentistry", "Dental", "ڈینٹل", "dental"),
    (r"physiotherapy|rehabilitation", "Physiotherapy", "فزیوتھراپی",
     "physiotherapy"),
    (r"medicine|surgery|gynae|paeds|pediatrics|ophthalm|\beye\b|\bent\b|"
     r"anesthesia|emergency treatment|first aid|first eid|clinical",
     "Medical / Clinical", "طبی", "medical_mdcat"),
    (r"engineering|dae civil|civil technolog|electrical|mechanical|"
     r"surveying|draftsman|drawing|building construction|estimation",
     "Engineering / Technical", "انجینئرنگ", "engineering"),
    (r"agriculture|crop|horticulture|soil|irrigation|forestry|wildlife|"
     r"livestock|veterinary|animal husbandry|fisheries",
     "Agriculture / Livestock / Forestry", "زراعت و مویشی",
     "agriculture_environment"),
    (r"management|administration|public administration|project|"
     r"monitoring|evaluation|human resource|marketing|business",
     "Management & Administration", "انتظام", "business_commerce"),
    (r"sociology|social work|social mobiliz|community",
     "Social Sciences", "سماجی علوم", "social_work_sociology"),
    (r"psychology", "Psychology", "نفسیات", "psychology"),
    (r"statistics|statistical", "Statistics", "شماریات", "statistics"),
    (r"library", "Library Science", "لائبریری سائنس", "library_science"),
    (r"history", "History", "تاریخ", "history"),
    (r"geography", "Geography", "جغرافیہ", "geography"),
    (r"political science|international relation|pakistan affairs.*politic",
     "Political Science", "سیاسیات", "political_science_ir"),
    (r"economics|banking", "Economics & Banking", "معاشیات و بینکاری",
     "banking_economics"),
    (r"social studies", "Social Studies", "معاشرتی علوم",
     "pakistan_studies"),
    (r"relevant subject|technical subject|subject specialist|post related|"
     r"relevant knowledge|^diploma$|^general$|^knowledge$|"
     r"subject \(|diploma related|professional subject|core subject|"
     r"related subject|subject knowledge|subject area|knowledge area|"
     r"field related|trade related|skill test|practical",
     "Relevant Subject", "متعلقہ مضمون", ""),
]

HEADER_SUBJECTS = re.compile(
    r"^(title of post|name of post|contents?|weightages?|s\.?\s*no\.?|"
    r"knowledge area|passing marks|total marks|test contents|"
    r"subject contents|contents? weightage|post contents|"
    r"title of posts? contents|name of posts? with bps.*|"
    r"contents? weightage.*|weightage.*contents?)$", re.I)
HEADER_POSTS = re.compile(
    r"^(weightages?|s\.?\s*no\.?|test contents|contents?|"
    r"title of post.*|name of post.*|part [ab].*|\(?bps[-\s]?\d+\)?|"
    r"\(?bs[-\s]?\d+\)?|post not detected|\(post not detected\)|"
    r"general|knowledge area|s\.?\s*no\.?\s*title.*|content weightages.*|"
    r"post name|title of post|position title.*)$", re.I)

# Teaching classification exactly from user's ETEA syllabus PDF
# (~/workspace/user/files/syllabus.pdf, checked 2026-12-22): 8 posts.
def _subj(name, ur, sid, marks):
    return {"subjectId": sid, "nameEn": name, "nameUr": ur,
            "questions": marks}

_GK = _subj("GK (Pakistan Studies + Islamiyat)", "عمومی معلومات",
            "pakistan_studies", 10)
_PED = _subj("Pedagogy", "تدریسیات", "education_teaching", 10)
_SOC = _subj("Social Studies", "معاشرتی علوم", "pakistan_studies", 10)
_ENG20 = _subj("English", "انگریزی", "english_language", 20)
_ENG25 = _subj("English", "انگریزی", "english_language", 25)
_MATH20 = _subj("Mathematics", "ریاضی", "mathematics", 20)
_MATH25 = _subj("Mathematics", "ریاضی", "mathematics", 25)
_MATH10 = _subj("Mathematics", "ریاضی", "mathematics", 10)
_SCI20 = _subj("General Science", "عمومی سائنس",
               "general_everyday_science", 20)
_URDU10 = _subj("Urdu", "اردو", "urdu_language", 10)

TEACHING_CURATED = [
    ("etea-teaching-pst", "PST (Primary School Teacher) (BPS-12)",
     [_ENG25, _MATH25, _SCI20, _SOC, _PED, _GK]),
    ("etea-teaching-ct", "CT (Certified Teacher) (BPS-15)",
     [_ENG25, _MATH25, _SCI20, _SOC, _PED, _GK]),
    ("etea-teaching-ct-it", "CT-IT (BPS-12)",
     [_subj("IT / Computer Science", "کمپیوٹر", "computer_it", 25),
      _ENG25, _MATH20, _SOC, _PED, _GK]),
    ("etea-teaching-dm", "DM (Drawing Master) (BPS-15)",
     [_subj("Fine Arts / Drawing", "فنون لطیفہ", "", 20),
      _ENG20, _MATH20, _SCI20, _GK, _PED]),
    ("etea-teaching-pet", "PET (Physical Education Teacher) (BPS-15)",
     [_subj("Physical Education", "جسمانی تعلیم", "sports_games", 20),
      _ENG20, _MATH20, _SCI20, _GK, _PED]),
    ("etea-teaching-at", "AT (Arabic Teacher) (BPS-15)",
     [_subj("Arabic", "عربی", "islamic_studies", 30),
      _ENG20, _URDU10, _SOC, _PED, _MATH10, _GK]),
    ("etea-teaching-tt", "TT (Theology Teacher) (BPS-15)",
     [_subj("Islamiyat", "اسلامیات", "islamic_studies", 30),
      _ENG20, _URDU10, _SOC, _PED, _MATH10, _GK]),
    ("etea-teaching-qari", "Qari / Qariya (BPS-12)",
     [_subj("Tajveed / Hifz, Islamiyat", "تجوید و حفظ، اسلامیات",
            "islamic_studies", 30),
      _ENG20, _URDU10, _MATH10, _SOC, _PED, _GK]),
]


def teaching_entries():
    out = []
    for eid, post, subjects in TEACHING_CURATED:
        out.append({
            "id": eid,
            "title": f"{post} — Education / Teaching",
            "service": "ETEA",
            "departmentId": "education",
            "department": "Education / Teaching",
            "post": post,
            "year": None,
            "projectCode": "",
            "upcoming": False,
            "testDateLabel": "",
            "lastDateLabel": "",
            "lastDate": "",
            "sourceLabel": "ETEA teaching syllabus (text form)",
            "totalMarks": 100,
            "unit": "%",
            "note": "",
            "sample": False,
            "subjects": [dict(x) for x in subjects],
        })
    return out


def dedupe_entries(entries):
    """Strong dedupe (v1.3.5, user: too many duplicates): same post +
    same/near-same subject composition merges into ONE syllabus across
    departments/years; appearances (department/year/project) are kept
    on the merged entry. Only genuinely different compositions stay
    separate. Near-same = same subject set, every mark within 5."""
    def norm_post(post):
        p = re.sub(r"\(bps[-\s]?\d+\)", "", (post or "").lower())
        p = re.sub(r"[^a-z0-9 ]", " ", p)
        return re.sub(r"\s+", " ", p).strip()

    aliases = {
        "comp science/ i.t": "computer / it", "it skills": "computer / it",
        "msword & msexcel": "computer / it", "basic maths": "basic mathematics",
        "gk": "general knowledge", "pak studies": "pakistan studies",
    }

    def composition(e):
        agg = {}
        for x in e.get("subjects", []):
            name = x.get("nameEn", "").strip().lower()
            name = aliases.get(name, name)
            agg[name] = agg.get(name, 0) + x.get("questions", 0)
        return sorted(agg.items())

    def near_same(a, b):
        if len(a) != len(b):
            return False
        return all(x[0] == y[0] and abs(x[1] - y[1]) <= 5
                   for x, y in zip(a, b))

    def rank(x):
        return (0 if str(x.get("id", "")).startswith("etea-ocr-") else 1,
                1 if x.get("upcoming") else 0, x.get("year") or 0)

    groups = []  # list of [post_key, composition, [entries]]
    for e in entries:
        key = norm_post(e.get("post", "")) or norm_post(e.get("title", ""))
        if e.get("postDerived"):
            # Derived labels (e.g. "Engineering Post") are not a real
            # post identity: never merge them across projects.
            key = key + "|" + str(e.get("departmentId", "")) + "|derived"
        comp = composition(e)
        placed = False
        for g in groups:
            if g[0] == key and (comp == g[1] if key.endswith("|derived")
                                else near_same(g[1], comp)):
                g[2].append(e)
                placed = True
                break
        if not placed:
            groups.append([key, comp, [e]])

    out = []
    removed = 0
    for _key, _comp, members in groups:
        removed += len(members) - 1
        rep = dict(max(members, key=rank))
        appearances = []
        seen = set()
        for m in sorted(members, key=rank, reverse=True):
            dept = (m.get("department") or "").strip()
            sig = (dept, m.get("year"), m.get("projectCode", ""))
            if sig in seen:
                continue
            seen.add(sig)
            appearances.append({
                "department": dept,
                "departmentId": m.get("departmentId", ""),
                "year": m.get("year"),
                "projectCode": m.get("projectCode", ""),
            })
        rep["appearances"] = appearances
        rep["mergedCount"] = len(members)
        out.append(rep)
    return out, removed



GENERIC_POST = re.compile(
    r"^(various posts?|advertisement\b.*|course content\b.*|"
    r"government of\b.*|office of\b.*|directorate of\b.*|"
    r"composition,? weightage.*|adp scheme\b.*|/.*|must have\b.*|"
    r"name of post\b.*|s\.?no\.?\b.*|contents?\b.*|"
    r"technical education & vocational.*|saidu college of|"
    r"center swat\b.*|shuhada e aps.*|public sector organization.*|"
    r"paper pattern for the post of\s+|.*\bdepartment\s+\d{4}\b.*)$", re.I)
GENERIC_SUBJECTS = {
    "english", "general knowledge", "pakistan studies", "islamiyat",
    "basic mathematics", "relevant subject", "urdu",
    "general knowledge (incl. pakistan studies & islamiyat)",
    "analytical reasoning / iq", "computer / it",
}

def _dominant_label(entry):
    subs = sorted(entry.get("subjects", []),
                  key=lambda s: -s.get("questions", 0))
    pick = next((s for s in subs
                 if s.get("nameEn", "").lower() not in GENERIC_SUBJECTS),
                subs[0] if subs else None)
    if not pick:
        return None
    name = re.split(r"\s*[(,/]", pick["nameEn"])[0].strip()
    if len(name) < 3:
        return None
    return f"{name} Post"

def repair_post_names(entries):
    """v1.3.6: OCR copied the first post name onto every segment of a
    project (Project 761: 7x Accounts Officer) and some titles are
    advertisement headers (Project 770, Various Posts x98). Never keep
    a wrong/generic post name: rename from the dominant subject
    (honest label), keep the first occurrence of a repeated post in a
    project, fix truncated names. Returns (entries, stats)."""
    stats = Counter()
    # Truncated / OCR-mangled name fixes (unambiguous).
    fixes = [
        (r"^Assistant Director \(Civil$", "Assistant Director (Civil)"),
        (r"^Assistant Manager Human$", "Assistant Manager (Human Resources)"),
        (r"^Manager Emplyement &?$", "Manager Employment"),
        (r"^Manager Advocacy &?$", "Manager Advocacy"),
        (r"^Public Relation Office \(CPS$", "Public Relations Officer"),
        (r"^Station House Incharge BPS$", "Station House Incharge"),
        (r"^Senior Monitoring &?$", "Senior Monitoring Officer"),
        (r"^Saidu College of$", None),
    ]
    for e in entries:
        post = (e.get("post") or "").strip()
        m = re.match(r"^paper pattern for the post of\s+(.+)$", post, re.I)
        if m:
            e["post"] = clean_text(m.group(1))
            stats["fixed_truncated"] += 1
            continue
        m = re.match(r"^(?:name of post & bps contents|s\.?no\.? name of post content)\s*\d*\.?\s*(.+)$", post, re.I)
        if m:
            e["post"] = clean_text(m.group(1))
            stats["fixed_truncated"] += 1
            continue
        m = re.match(r"^contents?\s+(.+)$", post, re.I)
        if m and len(m.group(1)) > 8:
            e["post"] = clean_text(m.group(1))
            stats["fixed_truncated"] += 1
            continue
        for pat, repl in fixes:
            if re.match(pat, post, re.I):
                if repl:
                    e["post"] = repl
                    stats["fixed_truncated"] += 1
                break
    # Repeated same post inside one project with different splits:
    # first occurrence keeps the name, later ones are other posts whose
    # name OCR lost -> dominant-subject label.
    by_proj_post = {}
    for e in entries:
        key = (e.get("projectCode", ""), (e.get("post") or "").lower())
        by_proj_post.setdefault(key, []).append(e)
    for (code, _post), group in by_proj_post.items():
        if not code or len(group) < 2:
            continue
        comps = {tuple(sorted((s["nameEn"], s["questions"])
                               for s in e.get("subjects", [])))
                 for e in group}
        if len(comps) < 2:
            continue
        for e in group[1:]:
            label = _dominant_label(e)
            if label and label.lower() != (e.get("post") or "").lower():
                e["post"] = label
                e["postDerived"] = True
                stats["renamed_repeated_in_project"] += 1
    # Generic / header titles -> dominant-subject label or exclude.
    out = []
    for e in entries:
        post = (e.get("post") or "").strip()
        if GENERIC_POST.match(post) or len(post) < 3:
            label = _dominant_label(e)
            if label:
                e["post"] = label
                e["postDerived"] = True
                stats["renamed_generic"] += 1
            else:
                stats["excluded_misleading"] += 1
                continue
        # Refresh title to match repaired post.
        dept = e.get("department", "")
        year = e.get("year")
        e["title"] = f"{e['post']} — {dept}" + (f" ({year})" if year else "")
        out.append(e)
    return out, stats


KNOWN_POSTS = [
    "Junior Clerk", "Senior Clerk", "Computer Operator", "Assistant",
    "Forest Guard", "Wildlife Watcher", "Constable", "Head Constable",
    "ASI", "Sub Inspector", "Junior Scale Stenographer", "Stenographer",
    "Steno Typist", "Typist", "Data Entry Operator", "Field Assistant",
    "Sub Engineer", "Assistant Director", "Deputy Director", "Director",
    "Accounts Officer", "Accountant", "Auditor", "Cashier", "Store Keeper",
    "Telephone Operator", "Driver", "Naib Qasid", "Chowkidar", "Sweeper",
    "Charge Nurse", "Staff Nurse", "Lady Health Visitor", "Vaccinator",
    "Clinical Technician", "Junior Clinical Technician", "Phlebotomist",
    "Laboratory Technician", "X-Ray Technician", "Dispenser", "Compounder",
    "Primary School Teacher", "PST", "CT", "SST", "PET", "DM", "AT", "TT",
    "Qari", "Subject Specialist", "Lecturer", "Professor", "Principal",
    "Patwari", "Tehsildar", "Naib Tehsildar", "Qanungo", "Girdawar",
    "Assistant Sub Inspector", "Prison Warder", "Warder", "Rescue",
    "Emergency Medical Technician", "Fire Rescuer", "Diver",
    "Social Mobilizer", "Monitoring Officer", "Planning Officer",
    "Research Officer", "Statistical Officer", "Admin Officer",
    "Office Assistant", "Office Superintendent", "Superintendent",
    "Head Draftsman", "Draftsman", "Tracer", "Surveyor", "Inspector",
    "Sub Inspector", "Excise Inspector", "Tax Inspector", "Mines Inspector",
    "Agriculture Officer", "Veterinary Officer", "Livestock Supervisor",
    "Fisheries Officer", "Forest Officer", "Range Forest Officer",
    "Deputy Ranger", "Forester", "Tube Well Operator", "Pump Operator",
    "Electrician", "Mechanic", "Plumber", "Mason", "Carpenter",
    "Security Guard", "Gate Keeper", "Cook", "Mali", "Baildar",
    "Head Clerk", "Assistant Head Clerk", "Senior Auditor", "Junior Auditor",
    "Assistant Engineer", "Executive Engineer", "SDO", "XEN",
    "Litigation Officer", "Law Officer", "Prosecutor", "Reader",
    "Process Server", "Bailiff", "Ahlmad", "Copyist", "Record Keeper",
    "Librarian", "Assistant Librarian", "Cataloguer", "Archivist",
    "Web Master", "Network Administrator", "System Administrator",
    "Software Engineer", "IT Officer", "GIS Analyst", "Data Analyst",
]


def clean_text(s):
    s = re.sub(r"https?://\S+|www\.\S+", "", s or "")
    s = s.replace("\\", " ").replace("|", " ").replace("‘", "'")
    s = re.sub(r"\s+", " ", s).strip(" .,:;_-–—[")
    if s.count("(") <= s.count(")"):
        s = s.rstrip(")")
    return s.strip()


def normalize_subject(raw):
    """Return (nameEn, nameUr, subjectId) or None if garbled/unreadable."""
    s = clean_text(raw)
    # Strip leading list markers: a) b) 1. 2) etc.
    s = re.sub(r"^([a-z]|\d{1,2})[).]\s*", "", s, flags=re.I)
    s = re.sub(r"\(bps[-\s]?\d+\)|\(bs[-\s]?\d+\)", "", s, flags=re.I)
    s = clean_text(s)
    if not s or HEADER_SUBJECTS.match(s):
        return None
    low = s.lower()
    for pattern, name_en, name_ur, sid in SUBJECT_RULES:
        if re.search(pattern, low):
            # Long topic-detail rows only count when the standard
            # subject term leads or closes the row; a keyword buried
            # in a paragraph is not a readable subject name.
            if len(s) > 70:
                m = re.search(pattern, low)
                if m.start() > 25 and m.end() < len(s) - 25:
                    continue
            return name_en, name_ur, sid
    # Readable short original subject (e.g. "DAE Civil", "AutoCAD" is
    # mapped above; "Sharia Law" mapped) — keep cleaned, no practice link.
    if re.search(r"hospital|department|directorate|government|office of|"
                 r"teaching hospital", low):
        return None
    if len(s) <= 45 and s.count("(") == s.count(")") and \
            re.fullmatch(r"[A-Za-z][A-Za-z0-9 &/().,'-]*", s):
        letters = re.sub(r"[^A-Za-z]", "", s)
        vowels = sum(ch in "aeiouAEIOU" for ch in letters)
        words = s.split()
        if len(letters) >= 3 and vowels >= max(1, len(letters) // 6) \
                and all(len(w) <= 18 for w in words):
            return s.title() if s.isupper() else s, "", ""
    return None


def split_post_prefix(subject):
    """'Junior Clerk (BPS-11) English' -> ('Junior Clerk (BPS-11)','English').
    Also known-post prefix without BPS. Returns (post|None, rest)."""
    s = clean_text(subject)
    m = re.match(r"^(.{2,60}?\(BPS[-\s]?\d{1,2}\))\s*[:.-]?\s+(.+)$", s,
                 flags=re.I)
    if m and normalize_subject(m.group(2)):
        post = re.sub(r"\(BPS[-\s]?(\d+)\)", r"(BPS-\1)", m.group(1),
                      flags=re.I)
        return clean_text(post), m.group(2)
    m = re.match(r"^\(BPS[-\s]?\d{1,2}\)\s*[:.-]?\s+(.+)$", s, flags=re.I)
    if m and normalize_subject(m.group(1)):
        return None, m.group(1)
    for post in sorted(KNOWN_POSTS, key=len, reverse=True):
        if s.lower().startswith(post.lower() + " "):
            rest = s[len(post):].strip(" :.-")
            if rest and normalize_subject(rest) and \
                    normalize_subject(s) is None or \
                    (rest and len(rest) < len(s) and
                     normalize_subject(rest) and
                     s.lower() not in (post.lower(),)):
                # Only split when the whole string is not itself a
                # cleaner standard subject than the remainder.
                whole = normalize_subject(s)
                part = normalize_subject(rest)
                if part and (whole is None or whole[0] == part[0]):
                    return post, rest
    return None, s


def department_for(title, post):
    hay = f"{title} {post}".lower()
    for dept_id, pattern in DEPT_RULES:
        if re.search(pattern, hay):
            name = dict(POPULAR)[dept_id]
            return dept_id, name
    hay_low = hay
    if "electric supply" in hay_low:
        return "dept-electric-supply", "Electric Supply Companies"
    if re.search(r"\bdfo\b|divisional forest", hay_low):
        return "forest", dict(POPULAR)["forest"]
    if "regional blood" in hay_low or re.search(r"\brbc\b", hay_low):
        return "health", dict(POPULAR)["health"]
    if "advocate general" in hay_low or re.search(r"\bphc\b", hay_low):
        return "judiciary", dict(POPULAR)["judiciary"]
    if re.search(r"lg&rdd|local govt|\btma\b|tehsil municipal", hay_low):
        return "local_govt", dict(POPULAR)["local_govt"]
    # Fallback: department named in the title after "in", else title.
    t = clean_title(title)
    m = re.search(r"\bin\s+(.+)$", t, flags=re.I)
    dept = clean_text(m.group(1) if m else t)
    dept = re.sub(r"\b(khyber pakhtunkhwa|kp|peshawar)\b", "", dept,
                  flags=re.I)
    dept = re.sub(r"^the\s+", "", dept, flags=re.I)
    dept = re.sub(r"^(government of|govt\.? of)\s+", "", dept, flags=re.I)
    dept = re.sub(r"\s*-\s*20\d\d\b.*$", "", dept)
    dept = re.sub(r"\[.*$", "", dept)
    if dept.count("(") > dept.count(")"):
        dept = dept[:dept.rfind("(")]
    dept = clean_text(dept)
    if re.search(r"syllabus|paper composition|corrigendum|advertisement",
                 dept, re.I) or len(dept) < 4:
        dept = "Other Departments"
    if len(dept) > 48:
        dept = dept[:48].rsplit(" ", 1)[0]
    dept = clean_text(dept) or "Other Departments"
    slug = re.sub(r"[^a-z0-9]+", "-", dept.lower()).strip("-")[:48] \
        or "other"
    return f"dept-{slug}", dept.title() if dept.isupper() else dept


def clean_title(title):
    t = clean_text(title or "")
    t = re.sub(r"^online application form for (recruitment|rectt\.?) of\s+",
               "", t, flags=re.I)
    t = re.sub(r"\s*-\s*20\d\d\s*$", "", t)
    return t


def post_from_title(title):
    t = clean_title(title)
    m = re.match(r"^(?:various posts?|posts?)\s+in\s+", t, flags=re.I)
    if m:
        return None
    m = re.match(r"^(.{3,70}?)\s+in\s+", t, flags=re.I)
    if m and not re.search(r"various|department|directorate|office",
                           m.group(1), re.I):
        return clean_text(m.group(1))
    return None


def parse_last_date(txt):
    m = re.search(r"Last Date:\s*(\d{1,2})-([A-Za-z]+)-(\d{4})", txt or "")
    if not m:
        return None
    try:
        return datetime.strptime(
            f"{m.group(1)} {m.group(2)} {m.group(3)}", "%d %B %Y").date()
    except ValueError:
        return None


def slugify(s, limit=40):
    return re.sub(r"[^a-z0-9]+", "-", (s or "").lower()).strip("-")[:limit]



def _adjacent_duplicates_only(seg):
    """Duplicate standard subjects are OK only when adjacent (sub-topic
    rows of one subject, e.g. Anatomy detail + Physiology detail).
    Non-adjacent repeats mean two posts merged into one segment."""
    seen = {}
    for i, r in enumerate(seg):
        name = r["norm"][0]
        if name in seen and seen[name] != i - 1:
            return False
        seen[name] = i
    return True


def _merge_adjacent(seg):
    merged = []
    for r in seg:
        if merged and merged[-1]["norm"][0] == r["norm"][0]:
            merged[-1] = dict(merged[-1],
                              weight=merged[-1]["weight"] + r["weight"])
        else:
            merged.append(r)
    return merged


def main():
    projects = sorted(os.listdir(BASE))
    published, excluded = [], []
    seen_signatures = set()
    stats = Counter()

    for folder in projects:
        path = os.path.join(BASE, folder)
        try:
            data = json.load(open(os.path.join(path, "syllabus.json")))
            txt = open(os.path.join(path, "syllabus.txt"),
                       errors="replace").read()
        except Exception as exc:  # unreadable project
            excluded.append((folder, f"unreadable: {exc}"))
            stats["projects_excluded"] += 1
            continue
        title = data.get("title") or folder
        code = str(data.get("code") or folder.split("_")[0])
        years = re.findall(r"\b(20\d\d)\b", title)
        year = int(years[-1]) if years else None
        last_date = parse_last_date(txt)
        if year is None and last_date:
            year = last_date.year

        # Clean rows first: drop headers, BPS-number pseudo-weights,
        # missing/garbled subjects. A dropped row inside a segment
        # invalidates that segment via the total check below, because
        # its weight is then missing from the sum.
        rows = []
        for raw in data.get("rows", []):
            try:
                weight = float(raw.get("weightage"))
            except (TypeError, ValueError):
                continue
            subject_raw = raw.get("subject") or ""
            if weight <= 0 or weight > 90:
                continue
            if HEADER_SUBJECTS.match(clean_text(subject_raw)):
                continue
            post_prefix, rest = split_post_prefix(subject_raw)
            norm = normalize_subject(rest)
            if norm is None:
                rows.append({"bad": True, "weight": weight,
                             "raw": subject_raw})
                continue
            post_label = clean_text(raw.get("post") or "")
            if HEADER_POSTS.match(post_label) or len(post_label) < 3:
                post_label = ""
            rows.append({
                "bad": False, "weight": weight, "norm": norm,
                "post_prefix": post_prefix, "post_label": post_label,
                "confidence": raw.get("confidence") or 0,
                "unit": raw.get("unit") or "",
            })

        # Segment contiguous rows whose weights total exactly 100.
        segments, current, run = [], [], 0.0
        for row in rows:
            if row["bad"]:
                if current:
                    segments.append(("garbled-row", current))
                    current, run = [], 0.0
                continue
            current.append(row)
            run += row["weight"]
            if abs(run - 100) < 0.01:
                segments.append(("ok", current))
                current, run = [], 0.0
            elif run > 100:
                # Previous post was incomplete and merged into this
                # one: drop leading rows until the remainder can be a
                # real syllabus, instead of losing the whole segment.
                dropped = []
                while run > 100 and len(current) > 1:
                    dropped.append(current.pop(0))
                    run = sum(r["weight"] for r in current)
                if dropped:
                    segments.append(("overflow", dropped))
                if abs(run - 100) < 0.01:
                    segments.append(("ok", current))
                    current, run = [], 0.0
        if current:
            segments.append(("incomplete", current))

        proj_published = 0
        for kind, seg in segments:
            reason = None
            if kind != "ok":
                reason = f"total does not validate ({kind}, " \
                         f"sum={sum(r['weight'] for r in seg):g})"
            elif len(seg) < 2:
                reason = "fewer than 2 subjects"
            elif len({r["norm"][0] for r in seg}) != len(seg) and not \
                    _adjacent_duplicates_only(seg):
                reason = "duplicate subject (merged posts?)"
            elif min(r["confidence"] for r in seg) < 0.30:
                reason = "very low OCR confidence row"
            elif sum(r["confidence"] for r in seg) / len(seg) < 0.55:
                reason = "low average OCR confidence"
            if reason:
                excluded.append((
                    f"{code} {clean_title(title)[:70]}",
                    reason + ": " + ", ".join(
                        f"{r['norm'][0]} {r['weight']:g}" for r in seg)))
                stats["segments_excluded"] += 1
                continue

            seg = _merge_adjacent(seg)
            post = next((r["post_prefix"] for r in seg
                         if r["post_prefix"]), None) \
                or next((r["post_label"] for r in seg
                         if r["post_label"]), None) \
                or post_from_title(title) or "Various Posts"
            post = clean_text(post)
            post = re.sub(r"^\d{1,2}[.)]\s*", "", post)
            post = re.sub(r"\(BPS[-\s]?$", "", post, flags=re.I).strip()
            if re.search(r"\(BPS-\d{1,2}$", post, flags=re.I):
                post += ")"
            post = post[:70]
            dept_id, dept_name = department_for(title, post)
            signature = (dept_id, post.lower(), year,
                         tuple((r["norm"][0], r["weight"]) for r in seg))
            if signature in seen_signatures:
                stats["duplicates_skipped"] += 1
                continue
            seen_signatures.add(signature)
            unit = "%" if any(r["unit"] == "%" for r in seg) else "marks"
            upcoming = bool(last_date and last_date >= TODAY)
            entry = {
                "id": f"etea-ocr-{code}-{proj_published + 1}-"
                      f"{slugify(post, 28)}",
                "title": f"{post} — {dept_name}"
                         + (f" ({year})" if year else ""),
                "service": "ETEA",
                "departmentId": dept_id,
                "department": dept_name,
                "post": post,
                "year": year,
                "projectCode": code,
                "upcoming": upcoming,
                "testDateLabel": "",
                "lastDateLabel": (last_date.strftime("%d %B %Y")
                                  if last_date else ""),
                "lastDate": last_date.isoformat() if last_date else "",
                "sourceLabel": "ETEA advertisement syllabus (text form)",
                "totalMarks": 100,
                "unit": unit,
                "note": "",
                "sample": False,
                "subjects": [
                    {"subjectId": r["norm"][2], "nameEn": r["norm"][0],
                     "nameUr": r["norm"][1],
                     "questions": int(r["weight"])
                     if r["weight"] == int(r["weight"]) else r["weight"]}
                    for r in seg
                ],
            }
            published.append(entry)
            proj_published += 1
            stats["segments_published"] += 1
        if proj_published:
            stats["projects_published"] += 1
        else:
            stats["projects_excluded"] += 1
            if not any(e[0].startswith(code + " ") for e in excluded):
                excluded.append((f"{code} {clean_title(title)[:70]}",
                                 "no readable syllabus rows"))

    # Merge curated (non-OCR) entries already shipped; strip links.
    curated = []
    existing_path = os.path.join(ROOT, "assets/data/syllabus.json")
    if os.path.exists(existing_path):
        for e in json.load(open(existing_path)).get("syllabus", []):
            if str(e.get("id", "")).startswith("etea-ocr-"):
                continue
            if e.get("id") in ("etea-pst-esed-contents",
                               "etea-ct-esed-contents") or \
                    str(e.get("id", "")).startswith("etea-teaching-"):
                continue  # replaced by TEACHING_CURATED below
            e = {k: v for k, v in e.items() if k != "website"}
            post = e.get("post", "")
            if "departmentId" not in e:
                dept_id, dept_name = department_for(
                    e.get("title", "") + " " + post, post)
                # Junior Clerk (Haripur sessions court) is Judiciary.
                if "haripur" in e.get("id", ""):
                    dept_id, dept_name = "judiciary", dict(POPULAR)["judiciary"]
                e["departmentId"], e["department"] = dept_id, dept_name
            if "year" not in e:
                yrs = re.findall(r"\b(20\d\d)\b",
                                 e.get("title", "") + e.get("id", ""))
                e["year"] = int(yrs[-1]) if yrs else None
            e.setdefault("projectCode", "")
            e.setdefault("lastDate", "")
            e["totalMarks"] = sum(s.get("questions", 0)
                                  for s in e.get("subjects", []))
            e.setdefault("unit", "%" if e["totalMarks"] else "")
            e["sourceLabel"] = re.sub(
                r"https?://\S+", "",
                e.get("sourceLabel", "")).strip()
            curated.append(e)

    published, repair_stats = repair_post_names(published)
    print("post-name repair:", dict(repair_stats))
    before_dedupe = len(curated) + len(teaching_entries()) + len(published)
    all_entries, dedupe_removed = dedupe_entries(
        curated + teaching_entries() + published)
    # No URLs anywhere in the published file (user rule).
    blob = json.dumps(all_entries)
    assert "http://" not in blob and "https://" not in blob, "URL leaked"
    for e in all_entries:
        if e["totalMarks"]:
            assert sum(s["questions"] for s in e["subjects"]) == \
                e["totalMarks"], e["id"]

    payload = {
        "version": 3,
        "updated": TODAY.isoformat(),
        "popularDepartments": POPULAR_IDS,
        "counts": {
            "published": len(all_entries),
            "curated": len(curated),
            "fromOcr": len(published),
            "projectsScanned": len(projects),
            "projectsPublished": stats["projects_published"],
            "projectsExcluded": stats["projects_excluded"],
            "segmentsExcluded": stats["segments_excluded"],
            "duplicatesSkipped": stats["duplicates_skipped"],
            "beforeDedupe": before_dedupe,
            "dedupeRemoved": dedupe_removed,
            "teachingCurated": len(TEACHING_CURATED),
            "postNameRepair": dict(repair_stats),
        },
        "syllabus": all_entries,
    }
    for out in ("assets/data/syllabus.json", "docs/packs/syllabus.json"):
        with open(os.path.join(ROOT, out), "w") as fh:
            json.dump(payload, fh, ensure_ascii=False, separators=(",", ":"))
            fh.write("\n")

    dept_counts = Counter(e["department"] for e in all_entries)
    with open(EXCLUDED_OUT, "w") as fh:
        fh.write("# Afzal Preps syllabus — excluded OCR items (verify later)\n\n")
        fh.write(f"Built {TODAY.isoformat()} from {len(projects)} ETEA "
                 f"projects. Published {len(all_entries)} syllabi "
                 f"({len(curated)} curated + {len(published)} from OCR, "
                 f"from {stats['projects_published']} projects). "
                 f"Excluded: {stats['projects_excluded']} projects with "
                 f"nothing publishable, {stats['segments_excluded']} "
                 f"invalid segments, {stats['duplicates_skipped']} "
                 f"exact duplicates skipped.\n\n")
        fh.write("Rule: only syllabi totalling exactly 100 with readable "
                 "standard subjects are published. Everything below "
                 "needs human verification against the original "
                 "advertisement before it can be added.\n\n")
        fh.write("## Published by department\n\n")
        for name, n in dept_counts.most_common():
            fh.write(f"- {name}: {n}\n")
        fh.write("\n## Excluded segments / projects\n\n")
        for where, why in excluded:
            fh.write(f"- {where} — {why}\n")

    print(json.dumps(payload["counts"], indent=1))
    print("departments:", dept_counts.most_common())
    print("excluded report:", EXCLUDED_OUT)


if __name__ == "__main__":
    main()
