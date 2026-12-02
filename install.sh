#!/bin/bash
# Greek Screen Translate - installer for macOS.
# Safe to run more than once: every step checks before it acts.
#
#   ./install.sh
#
# Written for the Bash 3.2 that ships with macOS.

set -euo pipefail

APP_DIR="$HOME/GreekTranslate"
KEYCHAIN_SERVICE="DEEPL_API_KEY"
# Pinned to a release tag and verified by checksum, so a changed or
# tampered file upstream is refused instead of installed.
MODEL_URL="https://raw.githubusercontent.com/tesseract-ocr/tessdata_best/4.1.0/ell.traineddata"
MODEL_SHA256="288b4ea00bab450cf39893d22f04a2835a8469b673b5b20dcb39b159d1bbc9b8"
SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

bold()  { printf '\033[1m%s\033[0m\n' "$*"; }
ok()    { printf '  \033[32m[ok]\033[0m   %s\n' "$*"; }
step()  { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
die()   { printf '\n\033[31mError:\033[0m %s\n' "$*" >&2; exit 1; }

sha256_of() { shasum -a 256 "$1" | awk '{print $1}'; }

# ---------------------------------------------------------------- preflight
step "Checking this Mac"
[ "$(uname -s)" = "Darwin" ] || die "This tool only works on macOS."
ok "macOS $(sw_vers -productVersion)"

[ -f "$SRC_DIR/greek_translate.py" ] || die "greek_translate.py not found next to install.sh. Run this from the repository folder."

if ! command -v brew >/dev/null 2>&1; then
    die "Homebrew is required. Install it from https://brew.sh, then run ./install.sh again."
fi
ok "Homebrew $(brew --version | head -1 | awk '{print $2}')"

# Homebrew requires the Command Line Tools, which provide /usr/bin/python3.
/usr/bin/python3 -c 'import sys; sys.exit(sys.version_info < (3, 8))' 2>/dev/null \
    || die "Python 3.8+ not found at /usr/bin/python3. Run: xcode-select --install"
ok "$(/usr/bin/python3 --version)"

# ---------------------------------------------------------------- tesseract
step "Installing Tesseract OCR"
if brew list --formula tesseract >/dev/null 2>&1; then
    ok "Tesseract already installed"
else
    brew install tesseract
    ok "Tesseract installed"
fi

TESSDATA="$(brew --prefix)/share/tessdata"
MODEL="$TESSDATA/ell.traineddata"

step "Installing the Greek OCR model"
if [ -f "$MODEL" ] && [ "$(sha256_of "$MODEL")" = "$MODEL_SHA256" ]; then
    ok "Greek model already installed and verified"
else
    TMP="$(mktemp "${TMPDIR:-/tmp}/ell.XXXXXX")"
    trap 'rm -f "$TMP"' EXIT
    curl -fL --progress-bar -o "$TMP" "$MODEL_URL" || die "Download failed: $MODEL_URL"
    GOT="$(sha256_of "$TMP")"
    [ "$GOT" = "$MODEL_SHA256" ] || die "Checksum mismatch on the Greek model (got $GOT). Refusing to install it."
    mkdir -p "$TESSDATA"
    mv "$TMP" "$MODEL"
    chmod 644 "$MODEL"   # mktemp creates 0600; tesseract may run as another user
    trap - EXIT
    ok "Greek model installed and verified"
fi

# ---------------------------------------------------------------- the script
step "Installing the translator"
mkdir -p "$APP_DIR"
cp "$SRC_DIR/greek_translate.py" "$APP_DIR/greek_translate.py"
chmod +x "$APP_DIR/greek_translate.py"
ok "Installed to $APP_DIR/greek_translate.py"

# ---------------------------------------------------------------- api key
step "DeepL API key"
if security find-generic-password -s "$KEYCHAIN_SERVICE" >/dev/null 2>&1; then
    printf '  A key is already saved in the Keychain. Replace it? [y/N] '
    read -r answer || answer=""
    case "$answer" in
        [yY]*) replace_key=1 ;;
        *)     replace_key=0; ok "Keeping the saved key" ;;
    esac
else
    replace_key=1
fi

if [ "$replace_key" = "1" ]; then
    echo "  Get a free key at https://www.deepl.com/pro-api (free keys end in :fx)."
    echo "  macOS asks for the key twice to confirm it. Paste the SAME key at both"
    echo "  prompts. Nothing appears on screen while you paste; that is normal."
    # -w at the end makes `security` prompt with hidden input, so the key
    # never appears on screen, in shell history, or in this script.
    # -U updates an existing item instead of failing.
    security add-generic-password -U -a "$USER" -s "$KEYCHAIN_SERVICE" -w \
        || die "Could not save the key to the Keychain."
    ok "Key saved to the login Keychain"
fi

# ---------------------------------------------------------------- verify
step "Verifying"
/usr/bin/python3 "$APP_DIR/greek_translate.py" --check \
    || die "Verification failed. Fix the item marked FAIL above, then run ./install.sh again."

# ---------------------------------------------------------------- hotkey
step "Hotkey"
if [ -f "$SRC_DIR/GreekTranslate.shortcut" ]; then
    echo "  Opening the shortcut. Click \"Add Shortcut\" in the window that appears."
    open "$SRC_DIR/GreekTranslate.shortcut"
    SHORTCUT_IMPORTED=1
else
    SHORTCUT_IMPORTED=0
fi

echo
bold "Installed. Three things left, all one-time:"
echo
echo "  1. Shortcuts > Settings > Advanced: turn on \"Allow Running Scripts\"."
if [ "$SHORTCUT_IMPORTED" = "1" ]; then
    echo "  2. Open the \"Greek Translate\" shortcut, click the (i) panel,"
    echo "     choose \"Add Keyboard Shortcut\", and press Ctrl-Option-T."
else
    echo "  2. Make a shortcut named \"Greek Translate\" with two actions:"
    echo "       Run Shell Script, with Shell set to zsh (NOT python3), containing:"
    echo "         /usr/bin/python3 \"\$HOME/GreekTranslate/greek_translate.py\""
    echo "       Show Content  (called Show Result on older macOS)"
    echo "     Then in its (i) panel choose \"Add Keyboard Shortcut\" and press"
    echo "     Ctrl-Option-T. Avoid Cmd-T; apps already use it."
fi
echo "  3. Press the hotkey once. macOS asks for Screen Recording permission;"
echo "     grant it in System Settings > Privacy & Security, then try again."
echo
echo "  Until step 3 is done, every capture comes back empty (\"No text recognized\")."
