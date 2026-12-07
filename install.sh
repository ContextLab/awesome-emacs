#!/bin/bash
# awesome-emacs installer for macOS.
#
#   ./install.sh                 from a checkout
#   curl -fsSL https://raw.githubusercontent.com/ContextLab/awesome-emacs/main/install.sh | bash
#
# Safe to run again: each step checks what is already in place and only
# does what is missing.  An existing Emacs configuration that did not come
# from awesome-emacs is moved aside, never deleted.
#
# Options:
#   --dir PATH    install the configuration into PATH (default: ~/.emacs.d)
#   --skip-brew   do not install the app, spell checker or fonts
#   --help        show this text

set -euo pipefail

REPO="ContextLab/awesome-emacs"
BRANCH="main"
TARGET="$HOME/.emacs.d"
SKIP_BREW=0
CHANGED=0
STAMP="$(date +%Y%m%d-%H%M%S)"

say()  { printf '%s\n' "$*"; }
step() { printf '\n==> %s\n' "$*"; }
did()  { CHANGED=1; printf '    %s\n' "$*"; }
ok()   { printf '    %s\n' "$*"; }
die()  { printf 'awesome-emacs: %s\n' "$*" >&2; exit 1; }

while [ $# -gt 0 ]; do
  case "$1" in
    --dir) [ $# -ge 2 ] || die "--dir needs a path"; TARGET="$2"; shift 2 ;;
    --skip-brew) SKIP_BREW=1; shift ;;
    --help|-h) sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) die "unknown option: $1 (try --help)" ;;
  esac
done

[ "$(uname -s)" = "Darwin" ] || die "this installer is for macOS only"

# ---------------------------------------------------------------------
# Where the configuration files come from: this checkout, or a download.
# ---------------------------------------------------------------------
SOURCE=""
CLEANUP=""
cleanup() { if [ -n "$CLEANUP" ]; then rm -rf "$CLEANUP"; fi; }
trap cleanup EXIT

script_dir=""
if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
  script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi
if [ -n "$script_dir" ] && [ -f "$script_dir/emacs/init.el" ]; then
  SOURCE="$script_dir"
else
  step "Downloading awesome-emacs"
  CLEANUP="$(mktemp -d "${TMPDIR:-/tmp}/awesome-emacs.XXXXXX")"
  curl -fsSL "https://github.com/$REPO/archive/refs/heads/$BRANCH.tar.gz" \
    | tar -xz -C "$CLEANUP" --strip-components 1
  [ -f "$CLEANUP/emacs/init.el" ] || die "the download did not contain emacs/init.el"
  SOURCE="$CLEANUP"
  ok "downloaded"
fi

# ---------------------------------------------------------------------
# Homebrew, the Emacs app, the spell checker and the fonts.
# ---------------------------------------------------------------------
EMACS_BIN="/Applications/Emacs.app/Contents/MacOS/Emacs"

find_brew() {
  if command -v brew >/dev/null 2>&1; then return 0; fi
  local candidate
  for candidate in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [ -x "$candidate" ]; then eval "$("$candidate" shellenv)"; return 0; fi
  done
  return 1
}

have_formula() { brew list --formula --versions "$1" >/dev/null 2>&1; }
have_cask()    { brew list --cask --versions "$1" >/dev/null 2>&1; }

have_font_file() {
  # $1 is a file-name pattern such as 'FiraCode*'.
  local dir
  for dir in "$HOME/Library/Fonts" /Library/Fonts; do
    if [ -d "$dir" ] && [ -n "$(find "$dir" -maxdepth 1 -iname "$1" -print -quit 2>/dev/null)" ]; then
      return 0
    fi
  done
  return 1
}

ensure_formula() {
  if have_formula "$1"; then ok "$1 is installed"
  else brew install "$1" && did "installed $1"; fi
}

ensure_font() {
  # $1 cask, $2 file-name pattern, $3 name for messages.
  if have_cask "$1" || have_font_file "$2"; then ok "$3 is installed"
  else brew install --cask "$1" && did "installed $3"; fi
}

emacs_major() {
  "$EMACS_BIN" --version 2>/dev/null | sed -n '1s/^GNU Emacs \([0-9][0-9]*\).*/\1/p'
}

install_emacs_app() {
  local cask="emacs-plus-app"
  if [ "$(uname -m)" != "arm64" ]; then cask="emacs-app"; fi   # Intel Macs

  if have_cask "$cask"; then ok "the Emacs app is installed ($cask)"; return 0; fi
  if [ -x "$EMACS_BIN" ]; then
    local major; major="$(emacs_major)"
    if [ -n "$major" ] && [ "$major" -ge 30 ]; then
      ok "using the Emacs $major app already in /Applications"
      return 0
    fi
    die "/Applications/Emacs.app is Emacs ${major:-of an unknown version}; version 30 or newer is needed. Move it away and run this again."
  fi

  if [ "$cask" = "emacs-plus-app" ]; then
    if ! grep -qx "d12frosted/emacs-plus" <<< "$(brew tap)"; then
      brew tap d12frosted/emacs-plus && did "added the emacs-plus tap"
    fi
    # Newer Homebrew asks for third-party taps to be trusted explicitly.
    if grep -qx "trust" <<< "$(brew commands --quiet 2>/dev/null || true)"; then
      brew trust d12frosted/emacs-plus >/dev/null 2>&1 || true
    fi
    # A Homebrew emacs formula owns the same command names as the app.
    local formula
    for formula in emacs emacs-plus@29 emacs-plus@30 emacs-plus@31; do
      if have_formula "$formula"; then
        brew unlink "$formula" >/dev/null 2>&1 || true
        did "unlinked the Homebrew formula $formula (brew link $formula restores it)"
      fi
    done
    local build="$HOME/.config/emacs-plus/build.yml"
    if [ ! -f "$build" ]; then
      mkdir -p "$(dirname "$build")"
      printf 'icon: liquid-glass\n' > "$build"
      did "chose the liquid-glass app icon ($build)"
    fi
    brew install --cask d12frosted/emacs-plus/emacs-plus-app && did "installed the Emacs app"
  else
    brew install --cask emacs-app && did "installed the Emacs app"
  fi
  [ -x "$EMACS_BIN" ] || die "the Emacs app was not found at /Applications/Emacs.app after installing"
}

if [ "$SKIP_BREW" -eq 0 ]; then
  step "Homebrew"
  if find_brew; then ok "Homebrew is installed"
  else
    say "    Homebrew is missing; starting its installer (it asks for your password)."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" </dev/tty
    find_brew || die "Homebrew was not found after its installer ran"
    did "installed Homebrew"
  fi
  export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1

  step "Emacs app"
  install_emacs_app

  step "Spell checker and fonts"
  ensure_formula aspell
  ensure_font font-fira-code 'FiraCode*' "the Fira Code font"
  ensure_font font-symbols-only-nerd-font 'SymbolsNerdFont*' "the icon font"
fi

# ---------------------------------------------------------------------
# The configuration.
# ---------------------------------------------------------------------
step "Configuration in $TARGET"
MARKER="$TARGET/.awesome-emacs"

move_aside() {
  local backup="$1.backup-$STAMP"
  mv "$1" "$backup"
  did "moved your existing $1 to $backup"
}

if [ -e "$TARGET" ] && [ ! -f "$MARKER" ]; then
  move_aside "$TARGET"
fi
if [ "$TARGET" = "$HOME/.emacs.d" ]; then
  # Emacs reads these before ~/.emacs.d, so they would hide this setup.
  for legacy in "$HOME/.emacs" "$HOME/.emacs.el"; do
    if [ -e "$legacy" ]; then move_aside "$legacy"; fi
  done
fi

mkdir -p "$TARGET"
for file in early-init.el init.el; do
  if [ -f "$TARGET/$file" ] && cmp -s "$SOURCE/emacs/$file" "$TARGET/$file"; then
    ok "$file is up to date"
  else
    cp "$SOURCE/emacs/$file" "$TARGET/$file"
    did "installed $file"
  fi
done
if [ ! -f "$TARGET/user.el" ]; then
  cat > "$TARGET/user.el" <<'EOF'
;;; user.el --- your own settings -*- lexical-binding: t -*-

;; This file is loaded last and is never overwritten by the installer.
;; Examples:
;;
;; (setq ae-spell-as-you-type t)     ; underline misspellings while typing
;; (setq ae-prose-width 100)         ; wider centered text column
EOF
  did "created user.el for your own settings"
fi
if [ ! -f "$MARKER" ]; then
  printf 'Installed by awesome-emacs (https://github.com/%s).\n' "$REPO" > "$MARKER"
  did "marked $TARGET as an awesome-emacs configuration"
fi

# ---------------------------------------------------------------------
# Packages, so the first launch does not have to download anything.
# ---------------------------------------------------------------------
count_packages() {
  # Number of package directories installed so far (0 before the first run).
  if [ -d "$TARGET/elpa" ]; then
    find "$TARGET/elpa" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' '
  else
    echo 0
  fi
}

step "Emacs packages"
if [ ! -x "$EMACS_BIN" ]; then
  ok "skipped: no Emacs app at /Applications/Emacs.app (packages install on first launch)"
else
  before="$(count_packages)"
  log="$(mktemp "${TMPDIR:-/tmp}/awesome-emacs-packages.XXXXXX")"
  if "$EMACS_BIN" --batch \
       --eval "(setq user-emacs-directory (file-name-as-directory \"$TARGET\") package-user-dir (expand-file-name \"elpa\" \"$TARGET\"))" \
       -l "$TARGET/early-init.el" -l "$TARGET/init.el" >"$log" 2>&1; then
    after="$(count_packages)"
    if [ "$before" = "$after" ]; then ok "packages are up to date"
    else did "installed Emacs packages"; fi
    rm -f "$log"
  else
    say "    Emacs reported a problem while loading the configuration:"
    tail -20 "$log" | sed 's/^/      /'
    rm -f "$log"
    die "the configuration did not load cleanly"
  fi
  # Emacs starts a gpg-agent to check package signatures and leaves it
  # running in the background; stop it.
  if command -v gpgconf >/dev/null 2>&1 && [ -d "$TARGET/elpa/gnupg" ]; then
    gpgconf --homedir "$TARGET/elpa/gnupg" --kill all >/dev/null 2>&1 || true
  fi
fi

# ---------------------------------------------------------------------
step "Done"
if [ "$CHANGED" -eq 0 ]; then
  say "    Nothing to do: awesome-emacs is already installed and up to date."
else
  say "    awesome-emacs is installed. Open Emacs from Applications or the Dock."
fi
