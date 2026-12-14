#!/usr/bin/env python3
# localization-check.py — every line of the app's text has its Japanese, and
# no text the user sees is left out of L().
#
#   python3 tests/localization-check.py            check (exit 1 on a problem)
#   python3 tests/localization-check.py --todo     list text not in L() yet
#
# How the app is translated (wacom-helper/Localize.swift): the English text is
# the key, L("…") looks it up in wacom-helper/ja.lproj/Localizable.strings, and
# macOS picks English or Japanese from the Mac's languages (or Pen's own, in
# System Settings › General › Language & Region › Applications).
#
# THE TRAPS this guards:
#  1. An L("…") with no Japanese shows English in the middle of a Japanese
#     window, and nothing else would notice.
#  2. A key that is not a plain literal (a variable, "\(x)" inside) cannot be
#     checked here, and a "\(x)" key is never found at run time, since the
#     table holds "%@". So L() takes literals only, joined with + at most.
#  3. A format whose Japanese has other %-placeholders than its English
#     crashes String(format:) or shows the wrong value.
#  4. A new label written without L() stays English. --todo lists those; the
#     check fails on them, except lines marked // en-only (logs, reports for
#     the developer, AppleScript code). That includes text inside a \(…) of
#     another string, and text written straight into an AppleScript string
#     (display dialog \"Updated to…\"): both were missed once, and two
#     dialogs stayed English in the Japanese window.
#  5. A dialog shows L("Grant…"), 許可… in Japanese, and the code checks the
#     answer against "Grant…": never true in Japanese, so the button does
#     nothing. Any == / != / case against the English of a translated text
#     fails, except tab identifiers and lines marked // en-only.
import json, os, re, subprocess, sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(REPO, "wacom-helper")
JA = os.path.join(SRC, "ja.lproj", "Localizable.strings")

# Files with no text for the user: command-line modes, self-tests, engines.
SKIP_FILES = {"SelfTests.swift", "OsaQuote.swift", "Localize.swift"}


def swift_unescape(s):
    out, i = [], 0
    while i < len(s):
        c = s[i]
        if c == "\\" and i + 1 < len(s):
            n = s[i + 1]
            if n == "n": out.append("\n")
            elif n == "t": out.append("\t")
            elif n == "\"": out.append("\"")
            elif n == "\\": out.append("\\")
            elif n == "'": out.append("'")
            elif n == "u" and s[i + 2:i + 3] == "{":
                j = s.index("}", i)
                out.append(chr(int(s[i + 3:j], 16))); i = j + 1; continue
            elif n == "(":
                raise ValueError("interpolation")
            else: out.append(n)
            i += 2; continue
        out.append(c); i += 1
    return "".join(out)


def read_literal(src, i):
    """src[i] is the opening quote. Returns (raw text, index after the closing quote)."""
    if src.startswith('"""', i):
        j = src.index('"""', i + 3)
        body = src[i + 3:j]
        # Swift multi-line literal: drop the first newline, strip the closing
        # line's indentation from every line.
        lines = body.split("\n")
        indent = len(lines[-1]) - len(lines[-1].lstrip(" "))
        lines = [l[indent:] if l.strip() else "" for l in lines[1:-1]]
        return ("\n".join(lines)).replace("\\\n", ""), j + 3, True
    j = i + 1
    while src[j] != '"':
        if src.startswith("\\(", j):
            # an interpolation: skip to its closing ")", past any strings in it
            j += 2; depth = 1
            while depth:
                if src[j] == '"': _, j, _ = read_literal(src, j); continue
                depth += {"(": 1, ")": -1}.get(src[j], 0); j += 1
            continue
        if src[j] == "\\": j += 2; continue
        if src[j] == "\n": raise ValueError("unterminated")
        j += 1
    return src[i + 1:j], j + 1, False


def l_calls(path):
    """Every L( … ) in a file: (line, key or None, error)."""
    src = open(path, encoding="utf-8").read()
    for m in re.finditer(r"(?<![A-Za-z0-9_.])L\(", src):
        line = src.count("\n", 0, m.start()) + 1
        i = m.end()
        parts = []
        try:
            while True:
                while src[i] in " \t\n": i += 1
                if src[i] != '"':
                    raise ValueError("not a literal")
                raw, i, multi = read_literal(src, i)
                parts.append(raw if multi else swift_unescape(raw))
                if multi and "\\(" in raw: raise ValueError("interpolation")
                while src[i] in " \t\n": i += 1
                if src[i] == "+": i += 1; continue
                if src[i] in ",)": break
                raise ValueError("unexpected %r" % src[i])
            yield line, "".join(parts), None
        except (ValueError, IndexError) as e:
            yield line, None, str(e)


def load_table():
    out = subprocess.run(["plutil", "-convert", "json", "-o", "-", JA], capture_output=True, text=True)
    if out.returncode != 0:
        print("  FAIL ja.lproj/Localizable.strings does not parse:", out.stderr.strip()); sys.exit(1)
    return json.loads(out.stdout)


FMT = re.compile(r"%(?:\d+\$)?[-+ 0#]*\d*(?:\.\d+)?(?:l{0,2}|h{0,2})[@dDuUxXoOfeEgGcCsSaAi%]")
JP = re.compile(r"[぀-ヿ一-鿿〜、「」]")   # 〜 、「」 alone are Japanese too: "%@〜%@", " and ", 「%@」

# Literals that look like text but are not for the user (checked by --todo).
NOT_TEXT = re.compile(
    r"^(?:[a-z0-9_.\-/]+|[A-Z][A-Za-z0-9]*|[A-Z0-9_]+|https?://.*|/.*|~/.*|com\..*|[^A-Za-z]*)$"
    r"|tell application|display dialog|choose from list|button name|x-apple\.|button returned|do shell script|end tell|osascript"
    # A file name on its own. Not "A .sai2 file now shows…": that is text,
    # and this rule once let the Finder notice and a folder prompt through.
    r"|^-[A-Za-z]|^\S*\.(?:sai2|exe|dll|plist|txt|log|json|mp4|png|app|so|sh|slc|ini)$")
LOG = re.compile(r"\b(?:wlog|print|NSLog|fputs|dlog|log|debugLog|fail|expect)\(")
# One word, capitalised, or one before a value: "Today", "Delete…",
# "Delete \(n)…". Text for the user more often than not, wherever it is (a
# tuple, an array, the far side of a ?:), so it needs L() or // en-only.
# Missed before: Today on the Statistics chart, Days/Hours/Weekdays/Calendar,
# Delete… under the Videos grid.
WORD = re.compile(r"^[A-Z][a-z]+(?: [a-z]+)*…?$|^[A-Z][a-z]+ \\\(")
# Where even one word is for the user: a label, a button, a card, a menu item.
SINK = re.compile(r"(?:\b(?:lbl|CardView|cardRow|InfoButton|feelRow|item|alertUser|setAccessibilityLabel|addItem|NSMenuItem|addButton)\(\s*"
                  r"|\b(?:title|withTitle|checkboxWithTitle|radioButtonWithTitle|labelWithString)\s*:\s*"
                  r"|\.(?:toolTip|stringValue|title|placeholderString|messageText|informativeText|prompt|message)\s*=\s*"
                  r"|\baccessibilityDescription\s*:\s*"
                  r"|\[\(\s*|\),\s*\(\s*)$")
BRANDS = {"Ko-fi ♥", "Ko-fi", "Pen", "SAI", "Wine", "Finder"}


# An AppleScript string that shows something, and the quoted words in such a
# string that are AppleScript's own, not text for the user.
APPLESCRIPT_UI = re.compile(r"display dialog|display alert|choose from list|with prompt|buttons \{")
APPLESCRIPT_WORD = re.compile(r"^(?:note|caution|stop|Terminal|Finder|System Events)$")


def words_in(raw):
    bare = re.sub(r"\\\((?:[^()]|\([^()]*\))*\)", " ", raw).replace("\\n", " ")
    return re.findall(r"[A-Za-z]{2,}", bare)


def nested_literals(raw):
    r"""Plain literals inside the \(…) of a literal's raw text: (offset, raw)."""
    out, i = [], 0
    while True:
        i = raw.find("\\(", i)
        if i < 0: return out
        j, depth = i + 2, 1
        while j < len(raw) and depth:
            if raw[j] == '"':
                try:
                    nraw, k, _ = read_literal(raw, j)
                except (ValueError, IndexError):
                    break
                out.append((j, nraw)); out += [(j + 1 + o, r) for o, r in nested_literals(nraw)]
                j = k; continue
            depth += {"(": 1, ")": -1}.get(raw[j], 0); j += 1
        i = j


def todo(paths):
    """Literals with words in them, outside L(), on lines not marked en-only."""
    found = []
    for p in paths:
        src = open(p, encoding="utf-8").read()
        inside = set()
        for m in re.finditer(r"(?<![A-Za-z0-9_.])L\(", src):
            depth, i = 1, m.end()
            while depth and i < len(src):
                if src[i] == '"':
                    try: _, i, _ = read_literal(src, i); continue
                    except ValueError: pass
                depth += {"(": 1, ")": -1}.get(src[i], 0); i += 1
            inside.update(range(m.start(), i))
        lines = src.split("\n")
        i = 0
        while i < len(src):
            if src.startswith("//", i):
                i = src.find("\n", i); i = len(src) if i < 0 else i; continue
            if src[i] == '"':
                start = i
                try: raw, i, multi = read_literal(src, i)
                except ValueError: i += 1; continue
                if start in inside: continue
                ln = src.count("\n", 0, start) + 1
                text = lines[ln - 1]
                # The mark on the line, or on a comment line right above it
                # (a multi-line string cannot have a comment after its """).
                above = lines[ln - 2].strip() if ln >= 2 else ""
                # Tab identifiers stay English on purpose (SetupWindow.swift).
                if "en-only" in text or LOG.search(text) or "identifier" in text: continue
                if above.startswith("//") and "en-only" in above: continue
                if not multi:
                    # Strings inside a \(…) of this one: checked as if
                    # written on their own (osaQuote("Delete the profile…")).
                    for off, nraw in nested_literals(raw):
                        if (start + 1 + off) not in inside and len(words_in(nraw)) >= 2 \
                                and not NOT_TEXT.search(nraw):
                            found.append((os.path.relpath(p, REPO), ln, nraw[:90]))
                    # Text typed straight into AppleScript: \"Updated to…\".
                    if APPLESCRIPT_UI.search(raw):
                        for q in re.findall(r'\\"((?:[^"\\]|\\[^"])*)\\"', raw):
                            if words_in(q) and not APPLESCRIPT_WORD.match(q):
                                found.append((os.path.relpath(p, REPO), ln, q[:90]))
                bare = re.sub(r"\\\((?:[^()]|\([^()]*\))*\)", " ", raw).replace("\\n", " ")
                words = re.findall(r"[A-Za-z]{2,}", bare)
                if not words or raw in BRANDS: continue
                at_sink = SINK.search(src[max(0, start - 60):start]) is not None
                # A key into a dictionary, b["Width"], is not text.
                if WORD.search(raw) and not re.search(r"\w\[\s*$", src[max(0, start - 3):start]):
                    at_sink = True
                if not at_sink:
                    if len(words) < 2: continue
                    if NOT_TEXT.search(raw) or NOT_TEXT.search(bare.strip()): continue
                found.append((os.path.relpath(p, REPO), ln, raw[:90]))
                continue
            i += 1
    return found


CMP = re.compile(r'[=!]=\s*"((?:[^"\\\n]|\\.)*)"|"((?:[^"\\\n]|\\.)*)"\s*[=!]=|\bcase\s+"((?:[^"\\\n]|\\.)*)"')


def raw_comparisons(paths, table):
    """== / != / case against the English of a text that is translated."""
    for p in paths:
        for ln, line in enumerate(open(p, encoding="utf-8"), 1):
            # Tab identifiers stay English on purpose (SetupWindow.swift).
            if "en-only" in line or "identifier" in line: continue
            for m in CMP.finditer(line):
                lit = next(g for g in m.groups() if g is not None)
                try: text = swift_unescape(lit)
                except ValueError: continue
                if text in table: yield os.path.relpath(p, REPO), ln, text


def main():
    paths = sorted(os.path.join(SRC, f) for f in os.listdir(SRC)
                   if f.endswith(".swift") and f not in SKIP_FILES)
    # Shared with the encoder, and it words the Videos tab's live line.
    paths.append(os.path.join(REPO, "timelapse-encoder", "LibraryCore.swift"))
    if "--todo" in sys.argv:
        for f, ln, raw in todo(paths): print(f"{f}:{ln}: {raw}")
        return
    table = load_table()
    fails = 0
    def fail(msg):
        nonlocal fails; fails += 1; print("  FAIL " + msg)
    keys = {}
    for p in paths:
        for line, key, err in l_calls(p):
            where = f"{os.path.relpath(p, REPO)}:{line}"
            if err: fail(f"{where}: L() takes a literal, with no \\(…) inside ({err})"); continue
            keys.setdefault(key, where)
    for key, where in keys.items():
        ja = table.get(key)
        if ja is None: fail(f"{where}: no Japanese for {key[:70]!r}"); continue
        kind = lambda t: sorted(re.sub(r"%\d+\$", "%", f) for f in FMT.findall(t))
        if kind(key) != kind(ja):
            fail(f"{where}: the Japanese has other placeholders than {key[:60]!r}")
        if "—" in ja: fail(f"{where}: em dash in the Japanese for {key[:60]!r}")
        if not JP.search(ja) and ja != key: fail(f"{where}: the Japanese for {key[:60]!r} has no Japanese in it")
    for key in table:
        if key not in keys: fail(f"ja.lproj has a line no code asks for: {key[:70]!r}")
    for f, ln, text in raw_comparisons(paths, table):
        fail(f"{f}:{ln}: compares with the English {text[:50]!r}, but the window shows its Japanese: compare with L(…)")
    left = todo(paths)
    for f, ln, raw in left: fail(f"{f}:{ln}: text outside L(): {raw!r} (or mark the line // en-only)")
    if fails: print(f"{fails} localization problem(s)"); sys.exit(1)
    print(f"  ok   all {len(keys)} lines of text have their Japanese, and none is left outside L()")


main()
