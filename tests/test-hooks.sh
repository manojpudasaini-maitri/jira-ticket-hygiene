#!/usr/bin/env bash
# Tests for the hook scripts. Needs bash, jq, grep, awk.
# Run: bash tests/test-hooks.sh
# Prints one line per case and exits non-zero if any case fails.
# shellcheck disable=SC2016 # test commands are literal strings, never expanded

cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
# Cases set their own allowlist; ignore the one in your environment.
unset JIRA_PROJECT_KEYS
pass=0 fail=0

# pr CASE COMMAND EXPECT [ENV]: EXPECT is "silent" or text the reminder must contain.
pr() {
  local out ctx
  out=$(jq -n --arg c "$2" '{tool_input:{command:$c}}' | env ${4:+"$4"} bash scripts/pr-reminder.sh)
  ctx=$(printf '%s' "$out" | jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null)
  check "$1" "$3" "$ctx"
}

# prompt CASE PROMPT EXPECT [ENV]: EXPECT is "silent" or the exact key list.
prompt() {
  local out ctx keys
  out=$(jq -n --arg p "$2" '{prompt:$p}' | env ${4:+"$4"} bash scripts/ticket-key-reminder.sh)
  ctx=$(printf '%s' "$out" | jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null)
  keys=$(printf '%s' "$ctx" | sed -n 's/^The prompt names Jira ticket(s) \([^.]*\)\..*/\1/p')
  if [ "$3" = silent ]; then check "$1" silent "$ctx"; else check "$1" "=$3" "=$keys"; fi
}

check() {
  local name=$1 want=$2 got=$3 ok=0
  if [ "$want" = silent ]; then [ -z "$got" ] && ok=1
  else case "$got" in *"$want"*) ok=1 ;; esac
  fi
  if [ $ok = 1 ]; then pass=$((pass + 1)); printf 'ok    %s\n' "$name"
  else fail=$((fail + 1)); printf 'FAIL  %s\n      want: %s\n      got:  %s\n' "$name" "$want" "${got:-(silent)}"
  fi
}

echo "== pr-reminder.sh"
pr "gh pr create"                  'gh pr create --title "Fix (ABC-123)" --body "Relates to ABC-99"' "A pull request was just opened"
pr "keys listed, title or branch"  'gh pr create --title "Fix (ABC-123)" --body "Relates to ABC-99"' "keys seen in the command: ABC-99,ABC-123"
pr "gh pr new (alias)"             'gh pr new -t "x"'                         "A pull request was just opened"
pr "gh draft --draft"              'gh pr create --draft -t "x"'              "A draft pull request was just opened"
pr "gh draft -d"                   'gh pr create -d -t "x"'                   "A draft pull request was just opened"
pr "gh --draft=false"              'gh pr create --draft=false -t "x"'        "A pull request was just opened"
pr "flag inside quoted title"      'gh pr create -t "add --draft support"'    "A pull request was just opened"
pr "glab -d is description"        'glab mr create -d "desc" -t "x"'          "A merge request was just opened"
pr "glab --draft"                  'glab mr create --draft -t "x"'            "A draft merge request was just opened"
pr "glab --wip"                    'glab mr create --wip -t "x"'              "A draft merge request was just opened"
pr "gh pr ready"                   'gh pr ready 3'                            "marked ready for review"
pr "gh pr ready --undo"            'gh pr ready 3 --undo'                     "turned back into a draft"
pr "glab mr update --ready"        'glab mr update 23 --ready'                "marked ready for review"
pr "glab mr update -r"             'glab mr update 23 -r'                     "marked ready for review"
pr "glab mr update --draft"        'glab mr update --draft'                   "turned back into a draft"
pr "glab mr update, other flags"   'glab mr update 23 --title "x"'            silent
pr "gh pr merge: may be queued"    'gh pr merge 3 --squash'                   "was just merged, or queued to merge"
pr "merged is not Done"            'gh pr merge 3 --squash'                   "merged is not Done"
pr "after cd &&"                   'cd repo && gh pr merge 3 --squash'        "was just merged"
pr "env prefix"                    'GH_TOKEN=abc gh pr merge 3'               "was just merged"
pr "if ...; then"                  'if gh pr merge 3; then echo ok; fi'       "was just merged"
pr "inside \$( )"                  'url=$(gh pr create -t "x (ABC-1)")'       "keys seen in the command: ABC-1"
pr "gh --auto: may be queued"      'gh pr merge 3 --auto --squash'            "or queued to merge"
pr "gh --disable-auto"             'gh pr merge 3 --disable-auto'             silent
pr "gh --admin merges directly"    'gh pr merge 3 --admin --squash'           "A pull request was just merged."
pr "glab merge, auto by default"   'glab mr merge 4'                          "or queued to merge"
pr "glab --auto-merge=false"       'glab mr merge 4 --auto-merge=false'       "A merge request was just merged."
pr "gh --web"                      'gh pr create --web'                       silent
pr "gh -w"                         'gh pr create -w'                          silent
pr "--help"                        'gh pr create --help'                      silent
pr "--dry-run"                     'gh pr create --dry-run -t "x"'            silent
pr "echo gh pr merge"              'echo gh pr merge 1'                       silent
pr "commit message text"           'git commit -m "note: gh pr create later"' silent
pr "quoted on its own line"        $'git commit -m "first line\ngh pr merge 1\n"' silent
pr "gh pr view / list"             'gh pr view 3 && gh pr list'               silent
pr "glab mr ready (no such cmd)"   'glab mr ready 3'                          silent
pr "heredoc body after create"     $'gh pr create -t "x (ABC-7)" --body "$(cat <<\'EOF\'\nUse --draft later; gh pr merge after review\nEOF\n)"' "A pull request was just opened"
pr "no key: generic wording"       'gh pr create -t "x"'                      "find its key in the pull request's title or branch name"
pr "allowlist, lower-case branch"  'gh pr create -H feat/abc-12-x -t "y"'     "keys seen in the command: ABC-12" "JIRA_PROJECT_KEYS=ABC"
pr "not a Bash payload"            ''                                         silent
pr "failed-command note"           'gh pr create -t "x"'                      "If the command failed, ignore this reminder."
pr "continuation: --draft"         $'gh pr create \\\n  --draft \\\n  --title "x"' "A draft pull request was just opened"
pr "continuation: --undo"          $'gh pr ready 12 \\\n  --undo'            "turned back into a draft"
pr "continuation: --web"           $'gh pr create \\\n  --web'               silent
pr "continuation: glab --ready"    $'glab mr update 23 \\\n  --ready'        "marked ready for review"
pr "heredoc into a file"           $'cat > release.sh <<\'EOF\'\ngh pr merge "$1" --squash\nEOF' silent
pr "heredoc <<- with tab"          $'cat > r.sh <<-EOF\ngh pr merge 1\n\tEOF\necho done' silent
pr "heredoc, then real call"       $'cat > notes.md <<\'EOF\'\nit doesn\'t matter\nEOF\ngh pr create --title \'Fix ABC-1\'' "keys seen in the command: ABC-1"
pr "odd quote in heredoc"          $'git commit -F - <<\'EOF\'\n27" monitors\nEOF\ngh pr create -t "x"' "A pull request was just opened"
pr "here-string is not heredoc"    'gh pr create -t "x" --body-file - <<< "body"' "A pull request was just opened"
pr "comment with apostrophe"       $'# don\'t forget the label\ngh pr create --title "x" --label \'bug\'' "A pull request was just opened"
pr "commented-out call"            $'# gh pr merge 3\necho hi'               silent
pr "second call counts"            'gh pr merge 5 --disable-auto; gh pr merge 6 --admin' "A pull request was just merged."
pr "env wrapper"                   'env GH_TOKEN=x gh pr merge 3 --admin'     "A pull request was just merged."
pr "brace group"                   '{ gh pr merge 3 --admin; }'               "A pull request was just merged."
pr "timeout wrapper"               'timeout 60 gh pr create -t "x"'           "A pull request was just opened"
pr "absolute path"                 '/opt/homebrew/bin/gh pr create -t "x"'    "A pull request was just opened"

echo "== ticket-key-reminder.sh"
prompt "one key"                       'fix ABC-123 now'                                  "ABC-123"
prompt "look-alikes ignored"           'GPT-4 X86-64 CWE-79 Q3-2026 IEEE-754 ORA-00942 SHA-256 UTF-8 ISO-8601 PR-12 PEP-8 FIPS-140 HTML-5 CSS-3' silent
prompt "underscores"                   'feat_ABC-12 and ABC-13_fix'                       "ABC-12,ABC-13"
prompt "comma list, sorted, unique"    'ABC-2,ABC-1 and ABC-1 again'                      "ABC-1,ABC-2"
prompt "lower case needs allowlist"    'see abc-5'                                        silent
prompt "allowlist allows PR-12"        'see PR-12'                                        "PR-12" "JIRA_PROJECT_KEYS=PR"
prompt "allowlist narrows"             'OPS-1 and abc-3'                                  "ABC-3" "JIRA_PROJECT_KEYS=ABC"
prompt "allowlist, two keys"           'OPS-1 and abc-3'                                  "ABC-3,OPS-1" "JIRA_PROJECT_KEYS=ABC,OPS"
prompt "VAL-7 not caught by V rule"    'VAL-7'                                            "VAL-7"
prompt "numeric order"                 'ABC-10 ABC-2 ABC-9'                               "ABC-2,ABC-9,ABC-10"
prompt "allowlist with spaces"         'OPS-1 and abc-3'                                  "ABC-3,OPS-1" "JIRA_PROJECT_KEYS=ABC OPS"
prompt "no key"                        'what is the status of the board?'                 silent

echo "== robustness"
out=$(printf 'not json' | bash scripts/pr-reminder.sh); rc=$?
check "bad JSON: silent, exit 0" "silent" "$out$( [ $rc = 0 ] || echo "rc=$rc")"
out=$(jq -n '{prompt:"ABC-1"}' | env PATH=/nonexistent /bin/bash scripts/ticket-key-reminder.sh); rc=$?
check "no jq: silent, exit 0" "silent" "$out$( [ $rc = 0 ] || echo "rc=$rc")"
for f in scripts/*.sh; do
  if bash -n "$f"; then check "syntax $f" "silent" ""; else check "syntax $f" "silent" "syntax error"; fi
done

echo "== $pass passed, $fail failed"
[ "$fail" = 0 ]
