#!/usr/bin/env bash
# Copyright 2026 RHerAle
# SPDX-License-Identifier: Apache-2.0
# Part of Founder Mode: https://github.com/RHerAle/FounderMode
# PostToolUse hook on SendMessage. A message costs output to write and then sits in the receiver's context, which
# every later request re-sends. The org chart caps messages between sessions; this hook logs the length of each one
# in state/message-length.tsv and, when a message runs over the cap, tells the sender on its next turn. It blocks
# nothing: the message has already gone. Advisors don't get it, since their votes travel by message.
# Arguments: FM_HOME, the role and the cap in characters, which the launcher writes into this hook's entry in
# --settings. Without them the hook does nothing. Claude reads the additionalContext it prints.
set -uo pipefail
[ $# -ge 3 ] || exit 0
home=$1 role=$2 cap=$3
[[ $cap =~ ^[1-9][0-9]*$ ]] || exit 0
in=$(cat)
n=$(jq -r '(.tool_input.message // "") | if type == "string" then length else (tostring | length) end' <<<"$in" 2>/dev/null) || exit 0
[[ $n =~ ^[0-9]+$ ]] && [ "$n" -gt 0 ] || exit 0
to=$(jq -j '.tool_input.to // "" | tostring | gsub("[\t\r\n]"; " ") | .[:60]' <<<"$in" 2>/dev/null)
mkdir -p "$home/state" 2>/dev/null
printf '%s\t%s\t%s\t%s\n' "$(date '+%F %H:%M')" "$role" "$to" "$n" >> "$home/state/message-length.tsv" 2>/dev/null
[ "$n" -le "$cap" ] && exit 0
c="That message had $n characters, and messages between sessions stop at $cap (org chart, Talking between sessions). Put longer material in a file and send its path."
jq -cn --arg c "$c" '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $c}}'
exit 0
