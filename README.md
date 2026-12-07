# awesome-emacs

Emacs, but awesome. MacOS native.

A ready-made Emacs setup for macOS that looks and behaves like a Mac app:
it follows the system light and dark appearance, uses the standard Command
shortcuts and native file panels, and gives each open document a tab.

| Dark | Light |
|-|-|
| ![The scratch buffer in dark mode, with a misspelled word underlined](docs/screenshots/dark.png) | ![A LaTeX file in light mode, with the build and view buttons](docs/screenshots/light.png) |

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/ContextLab/awesome-emacs/main/install.sh | bash
```

Or from a checkout:

```sh
git clone https://github.com/ContextLab/awesome-emacs.git
cd awesome-emacs
./install.sh
```

Then open Emacs from Applications or the Dock.

The installer can be run again at any time, for example to update. Each
step checks what is already in place and only does what is missing; a
second run on an up-to-date system reports "Nothing to do".

### What the installer does

1. Installs [Homebrew](https://brew.sh) if it is missing.
2. Installs the Emacs app if there is none in `/Applications`:
   [Emacs Plus](https://github.com/d12frosted/homebrew-emacs-plus) on Apple
   silicon, the `emacs-app` cask on Intel. An existing Emacs 30 or newer is
   used as it is.
3. Installs `aspell` for spell checking, the Fira Code font, and an icon
   font, unless they are already present.
4. Puts `early-init.el` and `init.el` into `~/.emacs.d`.
5. Downloads the Emacs packages the setup uses, so the first launch is
   immediate.

If `~/.emacs.d`, `~/.emacs` or `~/.emacs.el` already exists and did not come
from awesome-emacs, it is renamed with a `.backup-<date>` suffix. Nothing is
deleted.

Options: `--dir PATH` installs the configuration somewhere other than
`~/.emacs.d`; `--skip-brew` skips steps 1 to 3.

## What you get

- **Appearance.** Light and dark themes that switch with the macOS setting,
  a title bar that blends into the editor, and a toolbar of line icons.
  Text is set in Fira Code; tabs and the status line use the macOS system
  font.
- **Window.** Opens at 88 by 36, not full screen, showing the scratch
  buffer. The scratch buffer is plain text and is kept between sessions.
- **Tabs.** One per open document, in the order they were opened.
- **Mac dialogs.** Native Open and Save panels, a right-click menu, and
  File > Open Recent.
- **Prose.** Text and Markdown files soft-wrap in a centered column.
- **Code and LaTeX.** Line numbers; LaTeX uses AUCTeX with `latexmk` and
  RefTeX. In a LaTeX file the toolbar gains Build PDF and View PDF
  buttons, and Command-B builds.
- **Spelling.** Misspelled words are underlined as you type in text,
  Markdown and LaTeX files; right-click one for suggestions. Spell-Check
  Buffer (Tools > Spell Checking, the toolbar button, or Command-;) steps
  through the whole document. Both use aspell.
- **File types.** Markdown, LaTeX, BibTeX, YAML, JSON, TOML, HTML, CSS,
  shell scripts, and MATLAB/Octave `.m` files.

### Shortcuts

| Keys | Action |
|-|-|
| Command-N / Command-O | New document / Open with the macOS panel |
| Command-S / Shift-Command-S | Save / Save As |
| Command-W / Command-Q | Close tab / Quit |
| Command-Z / Shift-Command-Z | Undo / Redo |
| Command-X / C / V / A | Cut / Copy / Paste / Select All |
| Command-F / Command-G | Find / Find next |
| Command-; | Spell-Check Buffer |
| Command-B | Build the PDF (in LaTeX files) |
| Shift-Command-[ / ] | Previous / next tab |
| Command-= / Command-- / Command-0 | Larger / smaller / default text size |
| Command-L | Go to line |
| Command-/ | Comment or uncomment the line |

Option is the Emacs Meta key. The right Option key still types accented
characters. All standard Emacs key bindings keep working.

## Your own settings

`~/.emacs.d/user.el` is loaded last and is never overwritten by the
installer. For example:

```elisp
(setq ae-spell-as-you-type nil) ; no underlining of misspellings while typing
(setq ae-prose-width 100)       ; wider centered text column
```

Settings made through Emacs's Customize screens are stored in
`~/.emacs.d/custom.el`, which the installer also leaves alone.

## Uninstall

```sh
./uninstall.sh
```

This renames `~/.emacs.d` with a `.removed-<date>` suffix and tells you
where an earlier configuration was backed up. The Emacs app, aspell and the
fonts stay installed.

## Requirements and testing

- macOS on Apple silicon is what this has been run on. The installer has a
  path for Intel Macs and one for a Mac without Homebrew; neither has been
  tested.
- Emacs 30 or newer.

`tests/run.sh` runs the checks: shell lint, a real install into a temporary
directory (twice, to confirm the second run changes nothing), the backup of
an existing configuration, the uninstaller, and a suite of Emacs tests that
load the installed configuration and exercise it with real files and the
real spell checker.

## License

MIT. See [LICENSE](LICENSE).
