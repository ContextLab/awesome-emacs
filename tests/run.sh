#!/bin/bash
# Run every check for awesome-emacs: shell lint, a real install into a
# temporary directory (twice, to prove it is idempotent), the handling of
# an existing configuration, and the Emacs tests against that install.
#
#   tests/run.sh
#
# Needs the Emacs app in /Applications and aspell (./install.sh provides
# both).  Exits non-zero on the first failure.

set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
emacs="/Applications/Emacs.app/Contents/MacOS/Emacs"
work="$(mktemp -d "${TMPDIR:-/tmp}/awesome-emacs-test.XXXXXX")"
trap 'if [ -n "$work" ] && [ -d "$work" ]; then rm -rf "$work"; fi' EXIT

pass() { printf 'PASS  %s\n' "$*"; }
fail() { printf 'FAIL  %s\n' "$*" >&2; exit 1; }

[ -x "$emacs" ] || fail "no Emacs app at $emacs (run ./install.sh first)"

# 1. Shell lint.
if command -v shellcheck >/dev/null 2>&1; then
  shellcheck "$root/install.sh" "$root/uninstall.sh" "$root/tests/run.sh"
  pass "shellcheck"
else
  fail "shellcheck is not installed (brew install shellcheck)"
fi

# 2. Fresh install into an empty location.
target="$work/emacs.d"
"$root/install.sh" --dir "$target" --skip-brew > "$work/first.log" 2>&1 \
  || { cat "$work/first.log"; fail "first install exited with an error"; }
for file in early-init.el init.el user.el .awesome-emacs; do
  [ -f "$target/$file" ] || fail "first install did not create $file"
done
cmp -s "$root/emacs/init.el" "$target/init.el" || fail "init.el differs from the source"
[ -d "$target/elpa" ] || fail "first install did not install Emacs packages"
pass "fresh install"

# 3. Second run changes nothing.
"$root/install.sh" --dir "$target" --skip-brew > "$work/second.log" 2>&1 \
  || { cat "$work/second.log"; fail "second install exited with an error"; }
grep -q "Nothing to do" "$work/second.log" \
  || { cat "$work/second.log"; fail "second install did not report 'Nothing to do'"; }
pass "second install is a no-op"

# 4. The user's own files survive a reinstall, and a changed file is repaired.
printf '(setq ae-prose-width 100)\n' >> "$target/user.el"
printf 'my notes\n' > "$target/scratch.txt"
printf ';; local edit\n' >> "$target/init.el"
"$root/install.sh" --dir "$target" --skip-brew > "$work/third.log" 2>&1 \
  || { cat "$work/third.log"; fail "repair install exited with an error"; }
grep -q "ae-prose-width 100" "$target/user.el" || fail "user.el was overwritten"
[ "$(cat "$target/scratch.txt")" = "my notes" ] || fail "scratch.txt was overwritten"
cmp -s "$root/emacs/init.el" "$target/init.el" || fail "a modified init.el was not restored"
pass "reinstall keeps user.el and scratch.txt and restores init.el"

# 5. An existing configuration from elsewhere is moved aside, not deleted.
other="$work/other.d"
mkdir -p "$other"
printf ';; someone else'"'"'s config\n' > "$other/init.el"
"$root/install.sh" --dir "$other" --skip-brew > "$work/other.log" 2>&1 \
  || { cat "$work/other.log"; fail "install over an existing config exited with an error"; }
backup="$(find "$work" -maxdepth 1 -name 'other.d.backup-*' -print -quit)"
[ -n "$backup" ] || fail "the existing configuration was not backed up"
grep -q "someone else" "$backup/init.el" || fail "the backup does not hold the original init.el"
[ -f "$other/.awesome-emacs" ] || fail "the new configuration was not installed"
pass "existing configuration is backed up"

# 6. Uninstall moves the configuration aside and leaves a foreign one alone.
"$root/uninstall.sh" --dir "$other" > "$work/uninstall.log" 2>&1 \
  || { cat "$work/uninstall.log"; fail "uninstall exited with an error"; }
[ ! -e "$other" ] || fail "uninstall left the configuration in place"
[ -n "$(find "$work" -maxdepth 1 -name 'other.d.removed-*' -print -quit)" ] \
  || fail "uninstall did not keep a copy of the configuration"
if "$root/uninstall.sh" --dir "$backup" > "$work/uninstall2.log" 2>&1; then
  fail "uninstall removed a configuration that is not awesome-emacs"
fi
[ -f "$backup/init.el" ] || fail "uninstall touched a foreign configuration"
pass "uninstall"

# 7. No background helper is left running from the installs above.
sleep 1
if pgrep -f "gpg-agent --homedir $work" >/dev/null 2>&1; then
  fail "an install left a gpg-agent running"
fi
pass "no leftover background processes"

# 8. The Emacs tests, against the configuration installed in step 2.
#    Step 4 set ae-prose-width in user.el, which the tests read back.
"$emacs" --batch \
  --eval "(setq user-emacs-directory (file-name-as-directory \"$target\") package-user-dir (expand-file-name \"elpa\" \"$target\"))" \
  -l "$target/early-init.el" -l "$target/init.el" \
  -l "$root/tests/ae-test.el" \
  --eval "(progn (unless (= ae-prose-width 100) (error \"user.el was not loaded\")) (ert-run-tests-batch-and-exit))" \
  > "$work/ert.log" 2>&1 || { cat "$work/ert.log"; fail "Emacs tests"; }
grep -E '^Ran [0-9]+ tests' "$work/ert.log"
pass "Emacs tests"

printf '\nAll checks passed.\n'
