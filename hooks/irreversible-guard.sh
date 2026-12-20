#!/usr/bin/env bash
# Copyright 2026 RHerAle
# SPDX-License-Identifier: Apache-2.0
# Part of Founder Mode: https://github.com/RHerAle/FounderMode
# PreToolUse hook for Bash and Monitor, which both run shell commands. Stops the git, gh and docker commands on its
# list that publish under a founder's name or can't be undone, and tells the session to ask a founder first. It also
# stops a shell write to the files only a founder writes, and a session other than the coordinator starting another
# session from its shell. It
# catches accidents: a session set on getting past it can hide a command from any pattern, so the hard stop for a
# merge belongs on the server, in branch protection. It reads heredoc text too, so a session writes a file of example
# commands with the Write or Edit tool, not with cat <<EOF.
# Its one argument is the role's kind, which the launcher writes into this hook's entry in --settings; without it the
# hook does nothing. It takes no value from the environment, which can belong to another process. A founder lifts it
# by launching with FM_UNLOCK=1, and then the launcher leaves the hook out of the settings.
# Exit 2 blocks the call and shows stderr to Claude as the reason; exit 0 lets it through. The launcher sets
# onFailure: "block", so a guard that can't start, fails or times out blocks the call too. Exit 0 is no failure, so
# a guard that can't read the call (no jq on the PATH, or input that isn't JSON) exits 2 itself. A call without a
# command passes: Monitor can carry none.
set -uo pipefail
kind=${1:-}
[ -n "$kind" ] || exit 0
input=$(cat)
if [ -z "$input" ] || ! raw=$(jq -r '.tool_input.command // empty' <<<"$input" 2>/dev/null); then
  echo "Blocked by the founder-mode guard: it can't read this call (jq is missing or the input isn't JSON), so it can't check it. Ask a founder to fix the guard." >&2
  exit 2
fi
[ -n "$raw" ] || exit 0

# Two readings of the command; the guard blocks what either one catches. In the first, quotes and backslashes go, as
# the shell drops them: bash -c "git push origin main" is a push to main. In the second, a space inside quotes or after
# a backslash becomes _, so a quoted path stays one word: git -C "/tmp/my repo" push --force.
# A line split with a backslash is one line. One awk pass: bash's own ${raw//...} took 18 seconds on 1.76 MB.
one=$(printf '%s' "$raw" | awk 'BEGIN { RS = "\001" } { gsub(/\\\n/, " "); printf "%s", $0 }')
# The shell reads $'main' as main and ${IFS} as a space.
one=${one//\$\'/\'} one=${one//'${IFS}'/ } one=${one//'$IFS'/ }
one=$(printf '%s' "$one" | tr -d "\"'\\\\")
# A GraphQL query that starts on the line after query= belongs to that line.
one=${one//query=$'\n'/query=}
# Only a founder writes the mail unlocks and the order to send a text now, from their own terminal (hooks/founder-mail-gate.sh, hooks/outbound-gate.sh).
# Checked before the readings drop redirections, which is how a command would write one, and on the raw text and the
# reading without quotes, so founder-mail."unlock" counts too.
if [[ $raw$one =~ (founder-mail\.(unlock|now)|outbound\.unlock) ]]; then
  echo "Blocked by the founder-mode guard: no session reads or writes a mail unlock or a send-now order under \$FM_HOME/state. A topic that already went to the other founder, or an address or company that already got mail, goes out again only when a founder unlocks it from their own terminal." >&2
  exit 2
fi
# foreach emits one character per step: a reduce that appends to an array copies it on every character, and a 100 KB
# heredoc then held each call for 25 seconds.
two=$(jq -r '.tool_input.command // empty | [foreach explode[] as $c ({q: null, e: false, o: null}; .o = null
    | if .e then .e = false | .o = (if $c == 10 then 32 elif $c == 32 or $c == 9 then 95 else $c end)
    elif $c == 92 and .q != 39 then .e = true
    elif .q == null and ($c == 34 or $c == 39) then .q = $c
    elif .q != null and $c == .q then .q = null
    elif .q != null and ($c == 32 or $c == 9 or $c == 10) then .o = 95
    else .o = $c end; .o // empty)] | implode' <<<"$input" 2>/dev/null)
# One command per line, since grep compares one line at a time: ; & | ( ) and backticks end a command or a word,
# so (cd wt && git push), git push origin main;ls and git push -f>/dev/null read as plain commands. Each redirection
# goes first, with its target, as bash takes one anywhere in a command: gh 2>/dev/null pr merge 1. A here-string keeps
# its word, which bash <<<"..." runs, and a target stops at ( so the command in <(...) stays.
split() {
  printf '%s' "$1" | sed -E 's/<<</ /g; s/(^|[[:space:]])[0-9]+([<>])/\1\2/g; s/[<>]+&?[^[:space:];&|()`<>]*/ /g' \
    | tr ';&|()`' '\n\n\n\n\n\n'
}
# Each command substitution, $(...) or backticks, becomes the word X, innermost first, so the words after it stay with
# their command: git push origin "$(git branch --show-current)" -f. The readings without it see the command inside.
# One gsub pass per nesting level, over the whole command as one record: replacing one substitution at a time costs
# a pass per substitution, minutes for a long script.
flat() {
  printf '%s' "$1" | awk 'BEGIN { RS = "\001" } { while (gsub(/\$\([^()]*\)/, "X") > 0) {} gsub(/`[^`]*`/, "X"); printf "%s", $0 }'
}

match() { printf '%s' "$1" | grep -Eiq -- "$2"; }
hit() { match "$cmd" "$1"; }
# Anywhere in the line, not only at its start: a wrapper in front of gh once carried a write past an anchored pattern.
b='(^|[^[:alnum:]_.-])'
# Options between a command and its subcommand, each with or without a value: git -C ../wt push, docker compose -p x down.
o='([[:space:]]+-[^[:space:]]+([[:space:]]+[^-[:space:]][^[:space:]]*)?)*'

# Only a founder changes the weekly cap or the session cap, from their own terminal (hooks/weekly-cap.sh), or opens the
# subagent list again (subagents-closed), and only founder-mode publish ok writes the legal owner's approvals
# (publish-ok.tsv). Until a cap is reached, any session's shell could raise it. Checked on both readings before split
# drops redirections, which is how a command would write it. A target or an argument that ends in weekly-cap,
# session-cap, subagents-closed or publish-ok.tsv counts; reading passes.
w='[^[:space:];&|()<>]*((weekly|session)-cap|subagents-closed|publish-ok\.tsv)([[:space:];&|()<>]|$)' a='[^;&|()<>]*'
if match "$one"$'\n'"$two" ">[>|&]?[[:space:]]*$w|${b}(tee|cp|mv|rm|touch|truncate|ln|install|dd)([[:space:]]$a)?[[:space:]=]$w|${b}sed[[:space:]]($a[[:space:]])?(-[[:alnum:]]*i|--in-place)$a[[:space:]]$w|${b}sed[[:space:]]$a[[:space:]]$w($a[[:space:]])?(-[[:alnum:]]*i|--in-place)"; then
  echo "Blocked by the founder-mode guard: no session writes, moves or removes the caps in \$FM_HOME/weekly-cap and \$FM_HOME/session-cap, \$FM_HOME/subagents-closed or the publishing approvals in state/publish-ok.tsv. Only a founder changes the caps and the list, and only founder-mode publish ok writes an approval." >&2
  exit 2
fi

# gh: reads, gh pr create and local clones pass, and any other subcommand of a gh command group waits for a founder,
# so a write that gh adds later is blocked too. A group may carry gh's aliases (cs, ext, agent) or a plural
# (extensions, skills, agents). gh copilot runs an agent with the founder's GitHub session, so it always waits. A word
# after gh that names no gh command (prose in a commit message) passes.
# Known gap: a gh extension, an alias you define, or a command group newer than this list passes; add it here.
groups='pr|issue|repo|release|gist|run|workflow|cache|secret|variable|label|project|codespace|cs|org|ruleset|rs|attestation|at|auth|extension|ext|alias|config|ssh-key|gpg-key|agent-task|agent|discussion|skill|license|preview'
reads='view|list|ls|status|diff|checks?|watch|download|verify|get|search|browse|[a-z-]+-list'
gh_write() {
  local grp verb tok
  while IFS='|' read -r grp verb tok; do
    [ "$grp" = copilot ] && { why='gh copilot (it runs an agent with your GitHub session)'; return 0; }
    # A variable, a substitution (X in the flat readings) or a brace expansion in place of the group or the verb
    # hides which command runs: gh pr $ACTION 1, gh pr $(echo merge) 1, gh pr {merge,} 1.
    if [ "$grp" = X ] || { [ "$verb" = X ] && [[ $grp =~ ^($groups)s?$ ]]; }; then
      why='gh with a variable, a substitution or a brace expansion in place of its command'; return 0
    fi
    [[ -n $verb && $grp =~ ^($groups)s?$ ]] || continue
    # gh auth status prints the token with -t, which is why gh auth token waits too.
    if [[ $verb =~ ^($reads)$ ]] && ! [[ "$grp $verb" == 'auth status' && $tok == 1 ]]; then
      continue
    fi
    # Sessions open PRs, and these three write only to the local clone.
    [[ "$grp $verb" =~ ^(pr\ create|pr\ checkout|repo\ clone|gist\ clone)$ ]] && continue
    why="gh $grp $verb (only gh reads, gh pr create and local clones pass)"
    return 0
  # One pass over every gh call: sed drops the repository option with its value, and awk takes the group and the
  # verb, the first two words after gh that aren't options. It cuts each word at the first character a gh command
  # name can't hold, so a value an option leaves behind fails the read check above, and it turns a variable, a
  # substitution or a brace expansion into X. sort -u keeps one copy of each call, so the loop judges each distinct
  # call once; a process per line used to cost seconds on a heredoc.
  done < <(printf '%s' "$cmd" | grep -Eo "${b}gh([[:space:]].*)?" \
    | sed -E 's/^[^g]*//; s/[[:space:]]+(-R|--repo)([[:space:]]+|=)[^[:space:]]+//g' \
    | awk '{ g = v = ""; for (i = 2; i <= NF; i++) { x = $i; if (x ~ /^-/) continue
        if (x ~ /^[${]/) x = "X"; if (x != "X") sub(/[^a-z-].*/, "", x)
        if (g == "") g = x; else { v = x; break } }
      print g "|" v "|" ($0 ~ /[[:space:]](-t|--show-token)([[:space:]=]|$)/) }' | sort -u)
  return 1
}

# gh api writes when it gets a method or a field; pflag also takes a value glued to the flag (-fbody=hi). With -X GET,
# gh sends the fields as query parameters, so they read. A GraphQL query sends its text as a field too, so a query
# written inline (query={...} or query=query...) with no mutation passes as a read. Each gh api call is judged on its
# own line: a read next to a write doesn't clear the write. A query read from a file or a variable can't be checked and
# waits, and so does a GET with --input, which sends a body.
api_write() {
  # One awk pass over the lowercased gh api calls, which prints the first one that writes. A grep per check and line
  # took longer than the guard's timeout on a few thousand gh api lines.
  [ -n "$(printf '%s\n' "$cmd" | grep -Ei -- "${b}gh[[:space:]]+api([[:space:]]|$)" | awk -v b="$b" '
    { l = tolower($0) }
    l ~ /(-x|--method)[[:space:]=]*(post|put|patch|delete)/ { print; exit }
    l !~ /[[:space:]](-f|--field|--raw-field|--input)([[:space:]=]|$)|[[:space:]]-f[^[:space:]]/ { next }
    l ~ /(-x|--method)[[:space:]=]*get([[:space:]]|$)/ && l !~ /--input|mutation/ { next }
    l ~ (b "gh[[:space:]]+api[[:space:]]+graphql([[:space:]]|$)") && l !~ /mutation|=@|--input/ \
      && l ~ /([[:space:]]-f[[:space:]]*|[[:space:]]--(raw-)?field[[:space:]=]+)query=[[:space:]_]*(query|[{])/ { next }
    { print; exit }')" ]
}

check() {
  why='' end=" goes out under a founder's name or can't be undone. Ask a founder; with their OK, they relaunch this session with FM_UNLOCK=1."
  if gh_write; then :
  elif api_write; then
    why='gh api with a write'
  # git groups short options, so -fu forces and -ud deletes, and it accepts any unambiguous abbreviation of a long
  # option: --del is --delete, --mirr is --mirror, --force-w is --force-with-lease.
  elif hit "${b}git${o}[[:space:]]+push([[:space:]].*)?[[:space:]](--force(-[wi][a-z-]*)?|--m[a-z]*|--de[a-z]*|--pru[a-z]*|-[[:alnum:]]*[fd][[:alnum:]]*|\+[^[:space:]]+|:[^[:space:]]+)([[:space:]=]|$)"; then
    why='a git push that rewrites or deletes remote history'
  elif hit "${b}git${o}[[:space:]]+push([[:space:]].*)?[[:space:]](--al[a-z]*|--b[a-z]*|[^[:space:]]*\*[^[:space:]]*)([[:space:]]|$)"; then
    why='a git push of every branch (--all, --branches or a glob)'
  # A pushed tag publishes a version, and many release and deploy workflows run on one.
  # Known gap: a tag pushed by its bare name (git push origin v1.2) looks like a branch to the guard.
  elif hit "${b}git${o}[[:space:]]+push([[:space:]].*)?[[:space:]](--ta[a-z]*|--fol[a-z-]*|[^[:space:]]*refs/tags/[^[:space:]]*|tag[[:space:]]+[^-[:space:]][^[:space:]]*)([[:space:]=]|$)"; then
    why='a git push of tags (--tags, --follow-tags, refs/tags/ or tag <name>), which can start a release'
  # Known gap: a push that doesn't name main (bare, HEAD) isn't caught from a checkout of main; branch protection is.
  elif hit "${b}git${o}[[:space:]]+push([[:space:]].*)?[[:space:]]([^[:space:]]*:)?(refs/heads/)?(main|master)([[:space:]]|$)"; then
    why='a git push to main or master'
  elif hit "${b}git${o}[[:space:]]+worktree[[:space:]]+remove([[:space:]].*)?[[:space:]](--force|-f+)([[:space:]]|$)"; then
    why='git worktree remove --force'
  elif [ "$kind" != coordinator ] && hit "${b}git${o}[[:space:]]+worktree[[:space:]]+remove([[:space:]]|$)"; then
    why='git worktree remove (the coordinator removes worktrees)'
  elif hit "${b}docker(-compose|${o}[[:space:]]+compose)${o}[[:space:]]+(down|rm)([[:space:]].*)?[[:space:]](-[[:alnum:]]*v[[:alnum:]]*|--volumes)([[:space:]=]|$)" \
    || hit "${b}docker${o}[[:space:]]+(container[[:space:]]+)?(rm|remove)([[:space:]].*)?[[:space:]](-[[:alnum:]]*v[[:alnum:]]*|--volumes)([[:space:]=]|$)" \
    || hit "${b}docker${o}[[:space:]]+(volume[[:space:]]+(rm|remove|prune)|system[[:space:]]+prune([[:space:]].*)?[[:space:]]--volumes)([[:space:]]|$)"; then
    why='docker removing volumes'
  # A session started from a session's shell is outside the launcher: claude -p gets none of its settings, and
  # founder-mode <role> opens a role with whatever the shell adds. Only the coordinator opens sessions. The launcher's
  # own subcommands open none. The launcher counts as a bare word or as bin/founder-mode, anywhere in the line; after
  # any other slash it is a folder of that name, as in git -C ~/founder-mode log.
  elif [ "$kind" != coordinator ] && hit "${b}claude([[:space:]].*)?[[:space:]](-p|--print)([[:space:]=]|$)"; then
    why='claude -p'
    end=" starts a session with none of the launcher's settings (no guard, no weekly cap, no tool denials) and every connector of the account. Ask the coordinator or a founder."
  elif [ "$kind" != coordinator ] && printf '%s' "$cmd" | grep -Eio -- "((^|[^[:alnum:]_./-])|bin/)founder-mode[[:space:]]+[^[:space:]]+" \
    | awk '$NF !~ /^(init|stalled|delegations|mail|db|summary|retire|find-conversation|conflicts|unsynced|publish)$/ { f = 1 } END { exit !f }'; then
    why='founder-mode <role>'
    end=" opens a role's session from this shell, where FM_UNLOCK=1 leaves the guard out and extra flags go straight to claude. Ask the coordinator or a founder."
  fi
  [ -n "$why" ]
}

readings=("$one" "$two")
# Only a substitution makes the flat readings differ from the other two.
[[ $raw == *'$('* || $raw == *'`'* ]] && readings+=("$(flat "$one")" "$(flat "$two")")
for r in "${readings[@]}"; do
  cmd=$(split "$r")
  check && break
done
[ -n "$why" ] || exit 0
echo "Blocked by the founder-mode guard: $why$end" >&2
exit 2
