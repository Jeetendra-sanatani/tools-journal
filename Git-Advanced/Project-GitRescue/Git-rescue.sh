#!/usr/bin/env bash
# git-rescue.sh - a safety net for risky Git operations.
# Built across Git Advanced Days 01 (objects/refs are just files) and 04
# (reflog-based recovery). Creates NAMED, permanent snapshots under refs/rescue/
# so you aren't relying on reflog's ~90-day expiry window to undo a mistake.
#
# USAGE:
#   git-rescue.sh snapshot [label]        - save current HEAD as a named rescue point
#   git-rescue.sh list                     - list all rescue points, newest first
#   git-rescue.sh restore <name>           - hard-reset the current branch to a rescue point
#   git-rescue.sh before -- <git-command>  - snapshot automatically, then run the given git command
#   git-rescue.sh diff <name>              - show what's changed between a rescue point and HEAD
#   git-rescue.sh clean <days>             - remove rescue points older than <days> days
#   git-rescue.sh help                     - show this message

set -euo pipefail

REF_PREFIX="refs/rescue"

die() { echo "git-rescue: $1" >&2; exit 1; }

in_git_repo() {
  git rev-parse --is-inside-work-tree &>/dev/null || die "not inside a git repository."
}

cmd_snapshot() {
  in_git_repo
  local label="${1:-manual}"
  # sanitize label: only safe ref characters (printf avoids echo's trailing
  # newline being converted into a stray trailing '-' by tr)
  label=$(printf '%s' "$label" | tr -c 'A-Za-z0-9._-' '-')
  local ts
  ts=$(date -u +%Y%m%dT%H%M%SZ)
  local refname="${REF_PREFIX}/${ts}-${label}"
  local head_hash
  head_hash=$(git rev-parse HEAD)
  git update-ref "$refname" "$head_hash"
  echo "git-rescue: snapshot saved -> $refname (points at $head_hash)"
  echo "git-rescue: restore it anytime with: git-rescue.sh restore ${ts}-${label}"
}

cmd_list() {
  in_git_repo
  local refs
  refs=$(git for-each-ref --sort=-creatordate --format='%(refname:short) %(objectname:short) %(creatordate:relative)' "$REF_PREFIX" 2>/dev/null || true)
  if [ -z "$refs" ]; then
    echo "git-rescue: no rescue points found."
    return 0
  fi
  echo "git-rescue: rescue points (newest first)"
  echo "$refs" | sed "s|^${REF_PREFIX##*/}/||" | awk '{printf "  %-40s %-10s %s %s %s\n", $1, $2, $3, $4, $5}'
}

cmd_restore() {
  in_git_repo
  local name="${1:-}"
  [ -z "$name" ] && die "usage: git-rescue.sh restore <name>  (see 'git-rescue.sh list')"
  local refname="${REF_PREFIX}/${name}"
  git rev-parse --verify "$refname" &>/dev/null || die "no such rescue point: $name"
  local target
  target=$(git rev-parse "$refname")
  echo "git-rescue: about to hard-reset the CURRENT branch to $refname ($target)."
  read -r -p "git-rescue: this discards any uncommitted changes. Type 'yes' to continue: " confirm
  [ "$confirm" = "yes" ] || { echo "git-rescue: cancelled."; return 1; }
  git reset --hard "$target"
  echo "git-rescue: restored to $refname"
}

cmd_diff() {
  in_git_repo
  local name="${1:-}"
  [ -z "$name" ] && die "usage: git-rescue.sh diff <name>"
  local refname="${REF_PREFIX}/${name}"
  git rev-parse --verify "$refname" &>/dev/null || die "no such rescue point: $name"
  git diff "$refname" HEAD
}

cmd_before() {
  in_git_repo
  [ "${1:-}" = "--" ] && shift
  [ $# -eq 0 ] && die "usage: git-rescue.sh before -- <git-command...>"
  cmd_snapshot "before-$1"
  echo "git-rescue: running: git $*"
  git "$@"
}

cmd_clean() {
  in_git_repo
  local days="${1:-30}"
  case "$days" in ''|*[!0-9]*) die "usage: git-rescue.sh clean <days>  (days must be a number)";; esac
  local now cutoff
  now=$(date -u +%s)
  cutoff=$((now - days * 86400))
  local removed=0
  # %(creatordate:unix) asks git itself for the epoch seconds directly,
  # avoiding fragile manual date-string parsing across Linux/macOS date flavors.
  while read -r refname ts; do
    [ -z "$refname" ] && continue
    if [ "${ts:-0}" -lt "$cutoff" ]; then
      git update-ref -d "$refname"
      echo "git-rescue: removed old rescue point: $refname"
      removed=$((removed + 1))
    fi
  done < <(git for-each-ref --format='%(refname) %(creatordate:unix)' "$REF_PREFIX" 2>/dev/null || true)
  echo "git-rescue: removed $removed rescue point(s) older than $days days."
}

cmd_help() {
  sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'
}

main() {
  local sub="${1:-help}"
  shift || true
  case "$sub" in
    snapshot) cmd_snapshot "$@" ;;
    list)     cmd_list "$@" ;;
    restore)  cmd_restore "$@" ;;
    diff)     cmd_diff "$@" ;;
    before)   cmd_before "$@" ;;
    clean)    cmd_clean "$@" ;;
    help|-h|--help) cmd_help ;;
    *) die "unknown command '$sub'. Run 'git-rescue.sh help' for usage." ;;
  esac
}

main "$@"
