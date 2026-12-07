# 2026-12-07: initial build

Built in one session while moving a Mac from Aquamacs 3.6 to the Emacs Plus app.

## What exists
- `emacs/early-init.el`, `emacs/init.el`: the configuration (prefix `ae-`).
- `install.sh`, `uninstall.sh`: idempotent installer and remover.
- `tests/run.sh`, `tests/ae-test.el`: lint, real installs into a temp dir, 15 ERT tests.
- `.github/workflows/test.yml`: installs twice on macos-latest and runs the checks.

## Design decisions (from the user)
- Plain Emacs, not Spacemacs. Aquamacs-like: toolbar, tabs, Mac shortcuts and panels, scroll bars, plain status line.
- Follows macOS light/dark. Palette approved from an HTML mockup: dark #1c1d21 / light #ffffff, aqua accent.
- Fira Code for text; macOS system font for tabs and status line.
- Opens at 88x36 (80 was too narrow for the toolbar once the two LaTeX buttons show; they went into the overflow menu), not maximized, in a persistent text-mode scratch buffer.
- Spell-Check Buffer (ispell-buffer) is the spell command; as-you-type checking is off unless `ae-spell-as-you-type` is set.

## Not verified
- How the window looks after the last styling pass: checked by querying a running Emacs (fonts, colors, size), not by eye.
- Whether the accent line sits at the top edge of the open tab (it is a face overline inside a padded box).
- Intel Macs and Macs without Homebrew: installer paths exist, never run.

## Found and fixed while testing
- `find` on a missing `elpa` folder aborted the installer under `set -e` with pipefail.
- Tabs were ordered by `buffer-list`, not by opening order; files now register on `find-file-hook`.
- `frame-inhibit-implied-resize` left the first window at 70x29; the size is now set on `window-setup-hook`.

## Later the same day (1.0.0)
- Underline-as-you-type spelling is on by default (user request); right-click a marked word for corrections.
- Toolbar icons use a heuristic mask for a transparent background; user confirmed it looks right.
- LaTeX buffers get Build PDF and View PDF buttons in the same line style (shown with :visible); Command-B builds.
- `ae-keep-one-tool-bar` strips toolbar buttons that modes add (preview-latex, Info), so all icons share one style.
- Opening several files from the command line no longer splits the window with a buffer list.
- README screenshots are taken from a demo install (`--init-directory` on a temp dir, own server name), capturing only that window with `screencapture -l <window id>`.
- Toolbar buttons have a fixed width on macOS whatever the image size; shrinking icons does not make more fit.
