# Jira team settings

Copy this file into a repository your team shares (for example `docs/jira-team.md`), and point your agent instructions (`AGENTS.md`, `CLAUDE.md`) at it. A project-root `jira-team.md` also works. Fill in what applies and delete the rest. Read each value from Jira; don't guess.

**Last checked:** YYYY-MM-DD

## Project

- Jira site: `https://<your-site>.atlassian.net`
- Jira Cloud, or Data Center / Server: `<…>`
- Project key: `<KEY>`
- Board: `<board name>`, id `<board id>`
- Team time zone, for comment dates and stand-up windows: `<e.g. UTC, Europe/London>`

## Rules that override the skill

List any of your team's rules that differ from the skill's defaults. For example: "Confirm with the user before any Jira write."

## Required fields before work starts

Keep the defaults or edit the list:
- Assignee
- Story points
- Epic
- Sprint
- Fix version

Exemptions, per field, by issue type or label (e.g. "fix version: not needed for issue type Task with label `ops`"): `<…>`

Epics: by default they need only an assignee. Change this if your team sizes epics or puts them in sprints: `<…>`

Fix versions required from: `<YYYY-MM-DD>`. Work finished before this date had no version to take, so audits skip it.

## Thresholds

Leave a line out to use the skill's default (in brackets).

- Stuck work, in days with no status change: `<…>` (5)
- Review wait, in days a pull request may wait for a first review: `<…>` (2)
- Release risk, in days before a release date to flag unfinished tickets: `<…>` (3)
- Carry-over, in sprints a ticket has been in: `<…>` (3)
- Done-ticket checks (Done without a fix version, Done but not in production), how far back an audit looks: `<…>` (14 days)

## Field IDs

Find these with your Jira tool's "fields for an issue type" call, or in Jira's field settings.

| Field | ID | In JQL | How to set it |
|---|---|---|---|
| Story points | `customfield_<n>` | `cf[<n>]` or `"<field name>"` | Number |
| Sprint | `customfield_<n>` | `sprint` | Sprint id; some tools take the sprint name when creating a ticket |
| Fix version | `fixVersions` | `fixVersion` | A list of version names; the whole list is replaced on each write |
| Epic | Cloud: `parent`. Data Center / Server: usually `customfield_<n>` ("Epic Link") | `parent` or `"Epic Link"` | The epic's key |
| Reviewer | `<field id, or "none">` | | If none, set the reviewer on the pull request and note them in the description |

## Statuses

Transition IDs depend on the status a ticket is in, so the skill reads them from Jira each time; don't list them here.

| Status | Meaning on this team |
|---|---|
| To Do | |
| In Progress | |
| In Review | |
| QA | Entry rule, e.g. "merged and deployed to staging" |
| Done | |
| Won't Do | |

**Definition of Done:** `<e.g. serving in production and acceptance criteria met>`

## Ticket descriptions and comments

- Description template: `<e.g. a "Date · Reviewer" line, then Problem, Change, Acceptance criteria, Tests>`
- People in comments: `<by name, or by role ("the release owner")>`

## Story points

- Scale: `<e.g. 1, 2, 3, 5, 8>`
- Calibration, with one finished ticket per size:

| Points | Typical work | Example ticket |
|---|---|---|
| 1 | | |
| 2 | | |
| 3 | | |
| 5 | | |
| 8 | | |

## Sprints and releases

- Sprint length: `<e.g. two weeks>`
- How to find the active sprint: `project = <KEY> AND sprint in openSprints()`, then read the Sprint field
- Version naming: `<e.g. 1.<minor>.<patch>>`, written in Jira as `<exact pattern>`
- Release cadence: `<e.g. one release at the end of each sprint>`
- Hotfix rule: `<e.g. a new version, named and created by the release owner>`

## Stand-up

- Name, days, time and time zone: `<e.g. Daily stand-up, Monday to Friday, 09:30 team time>`
- What's reviewed: `<e.g. tickets created since the last stand-up and their priority, sprint and fix version; missing fields; blockers; release changes>`. Leave it blank if new tickets aren't reviewed at stand-up.

## Code and releases

- Where to search for pull requests: `<the whole <org> organisation, or a list of repos>`
- Ticket key convention: `<e.g. PR titles end with (KEY-123); several keys go there comma-separated>`

One row per repository, service or kind of change that reaches production its own way. Infrastructure code in a service's repository, for example, often deploys separately: give it its own row. An audit calls nothing Done without its production source.

| Repository, path or kind of change | PRs target | Default branch | How it reaches production | What's serving, and where to read it | Release branches cherry-picked? |
|---|---|---|---|---|---|
| `<org/repo>` | `<e.g. main>` | `<e.g. main>` | `<e.g. tag, then a deploy workflow>` | `<e.g. the last successful deploy run's commit>` | `<yes/no>` |
| `<org/repo>: <infra path>` | | | `<e.g. a plan reviewed, then applied by the platform team>` | `<e.g. the last apply run>` | |

## People, by role

- Release owner, who creates and names versions: `<role>`
- Production approver, who approves releases and hotfixes: `<role>`
- Sprint owner, who decides what goes into a sprint: `<role>`
- Reviewers, proposed when creating a ticket: `<role(s)>`
- Product decisions: `<role>`
