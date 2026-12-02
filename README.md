# Greek Screen Translate

Press a hotkey, drag over any Greek text on your Mac, and read the English.

It works on text you can't select or copy: images, scanned PDFs, WeChat messages, video subtitles, app interfaces. The translation pops up on screen and is copied to your clipboard.

## Why this exists

macOS can't do this for Greek. Live Text, the system feature that reads text out of images, doesn't recognize Greek script, and Apple Translate doesn't offer Greek. Most Mac screen translators are built on those two Apple features, so they inherit the same gap.

This tool swaps both out:

| Step | Apple's version | This tool |
|---|---|---|
| Read text from the screen | Live Text (no Greek) | [Tesseract](https://github.com/tesseract-ocr/tesseract), running on your Mac |
| Translate | Apple Translate (no Greek) | [DeepL API](https://www.deepl.com/pro-api) |

## Accuracy

Measured on modern Greek at normal on-screen sizes:

| Test | Character accuracy |
|---|---|
| 13 px text, light background | 100% |
| Real macOS screenshot, dark mode, two-line paragraph | 100% |
| Real macOS screenshot, dark mode, single menu label | 97.7% (one stray period) |

Raw Tesseract output scores around 98%. The rest comes from a cleanup pass that fixes look-alike characters Tesseract mixes up, such as the micro sign `µ` returned in place of the Greek letter `μ`, and breathing marks that modern Greek doesn't use.

Polytonic (ancient or church) Greek is not supported.

## Requirements

- macOS
- [Homebrew](https://brew.sh)
- A DeepL API key. The **free** plan comes with a monthly character allowance. DeepL's docs say 500,000 characters, but accounts can show more: run `--check` after installing to see yours. At 500,000, that's roughly a thousand paragraph-sized translations.

## Install

```bash
git clone https://github.com/Larry-Z-Li/screenTranslate.git
cd screenTranslate
./install.sh
```

The installer:

1. Installs Tesseract through Homebrew.
2. Downloads the Greek model from the official `tessdata_best` repository, pinned to release `4.1.0`, and refuses it if the SHA-256 checksum doesn't match.
3. Copies the translator to `~/GreekTranslate/`.
4. Asks for your DeepL key and stores it in the macOS Keychain. The key never goes in a file.
5. Runs a self-check that confirms Tesseract can read Greek and that DeepL accepts the key.

It's safe to run again. Each step checks before it acts, so a second run repairs anything missing or corrupted and leaves the rest alone.

### Then three one-time steps

1. **Shortcuts → Settings → Advanced:** turn on **Allow Running Scripts**.
2. **Create the hotkey.** If the repository includes `GreekTranslate.shortcut`, the installer opens it for you; click **Add Shortcut**. Otherwise, make a new shortcut named *Greek Translate* with two actions:
   - **Run Shell Script:** `/usr/bin/python3 "$HOME/GreekTranslate/greek_translate.py"`
   - **Show Result**

   Then open its **ⓘ** panel, choose **Add Keyboard Shortcut**, and press a combination such as **⌃⌥G**.
3. **Press the hotkey once.** macOS asks for Screen Recording permission. Grant it in **System Settings → Privacy & Security**, then press the hotkey again.

## Use

Press your hotkey, drag a box around the Greek text, and let go. Press **Esc** to cancel.

From Terminal:

```bash
python3 ~/GreekTranslate/greek_translate.py                 # Greek to English
python3 ~/GreekTranslate/greek_translate.py --to DE         # Greek to German (any DeepL language)
python3 ~/GreekTranslate/greek_translate.py --show-source   # also print the Greek it read
python3 ~/GreekTranslate/greek_translate.py --check         # test the install
```

## Privacy

- Reading text from the screen happens entirely on your Mac. Screenshots are deleted as soon as the text is read.
- Only the recognized text is sent to DeepL. No image ever leaves your computer.
- The API key lives in the login Keychain, not in any file.

## Installing on someone else's Mac

Each Mac needs a DeepL key, and there are two ways to handle it:

- **Each person uses their own free key.** Everyone gets their own monthly allowance, and nobody is billed for anyone else. Each person needs a DeepL account.
- **You enter your key on every Mac.** No accounts for anyone else, but every Mac shares your one monthly allowance, usage is billed to you, and anyone using that Mac can read the key out of its Keychain.

If you share a key, a DeepL Free account can have two active keys at once. Keep one for your own Mac and put the other on everyone else's. If the shared key leaks or gets overused, deactivate it in your DeepL account. Your own key keeps working. Then create a new shared key and run `./install.sh` on each Mac, answering **y** when it asks to replace the saved key. On the Free plan, running out of characters stops translations until the monthly reset; it never produces a bill.

## Troubleshooting

Run `python3 ~/GreekTranslate/greek_translate.py --check` first. It names what's wrong.

| Symptom | Cause |
|---|---|
| "No text recognized" on every try | Screen Recording permission isn't granted, so the capture shows only the wallpaper. |
| "tesseract not found" | Run `./install.sh` again. |
| "DeepL rejected the key (403)" | The key is wrong or deactivated. Run `./install.sh` again and replace it. |
| "DeepL quota exhausted" | The monthly character allowance is used up. It resets each billing period. |
| The hotkey does nothing | **Allow Running Scripts** is off in Shortcuts settings. |

## Uninstall

```bash
./uninstall.sh
```

This removes `~/GreekTranslate`, then asks before deleting the key, the Greek model, or Tesseract, since other software may use Tesseract. Delete the *Greek Translate* shortcut in the Shortcuts app to remove the hotkey.

## License

MIT. See [LICENSE](LICENSE).

This tool downloads, but does not include, Tesseract and its Greek model, both licensed Apache 2.0. Translation is provided by the DeepL API under DeepL's own terms.
