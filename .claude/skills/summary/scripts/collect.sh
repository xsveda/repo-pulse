#!/usr/bin/env bash
# collect.sh — print raw recent git activity for the repo-pulse "summary" skill.
#
# Usage: collect.sh [days]        (default: 7)
#
# Prints labelled plain-text sections (REPO, COMMITS, AUTHORS, TAGS, MERGED PRS)
# covering the last N days. No interpretation — the skill/subagent does that.
# Empty sections print "none". Exits 0 inside a git repo.

set -u

days="${1:-7}"
case "$days" in
  '' | *[!0-9]*)
    echo "usage: collect.sh [days]   (days must be a non-negative integer)" >&2
    exit 2
    ;;
esac

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "error: not inside a git repository" >&2
  exit 1
fi

# Tags created on GitHub (releases) only exist locally after a fetch.
# Best effort: ignore failures (offline, no access, no remote).
if [ -n "$(git remote)" ]; then
  git fetch --tags --quiet >/dev/null 2>&1 || true
fi

since="$days days ago"
cutoff=$(( $(date +%s) - days * 86400 ))

# Print the argument, or "none" when it is empty.
or_none() {
  if [ -z "$1" ]; then echo "none"; else printf '%s\n' "$1"; fi
}

echo "== REPO =="
echo "$(basename "$(git rev-parse --show-toplevel)") | last ${days} day(s) | generated $(date -u +%Y-%m-%dT%H:%MZ)"
echo

echo "== COMMITS =="
or_none "$(git log --since="$since" --date=short --format='%h %ad %an: %s' 2>/dev/null)"
echo

echo "== AUTHORS =="
# HEAD is passed explicitly: without a revision, shortlog reads stdin when not on a TTY.
or_none "$(git shortlog -sn --since="$since" HEAD 2>/dev/null | sed -E 's/^ *([0-9]+)\t(.*)$/\2: \1 commit(s)/')"
echo

echo "== TAGS =="
or_none "$(git for-each-ref refs/tags --sort=-creatordate \
  --format='%(creatordate:unix) %(refname:short) %(creatordate:short)' \
  | awk -v cutoff="$cutoff" '$1 >= cutoff { print $2 " (" $3 ")" }')"
echo

echo "== MERGED PRS =="
# Two shapes: merge commits ("Merge pull request #N from ...", title in the body)
# and squash merges ("Title (#N)").
prs=""
for sha in $(git log --since="$since" --format='%h' 2>/dev/null); do
  subject=$(git log -1 --format='%s' "$sha")
  case "$subject" in
    "Merge pull request #"*)
      num=$(printf '%s' "$subject" | sed -E 's/^Merge pull request #([0-9]+).*/\1/')
      title=$(git log -1 --format='%b' "$sha" | sed -n '/./{p;q;}')
      prs="${prs}#${num} ${title:-$subject}"$'\n'
      ;;
    *)
      if printf '%s' "$subject" | grep -Eq '\(#[0-9]+\)$'; then
        num=$(printf '%s' "$subject" | sed -E 's/.*\(#([0-9]+)\)$/\1/')
        title=$(printf '%s' "$subject" | sed -E 's/ *\(#[0-9]+\)$//')
        prs="${prs}#${num} ${title}"$'\n'
      fi
      ;;
  esac
done
or_none "${prs%$'\n'}"
