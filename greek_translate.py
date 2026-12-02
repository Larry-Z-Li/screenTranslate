#!/usr/bin/env python3
"""
Greek screen translator for macOS.
Select a region of the screen -> OCR it as Greek -> translate -> show + copy.

Pipeline: screencapture -i  ->  tesseract -l ell  ->  normalize  ->  DeepL
Pure standard library. No pip installs.

Setup: run ./install.sh from the repository.

Usage:
    python3 greek_translate.py              # Greek -> English
    python3 greek_translate.py --to DE      # Greek -> German (any DeepL target)
    python3 greek_translate.py --no-copy
    python3 greek_translate.py --check      # verify the install
"""

import argparse
import json
import os
import re
import subprocess
import sys
import tempfile
import unicodedata
import urllib.error
import urllib.parse
import urllib.request

# Shortcuts and Automator run scripts with a minimal PATH that can't see
# Homebrew, so tesseract would be "not found" from a hotkey. Add both prefixes.
for _p in ("/usr/local/bin", "/opt/homebrew/bin"):
    if _p not in os.environ.get("PATH", "").split(":"):
        os.environ["PATH"] = _p + ":" + os.environ.get("PATH", "")

KEYCHAIN_SERVICE = "DEEPL_API_KEY"
TESSERACT_PSM = "6"          # assume a uniform block of text
OCR_LANG = "ell"             # modern Greek


# ----------------------------------------------------------------- key lookup
def deepl_key() -> str:
    """Env var wins; otherwise read from the macOS Keychain."""
    key = os.environ.get("DEEPL_API_KEY", "").strip()
    if key:
        return key
    try:
        out = subprocess.run(
            ["security", "find-generic-password", "-s", KEYCHAIN_SERVICE, "-w"],
            capture_output=True, text=True, check=True,
        )
        return out.stdout.strip()
    except (subprocess.CalledProcessError, FileNotFoundError):
        die("No DeepL API key found.\n"
            "Add one with:\n"
            f'  security add-generic-password -a "$USER" -s {KEYCHAIN_SERVICE} -w "YOUR-KEY"')


def die(msg: str) -> None:
    print(msg, file=sys.stderr)
    sys.exit(1)


# -------------------------------------------------------------------- capture
def capture_region() -> str:
    """Interactive region select. Returns a png path, or exits if cancelled."""
    fd, path = tempfile.mkstemp(suffix=".png", prefix="greekshot-")
    os.close(fd)
    # -i interactive, -x no sound, -o no window shadow
    subprocess.run(["screencapture", "-i", "-x", "-o", path], check=False)
    if not os.path.exists(path) or os.path.getsize(path) == 0:
        os.path.exists(path) and os.unlink(path)
        sys.exit(0)          # user pressed Esc; not an error
    return path


# ------------------------------------------------------------------------ ocr
def ocr(path: str) -> str:
    try:
        out = subprocess.run(
            ["tesseract", path, "-", "-l", OCR_LANG, "--psm", TESSERACT_PSM],
            capture_output=True, text=True, check=True,
        )
    except FileNotFoundError:
        die("tesseract not found. Install it with:  brew install tesseract")
    except subprocess.CalledProcessError as e:
        die(f"OCR failed: {e.stderr.strip()}")
    return out.stdout


# ------------------------------------------------------------------ normalize
# Tesseract emits visual lookalikes from other Unicode blocks. Modern Greek is
# monotonic, so breathing marks and the iota subscript are always OCR noise.
LOOKALIKES = {
    "µ": "μ",   # MICRO SIGN        -> GREEK SMALL LETTER MU
    "¨": "̈",   # DIAERESIS         -> COMBINING DIAERESIS
    "‐": "-", "‑": "-", "–": "-", "—": "-",
    "«": '"', "»": '"', "“": '"', "”": '"',
}
POLYTONIC_MARKS = "̓̔͂ͅ"   # psili, dasia, ypogegrammeni, circumflex


def normalize(text: str) -> str:
    text = "".join(LOOKALIKES.get(c, c) for c in text)
    cleaned = []
    for ch in text:
        decomposed = unicodedata.normalize("NFD", ch)
        stripped = "".join(c for c in decomposed if c not in POLYTONIC_MARKS)
        cleaned.append(unicodedata.normalize("NFC", stripped))
    text = "".join(cleaned)
    # rejoin words split across a line break by hyphenation
    text = re.sub(r"(\w)-\n(\w)", r"\1\2", text)
    # soft-wrap inside a paragraph becomes a space; blank lines stay
    text = re.sub(r"(?<!\n)\n(?!\n)", " ", text)
    return re.sub(r"[ \t]{2,}", " ", text).strip()


# ------------------------------------------------------------------ translate
def deepl_host(key: str) -> str:
    # free-tier keys end in ":fx" and use a different host
    return "api-free.deepl.com" if key.endswith(":fx") else "api.deepl.com"


def deepl_error_message(e: urllib.error.HTTPError) -> str:
    """DeepL explains most rejections in a JSON body; surface that text."""
    try:
        return json.loads(e.read().decode("utf-8", "replace")).get("message", "").strip()
    except Exception:
        return ""


def describe_key(key: str) -> str:
    """Diagnose a rejected key without ever printing it."""
    notes = [f"is {len(key)} characters"]
    if key.endswith(":fx"):
        notes.append("ends in :fx, so it was sent to the Free server")
    elif key.endswith(":adm"):
        notes.append("ends in :adm, which marks an Admin key; those cannot translate")
    else:
        notes.append("has no :fx ending, so it was sent to the Pro server; "
                     "a Free key copied without its :fx ending fails this way")
    if any(c.isspace() for c in key):
        notes.append("contains spaces or line breaks, so the paste picked up extra text")
    return "The saved key " + "; ".join(notes) + "."


def translate(text: str, key: str, source: str, target: str) -> str:
    host = deepl_host(key)
    payload = {"text": [text], "target_lang": target}
    if source:
        payload["source_lang"] = source
    req = urllib.request.Request(
        f"https://{host}/v2/translate",
        data=json.dumps(payload).encode("utf-8"),
        headers={"Authorization": f"DeepL-Auth-Key {key}",
                 "Content-Type": "application/json"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=20) as resp:
            body = json.load(resp)
    except urllib.error.HTTPError as e:
        msg = deepl_error_message(e)
        detail = msg or f"HTTP {e.code}"
        if e.code == 403:
            die(f"DeepL rejected the key (403){': ' + msg if msg else ''}.\n"
                f"{describe_key(key)}\nRun ./install.sh again to replace it.")
        if e.code == 456:
            die("DeepL quota exhausted for this billing period.")
        die(f"DeepL error {e.code}: {detail}")
    except urllib.error.URLError as e:
        die(f"Could not reach DeepL: {e.reason}")
    return body["translations"][0]["text"]


def copy_to_clipboard(text: str) -> None:
    try:
        subprocess.run(["pbcopy"], input=text, text=True, check=True)
    except Exception:
        pass          # clipboard is a convenience, never fatal


# ---------------------------------------------------------------------- check
def check() -> None:
    """Verify every dependency without capturing the screen. Exit 1 on failure."""
    ok = True

    try:
        langs = subprocess.run(["tesseract", "--list-langs"],
                               capture_output=True, text=True, check=True)
        if OCR_LANG in langs.stdout.split():
            print("  [ok]   Tesseract with Greek model")
        else:
            print(f"  [FAIL] Tesseract is installed but the '{OCR_LANG}' model is missing")
            ok = False
    except (FileNotFoundError, subprocess.CalledProcessError):
        print("  [FAIL] tesseract not found  (brew install tesseract)")
        ok = False

    key = deepl_key()
    req = urllib.request.Request(
        f"https://{deepl_host(key)}/v2/usage",
        headers={"Authorization": f"DeepL-Auth-Key {key}"},
    )
    try:
        with urllib.request.urlopen(req, timeout=20) as resp:
            usage = json.load(resp)
        used, limit = usage.get("character_count", 0), usage.get("character_limit", 0)
        tier = "free" if key.endswith(":fx") else "pro"
        print(f"  [ok]   DeepL key works ({tier}): {used:,} of {limit:,} characters used this month")
    except urllib.error.HTTPError as e:
        msg = deepl_error_message(e)
        print(f"  [FAIL] DeepL rejected the key (HTTP {e.code}){': ' + msg if msg else ''}")
        print(f"         {describe_key(key)}")
        ok = False
    except urllib.error.URLError as e:
        print(f"  [FAIL] Could not reach DeepL: {e.reason}")
        ok = False

    sys.exit(0 if ok else 1)


# ----------------------------------------------------------------------- main
def main() -> None:
    ap = argparse.ArgumentParser(description="Translate Greek text from a screen selection.")
    ap.add_argument("--to", default="EN-US", help="target language (default EN-US)")
    ap.add_argument("--from", dest="source", default="EL",
                    help="source language, or empty string to auto-detect (default EL)")
    ap.add_argument("--no-copy", action="store_true", help="don't touch the clipboard")
    ap.add_argument("--show-source", action="store_true", help="print the OCR text too")
    ap.add_argument("--check", action="store_true",
                    help="verify tesseract, the Greek model and the DeepL key, then exit")
    args = ap.parse_args()

    if args.check:
        check()

    key = deepl_key()
    shot = capture_region()
    try:
        greek = normalize(ocr(shot))
    finally:
        os.unlink(shot)

    if not greek:
        die("No text recognized in that selection.")

    english = translate(greek, key, args.source, args.to)

    if args.show_source:
        print(greek, "\n")
    print(english)
    if not args.no_copy:
        copy_to_clipboard(english)


if __name__ == "__main__":
    main()
