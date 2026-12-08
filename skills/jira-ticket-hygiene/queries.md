# JQL for stand-up prep and board audits

Every query here is read-only. They're written for Jira Cloud; see `<EPIC>` below for Data Center and Server.

## Placeholders

- `<KEY>`: the project key.
- `<SP>`: the story points field. When you have only its ID, use `cf[<number>]` (e.g. `cf[12345]` for `customfield_12345`). When you have its name, quote it (`"Story Points"`).
- `<EPIC>`: the epic field. On Jira Cloud it's `parent`. On Jira Data Center or Server it's usually `"Epic Link"`. The settings record which.
- `<NO SPRINT>`: `(sprint is EMPTY OR (sprint not in openSprints() AND sprint not in futureSprints()))`. A plain `sprint is EMPTY` misses tickets whose only sprint has closed.
- `<NOT SUBTASK>`: `issuetype not in subTaskIssueTypes()`. Most teams set the required fields on the parent ticket, not on its sub-tasks, so these queries skip sub-tasks. Drop it if your team fills them in on sub-tasks too.
- `<MISSING>`: the missing-field condition, built from the settings' required fields, one clause per field, joined with OR. The default is `(<SP> is EMPTY OR <EPIC> is EMPTY OR fixVersion is EMPTY)`. The sprint is checked separately, with `<NO SPRINT>`.
  - Remove the clause for a field the team doesn't require.
  - For a field with exempt issue types, write its clause as `(fixVersion is EMPTY AND issuetype not in (<exempt types>))`.
  - For exempt labels, write `(fixVersion is EMPTY AND (labels is EMPTY OR labels not in (<exempt labels>)))`. On its own, `labels not in (...)` also drops every ticket with no labels at all.
- **Status names:** use the team's own names; `<Done>` stands for the team's done status. `statusCategory = "In Progress"` covers every in-progress status, In Review and QA included, so name the statuses when you mean one. `statusCategory = Done` includes Won't Do and similar, so write `status = "<Done>"` when you mean finished work.
- **Result limits:** command-line searches return a page, not everything: `gh search prs` returns 30 results unless you pass `--limit`, and `glab mr list` 30 per page unless you pass `--per-page`. Raise the limit, and say in the report if the results reached it.

## Thresholds

Take these from the settings. Without one, use the default and say so in the report.

| Threshold | Default |
|---|---|
| Stuck work: days with no status change | 5 |
| Review wait: days a pull request may wait for a first review | 2 |
| Release risk: days before a release date to flag unfinished tickets | 3 |
| Carry-over: sprints a ticket has been in | 3 |
| Done-ticket checks: how far back to look | 14 days |

## The last stand-up, dates and time zones

- **When was the last stand-up?** Take the stand-up days and time from the settings, and ask the user if it may have been skipped or moved. If the user's calendar is available and they allow it, read it there.
- **Quoted times are read in the Jira user's profile time zone,** which may differ from the team's. Check the profile's time zone, then write the window in it: `created >= "YYYY-MM-DD HH:mm"`.
- **Always give a time in history clauses** (`CHANGED ... AFTER`, `DURING`). With a date alone, a site may leave out the changes made during that day. Write `"YYYY-MM-DD 00:00"`.
- **Check the window** against a ticket created or changed just before or after its start.
- **Responses may return timestamps in yet another offset.** Convert them before showing or comparing them.
- **The window ends when you run the query.** Run it close to the stand-up, or re-run it then, so you don't miss tickets created in between.

## Engineer: stand-up prep

1. **What changed since the last stand-up:**
   - Status changes: `project = <KEY> AND assignee = currentUser() AND status CHANGED DURING ("<last stand-up>", now())`
   - Comments and other updates: `project = <KEY> AND assignee = currentUser() AND updated >= "<last stand-up>"`, then read each ticket's comments from that window.
   - Pull requests: `gh search prs --author @me --updated ">=<YYYY-MM-DD>"`.
   - Then say what comes next for each ticket in progress.
2. **Pull requests waiting:**
   - The user's own: `gh search prs --author @me --state open --limit 100`, then `gh pr view <number> --repo <org/repo> --json reviewDecision,reviews,isDraft` for each. On GitLab: `glab mr list --author=<username>`.
   - Flag approved pull requests that aren't merged, and ones with no review after the review-wait threshold. Skip drafts.
   - Reviews the user owes: `gh search prs --review-requested @me --state open`. On GitLab: `glab mr list --reviewer=@me`.
3. **Open blockers:**
   - `project = <KEY> AND assignee = currentUser() AND statusCategory != Done AND issueLinkType = "is blocked by"`
   - Link type names vary by site, so check them first.
   - Drop links whose blocking ticket is already Done.
   - If the site has a Flagged field, also check `Flagged is not EMPTY`.
4. **Missing a required field.** Two groups, which don't overlap:
   - Planned or started, so fix these first:
     `project = <KEY> AND assignee = currentUser() AND statusCategory != Done AND issuetype != Epic AND <NOT SUBTASK> AND (statusCategory = "In Progress" OR sprint in openSprints() OR sprint in futureSprints()) AND (<MISSING> OR <NO SPRINT>)`
   - Not yet planned (To Do, in no open or future sprint). Each one needs every field before work starts:
     `project = <KEY> AND assignee = currentUser() AND statusCategory = "To Do" AND <NO SPRINT> AND issuetype != Epic AND <NOT SUBTASK>`
5. **Tickets created since the last stand-up:** `project = <KEY> AND created >= "<last stand-up>"`
6. **Tickets that may miss their release:**
   - With a fix version: `project = <KEY> AND assignee = currentUser() AND statusCategory != Done AND fixVersion in unreleasedVersions() AND issuetype != Epic AND <NOT SUBTASK>`. For each, take the nearest release date among its fix versions. Flag it if that date is past, or within the release-risk threshold, and the work isn't yet in review.
   - Already missed: `project = <KEY> AND assignee = currentUser() AND statusCategory != Done AND fixVersion in releasedVersions() AND issuetype != Epic AND <NOT SUBTASK>`. The version shipped without it; propose moving it to the next one.
   - With no fix version: `project = <KEY> AND assignee = currentUser() AND statusCategory != Done AND fixVersion is EMPTY AND sprint in openSprints() AND issuetype != Epic AND <NOT SUBTASK>`. Use the sprint's end date instead, and say so.

## Project manager: board audit

Scope the audit before running it. By default, cover the active sprint and any work already started, not the whole backlog: the required-fields rule applies before work starts. Ask before auditing the whole project. Report counts first, then lists grouped by assignee.

- **Missing a required field, in the active sprint or already started** (epics need only an assignee by default):
  `project = <KEY> AND statusCategory != Done AND <NOT SUBTASK> AND (sprint in openSprints() OR statusCategory = "In Progress") AND (assignee is EMPTY OR (issuetype != Epic AND (<MISSING> OR <NO SPRINT>)))`
- **Of those, work started without a sprint**, worth its own line in the report: `project = <KEY> AND statusCategory = "In Progress" AND <NO SPRINT> AND issuetype != Epic AND <NOT SUBTASK>`
- **Since the last stand-up:**
  - created: `project = <KEY> AND created >= "<last stand-up>"`
  - status changes: `project = <KEY> AND status CHANGED DURING ("<last stand-up>", now())`
- **Open blockers:** the engineer's blockers query without the assignee clause, plus Flagged.
- **Stuck work:**
  - `project = <KEY> AND statusCategory = "In Progress" AND issuetype != Epic AND <NOT SUBTASK> AND NOT status CHANGED AFTER -<N>d`, where `<N>` is the stuck-work threshold. It's a status change that counts here: an update alone can be a sprint rollover or a rank change.
  - Then split the list. A ticket in review whose pull requests are all merged is waiting for a release, not stuck: list those separately.
- **Tickets that may miss their release, or already have:** the engineer's three release-risk queries, without the assignee clause.
- **Done without a fix version:**
  - `project = <KEY> AND status = "<Done>" AND status CHANGED TO "<Done>" AFTER "<start> 00:00" AND fixVersion is EMPTY AND issuetype != Epic AND <NOT SUBTASK>`, plus any exemptions from `<MISSING>`.
  - `<start>` is the later of two dates: the look-back threshold, and the date the settings say fix versions were required from. Work finished before then had no version to take.
- **Done but not in production:**
  - `project = <KEY> AND status = "<Done>" AND status CHANGED TO "<Done>" AFTER -<D>d AND issuetype != Epic AND <NOT SUBTASK>`, where `<D>` is the look-back threshold for Done tickets.
  - Check each ticket's pull requests against the production source. One that isn't serving, or that was reverted, needs a look: ask its owner. Don't reopen it yourself.
- **Pull requests waiting, board-wide:**
  - `gh search prs --owner <org> --state open --draft=false --limit 200`, then each one's review state. `--review approved` lists the approved ones.
  - On GitLab: `glab mr list --per-page 100`, in each project the team works in.
  - Flag approved pull requests that aren't merged, and ones with no review after the review-wait threshold.
- **Versions due soon:**
  - List the project's unreleased versions with their release dates.
  - For each one due within the release-risk threshold, count its tickets: `project = <KEY> AND fixVersion = "<version>"`.
  - Flag a version with open tickets: `... AND statusCategory != Done`.
  - Flag a version due soon that has no tickets at all, and an unreleased version whose release date has passed.
- **Carried over:** for `project = <KEY> AND sprint in openSprints() AND statusCategory != Done AND <NOT SUBTASK>`, read the Sprint field, which lists every sprint a ticket has been in. Flag tickets that have been in at least the carry-over threshold of sprints.
- **Statuses that don't match the evidence.** Skip epics here, and check them separately: an epic whose children are all Done may be ready to close, and a Done epic with open children needs a look.
  - **Matching pull requests to tickets:**
    - Use the ticket key in the title or branch name, across every repository the team works in. Search the whole organisation (`gh search prs`) if the settings don't list them all.
    - Where the team's convention puts the key in a set place (say a trailing `(KEY-123)`), a title that lists several keys there belongs to each of them.
    - A key elsewhere in the title, or only in the body, is usually a cross-reference. Ask when it's unclear.
  - In Review with every pull request merged **and serving in production**: a candidate for Done, if the acceptance criteria are met. Merged but not yet released is correctly In Review.
  - In Progress with every pull request merged: ask whether scope remains; if not, it belongs in In Review or Done.
  - In Review with only a draft pull request: belongs in In Progress.
  - In Progress with an open, non-draft pull request: belongs in In Review.
  - To Do with any pull request, open or merged: work has started.
  - In Progress or In Review with no pull request found: may be non-code work, so ask.
  - **Before calling anything Done:** use the settings' production source for that repository, or for that kind of change (infrastructure code, say, can reach production another way). Check cherry-picked release branches as the skill describes. If the settings have no source for it, ask; don't infer it from merges.
