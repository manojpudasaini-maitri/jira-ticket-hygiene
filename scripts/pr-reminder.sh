#!/usr/bin/env bash
# PostToolUse hook (Bash tool). After a pull or merge request is opened, marked
# ready, turned back into a draft or merged, remind the agent to update the
# linked Jira ticket with the jira-ticket-hygiene skill. Handles:
#   gh pr create|new|ready|merge
#   glab mr create|new|merge, and glab mr update with --ready, --draft or --wip
#
# How it reads the command:
# - Only a gh/glab call at a command position counts: the start of a line, or
#   after ; & | ( { or a backtick, a keyword such as if/then/do, a wrapper such
#   as env/time/timeout, or VAR=value prefixes. So `echo gh pr merge` doesn't.
# - Quoted text, heredoc bodies and comment lines are ignored, so a command
#   written into a file or a commit message doesn't count, and neither does a
#   flag inside a quoted title. Lines ending in a backslash are joined.
# - Skipped: --help, --web, --dry-run, and gh's --disable-auto.
# - A merge may only be queued (gh --auto, a merge queue, or glab's auto-merge,
#   which is on by default while a pipeline runs), so the reminder says to
#   check whether it merged.
# It sees only the command text, not whether it succeeded, and a pull request
# made from the current branch without naming it gets the generic "find the
# key" wording. Prints nothing otherwise. Always exits 0 so it never blocks.

command -v jq >/dev/null 2>&1 || exit 0
# shellcheck source-path=SCRIPTDIR source=jira-keys.sh
. "$(dirname "${BASH_SOURCE[0]}")/jira-keys.sh" 2>/dev/null || exit 0

input=$(cat)
cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null) || exit 0
[ -z "$cmd" ] && exit 0

# The command as the shell would run it, minus what can't be a command: heredoc
# bodies, comment lines and quoted strings (emptied). Continuation lines are
# joined. Keys are still read from $cmd, titles and bodies included.
bare=$(printf '%s\n' "$cmd" | awk -v q="'" '
  BEGIN { hdre = "(^|[^<])<<-?[ \t]*[\"" q "]?[A-Za-z_][A-Za-z0-9_]*[\"" q "]?" }
  hd != "" { t = $0; if (hdtabs) sub(/^\t+/, "", t); if (t == hd) hd = ""; next }
  /^[ \t]*#/ { next }
  {
    s = s $0 "\n"
    if (match($0, hdre)) {
      tok = substr($0, RSTART, RLENGTH); sub(/^[^<]?<</, "", tok)
      hdtabs = (tok ~ /^-/); sub(/^-?[ \t]*/, "", tok); gsub("[\"" q "]", "", tok); hd = tok
    }
  }
  END {
    gsub(/\\\n/, " ", s)
    gsub(/"([^"\\]|\\.)*"/, "\"\"", s)
    gsub(q "[^" q "]*" q, q q, s)
    printf "%s", s
  }')

# Every gh/glab call of interest at a command position, with its arguments.
# shellcheck disable=SC2016 # a literal regex: the $ and backticks are meant
calls=$(printf '%s\n' "$bare" \
  | grep -oE '(^|[;&|({`])[[:space:]]*((if|then|else|elif|do|while|until|time|command|exec|env|nohup|!)[[:space:]]+|timeout[[:space:]]+[0-9.]+[smhd]?[[:space:]]+|[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*([^[:space:];&|()`]*/)?(gh[[:space:]]+pr[[:space:]]+(create|new|ready|merge)|glab[[:space:]]+mr[[:space:]]+(create|new|merge|update))([[:space:]][^;&|)`]*)?')
[ -z "$calls" ] && exit 0

draft_status="a draft: In Progress"
review_status="open for review: In Review"
merged_status="merged is not Done: Done only once the team's definition of Done is met (by default, serving in production)"

# classify CALL: set what, status and noun for the first call that changes a
# pull or merge request; return 1 for one that doesn't.
classify() {
  call=$1
  # flag_on 'A|B': one of the flags is given, bare or =true.
  # flag_off 'A': the flag is given as =false.
  flag_on()  { printf '%s' "$call" | grep -qE "(^|[[:space:]])($1)(=true)?([[:space:]]|$)"; }
  flag_off() { printf '%s' "$call" | grep -qE "(^|[[:space:]])($1)=false([[:space:]]|$)"; }

  local head tool verb
  head=$(printf '%s' "$call" | grep -oE '(gh[[:space:]]+pr|glab[[:space:]]+mr)[[:space:]]+[a-z]+' | head -n1)
  tool=$(printf '%s' "$head" | awk '{print $1}')
  verb=$(printf '%s' "$head" | awk '{print $3}')

  flag_on '-h|--help|--web|--dry-run' && return 1
  [ "$tool" = gh ] && flag_on '-w' && return 1
  if [ "$tool" = gh ]; then noun="pull request"; else noun="merge request"; fi
  local queued="A $noun was just merged, or queued to merge (auto-merge or a merge queue). Check its state first; if it hasn't merged yet, no ticket update is needed until it does"

  case "$tool:$verb" in
    gh:create|gh:new)
      if flag_on '-d|--draft'; then
        what="A draft $noun was just opened"; status=$draft_status
      else
        what="A $noun was just opened"; status=$review_status
      fi ;;
    glab:create|glab:new)
      # On glab, -d is --description, not --draft.
      if flag_on '--draft|--wip'; then
        what="A draft $noun was just opened"; status=$draft_status
      else
        what="A $noun was just opened"; status=$review_status
      fi ;;
    gh:ready)
      if flag_on '--undo'; then
        what="A $noun was just turned back into a draft"; status=$draft_status
      else
        what="A $noun was just marked ready for review"; status=$review_status
      fi ;;
    glab:update)
      if flag_on '-r|--ready'; then
        what="A $noun was just marked ready for review"; status=$review_status
      elif flag_on '--draft|--wip'; then
        what="A $noun was just turned back into a draft"; status=$draft_status
      else
        return 1
      fi ;;
    gh:merge)
      flag_on '--disable-auto' && return 1
      if flag_on '--admin'; then what="A $noun was just merged"; else what=$queued; fi
      status=$merged_status ;;
    glab:merge)
      if flag_off '--auto-merge'; then what="A $noun was just merged"; else what=$queued; fi
      status=$merged_status ;;
    *) return 1 ;;
  esac
  return 0
}

found=
while IFS= read -r c; do
  [ -z "$c" ] && continue
  if classify "$c"; then found=1; break; fi
done <<EOF
$calls
EOF
[ -z "$found" ] && exit 0

keys=$(extract_keys "$cmd")
if [ -n "$keys" ]; then
  which="the linked Jira ticket. Ticket keys seen in the command: $keys. Confirm which one the $noun belongs to by its title or branch (a key only in the body is usually a cross-reference)"
else
  which="the linked Jira ticket (find its key in the $noun's title or branch name)"
fi

msg="$what. Use the jira-ticket-hygiene skill to update $which. Set the status by evidence ($status), add a progress comment with the $noun link, commit IDs and the next step, and add issue links where relevant. Check each fact at its source before writing, follow the skill's rules on what to ask first, and report what you changed. If the command failed, ignore this reminder."

jq -n --arg ctx "$msg" '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $ctx}}'
exit 0
