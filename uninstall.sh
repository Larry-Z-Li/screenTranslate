#!/bin/bash
# Greek Screen Translate - uninstaller for macOS.
# Removes what install.sh added. Shared pieces (Tesseract, the Greek model)
# are only removed if you say so, since other tools may use them.

set -euo pipefail

APP_DIR="$HOME/GreekTranslate"
KEYCHAIN_SERVICE="DEEPL_API_KEY"

ok()  { printf '  \033[32m[ok]\033[0m   %s\n' "$*"; }
ask() { printf '  %s [y/N] ' "$1"; read -r a || a=""; case "$a" in [yY]*) return 0 ;; *) return 1 ;; esac; }

[ "$(uname -s)" = "Darwin" ] || { echo "macOS only."; exit 1; }

if [ -d "$APP_DIR" ]; then
    rm -rf "$APP_DIR"
    ok "Removed $APP_DIR"
fi

if security find-generic-password -s "$KEYCHAIN_SERVICE" >/dev/null 2>&1; then
    if ask "Delete the saved DeepL key from the Keychain?"; then
        security delete-generic-password -s "$KEYCHAIN_SERVICE" >/dev/null
        ok "Deleted the DeepL key"
    fi
fi

if command -v brew >/dev/null 2>&1; then
    MODEL="$(brew --prefix)/share/tessdata/ell.traineddata"
    if [ -f "$MODEL" ] && ask "Remove the Greek OCR model?"; then
        rm -f "$MODEL"
        ok "Removed the Greek model"
    fi
    if brew list --formula tesseract >/dev/null 2>&1 && ask "Uninstall Tesseract? (say no if anything else uses it)"; then
        brew uninstall tesseract
        ok "Uninstalled Tesseract"
    fi
fi

echo
echo "Done. Delete the \"Greek Translate\" shortcut in the Shortcuts app to remove the hotkey."
