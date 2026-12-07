#!/bin/bash
# Remove the awesome-emacs configuration.
#
#   ./uninstall.sh [--dir PATH]
#
# The configuration directory (default: ~/.emacs.d) is moved to
# PATH.removed-<date>, not deleted, so your user.el, scratch.txt and
# packages can be recovered.  The Emacs app, aspell and the fonts stay
# installed; remove those with Homebrew if you want them gone.
# A directory that was not installed by awesome-emacs is left alone.

set -euo pipefail

TARGET="$HOME/.emacs.d"
while [ $# -gt 0 ]; do
  case "$1" in
    --dir) [ $# -ge 2 ] || { echo "--dir needs a path" >&2; exit 1; }; TARGET="$2"; shift 2 ;;
    --help|-h) sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 1 ;;
  esac
done

if [ ! -e "$TARGET" ]; then
  echo "Nothing to do: $TARGET does not exist."
  exit 0
fi
if [ ! -f "$TARGET/.awesome-emacs" ]; then
  echo "$TARGET was not installed by awesome-emacs; leaving it alone." >&2
  exit 1
fi

removed="$TARGET.removed-$(date +%Y%m%d-%H%M%S)"
mv "$TARGET" "$removed"
echo "Moved $TARGET to $removed."

latest="$(find "$(dirname "$TARGET")" -maxdepth 1 -name "$(basename "$TARGET").backup-*" 2>/dev/null | sort | tail -1)"
if [ -n "$latest" ]; then
  echo "Your earlier configuration is in $latest. To restore it:"
  echo "  mv \"$latest\" \"$TARGET\""
fi
