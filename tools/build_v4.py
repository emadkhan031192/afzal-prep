#!/usr/bin/env python3
"""Afzal Preps packs v4 / app 1.3.1+7 mega build.

Reads the v3 packs + catalog (question IDs and dated-paper order are
never changed) and produces:
  * 47 own categories (21 general + 10 medical + 16 suggested; the
    brief said 48 but listed 47 names) replacing the copied subject
    classification. Empty categories are hidden (not in the catalog).
  * Professional topic names (no "(General)", no source-style names).
  * Category packs docs/packs/cat-<id>.json.gz: the unique question
    bank partitioned by primary category is NOT duplicated as text
    across category packs for base topics; specialist view topics
    (keyword / set-reference) carry their questions in their own pack
    so each pack works offline on its own.
  * Catalog v4 in assets/data/catalog.json with honest totals:
    uniqueQuestions (bank) and arrangedQuestions (sum of the lengths
    of every original collection list shipped: department/paper sets
    + finest topic collections, each collection counted once, no
    repeats inside a list).
  * Starter rebuilt with category metadata.
  * docs/packs/manifest.json v4, docs/packs/pins.json,
    docs/packs/syllabus.json (+ bundled fallbacks in assets/data/).
  * Validation + a JSON report printed to stdout.

Department/paper packs keep their exact question lists and order;
only question metadata (s=primary category, t=topic) is rewritten.
"""
import gzip
import hashlib
import json
import os
import re
import sys
from collections import defaultdict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PACKS = os.path.join(ROOT, "docs", "packs")
ASSETS = os.path.join(ROOT, "assets", "data")

# ---------------------------------------------------------------- categories
# id, EN, UR, badge, colour, filter group, section
CATEGORIES = [
    # General 21
    ("english_language", "English Language", "انگریزی زبان", "EN", "#2563EB", "english", "general"),
    ("urdu_language", "Urdu Language & Literature", "اردو زبان و ادب", "UR", "#7C3AED", "urdu", "general"),
    ("islamic_studies", "Islamic Studies", "اسلامیات", "IS", "#15803D", "islamic", "general"),
    ("pakistan_studies", "Pakistan Studies", "مطالعہ پاکستان", "PK", "#166534", "pakistan", "general"),
    ("history", "History", "تاریخ", "HI", "#92400E", "world", "general"),
    ("geography", "Geography", "جغرافیہ", "GE", "#0E7490", "world", "general"),
    ("world_knowledge", "World Knowledge", "دنیا کی معلومات", "WK", "#0369A1", "world", "general"),
    ("current_affairs", "Current Affairs", "حالاتِ حاضرہ", "CA", "#B45309", "pakistan", "general"),
    ("mathematics", "Mathematics", "ریاضی", "MA", "#1D4ED8", "maths_iq", "general"),
    ("physics", "Physics", "طبیعیات", "PH", "#4338CA", "science", "general"),
    ("chemistry", "Chemistry", "کیمیا", "CH", "#0F766E", "science", "general"),
    ("biology", "Biology", "حیاتیات", "BI", "#16A34A", "science", "general"),
    ("general_everyday_science", "General & Everyday Science", "جنرل و روزمرہ سائنس", "GS", "#65A30D", "science", "general"),
    ("computer_it", "Computer & IT", "کمپیوٹر و آئی ٹی", "IT", "#0F4C5C", "computer", "general"),
    ("reasoning_iq", "Reasoning & IQ", "استدلال و ذہنی آزمائش", "IQ", "#A21CAF", "maths_iq", "general"),
    ("education_teaching", "Education & Teaching", "تعلیم و تدریس", "ED", "#C026D3", "pakistan", "general"),
    ("law_constitution", "Law & Constitution", "قانون و آئین", "LA", "#713F12", "pakistan", "general"),
    ("banking_economics", "Banking & Economics", "بینکاری و معاشیات", "BE", "#854D0E", "world", "general"),
    ("sports_games", "Sports & Games", "کھیل", "SP", "#EA580C", "world", "general"),
    ("agriculture_environment", "Agriculture & Environment", "زراعت و ماحول", "AG", "#3F6212", "science", "general"),
    ("mixed_practice", "Mixed Practice", "مخلوط مشق", "MX", "#475569", "world", "general"),
    # Medical 10
    ("medical_mdcat", "Medical & MDCAT", "میڈیکل و MDCAT", "MD", "#BE123C", "medical", "medical"),
    ("nursing", "Nursing", "نرسنگ", "NU", "#DB2777", "medical", "medical"),
    ("pharmacy", "Pharmacy", "فارمیسی", "RX", "#9333EA", "medical", "medical"),
    ("laboratory_technology", "Laboratory Technology", "لیبارٹری ٹیکنالوجی", "LT", "#0891B2", "medical", "medical"),
    ("radiology_imaging", "Radiology & Imaging", "ریڈیالوجی و امیجنگ", "XR", "#334155", "medical", "medical"),
    ("dental", "Dental", "دندان سازی", "DN", "#0D9488", "medical", "medical"),
    ("physiotherapy", "Physiotherapy", "فزیوتھراپی", "PT", "#65A30D", "medical", "medical"),
    ("anatomy_physiology", "Anatomy & Physiology", "تشریح و افعالِ جسم", "AP", "#E11D48", "medical", "medical"),
    ("pharmacology", "Pharmacology", "علم الادویہ", "PC", "#7E22CE", "medical", "medical"),
    ("microbiology_pathology", "Microbiology & Pathology", "مائیکرو بائیولوجی و پیتھالوجی", "MP", "#9D174D", "medical", "medical"),
    # Suggested 16
    ("engineering", "Engineering", "انجینئرنگ", "EG", "#B91C1C", "science", "suggested"),
    ("clerical_office", "Clerical & Office Skills", "کلرکی و دفتری مہارت", "CL", "#155E75", "computer", "suggested"),
    ("accounting_finance", "Accounting & Finance", "اکاؤنٹنگ و مالیات", "AF", "#A16207", "world", "suggested"),
    ("business_commerce", "Business & Commerce", "کاروبار و تجارت", "BC", "#9A3412", "world", "suggested"),
    ("statistics", "Statistics", "شماریات", "ST", "#1E40AF", "maths_iq", "suggested"),
    ("psychology", "Psychology", "نفسیات", "PS", "#86198F", "science", "suggested"),
    ("political_science_ir", "Political Science & IR", "سیاسیات و بین الاقوامی تعلقات", "PO", "#581C87", "world", "suggested"),
    ("criminology_security", "Criminology & Security", "جرمیات و سیکیورٹی", "CR", "#111827", "pakistan", "suggested"),
    ("journalism_media", "Journalism & Media", "صحافت و میڈیا", "JM", "#C2410C", "world", "suggested"),
    ("library_science", "Library & Information Science", "لائبریری و معلوماتی سائنس", "LB", "#57534E", "world", "suggested"),
    ("social_work_sociology", "Social Work & Sociology", "سماجی کام و عمرانیات", "SW", "#0F766E", "world", "suggested"),
    ("veterinary_livestock", "Veterinary & Livestock", "ویٹرنری و مویشی", "VT", "#4D7C0F", "medical", "suggested"),
    ("forestry_wildlife", "Forestry & Wildlife", "جنگلات و جنگلی حیات", "FW", "#14532D", "science", "suggested"),
    ("food_nutrition", "Food & Nutrition", "خوراک و غذائیت", "FN", "#D97706", "medical", "suggested"),
    ("geology_mining", "Geology & Mining", "ارضیات و کان کنی", "GM", "#78350F", "science", "suggested"),
    ("css_pms", "CSS/PMS Special", "CSS/PMS خصوصی", "CS", "#1E3A8A", "pakistan", "suggested"),
]
CAT = {c[0]: c for c in CATEGORIES}

# ------------------------------------------------------- leaf -> category map
# Exact leaf-id overrides first, then (subject,parent) rules, then subject.
LEAF_CAT = {
    "english-analogy": "reasoning_iq",
    "english-verbal-reasoning": "reasoning_iq",
    "pakistan_studies-constitution": "law_constitution",
    "pakistan_studies-amendment-of-constitution": "law_constitution",
    "pakistan_studies-chief-justice-of-pakistan": "law_constitution",
    "pakistan_studies-pakistan-police": "criminology_security",
    "pakistan_studies-sports-or-games": "sports_games",
    "pakistan_studies-agriculture": "agriculture_environment",
    "pakistan_studies-seasons-urdu": "agriculture_environment",
    "pakistan_studies-forests-in-pakistan": "forestry_wildlife",
    "pakistan_studies-national-parks-in-pakistan": "forestry_wildlife",
    "pakistan_studies-economy-of-pakistan": "banking_economics",
    "pakistan_studies-currency-note-of-pakistan": "banking_economics",
    "pakistan_studies-education-in-pakistan": "education_teaching",
    "pakistan_studies-universities": "education_teaching",
    "pakistan_studies-natural-resources": "geology_mining",
    "pakistan_studies-oil-gas-reserves-in-pakistan": "geology_mining",
    "general_knowledge-economics": "banking_economics",
    "general_knowledge-international-sports-games-events": "sports_games",
    "general_knowledge-news-agency": "journalism_media",
    "general_knowledge-world-movies-and-actors": "journalism_media",
    "general_knowledge-world-famous-crops": "agriculture_environment",
    "general_knowledge-major-forests-in-world": "forestry_wildlife",
    "general_knowledge-world-oil-reserves": "geology_mining",
    "current_affairs-sports-games": "sports_games",
    "current_affairs-covid19": "medical_mdcat",
    "general_knowledge-covid-19": "medical_mdcat",
    "everyday_science-human-body-organs": "anatomy_physiology",
    "everyday_science-disease": "medical_mdcat",
    "everyday_science-vitamins": "food_nutrition",
    "mathematics-statistics": "statistics",
    "general-accounting": "accounting_finance",
    "general-financial-management": "business_commerce",
    "general-human-resource-management": "business_commerce",
    "general-psychology": "psychology",
    "general-psychological-assessment": "psychology",
    "general-social-studies": "social_work_sociology",
    "general-public-administration": "political_science_ir",
    "general-sindhi-language": "mixed_practice",
    "general-drawing": "education_teaching",
    "general-physical-education": "sports_games",
    "general-first-aid": "medical_mdcat",
    "general-law": "law_constitution",
    "general-agriculture": "agriculture_environment",
}
PARENT_CAT = {
    ("pakistan_studies", "History of Pakistan"): "history",
    ("general_knowledge", "World Geography"): "geography",
    ("general_knowledge", "World History and Politics"): "history",
    ("everyday_science", "Biology"): "biology",
    ("everyday_science", "Physics and Space"): "physics",
    ("everyday_science", "Chemistry"): "chemistry",
    ("mathematics", "Reasoning and Aptitude"): "reasoning_iq",
}
SUBJECT_CAT = {
    "english": "english_language",
    "urdu": "urdu_language",
    "islamic": "islamic_studies",
    "pakistan_studies": "pakistan_studies",
    "general_knowledge": "world_knowledge",
    "current_affairs": "current_affairs",
    "everyday_science": "general_everyday_science",
    "general_science": "general_everyday_science",
    "mathematics": "mathematics",
    "computer": "computer_it",
    "intelligence": "reasoning_iq",
    "pedagogy": "education_teaching",
    "nursing": "nursing",
    "general": "mixed_practice",
}

# Professional renames (leaf id -> EN). Urdu cleaned separately.
RENAME = {
    "pakistan_studies-mountains-in-pakistan": "Peaks of Pakistan",
    "pakistan_studies-rivers-canals-lakes": "Rivers & Dams of Pakistan",
    "pakistan_studies-dams-and-water-resources": "Dams & Water Resources",
    "pakistan_studies-constitution": "Constitution of Pakistan",
    "islamic-prophet-muhammad": "Life of Prophet Muhammad ﷺ",
    "islamic-khulafa-rashideen": "The Four Caliphs",
    "english-sentence-completion": "Complete the Sentence",
    "english-mark-the-correct-sentence": "Find the Correct Sentence",
    "everyday_science-biology": "Biology: Life & Living Things",
    "everyday_science-physics": "Physics: Force, Light & Energy",
    "everyday_science-chemistry": "Chemistry: Elements & Compounds",
    "mathematics-percentage": "Percentage, Profit & Loss",
    "computer-ms-office": "MS Office Complete",
    "everyday_science-human-body-organs": "Human Anatomy",
    "nursing-general-nursing": "Nursing Essentials",
    "english-synonyms": "Synonyms & Antonyms",
    "general_knowledge-capital-of-world-countries": "Capitals & Currencies",
    "english-vocabulary": "English Vocabulary",
    "english-vocabulary-idioms-phrases-for-css": "CSS Vocabulary & Idioms",
    "urdu-mixed": "Urdu Mixed Practice",
    "islamic-mixed": "Islamic Mixed Practice",
    "english-mixed": "English Mixed Practice",
    "computer-mixed": "Computer Mixed Practice",
    "mathematics-mixed": "Maths Mixed Practice",
    "current_affairs-mixed": "Current Affairs Mixed Practice",
    "general_knowledge-mixed": "World Knowledge Mixed Practice",
    "pakistan_studies-mixed": "Pakistan Mixed Practice",
    "everyday_science-mixed": "Science Mixed Practice",
    "pedagogy-mixed": "Teaching & Learning Concepts",
    "general-mixed": "Mixed Practice — All Subjects",
    "pakistan_studies-important": "Pakistan Key Facts",
    "general-law": "Law Essentials",
    "general-agriculture": "Agriculture Essentials",
    "general_knowledge-most-important-abbreviations": "Abbreviations",
    "computer-information-technology-it": "IT Fundamentals",
    "everyday_science-basics-of-everyday-science": "Everyday Science Basics",
    "general_science-general-science-class-9": "Class 9 Science",
    "general_science-general-science-class-10": "Class 10 Science",
    "current_affairs-covid19": "COVID-19 in Pakistan",
    "general_knowledge-covid-19": "COVID-19 Worldwide",
}
# Merged view topics: new topic id -> (EN, UR, category, [leaf ids])
MERGES = {
    "topic-synonyms-antonyms": ("Synonyms & Antonyms", "ہم معنی و متضاد الفاظ",
                                "english_language",
                                ["english-synonyms", "english-antonyms"]),
    "topic-capitals-currencies": ("Capitals & Currencies", "دارالحکومت و کرنسیاں",
                                  "world_knowledge",
                                  ["general_knowledge-capital-of-world-countries",
                                   "general_knowledge-currency-of-world-countries"]),
    "topic-percentage-profit-loss": ("Percentage, Profit & Loss", "فیصد، منافع و نقصان",
                                     "mathematics",
                                     ["mathematics-percentage",
                                      "mathematics-profit-and-loss"]),
}
# Leaves absorbed into a merge are not shown separately.
ABSORBED = {leaf for _, _, _, leaves in MERGES.values() for leaf in leaves}

# Keyword specialist topics: (topic id, EN, UR, category, regex)
# Applied to the mixed / general leaves listed in KEYWORD_SOURCES, and
# (for medical) also to biology/health leaves. Matched questions are
# additionally arranged under the specialist topic; the original leaf
# collection stays complete.
KEYWORD_TOPICS = [
    ("topic-pharmacy-essentials", "Pharmacy Essentials", "فارمیسی کی بنیادیں", "pharmacy",
     r"\b(pharmacist|pharmacy|dispensing|dosage form|tablet|capsule|syrup|ointment|prescription)\b"),
    ("topic-pharmacology-basics", "Pharmacology Basics", "علم الادویہ کی بنیادیں", "pharmacology",
     r"\b(pharmacology|antibiotic|analgesic|antipyretic|sedative|drug action|side effect|adverse effect|mechanism of action)\b"),
    ("topic-lab-technology", "Laboratory Technology", "لیبارٹری ٹیکنالوجی", "laboratory_technology",
     r"\b(laboratory|microscope|centrifuge|blood sample|urine test|haemoglobin|hemoglobin|esr\b|wbc|rbc|platelet count|culture medium|staining)\b"),
    ("topic-radiology-imaging", "Radiology & Imaging", "ریڈیالوجی و امیجنگ", "radiology_imaging",
     r"\b(x-ray|x ray|radiology|radiograph|ct scan|mri|ultrasound|sonograph|mammograph|contrast media)\b"),
    ("topic-dental-care", "Dental Care", "دندان کی دیکھ بھال", "dental",
     r"\b(dental|dentist|tooth|teeth|gingiv|caries|enamel|denture|orthodont)\b"),
    ("topic-physiotherapy-basics", "Physiotherapy Basics", "فزیوتھراپی کی بنیادیں", "physiotherapy",
     r"\b(physiotherap|rehabilitation|range of motion|muscle strength|gait|posture correction)\b"),
    ("topic-microbiology", "Microbiology & Pathology", "مائیکرو بائیولوجی و پیتھالوجی", "microbiology_pathology",
     r"\b(bacteria|virus|fungi|microorganism|pathogen|infection|immunity|antibody|antigen|vaccine|parasite)\b"),
    ("topic-human-anatomy-kw", "Human Body Systems", "انسانی جسم کے نظام", "anatomy_physiology",
     r"\b(heart|liver|kidney|lung|brain|stomach|intestine|blood vessel|artery|vein|nerve|muscle|bone|skeleton|gland|hormone)\b"),
    ("topic-engineering-basics", "Engineering Basics", "انجینئرنگ کی بنیادیں", "engineering",
     r"\b(engineering|concrete|cement|steel structure|beam|column|load bearing|surveying|thermodynamic|circuit|voltage|resistance|ohm)\b"),
    ("topic-clerical-office", "Clerical & Office Skills", "کلرکی و دفتری مہارت", "clerical_office",
     r"\b(typing speed|shorthand|filing|dispatch|diary register|noting|drafting|office procedure|stenographer|key depression)\b"),
    ("topic-criminology", "Criminology & Security", "جرمیات و سیکیورٹی", "criminology_security",
     r"\b(crime|criminal|fir\b|investigation|forensic|prison|jail|police station|constable|security guard|terroris)\b"),
    ("topic-journalism-media", "Journalism & Media", "صحافت و میڈیا", "journalism_media",
     r"\b(journalis|newspaper|news agency|editor|reporter|media|broadcast|television channel|press club)\b"),
    ("topic-library-science", "Library Science", "لائبریری سائنس", "library_science",
     r"\b(library|librarian|catalogu|dewey|bibliograph|isbn|issn|archive)\b"),
    ("topic-veterinary", "Veterinary & Livestock", "ویٹرنری و مویشی", "veterinary_livestock",
     r"\b(veterinary|livestock|cattle|buffalo|poultry|animal husbandry|dairy farm|goat|sheep breed)\b"),
    ("topic-forestry-wildlife", "Forestry & Wildlife", "جنگلات و جنگلی حیات", "forestry_wildlife",
     r"\b(forest|wildlife|national park|endangered species|deforestation|afforestation|timber)\b"),
    ("topic-food-nutrition", "Food & Nutrition", "خوراک و غذائیت", "food_nutrition",
     r"\b(nutrition|vitamin|protein|carbohydrate|balanced diet|calorie|malnutrition|food safety)\b"),
    ("topic-geology-mining", "Geology & Mining", "ارضیات و کان کنی", "geology_mining",
     r"\b(geolog|mineral|rock type|igneous|sedimentary|metamorphic|mining|coal mine|earthquake|seismic|fossil)\b"),
    ("topic-business-commerce-kw", "Business & Commerce", "کاروبار و تجارت", "business_commerce",
     r"\b(marketing|management|entrepreneur|business|commerce|trade|import|export|stock exchange|share market)\b"),
    ("topic-accounting-kw", "Accounting & Finance", "اکاؤنٹنگ و مالیات", "accounting_finance",
     r"\b(accounting|ledger|balance sheet|debit|credit entry|journal entry|audit|taxation|income tax)\b"),
    ("topic-psychology-kw", "Psychology Practice", "نفسیات", "psychology",
     r"\b(psycholog|behaviour|behavior|personality|intelligence test|learning theory|motivation theory)\b"),
    ("topic-political-science-kw", "Political Science & IR", "سیاسیات و بین الاقوامی تعلقات", "political_science_ir",
     r"\b(democracy|dictatorship|foreign policy|diplomacy|political party|election commission|parliament)\b"),
    ("topic-social-work-kw", "Social Work & Sociology", "سماجی کام و عمرانیات", "social_work_sociology",
     r"\b(sociolog|social work|community development|social welfare|population growth|urbanization|urbanisation)\b"),
    ("topic-statistics-kw", "Statistics Practice", "شماریات", "statistics",
     r"\b(statistics|mean median|standard deviation|probability|frequency distribution|sampling)\b"),
    ("topic-banking-kw", "Banking & Economics", "بینکاری و معاشیات", "banking_economics",
     r"\b(bank|banking|interest rate|inflation|gdp|monetary|fiscal|loan|deposit account|central bank)\b"),
    ("topic-agriculture-kw", "Agriculture & Environment", "زراعت و ماحول", "agriculture_environment",
     r"\b(agriculture|crop|fertilizer|fertiliser|irrigation|seed variety|pesticide|soil type|environment pollution|climate change)\b"),
]
KEYWORD_SOURCES = {
    "general-mixed", "english-mixed", "urdu-mixed", "islamic-mixed",
    "pakistan_studies-mixed", "general_knowledge-mixed",
    "current_affairs-mixed", "everyday_science-mixed",
    "computer-mixed", "mathematics-mixed",
    "everyday_science-biology", "everyday_science-disease",
    "everyday_science-basics-of-everyday-science",
    "everyday_science-branch-of-science",
    "general-law", "general-agriculture",
}
# Department set-reference topics: topic id -> (EN, UR, category, [entry ids])
SET_TOPICS = [
    ("topic-mdcat-collection", "MDCAT Practice Collection", "MDCAT مشقی مجموعہ",
     "medical_mdcat", ["health-mdcat-practice-compilation"]),
    ("topic-nursing-collections", "Nursing Practice Collections", "نرسنگ مشقی مجموعے",
     "nursing", ["health-charge-nurse", "health-staff-nurse",
                 "health-bsn-nursing-practice-compilation",
                 "health-afns-nursing-practice-compilation",
                 "health-nursing-assistant"]),
    ("topic-lab-assistant", "Laboratory Assistant Collection", "لیبارٹری اسسٹنٹ مجموعہ",
     "laboratory_technology", ["health-laboratory-assistant"]),
    ("topic-engineering-collections", "Engineering Practice Collections", "انجینئرنگ مشقی مجموعے",
     "engineering", ["other-sub-engineer-civil", "other-civil-engineer",
                     "other-electrical-engineering-practice-compilation",
                     "other-mechanical-engineering-practice-compilation",
                     "armed_forces-military-engineering-services-mes-practice-compilation",
                     "other-university-of-engineering-and-technology-uet-practice-compilation"]),
    ("topic-junior-clerk-collection", "Junior Clerk Practice Collection", "جونیئر کلرک مشقی مجموعہ",
     "clerical_office", ["other-junior-clerk"]),
    ("topic-css-pms-collections", "CSS/PMS Practice Collections", "CSS/PMS مشقی مجموعے",
     "css_pms", ["other-css-practice-compilation",
                 "other-css-mpt-practice-compilation",
                 "other-pms-practice-compilation"]),
    ("topic-forestry-collections", "Forestry Practice Collections", "جنگلات مشقی مجموعے",
     "forestry_wildlife", ["other-forest-guard",
                           "other-forest-department-practice-compilation"]),
    ("topic-library-collection", "Library Practice Collection", "لائبریری مشقی مجموعہ",
     "library_science", ["other-national-library-of-pakistan-nlp-practice-compilation"]),
    ("topic-agriculture-collections", "Agriculture Practice Collections", "زراعت مشقی مجموعے",
     "agriculture_environment", ["other-agriculture-officer",
                                 "other-agriculture-practice-compilation"]),
    ("topic-food-collections", "Food Department Collections", "محکمہ خوراک مجموعے",
     "food_nutrition", ["other-food-department-practice-compilation",
                        "other-food-grain-supervisor"]),
]

POPULAR_LEAVES = [
    "english-synonyms", "english-sentence-completion", "english-mark-the-correct-sentence",
    "english-preposition", "english-tenses",
    "islamic-prophet-muhammad", "islamic-quran-and-surah",
    "islamic-khulafa-rashideen",
    "pakistan_studies-mountains-in-pakistan",
    "pakistan_studies-rivers-canals-lakes",
    "pakistan_studies-constitution",
    "pakistan_studies-pakistan-history-712-1947",
    "pakistan_studies-pakistan-history-1947-onwards",
    "pakistan_studies-geography-of-pakistan",
    "general_knowledge-capital-of-world-countries", "general_knowledge-international-organization",
    "general_knowledge-world-geography",
    "general_knowledge-international-sports-games-events",
    "everyday_science-biology", "everyday_science-physics",
    "everyday_science-chemistry", "everyday_science-human-body-organs",
    "everyday_science-planets",
    "mathematics-basic-math", "mathematics-percentage",
    "mathematics-algebra", "mathematics-iq-questions", "mathematics-series-completion",
    "computer-information-technology-it", "computer-ms-office",
    "computer-ms-word", "computer-ms-excel",
    "computer-computer-shortcut-keys",
    "intelligence-verbal-intelligence", "intelligence-analytical-reasoning",
    "pedagogy-mixed", "urdu-urdu-famous-authors",
    "urdu-urdu-idioms-in-urdu", "general-law", "nursing-general-nursing",
    "current_affairs-first-in-pakistan",
]

BANNED_NAME = re.compile(
    r"\(General\)|\(Urdu\)|— General$|\(CSS\)|Most Important|Key Concepts|"
    r"Practice Set|Questions$|testpoint", re.I)


def clean_en(name):
    name = re.sub(r"\s*\((General|Urdu)\)\s*", " ", name)
    name = re.sub(r"\s*—\s*General$", "", name)
    name = name.replace("Class 9 — General", "Class 9 Science")
    name = name.replace("Class 10 — General", "Class 10 Science")
    name = re.sub(r"\s+", " ", name).strip(" -—")
    return name


def clean_ur(name):
    name = name.replace("(عمومی)", "").replace("(اردو)", "")
    return re.sub(r"\s+", " ", name).strip()


def load_json(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def write_gz(path, obj):
    raw = json.dumps(obj, ensure_ascii=False, separators=(",", ":")).encode()
    gz = gzip.compress(raw, compresslevel=6, mtime=0)
    with open(path, "wb") as f:
        f.write(gz)
    return len(gz), hashlib.sha256(gz).hexdigest()


def main():
    catalog = load_json(os.path.join(ASSETS, "catalog.json"))
    if catalog.get("version") != 3:
        print("catalog is not v3; refusing to re-run over v4", file=sys.stderr)
        return 1
    manifest_old = load_json(os.path.join(PACKS, "manifest.json"))

    # ---- load every v3 pack: bank + set lists
    bank = {}          # id -> question dict (subject-pack variant preferred)
    set_lists = {}     # set id -> [question ids] (full original list)
    pack_objs = {}
    for info in manifest_old["packs"]:
        path = os.path.join(PACKS, os.path.basename(info["file"]))
        with gzip.open(path, "rt", encoding="utf-8") as f:
            pack = json.load(f)
        pack_objs[info["id"]] = (info, pack)
        for s in pack["sets"]:
            ids = list(dict.fromkeys(s["q"]))  # no repeats inside a list
            if s["id"] in set_lists and set_lists[s["id"]] != ids:
                print(f"WARN set {s['id']} differs across packs", file=sys.stderr)
            set_lists.setdefault(s["id"], ids)
        for q in pack["questions"]:
            if q["i"] not in bank or info["kind"] == "subject":
                bank[q["i"]] = q
    unique_total = len(bank)

    # ---- leaf topics from catalog subjects
    leaves = {}  # leaf id -> dict(subject,parent,titleEn,titleUr)
    for subj in catalog["subjects"]:
        for topic in subj["topics"]:
            subs = topic.get("subtopics") or []
            if subs:
                for sub in subs:
                    leaves[sub["id"]] = dict(
                        subject=subj["id"], parent=topic["titleEn"],
                        titleEn=sub["titleEn"], titleUr=sub["titleUr"])
            else:
                leaves[topic["id"]] = dict(
                    subject=subj["id"], parent="",
                    titleEn=topic["titleEn"], titleUr=topic["titleUr"])

    def leaf_category(leaf_id):
        if leaf_id in LEAF_CAT:
            return LEAF_CAT[leaf_id]
        leaf = leaves[leaf_id]
        # class-wise science leaves
        title = leaf["titleEn"].lower()
        if leaf["subject"] == "general_science":
            if "biology" in title:
                return "biology"
            if "chemistry" in title:
                return "chemistry"
            if "physics" in title:
                return "physics"
            return "general_everyday_science"
        if leaf["subject"] == "mathematics" and leaf["parent"] == "Arithmetic":
            return "mathematics"
        if leaf["subject"] == "mathematics" and "Algebra" in leaf["parent"]:
            return "mathematics"
        return PARENT_CAT.get((leaf["subject"], leaf["parent"]),
                              SUBJECT_CAT[leaf["subject"]])

    # primary category per question (from its finest topic leaf)
    primary = {}
    for qid, q in bank.items():
        leaf = q.get("t")
        primary[qid] = leaf_category(leaf) if leaf in leaves else "mixed_practice"

    # ---- build category topics
    cat_topics = defaultdict(list)   # cat id -> [topic dict]
    topic_ids_by_cat = defaultdict(set)

    def add_topic(cat_id, topic_id, title_en, title_ur, ids, popular=False):
        ids = list(dict.fromkeys(ids))
        if not ids or topic_id in topic_ids_by_cat[cat_id]:
            return
        topic_ids_by_cat[cat_id].add(topic_id)
        cat_topics[cat_id].append(dict(
            id=topic_id, titleEn=clean_en(title_en), titleUr=clean_ur(title_ur),
            questionCount=len(ids), packId=f"cat-{cat_id}",
            group=CAT[cat_id][5], popular=popular, _ids=ids))

    for leaf_id, leaf in leaves.items():
        if leaf_id in ABSORBED:
            continue
        cat_id = leaf_category(leaf_id)
        add_topic(cat_id, leaf_id, RENAME.get(leaf_id, leaf["titleEn"]),
                  leaf["titleUr"], set_lists.get(leaf_id, []),
                  popular=leaf_id in POPULAR_LEAVES)
    for topic_id, (en, ur, cat_id, leaf_ids) in MERGES.items():
        ids = []
        for leaf_id in leaf_ids:
            ids.extend(set_lists.get(leaf_id, []))
        add_topic(cat_id, topic_id, en, ur, ids,
                  popular=any(l in POPULAR_LEAVES for l in leaf_ids))

    # keyword specialist topics (views over mixed/general collections)
    # Keyword specialist views search the whole bank (except pure
    # language leaves, where a word match is not subject content).
    source_ids = [qid for qid, q in bank.items()
                  if not (q.get("t") or "").startswith(("english-", "urdu-"))]
    for topic_id, en, ur, cat_id, pattern in KEYWORD_TOPICS:
        rx = re.compile(pattern, re.I)
        ids = [qid for qid in source_ids
               if qid in bank and rx.search(bank[qid].get("q", ""))]
        if len(ids) >= 5:
            add_topic(cat_id, topic_id, en, ur, ids)

    # department set-reference topics (full original set lists)
    entry_sets = {}
    for dept in catalog["departments"]:
        for entry in dept["posts"] + dept["practiceSets"]:
            entry_sets[entry["id"]] = [s["id"] for s in entry["sets"]]
    for topic_id, en, ur, cat_id, entry_ids in SET_TOPICS:
        ids = []
        for entry_id in entry_ids:
            for set_id in entry_sets.get(entry_id, []):
                ids.extend(set_lists.get(set_id, []))
        add_topic(cat_id, topic_id, en, ur, ids)

    # ---- honest totals
    dept_set_ids = set()
    for dept in catalog["departments"]:
        for entry in dept["posts"] + dept["practiceSets"]:
            for s in entry["sets"]:
                dept_set_ids.add(s["id"])
    arranged_dept = sum(len(set_lists[s]) for s in dept_set_ids)
    arranged_topics = sum(len(set_lists[l]) for l in leaves)
    arranged_total = arranged_dept + arranged_topics

    # ---- category packs: questions = union of topic ids in the category
    pack_infos = []
    subjects_out = []
    empty_categories = []
    category_counts = {}
    for cat in CATEGORIES:
        cat_id = cat[0]
        topics = sorted(cat_topics.get(cat_id, []),
                        key=lambda t: -t["questionCount"])
        if not topics:
            empty_categories.append(cat_id)
            continue
        qids = []
        seen = set()
        for t in topics:
            for qid in t["_ids"]:
                if qid not in seen:
                    seen.add(qid)
                    qids.append(qid)
        questions = []
        for qid in qids:
            q = dict(bank[qid])
            q["s"] = primary[qid]
            questions.append(q)
        pack = dict(packId=f"cat-{cat_id}", version=4, questions=questions,
                    sets=[dict(id=t["id"], titleEn=t["titleEn"], service=None,
                               year=None, q=t["_ids"]) for t in topics])
        gz_bytes, sha = write_gz(os.path.join(PACKS, f"cat-{cat_id}.json.gz"), pack)
        pack_infos.append(dict(
            id=f"cat-{cat_id}", kind="category", version=4,
            titleEn=cat[1], titleUr=cat[2], questionCount=len(questions),
            file=f"packs/cat-{cat_id}.json.gz", gzipBytes=gz_bytes, sha256=sha))
        category_counts[cat_id] = len(questions)
        subjects_out.append(dict(
            id=cat_id, titleEn=cat[1], titleUr=cat[2], code=cat[3],
            color=cat[4], group=cat[5], section=cat[6],
            questionCount=len(questions), packId=f"cat-{cat_id}",
            topics=[{k: v for k, v in t.items() if not k.startswith("_")}
                    for t in topics]))

    # ---- rewrite metadata in department/paper packs (lists untouched)
    for pack_id, (info, pack) in pack_objs.items():
        if info["kind"] == "subject":
            continue  # old subject packs stay on Pages for old app versions
        for q in pack["questions"]:
            if q["i"] in primary:
                q["s"] = primary[q["i"]]
        pack["version"] = 4
        path = os.path.join(PACKS, os.path.basename(info["file"]))
        gz_bytes, sha = write_gz(path, pack)
        pack_infos.append(dict(
            id=info["id"], kind=info["kind"], version=4,
            titleEn=info["titleEn"], titleUr=info["titleUr"],
            questionCount=info["questionCount"], file=info["file"],
            gzipBytes=gz_bytes, sha256=sha))

    # departments: point topic-less entries at v4 packs (ids unchanged)
    departments = catalog["departments"]
    papers = catalog["papers"]

    popular_out = []
    for subj in subjects_out:
        for t in subj["topics"]:
            if t["popular"]:
                popular_out.append(dict(
                    topicId=t["id"], subjectId=subj["id"],
                    titleEn=t["titleEn"], titleUr=t["titleUr"],
                    questionCount=t["questionCount"], packId=t["packId"]))
    popular_out.sort(key=lambda p: -p["questionCount"])
    popular_out = popular_out[:40]
    popular_ids = {p["topicId"] for p in popular_out}
    for subj in subjects_out:
        for t in subj["topics"]:
            t["popular"] = t["id"] in popular_ids

    catalog_out = dict(
        version=4, generated="2026-12-22",
        totalQuestions=unique_total,
        arrangedQuestions=arranged_total,
        arrangedBreakdown=dict(departmentAndPaperSets=arranged_dept,
                               topicCollections=arranged_topics),
        subjects=subjects_out, departments=departments, papers=papers,
        popularTopics=popular_out, packs=pack_infos,
        idMigration=catalog.get("idMigration", {}))
    with open(os.path.join(ASSETS, "catalog.json"), "w", encoding="utf-8") as f:
        json.dump(catalog_out, f, ensure_ascii=False, separators=(",", ":"))

    manifest = dict(version=4, packs=pack_infos)
    with open(os.path.join(PACKS, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=1)

    # ---- starter: same 2000 questions, category metadata, topic sets
    starter = load_json(os.path.join(ASSETS, "starter.json"))
    starter_qs = []
    for q in starter["questions"]:
        q = dict(bank[q["i"]])
        q["s"] = primary[q["i"]]
        starter_qs.append(q)
    starter_ids = {q["i"] for q in starter_qs}
    starter_sets = []
    for subj in subjects_out:
        for t in subj["topics"]:
            ids = [i for i in
                   next(x["_ids"] for x in cat_topics[subj["id"]]
                        if x["id"] == t["id"]) if i in starter_ids]
            if ids:
                starter_sets.append(dict(id=t["id"], titleEn=t["titleEn"],
                                         service=None, year=None, q=ids))
    with open(os.path.join(ASSETS, "starter.json"), "w", encoding="utf-8") as f:
        json.dump(dict(packId="starter", version=4, questions=starter_qs,
                       sets=starter_sets), f, ensure_ascii=False,
                  separators=(",", ":"))

    # ---- validation
    errors = []
    names = [s["titleEn"] for s in subjects_out]
    names += [t["titleEn"] for s in subjects_out for t in s["topics"]]
    for name in names:
        if BANNED_NAME.search(name):
            errors.append(f"banned name: {name}")
    for subj in subjects_out:
        seen_titles = set()
        for t in subj["topics"]:
            if t["titleEn"].lower() in seen_titles:
                errors.append(f"duplicate topic {t['titleEn']} in {subj['id']}")
            seen_titles.add(t["titleEn"].lower())
        if subj["questionCount"] == 0:
            errors.append(f"empty category shown: {subj['id']}")
        for t in subj["topics"]:
            if t["questionCount"] == 0:
                errors.append(f"empty topic: {t['id']}")
    for set_id, ids in set_lists.items():
        if len(ids) != len(set(ids)):
            errors.append(f"repeat inside list {set_id}")
    if sum(1 for _ in bank) != unique_total:
        errors.append("bank size changed")
    report = dict(
        uniqueQuestions=unique_total, arrangedQuestions=arranged_total,
        arrangedDepartmentAndPaperSets=arranged_dept,
        arrangedTopicCollections=arranged_topics,
        categoriesShown=len(subjects_out), emptyCategories=empty_categories,
        categoryCounts=category_counts,
        topicsTotal=sum(len(s["topics"]) for s in subjects_out),
        popularTopics=len(popular_out), packs=len(pack_infos),
        largestPack=max(p["gzipBytes"] for p in pack_infos),
        totalPackGzip=sum(p["gzipBytes"] for p in pack_infos),
        errors=errors)
    print(json.dumps(report, ensure_ascii=False, indent=1))
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
