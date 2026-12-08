# jira-ticket-hygiene

[![skills.sh](https://skills.sh/b/manojpudasaini-maitri/jira-ticket-hygiene)](https://skills.sh/manojpudasaini-maitri/jira-ticket-hygiene)

A skill that keeps Jira tickets accurate for engineers and project managers. It works with any agent that supports skills, and comes with optional reminder hooks for Claude Code.

What it does:
- **Status by evidence.** It sets a ticket's status from its pull requests and releases: In Progress, In Review, and Done only once released. On your own tickets it makes the move and tells you; on anyone else's it asks first.
- **Required fields.** It checks the assignee, story points, epic, sprint and fix version whenever it touches a ticket. It proposes values for empty ones and sets them once you agree.
- **Current descriptions.** When a later decision changes the plan, it proposes updating the description.
- **Releases and hotfixes.** It proposes the release each ticket will ship in, and moving those that will miss it. Creating versions stays with the release owner, and hotfixes need the production approver's word.
- **Stand-up prep and board audits.** It lists what changed since the last stand-up, missing fields, blockers, pull requests waiting, tickets at risk of missing a release, stuck work, and statuses that don't match the evidence.
- **A history on each ticket.** It comments at each major step with links and commit IDs, records blockers, and links related tickets.
- **Facts checked first.** It checks each fact at its source before writing it to a ticket, and labels what it couldn't check.

It's written for Jira Cloud. On Data Center or Server some field names differ, and the team settings record them.

## Install

Pick one of the two. Installing both gives you the skill twice.

### Skill only, for any agent

```bash
npx skills add manojpudasaini-maitri/jira-ticket-hygiene
```

### Claude Code plugin: the skill plus reminder hooks

In a terminal:

```bash
claude plugin install jira-ticket-hygiene --marketplace manojpudasaini-maitri/jira-ticket-hygiene
```

Or inside Claude Code: `/plugin marketplace add manojpudasaini-maitri/jira-ticket-hygiene`, then `/plugin install jira-ticket-hygiene@jira-ticket-hygiene`.

## Where it works

- **Claude Code in the terminal, the VS Code extension, and the Claude desktop app's local sessions:** the skill and the hooks. A plugin installed at user scope in one of them is available in the others. Tested in the terminal on Linux; the desktop app and VS Code follow Claude Code's documentation but aren't tested.
  - The terminal install command needs Claude Code 2.1.292 or later.
  - After installing, start a new session, or run `/reload-plugins` in one that's already open.
  - Plugins aren't available in the desktop app's WSL sessions. Cloud sessions don't get plugins installed on your computer; they need their own install.
- **The Claude desktop app's chat, and claude.ai:** the skill only. Chat skips plugin hooks, except in the unified Claude experience. Add the marketplace under Customize > Plugins, or upload the skill folder as a ZIP. Skills there need code execution turned on. Not tested.
- **Other agents:** the skill, installed with `npx skills add`.

Wherever it runs, the skill needs access to your Jira, and for pull request evidence, to your code host.

**When it's used.** The agent decides from the skill's description when a task calls for it, so it isn't guaranteed to run every time; the hooks remind it at the key moments. To run it yourself, type `/jira-ticket-hygiene:jira-ticket-hygiene` (plugin install) or `/jira-ticket-hygiene` (skill install).

## The hooks

They only remind the agent; they never change a ticket themselves.
- **After a pull request command the agent runs in its shell:** `gh pr create`, `gh pr ready`, `gh pr merge`, `glab mr create`, `glab mr merge`, and `glab mr update --ready` or `--draft`. The reminder says to update the linked ticket, with the status the evidence supports.
- **When your prompt names a ticket key** such as `ABC-123`: a reminder to use the skill if the turn works on that ticket.

How they decide:
- They watch shell commands only. A pull request opened another way (through a GitHub or GitLab MCP server, `gh api`, or a push option) gets no reminder.
- They read the command text, not its result, and the reminder tells the agent to ignore it if the command failed. The skill checks the pull request's real state before changing the ticket.
- A pull request opened from the current branch without naming the ticket gets a reminder to find the key in its title or branch.
- They count a `gh` or `glab` call only where a command starts, so `echo gh pr merge` doesn't count. They ignore quoted text, heredoc bodies and comment lines, so a command written into a file or a commit message doesn't count either. Lines continued with `\` are read as one.
- They skip `--help`, `--web` and `--dry-run`. A merge may only be queued (`gh pr merge --auto`, a merge queue, or `glab mr merge`, which turns on auto-merge by default while a pipeline runs), so the merge reminder says to check whether it merged first.

**Ticket keys.** By default the hooks match upper-case keys like `ABC-123`, and skip common look-alikes such as `SHA-256` or `UTF-8`. Set `JIRA_PROJECT_KEYS` to your project keys, separated by commas or spaces, to match only those, in any case, so `abc-123` in a branch name counts too. Set it in your shell before starting Claude Code, or in Claude Code's settings:

```json
{ "env": { "JIRA_PROJECT_KEYS": "ABC,OPS" } }
```

**Requirements:** `bash`, `jq`, `grep` and `awk`. On Windows, Claude Code runs hooks in Git Bash; without Git Bash it uses PowerShell, where these hooks won't work. Without `jq` the hooks do nothing. They're tested on Linux; macOS and Windows aren't tested yet.

**Turning them off:** disable the plugin with `claude plugin disable jira-ticket-hygiene@jira-ticket-hygiene`. Setting `"disableAllHooks": true` also works, but it turns off every hook you have, not just these.

## Set up

1. Copy `skills/jira-ticket-hygiene/team-settings-template.md` into a repository your team shares, for example `docs/jira-team.md`. Fill it in from your Jira project, and point your agent instructions (`AGENTS.md`, `CLAUDE.md`) at it.
2. Give your agent access to Jira, through an Atlassian MCP server, a Jira CLI or the REST API.
3. For pull request evidence, give it your code host's CLI (`gh` or `glab`).

Without a settings file, the skill reads what it can from Jira, asks you for the rest, and offers to save the answers.

## Files

- `skills/jira-ticket-hygiene/SKILL.md`: the skill.
- `skills/jira-ticket-hygiene/queries.md`: the JQL for stand-up prep and board audits.
- `skills/jira-ticket-hygiene/team-settings-template.md`: your team's settings.
- `.claude-plugin/`, `hooks/hooks.json`, `scripts/`: the Claude Code plugin and its hooks.
- `tests/test-hooks.sh`: tests for the hooks. Run `bash tests/test-hooks.sh`.

## License

MIT. See [LICENSE](LICENSE).
