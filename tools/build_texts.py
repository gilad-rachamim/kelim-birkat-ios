"""Builds Sources/texts.json from the Sefaria JSON files in tools/sefaria/. Run: python -I tools/build_texts.py

No liturgy is typed here: every word of the prayer comes from a source segment (picked by index).
This file only strips the source's HTML and instruction labels and turns the source's optional
words into markers {{flag:words}} / {{!flag:words}} that the app resolves by the date.
"""
import html, json, re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def load(name):
    d = json.loads((ROOT / f"tools/sefaria/{name}.json").read_text(encoding="utf-8"))
    v = d["versions"][0]
    return v["text"], {"ref": d["ref"], "version": v["versionTitle"], "license": v["license"]}


ASH, ASH_INFO = load("ashkenaz")
SEF, SEF_INFO = load("sefard")
EDOT, EDOT_INFO = load("edot")


def clean(s):
    """Strip tags; the source's bold opening word is kept as **word**."""
    s = re.sub(r"<br\s*/?>", "\n", s)
    s = re.sub(r"</?b>", "**", s)
    s = html.unescape(re.sub(r"<[^>]+>", "", s))
    s = s.replace("\u00a0", " ").replace("\u2009", " ")
    s = re.sub(r"\*\*\s*\*\*", " ", s)
    s = re.sub(r"[ \t]+", " ", s)
    return re.sub(r" *\n *", "\n", s).strip()


def sub(s, old, new, count=1):
    """Exact replacement that fails loudly if the source text is not what we expect."""
    out, n = re.subn(old, new, s, count=count)
    if not n:
        raise SystemExit(f"pattern not found: {old!r} in {s[:120]!r}")
    return out


def T(text, when=None, mark=False, small=False):
    """A prayer block. when = list of flags (any of them), mark = highlighted as today's addition."""
    text = clean(text)
    assert text, "empty source segment"
    b = {"k": "t", "t": text}
    if when:
        b["when"] = when
    if mark:
        b["mark"] = True
    if small:
        b["small"] = True
    return b


def R(text, when=None):
    """A rubric (instruction). Not part of the prayer."""
    b = {"k": "r", "t": clean(text)}
    if when:
        b["when"] = when
    return b


def page(key, title, blocks, when=None):
    p = {"key": key, "title": title, "blocks": blocks}
    if when:
        p["when"] = when
    return p


YAALEH_DAYS = [("rc", "ראש חודש"), ("pesach", "פסח"), ("shavuot", "שבועות"), ("sukkot", "סוכות"),
               ("shemini", "שמיני עצרת"), ("rh", "ראש השנה")]
FORGOT = ["shabbat", "rc", "yomtov"]


def ashkenaz_like(t, ix, shavuot_line):
    """ix: segment indices of one Metsudah text (Ashkenaz or Sefard)."""
    def ten(s):
        # "(<small>בעשרה</small> אֱלֺהֵינוּ)" -> only with ten
        return sub(s, r" ?\(<small>בעשרה</small> ([^)]+)\)", r"{{ten: \1}}")

    zimun = [
        R("המזמן:"), T(t[ix["rabotai"]]),
        R("המסובים:"), T(t[ix["yehi1"]]),
        R("המזמן חוזר:"), T(t[ix["yehi2"]]),
        R("וממשיך:"), T(ten(t[ix["birshut"]])),
        R("המסובים:"), T(ten(t[ix["baruch1"]])),
        R("המזמן חוזר:"), T(ten(t[ix["baruch2"]])),
    ]
    if "baruchhu" in ix:
        zimun += [R("ויש המוסיפים:"), T(sub(t[ix["baruchhu"]], r"^<small>[^<]*</small>\s*", "")
                                       if "<small>" in t[ix["baruchhu"]] else t[ix["baruchhu"]])]

    occasion = {"rc": t[ix["rc_line"]], "pesach": t[ix["pesach_line"]], "shavuot": shavuot_line,
                "sukkot": t[ix["sukkot_line"]], "shemini": t[ix["shemini_line"]], "rh": t[ix["rh_line"]]}
    yaaleh = [T(t[ix["yaaleh"]], ["yaaleh"], True)]
    for flag, _ in YAALEH_DAYS:
        yaaleh.append(T(sub(occasion[flag], r"^<small>[^<]*</small>\s*", ""), [flag], True))
    yaaleh.append(T(t[ix["zochrenu"]], ["yaaleh"], True))

    # "<word> X Y (<small>note</small> <other word> X Y)" -> one of the two words by the day
    migdol = sub(t[ix["final"]], r"(\S+)( \S+ \S+) \(<small>[^<]*</small> (\S+) \S+ [^)]*\)",
                 r"{{!migdol:\1}}{{migdol:\3}}\2")

    nisim_prefix = []
    pages = [
        page("opening", "לפני הברכה", [
            R("בימות החול:", ["weekday"]), T(t[ix["naharot"]], ["weekday"]),
            R("בשבת, ביום טוב ובימים שאין אומרים בהם תחנון:", ["special"]), T(t[ix["maalot"]], ["special"]),
        ]),
        page("zimun", "זימון", zimun, ["zimun"]),
        page("zan", "ברכת הזן", [T(t[ix["zan"]])]),
        page("land", "ברכת הארץ", nisim_prefix + [
            T(t[ix["nodeh"]]),
            R("על הניסים:", ["nisim"]), T(t[ix["nisim"]], ["nisim"], True),
            T(t[ix["chanukah"]], ["chanukah"], True), T(t[ix["purim"]], ["purim"], True),
            T(t[ix["hakol"]]),
        ]),
        page("jerusalem", "בונה ירושלים", [
            T(t[ix["rachem"]]),
            R("בשבת מוסיפים:", ["shabbat"]), T(t[ix["retzeh"]], ["shabbat"], True),
            R("יעלה ויבוא:", ["yaaleh"]), *yaaleh,
            T(t[ix["uvneh"]]),
        ]),
        page("tov", "הטוב והמטיב", [T(t[ix["hatov"]])]),
    ]
    har = [T(t[i]) for i in ix["harachaman"]]
    har += ix["table"](t)
    har += [
        T(t[ix["h_shabbat"]], ["shabbat"], True),
        T(t[ix["h_rc"]], ["rc"], True),
        T(t[ix["h_yt"]], ["yomtov"], True),
        T(t[ix["h_rh"]], ["rh"], True),
        T(t[ix["h_sukkot"]], ["sukkot"], True),
    ]
    pages.append(page("harachaman", "הרחמן", har))
    pages.append(page("end", "חתימה", [T(migdol), T(t[ix["yiru"]])]))
    f = ix["forgot"]
    pages.append(page("forgot", "שכחתם תוספת?", [
        R("ברכה למי ששכח ״רצה״ או ״יעלה ויבוא״ ונזכר לפני ״הטוב והמטיב״. הדינים משתנים לפי היום והסעודה – אם יש ספק, שאלו רב."),
        R("בשבת:", ["shabbat"]), T(t[f[0]], ["shabbat"]),
        R("בראש חודש:", ["rc"]), T(t[f[1]], ["rc"]),
        R("ביום טוב:", ["yomtov"]), T(t[f[2]], ["yomtov"]),
        R("ביום טוב שחל בשבת:", ["ytshabbat"]), T(t[f[3]], ["ytshabbat"]),
        R("בראש השנה:", ["rh"]), T(t[f[4]], ["rh"]),
        R("בראש השנה שחל בשבת:", ["rhshabbat"]), T(t[f[5]], ["rhshabbat"]),
    ], FORGOT))
    return pages


def ash_table(t):
    return [
        R("הסמוך על שולחן הוריו:"), T(t[57]),
        R("הסמוך על שולחן עצמו:"), T(t[59]),
        T(t[60]),
        R("אורח אצל אחרים מברך את בעל הבית:"), T(t[62]),
        T(t[63]),
    ]


def sef_table(t):
    return [
        R("הסמוך על שולחן הוריו:"), T(t[72]),
        R("הסמוך על שולחן עצמו:"), T(t[74]),
        T(t[75]),
        R("אורח אצל אחרים מברך את בעל הבית:"), T(t[77]),
        T(t[78]),
    ]


ashkenaz = ashkenaz_like(ASH, {
    "naharot": 1, "maalot": 3, "rabotai": 6, "yehi1": 8, "yehi2": 10, "birshut": 12, "baruch1": 14,
    "baruch2": 18, "baruchhu": 19, "zan": 21, "nodeh": 23, "nisim": 25, "chanukah": 27, "purim": 29,
    "hakol": 30, "rachem": 32, "retzeh": 34, "yaaleh": 36, "rc_line": 37, "pesach_line": 38,
    "sukkot_line": 40, "shemini_line": 41, "rh_line": 42, "zochrenu": 44, "uvneh": 46, "hatov": 48,
    "harachaman": range(49, 56), "table": ash_table, "h_shabbat": 65, "h_rc": 67, "h_yt": 69,
    "h_rh": 71, "h_sukkot": 73, "final": 74, "yiru": 75, "forgot": [78, 80, 82, 84, 86, 88],
}, ASH[39])

# Sefard has no Shavuot line in this edition; the same publisher's line is taken from the Ashkenaz text
# (identical to the Torat Emet Sefard wording).
sefard = ashkenaz_like(SEF, {
    "naharot": 1, "maalot": 3, "rabotai": 8, "yehi1": 10, "yehi2": 12, "birshut": 14, "baruch1": 16,
    "baruch2": 18, "baruchhu": 20, "zan": 36, "nodeh": 38, "nisim": 40, "chanukah": 42, "purim": 44,
    "hakol": 45, "rachem": 47, "retzeh": 49, "yaaleh": 51, "rc_line": 52, "pesach_line": 53,
    "sukkot_line": 55, "shemini_line": 56, "rh_line": 57, "zochrenu": 59, "uvneh": 61, "hatov": 63,
    "harachaman": range(64, 71), "table": sef_table, "h_shabbat": 80, "h_rc": 82, "h_yt": 84,
    "h_rh": 86, "h_sukkot": 88, "final": 89, "yiru": 90, "forgot": [93, 95, 99, 101, 103, 105],
}, ASH[39])


def strip_small(s):
    return re.sub(r"<small>[^<]*</small>", "", s)


def unwrap(s):
    """Edot: whole segments are wrapped in <small> to mark them as additions; remove the label and wrapper."""
    s = re.sub(r"<small><small>(?:ביום טוב מוסיפים:)</small> (טוֹב)</small>", r"{{yomtov:\1 }}", s)
    s = re.sub(r"<small><small>[^<]*</small>", "", s)
    s = re.sub(r"<small>(?:בשבת|בר''ח|ברה''ש|בסוכות|במועדים|ביו''ט|בחנוכה אומרים|בחנוכה ופורים אומרים)</small>", "", s)
    s = re.sub(r"<small>בפורים אומרים ", "<small>", s)
    return re.sub(r"</?small>", "", s)


E = EDOT
zimun10 = E[10]
zimun10 = sub(zimun10, r"\(<small>בשבת</small> ([^)]+)\)", r"{{shabbat:\1}}")
zimun10 = sub(zimun10, r"\(<small>ביו\"ט</small> ([^)]+)\)", r"{{yomtov:\1}}")
zimun10 = sub(zimun10, r"\(<small>בסוכה</small> ([^)]+)\)", r"{{sukkot:\1}}")


def ten_edot(s):
    return sub(s, r" ?<small>\(בעשרה ויותר: <b>([^<]+)</b>\)</small>", r"{{ten: \1}}")


zan = sub(sub(E[15], r" <small>\(ר\"ת.*?\)</small>", ""), r" <small>\(כמספר.*?</small>", "")

edot_migdol = sub(E[58], r"(\S+) \(<small>[^<]*</small> (\S+)\)", r"{{!migdol:\1}}{{migdol:\2}}")

guest = E[56].split("<br><br>")
assert len(guest) == 3, len(guest)

e_occ = [("rc", 27), ("pesach", 28), ("shavuot", 29), ("rh", 30), ("sukkot", 31), ("shemini", 32)]

edot = [
    page("opening", "לפני הברכה", [R("נוטלים מים אחרונים ואומרים:"), T(unwrap(E[2])), T(unwrap(E[3]))]),
    page("zimun", "זימון", [
        R("המזמן:"), T(E[6]), R("המסובים:"), T(E[8]), R("המזמן:"), T(ten_edot(zimun10)),
        R("המסובים:"), T(ten_edot(E[12])), R("המזמן:"), T(ten_edot(E[14])),
    ], ["zimun"]),
    page("zan", "ברכת הזן", [T(zan)]),
    page("land", "ברכת הארץ", [
        T(E[16]),
        R("על הניסים:", ["nisim"]), T(unwrap(E[18]), ["nisim"], True),
        T(unwrap(E[19]), ["chanukah"], True), T(unwrap(E[20]), ["purim"], True),
        T(E[21]),
    ]),
    page("jerusalem", "בונה ירושלים", [
        T(E[22]),
        R("בשבת אומרים:", ["shabbat"]), T(unwrap(E[24]), ["shabbat"], True),
        R("יעלה ויבוא:", ["yaaleh"]), T(unwrap(E[26]), ["yaaleh"], True),
        *[T(unwrap(E[i]), [f], True) for f, i in e_occ],
        T(unwrap(E[33]), ["yaaleh"], True),
        T(sub(E[34], r" <small>ואומר בלחש</small>", "")),
    ]),
    page("tov", "הטוב והמטיב", [T(strip_small(E[41]).strip())]),
    page("harachaman", "הרחמן", [
        T(E[42]),
        T(unwrap(E[44]), ["shabbat"], True), T(unwrap(E[46]), ["rc"], True), T(unwrap(E[48]), ["rh"], True),
        T(unwrap(E[50]), ["sukkot"], True), T(unwrap(E[52]), ["moed"], True), T(unwrap(E[54]), ["yomtov"], True),
        T(E[55]),
        R("אורח אומר:"), T(unwrap(re.sub(r"<small>אורח אומר</small><br>", "", guest[0]))),
        R("בסעודת חתן:"), T(re.sub(r"<small>בסעודת חתן</small><br>", "", guest[1]), small=True),
        R("בסעודת מילה:"), T(unwrap(re.sub(r"<small>בסעודת מילה</small><br>", "", guest[2])), small=True),
        T(E[57]),
    ]),
    page("end", "חתימה", [T(edot_migdol)]),
    page("forgot", "שכחתם תוספת?", [
        R("למי ששכח ״רצה״ או ״יעלה ויבוא״ ונזכר לפני ברכת הטוב והמטיב. שם ומלכות אומרים רק בשבת או בליל יום טוב ראשון של פסח או סוכות; בספק שאלו רב."),
        T(unwrap(E[36])),
        R("לשבת:", ["shabbat"]), T(unwrap(E[37]), ["shabbat"]),
        R("לראש חודש:", ["rc"]), T(sub(unwrap(E[38]), r" ע\"כ בחול", ""), ["rc"]),
        R("לראש השנה:", ["rh"]), T(unwrap(E[39]), ["rh"]),
        R("לשלוש רגלים והחתימה (בוחרים את המילים המתאימות בסוגריים):", ["yomtov", "shabbat", "rc"]),
        T(unwrap(E[40]), ["yomtov", "shabbat", "rc"]),
    ], FORGOT),
]

out = {
    "credits": {"ashkenaz": ASH_INFO, "sefard": SEF_INFO, "edot": EDOT_INFO},
    "nusach": {"ashkenaz": ashkenaz, "sefard": sefard, "edot": edot},
}
(ROOT / "Sources").mkdir(exist_ok=True)
(ROOT / "Sources/texts.json").write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding="utf-8", newline="\n")
with open(ROOT / "tools/texts_review.txt", "w", encoding="utf-8") as f:
    for name, pages in out["nusach"].items():
        f.write(f"\n######## {name}\n")
        for p in pages:
            f.write(f"== {p['title']} {p.get('when', '')}\n")
            for b in p["blocks"]:
                f.write(f"  {b['k']} {b.get('when', '')} {b['t']}\n")
print("ok")
