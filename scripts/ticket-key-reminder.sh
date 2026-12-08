#!/usr/bin/env bash
# UserPromptSubmit hook. When the user's prompt names a Jira ticket key
# (ABC-123), remind the agent to use the jira-ticket-hygiene skill if the turn
# works on or updates that ticket. Prints nothing when no key is found.
# Always exits 0 so it never blocks a prompt.
# Set JIRA_PROJECT_KEYS="ABC,OPS" to match only your projects' keys (see
# jira-keys.sh).

command -v jq >/dev/null 2>&1 || exit 0
# shellcheck source-path=SCRIPTDIR source=jira-keys.sh
. "$(dirname "${BASH_SOURCE[0]}")/jira-keys.sh" 2>/dev/null || exit 0

input=$(cat)
prompt=$(printf '%s' "$input" | jq -r '.prompt // empty' 2>/dev/null) || exit 0
[ -z "$prompt" ] && exit 0

keys=$(extract_keys "$prompt")
[ -z "$keys" ] && exit 0

msg="The prompt names Jira ticket(s) $keys. If this turn creates, updates or works on any of them, or opens or merges a pull request for them, use the jira-ticket-hygiene skill before acting. For a read-only question about them, no ticket update is needed."

jq -n --arg ctx "$msg" '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: $ctx}}'
exit 0
