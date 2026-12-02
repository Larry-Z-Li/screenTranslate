#!/bin/bash
# Greek Screen Translate - installer for macOS.
#
# On a new Mac, paste this one line into Terminal:
#
#   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Larry-Z-Li/screenTranslate/main/install.sh)"
#
# Or, from a clone of the repository:  ./install.sh
#
# Safe to run more than once: every step checks before it acts.
# Written for the Bash 3.2 that ships with macOS.

set -euo pipefail

REPO_RAW="https://raw.githubusercontent.com/Larry-Z-Li/screenTranslate/main"
HOMEBREW_INSTALLER="https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh"
APP_DIR="$HOME/GreekTranslate"
KEYCHAIN_SERVICE="DEEPL_API_KEY"
# Pinned to a release tag and verified by checksum, so a changed or
# tampered file upstream is refused instead of installed.
MODEL_URL="https://raw.githubusercontent.com/tesseract-ocr/tessdata_best/4.1.0/ell.traineddata"
MODEL_SHA256="288b4ea00bab450cf39893d22f04a2835a8469b673b5b20dcb39b159d1bbc9b8"

bold()  { printf '\033[1m%s\033[0m\n' "$*"; }
ok()    { printf '  \033[32m[ok]\033[0m   %s\n' "$*"; }
step()  { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
die()   { printf '\n\033[31mError:\033[0m %s\n' "$*" >&2; exit 1; }
sha256_of() { shasum -a 256 "$1" | awk '{print $1}'; }

# Run from a clone (./install.sh) or straight from the web (bash -c "$(curl ...)")?
# In the second case there is no script file, so BASH_SOURCE is empty.
if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "$(dirname "${BASH_SOURCE[0]}")/greek_translate.py" ]; then
    SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    FROM_WEB=0
else
    SRC_DIR="$(mktemp -d "${TMPDIR:-/tmp}/greektranslate.XXXXXX")"
    FROM_WEB=1
fi
cleanup() { if [ "$FROM_WEB" = "1" ]; then rm -rf "$SRC_DIR"; fi; }
trap cleanup EXIT

# Put an installed-but-unlisted Homebrew on PATH (the "Next steps" problem).
load_brew() {
    command -v brew >/dev/null 2>&1 && return 0
    for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
        if [ -x "$b" ]; then eval "$("$b" shellenv)"; return 0; fi
    done
    return 1
}

# Make future Terminal windows find Homebrew too, as its "Next steps" asks.
persist_brew_path() {
    [ -x /opt/homebrew/bin/brew ] || return 0          # Intel Macs need nothing
    grep -qs 'brew shellenv' "$HOME/.zprofile" && return 0
    # shellcheck disable=SC2016  # the $(...) must be written literally
    printf '\neval "$(/opt/homebrew/bin/brew shellenv)"\n' >> "$HOME/.zprofile"
    ok "Added Homebrew to ~/.zprofile for future Terminal windows"
}

# ---------------------------------------------------------------- preflight
step "Checking this Mac"
[ "$(uname -s)" = "Darwin" ] || die "This tool only works on macOS."
ok "macOS $(sw_vers -productVersion)"

# ---------------------------------------------------------------- homebrew
if load_brew; then
    persist_brew_path
else
    printf '  Homebrew is not installed. Install it now? macOS will ask for this\n'
    printf '  Mac'"'"'s login password; its owner should type it. [Y/n] '
    read -r answer || answer=""
    case "$answer" in
        [nN]*) die "Homebrew is required. Install it from https://brew.sh, then run this again." ;;
    esac
    /bin/bash -c "$(curl -fsSL "$HOMEBREW_INSTALLER")" || die "The Homebrew installer failed."
    load_brew || die "Homebrew installed, but brew can't be found. Open a new Terminal window and run this again."
    persist_brew_path
fi
ok "Homebrew $(brew --version | head -1 | awk '{print $2}')"

# Homebrew installs the Command Line Tools, which provide /usr/bin/python3.
/usr/bin/python3 -c 'import sys; sys.exit(sys.version_info < (3, 8))' 2>/dev/null \
    || die "Python 3.8+ not found at /usr/bin/python3. Run: xcode-select --install"
ok "$(/usr/bin/python3 --version)"

# ---------------------------------------------------------------- download
if [ "$FROM_WEB" = "1" ]; then
    step "Downloading the translator"
    curl -fsSL -o "$SRC_DIR/greek_translate.py" "$REPO_RAW/greek_translate.py" \
        || die "Could not download greek_translate.py from $REPO_RAW"
    curl -fsSL -o "$SRC_DIR/uninstall.sh" "$REPO_RAW/uninstall.sh" \
        || die "Could not download uninstall.sh from $REPO_RAW"
    # Optional: only present once a shared shortcut has been added to the repo.
    curl -fsSL -o "$SRC_DIR/GreekTranslate.shortcut" "$REPO_RAW/GreekTranslate.shortcut" 2>/dev/null \
        || rm -f "$SRC_DIR/GreekTranslate.shortcut"
    ok "Downloaded from github.com/Larry-Z-Li/screenTranslate"
fi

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
    TMP="$SRC_DIR/ell.download"
    [ "$FROM_WEB" = "1" ] || TMP="$(mktemp "${TMPDIR:-/tmp}/ell.XXXXXX")"
    curl -fL --progress-bar -o "$TMP" "$MODEL_URL" || { rm -f "$TMP"; die "Download failed: $MODEL_URL"; }
    GOT="$(sha256_of "$TMP")"
    if [ "$GOT" != "$MODEL_SHA256" ]; then
        rm -f "$TMP"
        die "Checksum mismatch on the Greek model (got $GOT). Refusing to install it."
    fi
    mkdir -p "$TESSDATA"
    mv "$TMP" "$MODEL"
    chmod 644 "$MODEL"   # mktemp creates 0600; tesseract may run as another user
    ok "Greek model installed and verified"
fi

# ---------------------------------------------------------------- the script
step "Installing the translator"
mkdir -p "$APP_DIR"
cp "$SRC_DIR/greek_translate.py" "$APP_DIR/greek_translate.py"
chmod +x "$APP_DIR/greek_translate.py"
# Keep the uninstaller with the app, so it works however this was installed.
if [ -f "$SRC_DIR/uninstall.sh" ]; then
    cp "$SRC_DIR/uninstall.sh" "$APP_DIR/uninstall.sh"
    chmod +x "$APP_DIR/uninstall.sh"
fi
ok "Installed to $APP_DIR"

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
    || die "Verification failed. Fix the item marked FAIL above, then run the installer again."

# ---------------------------------------------------------------- hotkey
step "Hotkey"
SHORTCUT_IMPORTED=0
if [ -f "$SRC_DIR/GreekTranslate.shortcut" ]; then
    # Copy it somewhere permanent first: Shortcuts reads the file after `open` returns.
    cp "$SRC_DIR/GreekTranslate.shortcut" "$APP_DIR/GreekTranslate.shortcut"
    echo "  Opening the shortcut. Click \"Add Shortcut\" in the window that appears."
    open "$APP_DIR/GreekTranslate.shortcut"
    SHORTCUT_IMPORTED=1
fi

echo
bold "Installed. Three things left, all one-time:"
echo
echo "  1. Shortcuts > Settings > Advanced: turn on \"Allow Running Scripts\"."
if [ "$SHORTCUT_IMPORTED" = "1" ]; then
    echo "  2. Open the \"Greek Translate\" shortcut, click the (i) panel,"
    echo "     choose \"Add Keyboard Shortcut\", and press Ctrl-Option-A."
else
    echo "  2. Make a shortcut named \"Greek Translate\" with two actions:"
    echo "       Run Shell Script, with Shell set to zsh (NOT python3), containing:"
    echo "         /usr/bin/python3 \"\$HOME/GreekTranslate/greek_translate.py\""
    echo "       Show Content  (called Show Result on older macOS)"
    echo "     Then in its (i) panel choose \"Add Keyboard Shortcut\" and press"
    echo "     Ctrl-Option-A. Avoid Cmd-T; apps already use it."
fi
echo "  3. Press the hotkey once. macOS asks for Screen Recording permission;"
echo "     grant it in System Settings > Privacy & Security, then try again."
echo
echo "  Until step 3 is done, every capture comes back empty (\"No text recognized\")."
echo "  To remove everything later:  ~/GreekTranslate/uninstall.sh"
