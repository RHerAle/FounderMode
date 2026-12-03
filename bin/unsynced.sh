#!/usr/bin/env bash
# Copyright 2026 RHerAle
# SPDX-License-Identifier: Apache-2.0
# Part of Founder Mode: https://github.com/RHerAle/FounderMode
# founder-mode unsynced [--no-fetch] [repo...]
# Before the founders close the sessions for the night, what would stay on this machine only: worktrees with changes or
# with commits no remote has, local branches with commits no remote has, and stashes. The other founder can only pick up
# what was pushed. It counts and never prints file names, since a repository can hold files no session should open.
# Without repos it reads $FM_HOME/repos.txt, one path per line (# starts a comment). It fetches each repository's
# remotes first, so a branch pushed from elsewhere counts as pushed; --no-fetch skips that.
# Exit: 0 when nothing is left, 1 when something is, 2 on a usage error.
set -uo pipefail
usage="usage: founder-mode unsynced [--no-fetch] [repo...]   (without repos: \$FM_HOME/repos.txt)"
fetch=1
case ${1:-} in --no-fetch) fetch=0; shift ;; -h|--help) echo "$usage"; exit 0 ;; -*) echo "$usage" >&2; exit 2 ;; esac
if [ $# -gt 0 ]; then
  repos=("$@")
else
  list=${FM_HOME:-$HOME/.founder-mode}/repos.txt
  [ -f "$list" ] || { echo "founder-mode unsynced: no repos given and no $list" >&2; echo "$usage" >&2; exit 2; }
  mapfile -t repos < <(sed -e 's/#.*//' -e 's/[[:space:]]*$//' -e "s|^~|$HOME|" "$list" | grep -v '^$')
fi
left=0
for r in "${repos[@]}"; do
  if ! git -C "$r" rev-parse --git-dir >/dev/null 2>&1; then echo "REPO $r: not a git repository"; left=1; continue; fi
  [ "$fetch" = 0 ] || timeout 90 git -C "$r" fetch -q --all 2>/dev/null || echo "FETCH $r: failed, counts may be stale"
  while read -r wt; do
    [ -d "$wt" ] || { echo "WORKTREE $wt: gone (git worktree prune)"; left=1; continue; }
    b=$(git -C "$wt" symbolic-ref -q --short HEAD || echo "detached at $(git -C "$wt" rev-parse --short HEAD)")
    dirty=$(git -C "$wt" status --porcelain 2>/dev/null | wc -l)
    if up=$(git -C "$wt" rev-parse -q --abbrev-ref '@{u}' 2>/dev/null); then
      ahead=$(git -C "$wt" rev-list --count '@{u}..HEAD' 2>/dev/null)
    else
      up=none ahead=$(git -C "$wt" rev-list --count HEAD --not --remotes 2>/dev/null)
    fi
    [ "$dirty" = 0 ] && [ "${ahead:-0}" = 0 ] && continue
    echo "WORKTREE $wt [$b] changes=$dirty unpushed=${ahead:-?} upstream=$up"; left=1
  done < <(git -C "$r" worktree list --porcelain 2>/dev/null | sed -n 's/^worktree //p')
  while read -r br; do
    n=$(git -C "$r" rev-list --count "refs/heads/$br" --not --remotes 2>/dev/null)
    [ "${n:-0}" = 0 ] && continue
    echo "BRANCH $r $br: $n commits on no remote"; left=1
  done < <(git -C "$r" for-each-ref refs/heads --format='%(refname:short)')
  s=$(git -C "$r" stash list 2>/dev/null | wc -l)
  [ "$s" = 0 ] || { echo "STASH $r: $s"; left=1; }
done
[ "$left" = 0 ] && echo "# nothing left unpushed in ${#repos[@]} repositories"
exit "$left"
