#!/usr/bin/env bash
# Copyright 2026 RHerAle
# SPDX-License-Identifier: Apache-2.0
# Part of Founder Mode: https://github.com/RHerAle/FounderMode
# founder-mode conflicts [--no-fetch] [--base REF] [--authors REGEX] <head> [path...]
# Before a session asks for review, it shows whether its head would conflict with the open branches of other people on
# the same files. Each remote branch that touches those paths gets a git merge-tree against the head, printed as the
# command and its output, so the session quotes evidence instead of a guess. A conflict the base branch already has with
# that branch, with no extra conflict blocks from the head, is "already there" and does not count: the head did not
# cause it. A modify/delete or a binary conflict leaves no markers, so a file only counts as already there when the
# base also conflicts in it.
# Without paths it takes the files the head changes against the base. --authors keeps the branches with a commit
# since the base whose author name matches REGEX (git log %an), for instance the other founder's names; without it,
# every remote branch counts. Runs in the repository of the current folder. Needs merge-tree --write-tree (tested: git 2.53).
# Exit: 0 with no new conflict, 1 with at least one, 2 on a usage or merge-tree error.
set -uo pipefail
usage="usage: founder-mode conflicts [--no-fetch] [--base REF] [--authors REGEX] <head> [path...]"
fetch=1 base=origin/main authors=
while [ $# -gt 0 ]; do
  case $1 in
    --no-fetch) fetch=0; shift ;;
    --base) [ $# -ge 2 ] || { echo "$usage" >&2; exit 2; }; base=$2; shift 2 ;;
    --authors) [ $# -ge 2 ] || { echo "$usage" >&2; exit 2; }; authors=$2; shift 2 ;;
    -h|--help) echo "$usage"; exit 0 ;;
    -*) echo "$usage" >&2; exit 2 ;;
    *) break ;;
  esac
done
[ $# -ge 1 ] || { echo "$usage" >&2; exit 2; }
no() { echo "founder-mode conflicts: $*" >&2; exit 2; }
git rev-parse --git-dir >/dev/null 2>&1 || no "not inside a git repository"
remote=${base%%/*}
[ "$fetch" = 0 ] || git fetch -q "$remote" || no "git fetch $remote failed"
head=$(git rev-parse --verify -q "$1^{commit}") || no "$1 is not a commit"
git rev-parse --verify -q "$base^{commit}" >/dev/null || no "$base is not a commit"
shift
if [ $# -gt 0 ]; then paths=("$@"); else mapfile -t paths < <(git diff --name-only "$base...$head"); fi
[ ${#paths[@]} -gt 0 ] || no "the head changes nothing against $base"

# blocks TREE FILE: how many <<<<<<< blocks merge-tree left in FILE.
blocks() { git show "$1:$2" 2>/dev/null | grep -c '^<<<<<<<'; }
# conflicted OUTPUT: the conflicted files of a merge-tree --name-only run, one per line.
conflicted() { sed -n '2,/^$/p' <<<"$1" | sed '/^$/d'; }

echo "# head $head, base $base $(git rev-parse --short "$base"), paths: ${paths[*]}"
seen=0 new=0 old=0
while read -r br; do
  if [ -n "$authors" ]; then
    # Held in a variable: grep -q on a pipe can close it early, and pipefail then reports git log as failed.
    names=$(git log --format=%an "$base..$br")
    grep -Eq -- "$authors" <<<"$names" || continue
  fi
  [ -n "$(git diff --name-only "$base...$br" -- "${paths[@]}")" ] || continue
  seen=$((seen + 1))
  echo "\$ git merge-tree --write-tree $br $head"
  out=$(git merge-tree --write-tree "$br" "$head"); rc=$?
  echo "$out"; echo "rc=$rc"
  [ "$rc" = 0 ] && continue
  [ "$rc" = 1 ] || no "merge-tree failed (rc=$rc) on $br"
  on_head=$(git merge-tree --write-tree --name-only "$br" "$head")
  on_base=$(git merge-tree --write-tree --name-only "$br" "$base"); rcb=$?
  [ "$rcb" -le 1 ] || no "merge-tree failed (rc=$rcb) on $br and $base"
  in_base=$(conflicted "$on_base")
  t_head=$(head -n 1 <<<"$out") t_base=$(head -n 1 <<<"$on_base") fresh=0
  while read -r f; do
    [ -n "$f" ] || continue
    bh=$(blocks "$t_head" "$f") bb=$(blocks "$t_base" "$f")
    if ! grep -qxF -- "$f" <<<"$in_base"; then echo "  new: $f ($base has no conflict in it with this branch)"; fresh=1
    elif [ "$bh" -gt "$bb" ]; then echo "  new: $f ($bh blocks; $base leaves $bb)"; fresh=1
    else echo "  already there: $f ($base already leaves $bb blocks with this branch)"; fi
  done < <(conflicted "$on_head")
  if [ "$fresh" = 1 ]; then new=$((new + 1)); else old=$((old + 1)); fi
done < <(git for-each-ref --format='%(refname:short)' "refs/remotes/$remote" | grep -vxF -e "$base" -e "$remote/HEAD" -e "$remote")
echo "# $seen branches touch those paths; $new with a new conflict; $old only with conflicts $base already has"
[ "$new" = 0 ]
