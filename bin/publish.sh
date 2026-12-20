#!/usr/bin/env bash
# Copyright 2026 RHerAle
# SPDX-License-Identifier: Apache-2.0
# Part of Founder Mode: https://github.com/RHerAle/FounderMode
# founder-mode publish triage <file> --answers 'id=y,id=n,...' [--reason "why a warning is a no"]
# founder-mode publish ok <file> "note"
# founder-mode publish review <file> ["public context"]
# The order for a text that will be published (a web page, a paper, an abstract, a post):
#   1. triage: answer every question of $FM_HOME/publish.tsv about this file. A yes sends it to the legal owner. So
#      does a pattern of a "legal" question that the text matches, whatever the answer. A "warn" pattern that matches
#      a no needs --reason, which the log keeps. A file with under 200 characters of readable text counts as not read
#      and goes to the legal owner. Exit 0 when it needs no legal review, 10 when it does, 2 on a usage error.
#   2. ok: when the triage asked for it, the legal owner approves that exact version. The approval is tied to the
#      file's sha256, so any later edit needs a new triage and, if that asks again, a new ok. Only the role named in
#      $FM_HOME/publish-approver (default: legal) may run it.
#   3. review: only once 1 and 2 are done, the file goes to the outside reviewer that $FM_HOME/external-review runs,
#      a program the founders write for a model from another company. Sending a text to an outside service can
#      already be the harm, which is why the legal owner comes first. The note goes too, so it must not match a
#      "legal" pattern, and neither file nor note may hold a confidential term of forbidden-terms.tsv. What comes back
#      is an unchecked claim: the author answers each point and the owners recompute every figure from its script.
# A row in the triage log for this version that said "legal" keeps it at "legal", even after a later triage says no.
# Logs: state/publish-triage.tsv and state/publish-ok.tsv. FM_ROLE names who runs it; like founder-mode db, this
# guards against accidents and stops no session set on getting past it. The launcher passes FM_HOME first.
set -euo pipefail
home=$1; shift
st=$home/state triage_log=$home/state/publish-triage.tsv ok_log=$home/state/publish-ok.tsv
questions=$home/publish.tsv
die() { echo "founder-mode publish: $1" >&2; exit "${2:-2}"; }
sha() { sha256sum -- "$1" | cut -d' ' -f1; }
clean() { printf '%s' "$1" | tr '\t\n\r' '   '; }
# The readable text of a file: plain text as it is, a PDF through pdftotext when it is installed, anything else empty.
text_of() {
  case "$(file -b --mime-type -- "$1" 2>/dev/null)" in
    application/pdf) command -v pdftotext >/dev/null && pdftotext -q -layout -- "$1" - 2>/dev/null || true ;;
    text/*|application/json|application/xml|image/svg+xml) cat -- "$1" ;;
    *) ;;
  esac
}
# The questions: id, effect (legal or warn), question, an extended regex matched ignoring case, or "-" for none.
rows() { grep -v '^#' "$questions" | awk -F'\t' 'NF >= 4'; }

order=${1:-}; [ $# -gt 0 ] && shift
case $order in triage|review) [ -f "$questions" ] || die "no $questions; copy templates/publish.tsv there and adapt it" ;; esac
case $order in
  triage)
    [ $# -ge 1 ] && [ -f "$1" ] || die "usage: founder-mode publish triage <file> --answers 'id=y,id=n,...' [--reason \"...\"]"
    f=$1; shift; answers= reason=
    while [ $# -gt 0 ]; do
      case $1 in
        --answers) answers=${2:-}; shift 2 || die "--answers needs a value" ;;
        --reason) reason=${2:-}; shift 2 || die "--reason needs a value" ;;
        *) die "unknown option $1" ;;
      esac
    done
    t=$(text_of "$f"); legal=() warn=()
    while IFS=$'\t' read -r id effect q pat; do
      a=$(printf ',%s,' "$answers" | grep -oE ",$id=[yn]," | head -n 1 | tr -d ,) || true
      [ -n "$a" ] || die "answer every question, y or n: $id ($q)"
      hit=
      [ "$pat" = - ] || hit=$(printf '%s' "$t" | grep -oiE -m 1 -- "$pat" | head -n 1) || true
      if [ "${a#*=}" = y ]; then legal+=("$id")
      elif [ -n "$hit" ] && [ "$effect" = legal ]; then legal+=("$id (the text says \"$hit\")")
      elif [ -n "$hit" ]; then warn+=("$id (\"$hit\")"); fi
    done < <(rows)
    n=$(printf '%s' "$t" | tr -d '[:space:]' | wc -c)
    [ "$n" -ge 200 ] || legal+=("not read ($n characters of text)")
    if [ ${#warn[@]} -gt 0 ] && [ ${#legal[@]} = 0 ] && [ -z "${reason// /}" ]; then
      die "the text matches: $(IFS=';'; echo "${warn[*]}"). If the answer is still no, run again with --reason \"why\"; otherwise answer y."
    fi
    decision=clear; [ ${#legal[@]} = 0 ] || decision=legal
    mkdir -p "$st"
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(date '+%F %H:%M')" "${FM_ROLE:--}" "$(realpath -- "$f")" "$(sha "$f")" "$decision" \
      "$(clean "$(IFS=';'; echo "${legal[*]:-}")")" "$(clean "$(IFS=';'; echo "${warn[*]:-}")")" "$(clean "$reason")" >> "$triage_log"
    if [ "$decision" = legal ]; then
      echo "Needs the legal owner first: $(IFS=';'; echo "${legal[*]}"). The outside review waits for founder-mode publish ok on this version."
      exit 10
    fi
    echo "No legal review needed. Next: founder-mode publish review $f"
    ;;
  ok)
    [ $# -ge 2 ] && [ -f "$1" ] && [ -n "${2// /}" ] || die 'usage: founder-mode publish ok <file> "note"'
    approver=legal; [ -f "$home/publish-approver" ] && approver=$(tr -d '[:space:]' < "$home/publish-approver")
    [ "${FM_ROLE:-}" = "$approver" ] || die "only the $approver session approves a version for publishing"
    mkdir -p "$st"
    printf '%s\t%s\t%s\t%s\n' "$(date '+%F %H:%M')" "$(sha "$1")" "$(realpath -- "$1")" "$(clean "$2")" >> "$ok_log"
    echo "approved: $(sha "$1" | cut -c1-12) $1"
    ;;
  review)
    [ $# -ge 1 ] && [ -f "$1" ] || die 'usage: founder-mode publish review <file> ["public context"]'
    f=$1 note=${2:-} h=$(sha "$1")
    d=$(awk -F'\t' -v h="$h" '$4 == h { d = (d == "legal" ? d : $5) } END { print d }' "$triage_log" 2>/dev/null || true)
    case $d in
      clear) ;;
      legal) awk -F'\t' -v h="$h" '$2 == h { ok = 1 } END { exit !ok }' "$ok_log" 2>/dev/null \
               || die "the triage sent this version to the legal owner, who hasn't approved it (founder-mode publish ok). Nothing went out." 4 ;;
      *) die "this version has no triage. Run founder-mode publish triage first. Nothing went out." 4 ;;
    esac
    terms=$(awk -F'\t' '$1 == "confidential" && $2 != "" { print $2 }' "$home/forbidden-terms.tsv" 2>/dev/null || true)
    if [ -n "$terms" ]; then
      { text_of "$f"; printf '\n%s\n' "$note"; } | grep -qiwF -f <(printf '%s\n' "$terms") \
        && die "the file or the note holds a confidential term of forbidden-terms.tsv. Nothing went out." 4
    fi
    while IFS=$'\t' read -r id effect _ pat; do
      [ "$effect" = legal ] && [ "$pat" != - ] && printf '%s' "$note" | grep -qiE -- "$pat" \
        && die "the note touches $id, and the note skips the triage. Take it out of the note. Nothing went out." 4
    done < <(rows)
    rv=$home/external-review
    [ -x "$rv" ] || die "no outside reviewer: write $rv, an executable that takes a prompt file and the document and prints the review (see templates/external-review.example)" 5
    out=$home/work/${FM_ROLE:-shared}/review; mkdir -p "$out"
    dest=$out/$(basename -- "$f" | tr -c 'A-Za-z0-9._\n-' '_')-$(date +%Y%m%d-%H%M).md
    prompt=$(mktemp); trap 'rm -f "$prompt"' EXIT
    cat > "$prompt" <<'EOF'
You are a hostile outside reviewer. The attached document is about to be published. Review it as a demanding expert in its field would, without softening or praise.
For each quantitative, technical or product claim, say: (1) against which baseline or comparison it holds, and which one is missing; (2) the likely sample or selection biases; (3) the uncertainty or statistics that are missing; (4) whether it is trivial or already known (cite work only when you are sure; otherwise say so); (5) what it promises beyond what it shows, or what the text gives no way to check.
Then give a verdict (publishable, major changes, not publishable), the three weakest points and the sentences you would cut. 900 words at most.
EOF
    [ -z "$note" ] || printf '\nContext: %s\n' "$note" >> "$prompt"
    { printf '# Outside review: %s\n\nsha256 of the text: %s. Date: %s. Unchecked: verify each point before you act on it.\n\n' \
        "$f" "${h:0:12}" "$(date '+%F %H:%M')"
      "$rv" "$prompt" "$f"; } > "$dest" || die "the outside reviewer failed; its partial output is in $dest" 1
    echo "$dest"
    ;;
  *) die "usage: founder-mode publish triage|ok|review <file> ..." ;;
esac
