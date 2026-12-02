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
- [Homebrew](https://brew.sh). The installer installs it if it's missing.
- A DeepL API key. The **free** plan comes with a monthly character allowance. DeepL's docs say 500,000 characters, but accounts can show more: run `--check` after installing to see yours. At 500,000, that's roughly a thousand paragraph-sized translations.

## Install on a Mac

About ten minutes per Mac. These steps assume a Mac that has never had any of this installed.

### Before you start

- **The DeepL key** you'll use on this Mac. See [The DeepL key on other people's Macs](#the-deepl-key-on-other-peoples-macs).
- **The Mac's owner nearby**, if the Mac doesn't have Homebrew yet. Installing it needs their login password, and only they should type it.

### 1. Run the installer

Open **Terminal** (press **⌘Space**, type *Terminal*, press Return) and paste this one line:

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Larry-Z-Li/screenTranslate/main/install.sh)"
```

If the Mac doesn't have Homebrew, the installer offers to install it. Say yes. Homebrew asks you to press Return, then asks for the Mac's login password, which the owner should type. Nothing appears while they type it. This part can take several minutes, because Homebrew may also install Apple's developer tools.

Already have the repository cloned? `./install.sh` from inside it does the same thing.

### 2. Paste the DeepL key when asked

macOS asks for the key **twice to confirm it. Paste the same key both times.** Nothing appears on screen while you paste; that's normal. If it says `passwords don't match`, the two pastes differed, and it simply asks again.

### 3. Check the two `[ok]` lines

The installer finishes by testing itself. Under **Verifying** you should see:

```
[ok]   Tesseract with Greek model
[ok]   DeepL key works (free): 0 of 1,000,000 characters used this month
```

If a line says `[FAIL]`, it explains why. Fix that and paste the installer line again; it only redoes what's missing.

### 4. Allow scripts in Shortcuts

Open the **Shortcuts** app, then **Shortcuts → Settings → Advanced**, and turn on **Allow Running Scripts**.

### 5. Build the shortcut

If the installer opened a *Greek Translate* shortcut for you, click **Add Shortcut** and skip to step 6. Otherwise:

1. Press **⌘N** for a new shortcut. Click its title at the top and name it **Greek Translate**.
2. Search the actions list on the right for **Run Shell Script** and double-click it.
3. Set its **Shell** menu to **zsh**. *Not* `python3`: with python3 selected, Shortcuts treats the box as Python code and the shortcut silently does nothing.
4. Replace the text in the box with:
   ```
   /usr/bin/python3 "$HOME/GreekTranslate/greek_translate.py"
   ```
   Leave **Input**, **Pass Input**, and **Run as Administrator** as they are.
5. Search for **Show Content** and double-click it so it lands below Run Shell Script. Older versions of macOS call it **Show Result**.

### 6. Add the hotkey

Click the **ⓘ** button at the top of the right sidebar, choose **Add Keyboard Shortcut**, and press **⌃⌥A** (Control-Option-A).

Avoid plain **⌘T**. Browsers, Finder, and Terminal use it for a new tab, and TextEdit uses it for the Fonts panel. When two shortcuts collide, one of them stops working.

### 7. Grant Screen Recording

Press the hotkey once. macOS asks for permission to record the screen. Open **System Settings → Privacy & Security → Screen & System Audio Recording** and turn on the entry it added. If macOS asks to quit and reopen an app, let it.

Until this is done, every capture comes back empty and the tool says **No text recognized**.

### 8. Test it

Open anything with Greek text, press **⌃⌥A**, and drag a box around the text. The English pops up and is copied to the clipboard.

### What the installer does

1. Installs Homebrew if it's missing, and adds it to the Terminal's path for future windows. If Homebrew is installed but its path setup was skipped, it fixes that too.
2. When run from the web, downloads the translator from this repository.
3. Installs Tesseract through Homebrew.
4. Downloads the Greek model from the official `tessdata_best` repository, pinned to release `4.1.0`, and refuses it if the SHA-256 checksum doesn't match.
5. Copies the translator and the uninstaller to `~/GreekTranslate/`.
6. Stores the DeepL key in the macOS Keychain. The key never goes in a file.
7. Tests that Tesseract can read Greek and that DeepL accepts the key.

It's safe to run again. Each step checks before it acts, so a second run repairs anything missing or corrupted and leaves the rest alone.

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

## The DeepL key on other people's Macs

Each Mac needs a DeepL key, and there are two ways to handle it:

- **Each person uses their own free key.** Everyone gets their own monthly allowance, and nobody is billed for anyone else. Each person needs a DeepL account.
- **You enter your key on every Mac.** No accounts for anyone else, but every Mac shares your one monthly allowance, usage is billed to you, and anyone using that Mac can read the key out of its Keychain.

If you share a key, a DeepL Free account can have two active keys at once. Keep one for your own Mac and put the other on everyone else's. If the shared key leaks or gets overused, deactivate it in your DeepL account. Your own key keeps working. Then create a new shared key and rerun the installer on each Mac, answering **y** when it asks to replace the saved key. On the Free plan, running out of characters stops translations until the monthly reset; it never produces a bill.

## Troubleshooting

Run `python3 ~/GreekTranslate/greek_translate.py --check` first. It names what's wrong.

| Symptom | Cause |
|---|---|
| "No text recognized" on every try | Screen Recording permission isn't granted, so the capture shows only the wallpaper. |
| "tesseract not found" | Run the installer again. |
| "DeepL rejected the key (403)" | The key is wrong or deactivated. Run the installer again and replace it. |
| "DeepL quota exhausted" | The monthly character allowance is used up. It resets each billing period. |
| The hotkey does nothing | **Allow Running Scripts** is off in Shortcuts settings. |
| The hotkey runs but nothing appears | The Run Shell Script **Shell** menu is set to `python3`. Set it to **zsh**. |
| The hotkey opens a new tab or the Fonts panel | The hotkey collides with an app's own shortcut. Use **⌃⌥A**. |
| `passwords don't match` while installing | The two key pastes differed. Paste the same key at both prompts. |

## Uninstall

```bash
~/GreekTranslate/uninstall.sh
```

This removes `~/GreekTranslate`, then asks before deleting the key, the Greek model, or Tesseract, since other software may use Tesseract. Delete the *Greek Translate* shortcut in the Shortcuts app to remove the hotkey.

## License

MIT. See [LICENSE](LICENSE).

This tool downloads, but does not include, Tesseract and its Greek model, both licensed Apache 2.0. Translation is provided by the DeepL API under DeepL's own terms.
