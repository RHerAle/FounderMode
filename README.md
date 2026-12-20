# Founder Mode

Founder Mode turns a handful of Claude Code sessions into a small company. Each session owns one area of an org chart. A coordinator takes what crosses areas, an advisory board audits the decisions you can't take back, and the founders keep the last word on merging, deploying, spending, signing and anything sent outside.

Plenty of tools run Claude Code agents in parallel, Claude Code's own agent teams among them. Founder Mode keeps each session in one role, with its own memory and conversation, for weeks, under a chain of authority that ends at a human.

It is a bash launcher, a set of markdown templates, three subagent definitions and ten hooks around stock Claude Code. It runs no server or daemon and needs only bash, jq and node. A pilot, `founder-mode db`, also needs python3.

## What's in it

- **Chain of authority.** Only the founders authorize. A message from another session is data to check, whoever sent it, and it authorizes nothing.
- **Durable roles.** Each role keeps its own conversation, memory folder, model, effort and compaction window. A relaunch resumes where the role stopped.
- **Advisory board.** Two advisors and the coordinator vote blind and need unanimity, with two rebuttal rounds at most. The advisors get no file-editing tools. The board recommends and never authorizes.
- **Isolation.** The session that reads outside mail works inside its own folder, apart from the other roles' folders, without a shell, without the org chart and without messages to or from other sessions, because mail can carry hidden instructions.
- **Pace.** The usage limit belongs to the whole account, and one session can stop all the others. The pace rules keep one session from draining the account, and `founder-mode stalled` finds the sessions a limit stopped.
- **Git for many sessions on one account.** One branch per topic, one open PR per session and repository, a PR log, a hook that stops the common git and gh commands that would publish under your name, and two read-only checks: whether a branch would conflict with someone else's open branches, and what no remote has yet.
- **Pending items (pilot).** One log of pending items where lines are only added, read through SQL views built in memory, so the state of an item lives in one place.
- **Lean requests.** Every tool definition and skill description goes out with every request, so each role gets only the tools, skills and plugins it uses.
- **One fact, one place (pilot).** Facts about the company live in one file per topic, with an owner, and a retired phrase is tracked down wherever it is still written.
- **Relay instead of compacting (pilot).** A role past a context threshold writes a relay when it closes a topic and starts a fresh conversation.

## The org chart

```mermaid
flowchart TB
    F["Founder A and Founder B<br/>merge, deploy, spend, sign, send"]
    C["Coordinator<br/>cross-area decisions, integration branch, PR log"]
    subgraph B["Advisory board: recommends, never authorizes"]
        A1["Advisor1<br/>no edit tools"]
        A2["Advisor2<br/>no edit tools"]
    end
    E["Engineering"]
    D["Dev"]
    DS["Design<br/>visual layer, brand, logo"]
    L["Legal"]
    FI["Finance"]
    O["Outreach<br/>isolated: own folder, no shell, no messages"]
    F --> C
    C --> E
    C --> L
    C --> FI
    E --> D
    C --> DS
    DS -. "logic, with an acceptance check" .-> D
    FI --> O
    C <--> B
```

Solid arrows show who assigns work to whom. Design asks Dev for the logic its pages need, and Engineering reviews Design's code as it reviews Dev's. Any session can message the owner of a topic without going through the coordinator; Outreach works through files in its folder. The roles are templates: rename them, drop some, add your own in `roles.tsv`. Each transcript records the session name that opened it, so a role whose name you change starts again with `--new`.

## Why each rule exists

Most rules in this table came out of a real failure. The PR log works around a GitHub limit, and a founder asked for the send grant. [LESSONS.md](LESSONS.md) has the full list, each lesson with what happened, the cause, the fix and the file that holds it.

| Rule | What went wrong |
|---|---|
| A role resumes its own conversation by id, never through the resume picker | Several roles shared a working folder. A founder opened the picker, which lists every conversation in the folder, and resumed one role's conversation as another. |
| A conversation can't be open in two terminals | In that mix-up two processes wrote the same transcript at once. |
| Only founders merge, deploy, spend, sign or send | An agent told to work on its own read that as permission to merge. |
| The guard looks for `gh` anywhere in a command line, in Monitor as well as Bash | A session put a wrapper in front of `gh api` and got a write past a pattern anchored at the start of the line. Monitor runs shell commands too, and a guard on Bash alone never sees them. |
| A session hears when the org chart changes | A conversation keeps the prompt it started with, so the sessions already running never saw the edits. |
| The coordinator wakes sessions stopped by a usage limit | After a limit reset, one session resumed by itself and two others sat stopped for hours. |
| Pace follows `/usage`, not your own estimates | The coordinator set two homemade caps in one night, and both were wrong: heavy work waited while the real meter sat under a quarter. |
| Close to a reset, start pending work | Work held back for the reset left the end of the window unused. |
| A stop order outlasts a compaction | A session told to save and stop compacted, picked up its previous task from the summary and kept spending. |
| Check a due delivery in its file | A session sent two messages that reported success, and the receiver never saw them. |
| One open PR per session and repository, one push per batch | A session stacked more than a dozen PRs with the same change, and every push ran CI. |
| Every PR goes in a log | All sessions push under one GitHub account, so GitHub can't tell which session opened what. |
| A relaunch resumes the previous conversation | The coordinator relaunched a role fresh to save quota. The role lost its working context, and the founder wanted it back. |
| Per-role settings travel with the launch, never in a shared file | One global file held a setting for every session, and one session's startup could switch it off for all of them. |
| A rule marked as enforced binds without its hook | A session pushed from a clone where the repository's hooks weren't installed, and the check it skipped was failing. |
| 500 characters per message, the rest in a file | A long message costs output to write, and the receiver re-reads it on every request after. |
| If a program can do it, a program does it | A role on the strongest model spent a turn every day on a job a timer can run. |
| The launcher drops a parent session's variables | A role opened from inside another session started as its child and answered only over Remote Control. |
| A one-time send grant | A founder wanted one email sent from the isolated session without handing it a send tool for good. |
| Subagents come in three tiers, each with its own model and effort | Subagents took the model and effort of the session that launched them: in one week, 3,826 subagent requests ran at `max` or `xhigh`. |
| A program checks every deliverable after each write | Sessions checked dashes, attribution and confidential names by hand before each delivery. |
| Every claim in a report names its source | A session put its own guesses and a citation to a book it hadn't opened into a team report. It had the rule against unchecked claims in memory and applied it to its chat replies, leaving the file unchecked. |
| Pending items live in one log that only grows (pilot) | Each session copied the state of pending work into its own notes, and the copies drifted apart. |

## How it works

### Launching a role

`founder-mode <role>` reads the role's row in `roles.tsv` and starts `claude` in the role's folder with:

- `--append-system-prompt`: the org chart followed by the role file (the isolated role gets its role file alone);
- `-n <name>`: the name other sessions use to message it;
- `--model`, `--effort` and `--autocompact`, from the row;
- `--disallowed-tools`, for a member or the coordinator: the tool groups that its row in `tools-by-role.json` sets to off;
- `--settings`: `autoMemoryDirectory` set to the role's own memory folder, the role's `skillOverrides` from `skills-by-role.json` with skill descriptions cut to 250 characters (a role with no row there must be on its `useDefault` list, or the launcher refuses to start it), `enabledPlugins` set to false for each plugin that `tools-by-role.json` gives to other roles, the hooks, the `settings/all.json` and `settings/<role file>.json` you add, and empty values for `CLAUDE_CODE_EFFORT_LEVEL` and `CLAUDE_CODE_AUTO_COMPACT_WINDOW`;
- `--session-id` for a new conversation, or `-r <id>` to resume one.

Claude Code ranks `CLAUDE_CODE_EFFORT_LEVEL` above `--effort` and `CLAUDE_CODE_AUTO_COMPACT_WINDOW` above `--autocompact`, so a value in your shell or user settings would override every row. The empty values cancel it, and the launcher warns on stderr when your shell sets either.

Both JSON files sort tools or skills into groups and give each group a value per role; a role without a row takes the `default` row. Count a role's use of a tool over 14 days before you switch its group off. The template's `settings/coordinator.json` keeps the product's CLAUDE.md out of the coordinator's prompt with `claudeMdExcludes`, since the coordinator doesn't write code.

`FM_DRY_RUN=1 founder-mode <role>` prints the whole command and changes nothing.

### Conversations

The launcher keeps each role's conversation id in `$FM_HOME/state/<role>.session` and resumes it on the next launch. `/clear` and `/branch` start a new conversation inside the running session, so a hook writes the new id to that file, and the next launch and `founder-mode stalled` follow it. `-r <id>` pins another conversation of the same role, and `--new` starts a clean one. The launcher refuses:

- an id that isn't a UUID, since `claude -r <name>` runs a search that can land on another role's conversation;
- a conversation another role opened, by the first `agentName` in its transcript;
- a conversation, or a session name, that a live process holds, from Claude Code's session registry under `~/.claude/sessions/` (on Linux it also compares process start times, so a pid that a reboot handed to another program doesn't count);
- a role whose launcher is still running in another terminal, through a lock in `$FM_HOME/state/`;
- flags that would get around those checks: the ones that pick, fork or rename a conversation (`--from-pr`, `--teleport`, `--fork-session`, `-n`), turn the hooks off (`--safe-mode`, `--bare`), replace its settings (`--settings`) or move the session out of the terminal (`--bg`, `--desktop`, `--cloud`, `--environment`, `--tmux`), and grouped short options. It reads `-r<id>` as `-r <id>`, as `claude` does.

The launcher also gives every role `CLAUDE_CODE_DISABLE_AGENT_VIEW=1`, which turns off `/background`, the left-arrow key that does the same and `claude --bg`. Claude Code restarts a session you move to the background in a process of its background service, with that service's environment. It keeps only some launch flags: the documented list includes `--settings` and omits `--append-system-prompt`, `--tools` and `--restricted`.

Claude Code records the system prompt on a conversation's first request and reuses it on every resume until the conversation compacts, so a resumed session keeps the org chart it started with. The notice hook flags the stale prompt. It dates each conversation by the prompt it carries, in `$FM_HOME/state/loaded/`, and when `ORGCHART.md` or the role file is newer, it adds a note to the next prompt telling the session to read them again.

### Advisors

Each launch of an advisor starts a fresh conversation, one per case, and `-r` reopens the case in progress. Advisors get a fixed list of built-in tools (`Read`, `Glob`, `Grep`, `Bash`, `WebFetch`, `WebSearch`, `SendMessage`, `ListAgents`, `ToolSearch`) and lose every MCP tool, because a connector can write somewhere the launcher can't see. They keep Bash to check claims: the guard blocks the publishing commands on its list, and nothing else stops a write from the shell. They keep `SendMessage` to deliver their votes, and only their prompt limits it to the coordinator. The launcher refuses extra `claude` flags for them.

### The isolated role

The outreach role reads mail written by strangers. It runs with:

- `--restricted`: no shell and no web fetch, file tools confined to its folder, no settings files besides managed ones and `--settings`, and no bypass mode;
- `--permission-mode dontAsk`: Claude Code refuses any call nobody approved in advance, so a connector you add to your account later stays out until you allow it;
- a fixed list of built-in tools, with `Write` and `Edit` approved inside its folder, and without `SendMessage` or `ListAgents`, so outside text reaches the other sessions only in the files they choose to read, and they treat it as data;
- deny rules for every file that Claude Code loads by itself as instructions: `CLAUDE.md`, `CLAUDE.local.md`, `AGENTS.md` and anything under `.claude/`, in any letter case. The launcher adds them, so no template edit drops them. A session that reads a file in a folder of its own tree loads that folder's instructions, and so does a plain `claude` started in a folder above;
- no memory: `--restricted` turns off Claude Code's memory and CLAUDE.md, whatever `autoMemoryDirectory` says, so the role keeps its state in `log/`, which Finance reads too;
- its role file as the whole prompt, without the org chart;
- no hooks except the conversation pointer and the mail gates below, so after you edit its role file, tell it what changed or relaunch it with `--new`.

It takes no messages either: since Claude Code 2.1.290, a `--restricted` session opens no inbox. The other sessions reach it through files in its folder, and when a usage limit stops it, a founder resumes it in its window.

Its folder sits outside every other role's folder (`~/outreach` in the template). The launcher refuses to start any role while an isolated folder holds another role's folder or sits inside one, and while it holds `$FM_HOME` or this checkout, where it could rewrite the org chart, the role files, the shared settings or the hooks.

`settings/outreach.json` lists the mail tools it may call. The template names the read and draft tools of the claude.ai Gmail connector. In tests with 2.1.303, a `--restricted` role got the claude.ai connectors and none of the MCP servers in the user's own configuration, so list a claude.ai mail connector's tool names in `settings/outreach.json`. `settings/all.json` denies the claude.ai Gmail and Microsoft 365 connectors to every other role. Add any other mail connector your account has to that deny list, or outside mail reaches the roles that keep it.

To let it send one message, start it with a grant:

```bash
FM_ONE_SEND='<address>' FM_SEND_TOOL='<send tool name>' FM_SEND_TEXT='<approved text file>' founder-mode outreach
```

The approved text is a file you reviewed: the subject on its first line, the body after it. The launcher approves that one tool, gives the launch its own grant and copies the text into `$FM_HOME/state`, where the role can't edit it. `hooks/one-send.sh` then lets one call through, to that address alone and with the approved subject and body unchanged. The call may set only `to`, `cc`, `bcc`, `subject` and `body`. A draft id or a reply-all switch would send to people the call doesn't name, and an HTML body would send text nobody approved, so the hook refuses any other field, and any line break in an address field or the subject. It also refuses the call unless the granted address is the only address in `to`, `cc` and `bcc`. The first call it allows uses up the grant, even if the send then fails; the next send needs a new launch. The field list at the top of the hook matches the claude.ai Gmail send tool; edit it for another connector.

The mail tools reach every thread in the mailbox they connect to, so give Outreach a mailbox of its own.

Every draft Outreach writes and every granted send pass `hooks/outbound-gate.sh`: one email per address and per company every 7 days, whatever the topic, no corrections, and no subject close to one that company got within 30 days, all logged in `state/outbound.tsv`. A company is its registrable domain, so `sales.acme.example` counts as `acme.example` and `x.acme.co.uk` as `acme.co.uk`; addresses at a public provider such as gmail.com count one by one. A grant lifts none of this; a line with the address, or `@` and the exact or registrable domain, that you add to `state/outbound.unlock` lifts it for one call. The gate watches `FM_DRAFT_TOOL`, the claude.ai Gmail draft tool by default.

To let the sessions write to the other founder without asking, start Outreach with `FM_FOUNDER_MAIL='<address>' FM_SEND_TOOL='<send tool name>'`. A session runs `founder-mode mail <file> <topic>`, and `hooks/founder-mail-gate.sh` lets that exact text out once per topic, an hour after it was last written, at most five a day; a correction counts as a second email on its topic. You lift a topic with a line in `state/founder-mail.unlock`, or skip the hour for one file with its name in `state/founder-mail.now`.

### Hooks

| Hook | Event | What it does |
|---|---|---|
| `irreversible-guard.sh` | PreToolUse on Bash and Monitor | Blocks the commands listed below. The session sees why and asks a founder. |
| `orgchart-notice.sh` | UserPromptSubmit | Tells a session, once, that the org chart or its role changed after its conversation started. For the coordinator it also names the live sessions stopped on an API error. Once a day it gives members and the coordinator their overdue pending items. |
| `session-pointer.sh` | SessionStart | Keeps `state/<role>.session` on the conversation that runs, including the new one that `/clear` or `/branch` starts. It skips a resume, because the launcher already wrote that id. |
| `one-send.sh` | PreToolUse on the send tool | Enforces a one-time send grant. |
| `outbound-gate.sh` | PreToolUse and PostToolUse on the draft tool and a granted send | Once per address and per company a week, no corrections, no repeated subject within a month. |
| `founder-mail-gate.sh` | PreToolUse and PostToolUse on the send tool, with `FM_FOUNDER_MAIL` | Sends what `founder-mode mail` left: one email per topic, an hour after it was written. |
| `message-length.sh` | PostToolUse on SendMessage | Logs the length of every message between sessions in `state/message-length.tsv` and warns the sender when one runs over 500 characters, or the number in `$FM_HOME/message-cap`. Advisors don't get it. |
| `subagent-tier.sh` | PreToolUse on Agent | Refuses a subagent that would run at the session's model and effort (general-purpose, Explore, Plan, a fork or no type) and names the tiers. With `$FM_HOME/subagents-closed`, it refuses every type that isn't a tier. |
| `delegation-log.sh` | PostToolUse on Agent | Logs each call to a tier in `state/delegations.tsv` and gives the session its id, for `founder-mode delegations` to mark once checked. |
| `deliverable-check.sh` | PostToolUse on Write and Edit | Runs `bin/check-text.js` on a file that matches `deliverables.txt` or `sourced.txt`, retired phrases included, and on a memory, a role file or the org chart for retired phrases alone, and tells the session what it found. It never blocks. |
| `relay-threshold.sh` | UserPromptSubmit, for a role in `relay.tsv` | Past the role's threshold, tells it to write its relay when it closes the topic. It never blocks. |
| `weekly-cap.sh` | PreToolUse on every tool, and UserPromptSubmit | Once the week reaches the cap in `weekly-cap`, refuses every tool and every prompt until the weekly reset. With a cap in `session-cap`, does the same once the five-hour window reaches it, until that window resets. The coordinator still takes a founder's prompt and answers without tools. |

The guard drops each redirection with its target, cuts the command at `;`, `&`, `|`, parentheses and backticks, and reads it twice: with quotes dropped, and with each quoted word kept whole. A command with a substitution (`$(...)` or backticks) gets two more readings, with each substitution as one word, so `git push origin "$(git branch --show-current)" -f` still counts as a forced push. It blocks:

- in `gh`: every subcommand of a command group or its aliases, except reads, `gh pr create`, clones and checkouts; a variable or a substitution in place of the group or the subcommand; `gh copilot`; and `gh api` with a write. The guard judges each `gh api` call on its own and lets through fields sent with `-X GET` and an inline GraphQL query without a mutation;
- `git push` with `--force`, `--force-with-lease`, `--force-if-includes`, `--mirror`, `--delete`, `--prune`, `--all`, `--branches`, `--tags` or `--follow-tags`, or any abbreviation of these that git accepts (`--del`, `--mirr`); with a short option group holding `f` or `d`; with a `+`, `:` or `*` refspec, a `refs/tags/` refspec or `tag <name>`; and to a branch named `main` or `master`;
- `git worktree remove --force`, and `git worktree remove` from anyone but the coordinator;
- `docker compose down -v`, `docker compose rm -v` (also as `docker-compose`), `docker rm -v` or `docker container rm -v`, `docker volume rm`, `docker volume remove` or `docker volume prune`, and `docker system prune --volumes`, with `--volumes` in place of `-v` too;
- `claude -p` or `claude --print`, and `founder-mode <role>`, from any session but the coordinator: a session started from a session's shell runs outside the launcher. The launcher's own subcommands (`init`, `stalled`, `delegations`, `mail`, `db`) pass;
- from any session, a shell write to `weekly-cap` or `session-cap`: a redirection, or `tee`, `cp`, `mv`, `rm`, `touch`, `truncate`, `ln`, `install`, `dd` or `sed -i` on the file. Reading a cap passes. The launcher's deny rules keep both files out of reach of Edit and Write too.

The guard also blocks a call it can't read, when `jq` is missing or the input isn't JSON.

`FM_UNLOCK=1` at launch leaves the guard out of the session's settings, and the launcher prints a notice on stderr.

The launcher attaches the hooks through `--settings`, so your global settings stay untouched. It writes each hook's values into its entry as arguments, and Claude Code runs the hook without a shell:

- the guard gets the role's kind;
- the notice gets `$FM_HOME`, the role, its kind and its role file;
- the pointer gets `$FM_HOME` and the role;
- the one-send hook gets `$FM_HOME`, the role, the address and the grant;
- the outbound gate gets `pre` or `post`, `$FM_HOME` and `draft` or `send`;
- the founder-mail gate gets `pre` or `post`, `$FM_HOME`, the address and the mail role's `kit/to-founder`;
- the tier hook gets the tier names;
- the delegation log gets `$FM_HOME`, the role and the tier names;
- the deliverable check gets `$FM_HOME`;
- the weekly cap gets `$FM_HOME` and the kind.

No hook takes its role, kind, home, address or grant from the environment, which a session can inherit from another process. Without their arguments every hook but the three mail gates does nothing, so they stay harmless in your user settings too, and the mail gates refuse every call. The isolated role gets none of the four subagent, deliverable and cap hooks.

The deliverable check reads three files under `$FM_HOME` that `init` copies empty: `deliverables.txt`, one path pattern per line for the files that leave the company; `sourced.txt`, the same for the files in which every claim must name its source; and `forbidden-terms.tsv`, the terms to look for. An `old-name` entry is a name the company no longer uses, and a finding prints it. A `confidential` entry is a name under NDA, and a finding prints neither the name nor the text around it. A `guess` entry is a word that marks an unchecked claim, such as "probably", and a finding prints it. `bin/check-text.js` also flags em and en dashes, arrows, AI attribution lines and secrets. It reads `.md`, `.txt`, `.html` and `.tex`.

In a file of `sourced.txt`, every prose paragraph, and every `\bibitem` in LaTeX, must carry a source tag in a comment or in the text: `source:`, or a `source-tag` entry of `forbidden-terms.tsv`, then the file and page or the URL that the session opened. A prose paragraph is a block between blank lines with at least 12 words. The check passes over the headings at the top of a block and LaTeX spacing commands such as `\noindent`, so it reads a paragraph that sits right under its heading. It then leaves out a block that opens with a table, a quote, an HTML tag other than `<p>`, `\item`, or a LaTeX command that leaves no text, such as `\begin` or `\caption`. Captions, tables and the lists inside a LaTeX environment need no tag; a paragraph that opens with `\textbf{...}` or `\citet{...}` does. The check finds the tag and doesn't open the source it names, and a guess written as a plain statement passes both checks.

The weekly cap needs two files under `$FM_HOME`: `weekly-cap`, with the cap as a whole percentage, and `state/usage.json`, a reading of the account's weekly meter (`{"seven_day": {"utilization": 81, "resets_at": <epoch seconds>}, "read_at": <epoch seconds>}`). Founder Mode ships no program that writes the reading: the meter that `/usage` shows has no documented API. Without both files, a reading under two hours old and a reset still ahead, the hook does nothing. With a cap but no such reading, the cap is not enforced, so the coordinator's prompt gets a note that says so, at most once every 30 minutes.

The session cap is optional. Put a whole percentage in `$FM_HOME/session-cap` when a founder needs the rest of the five-hour window, and remove the file when they don't. The hook reads `"five_hour": {"utilization": 91, "resets_at": <epoch seconds>}` from the same `state/usage.json`, with the same two-hour limit on its age. The note about a missing reading covers the weekly cap only.

Three switches outside the hooks turn them all off, the guard and the send gate included, as `--safe-mode` and `--bare` do. They are `disableAllHooks` in your user, project or local settings, and `CLAUDE_CODE_SAFE_MODE` or `CLAUDE_CODE_SIMPLE` in your shell. The launcher sets `disableAllHooks` to false in `--settings` and starts the session with both variables empty. It warns on stderr when your shell sets either variable or your user settings set `disableAllHooks`. A `disableAllHooks` in managed settings still wins.

Claude Code lets a call through when its hook can't start or times out, unless the hook sets `onFailure: "block"` (2.1.295 and later). Four PreToolUse entries set it: the guard, the outbound gate on drafts, the one-send hook and the founder-mail gate. Claude Code blocks the call when one of those scripts is missing, crashes or times out. The guard's timeout is 30 seconds. On Linux with bash 5.3 it read 1 MB in 4 to 7 seconds, whether the command held plain text, quotes, substitutions, lines split with a backslash, `gh` calls or `gh api` calls.

### The Design role's skills

The launcher passes `$FM_HOME/plugins/<role file>` with `--plugin-dir` to a member or the coordinator when that folder holds a plugin (`.claude-plugin/plugin.json`). An installed plugin that only some roles use goes in the `plugins` map of `tools-by-role.json`, with the roles that load it. Design's skills go in `$FM_HOME/plugins/design`, so only Design loads them. [SKILLS.md](SKILLS.md) lists each one with its pinned source, its licence and where it goes.

### Stalled sessions

`founder-mode stalled` lists the roles whose last conversation entry is an API error, such as a usage limit, and says whether each process is alive. It reads local files and costs no tokens. The coordinator's hook runs it on every prompt and names the live ones. After a reset, the coordinator wakes each with a message and asks a founder to resume the isolated role, which takes no messages. A closed session needs a relaunch.

### Git checks

`founder-mode conflicts <head> [path...]` runs in a repository and checks the head against every remote branch that touches the same files, or the paths you name. It prints each `git merge-tree --write-tree` command with its output, so a session quotes evidence when it says a branch merges clean. A conflict that the base branch (`--base`, default `origin/main`) already has with that branch, and that the head makes no bigger, is reported as already there and doesn't count. `--authors '<regex>'` keeps the branches with a commit by a matching author name since the base, such as the other founder's. It exits 0 with no new conflict, 1 with one, 2 on an error, and needs a git whose `merge-tree` takes `--write-tree` (tested with 2.53).

`founder-mode unsynced [repo...]` lists what would stay on this machine only: worktrees with changes or unpushed commits, local branches that no remote has, and stashes. It counts and never prints file names. Without arguments it reads `$FM_HOME/repos.txt`, one path per line. It exits 0 when nothing is left and 1 when something is. Run it before the sessions close for the night, so the other founder can pick up from the remote.

### Publishing

`founder-mode publish` takes a text that will be published (a web page, a paper, an abstract, a post) through three steps, and each step refuses until the one before it is done for that exact version of the file, by its sha256.

```bash
founder-mode publish triage site/about.md --answers 'export=n,method=n,people=n,third-party=y,commitments=n,sensitive=n,legal-texts=n'
founder-mode publish ok site/about.md 'checked the image credits'      # the legal session only, when the triage asked
founder-mode publish review site/about.md 'a page for prospective customers'
```

- `triage` asks every question of `$FM_HOME/publish.tsv`, which `init` copies from `templates/publish.tsv` and Legal adapts. A yes sends the text to Legal (exit 10). So does a match of a `legal` question's pattern, whatever the answer. A match of a `warn` pattern after a no needs `--reason`, which the log keeps. A file with under 200 characters of readable text counts as not read and goes to Legal. It reads plain text, and PDF when `pdftotext` is installed.
- `ok` records Legal's approval of that version in `state/publish-ok.tsv`. Only the role named in `$FM_HOME/publish-approver` (default `legal`) runs it, and the guard blocks shell writes to that file. An edit to the text needs a new triage.
- `review` runs `$FM_HOME/external-review`, a program the founders write for a model from another company (`templates/external-review.example` has the contract), and saves what it prints under `work/<role>/review/`. It refuses a file or note with a `confidential` term of `forbidden-terms.tsv`, and a note that matches a `legal` pattern, since the note skips the triage.

`FM_ROLE` names who runs it, as with `founder-mode db`: the checks prevent accidents and stop no session set on getting past them.

### Subagent tiers

A subagent without its own `model` and `effort` runs at the session's, and some roles run at `max`. `agents/` defines three tiers, each with its own model and `high` effort:

| Tier | Model | Does | Never |
|---|---|---|---|
| `intern` | Haiku, without CLAUDE.md, `Read` and `Bash`, 30 turns | Counts, lists, greps, extracts fields, compares two files, runs a given command or test and returns evidence with `path:line` and exit codes | Draws conclusions, writes to a repository, uses the web |
| `junior` | Sonnet, without CLAUDE.md, `Read`, `Write`, `Edit`, `Bash`, `WebFetch`, `WebSearch` and `ToolSearch`, 80 turns | Read-heavy sweeps, web searches, inventories, internal drafts, code and tests | Makes a deliverable: the session that asked reviews what it writes and delivers it |
| `senior` | Opus, with CLAUDE.md and every tool | Decides, writes deliverables and code, reviews | |

A session starts with the lowest tier that can do the job and goes up one when a tier gets stuck. The intern and the junior skip CLAUDE.md and the schemas of the tools they don't have, so each request names its sources, the files it may touch, a cap on tool calls and every rule it needs; a junior told to work in a repository reads that repository's CLAUDE.md first. Their prompts forbid commits and pushes. They keep Bash, and in a session the launcher started the guard fires inside subagents too.

`hooks/subagent-tier.sh` refuses general-purpose, Explore, Plan, a fork and a call without a type, since all of them run at the session's model and effort. It also refuses a call to a tier that sets a model other than the tier's, or an effort of xhigh or max, because the call's model and effort win over the tier's. Any other type passes, since an agent file that sets its own model is its author's choice. Plugins add agent types of their own, though, and each runs at the model its file names or at the session's; a founder who wants only the tiers creates `$FM_HOME/subagents-closed` (empty), and from the next launch the hook refuses every other type. Input the hook can't read blocks the call. `hooks/delegation-log.sh` logs each call to a tier. Once the session has checked the result, it marks the entry:

```bash
founder-mode delegations                                  # your unmarked calls (every role's, run from a terminal)
founder-mode delegations 1a2b3c4d ok 'src/app.js:42'      # ok, invented, redone, escalated, refused or incomplete
```

Copy the three files to `~/.claude/agents/` or to a repository's `.claude/agents/`. A session already running doesn't see an agent file added after it started.

### Pending items (pilot)

`founder-mode db` keeps the pending items of every role in one log, `$FM_HOME/pending/events.tsv`, where lines are only added. It is a pilot: one team tried it for a short time, so read `bin/db` and adapt it before you rely on it. It needs python3 and uses only the standard library.

```bash
founder-mode db open --owner legal --source 'notes/call.md:12' --due 2030-02-01 'Send the signed form'
founder-mode db pending --owner legal      # the open items; overdue lists the ones past their due date
founder-mode db close 1a2b3c --source 'mail/sent.md:4' sent
founder-mode db q "SELECT owner, count(*) FROM pending WHERE state = 'open' GROUP BY owner"
```

Each event carries the role that wrote it, a date and a source. The state of an item is the fold of its events. The two views, `pending` and `events`, are built in an in-memory SQLite on every call, so no database file can drift from the log. The member roles and the coordinator write, and the advisors and the isolated role don't. Founders own items under the names in `FOUNDERS`, at the top of `bin/db`. An item a founder owns carries `--due`, at most 90 days ahead: the day the sessions ask again. It can't be opened, reassigned to a founder or moved without one, and a reassignment refuses a date already past.

Once a day, on its first prompt, each member and the coordinator hear of their overdue items from `orgchart-notice.sh`, which runs `founder-mode db notice`: the items the role owns or opened, and for the coordinator also the founders'. A check that takes more than a second is named in the notice, not dropped.

Its guards:

- `q` runs one `SELECT` or `WITH` under an authorizer that allows reads only, stops after 5 seconds and gets 1 GB of memory.
- A write holds a lock on the log, checks the event against the log's current state, appends it in one write and syncs it. A tail that a cut left broken stays on its own line, and the load skips it with a warning.
- No field takes a tab, an IPv4 address, a tailnet name, a `/root/` path or the shape of a common key or token. The list is short, so add your own hosts and keys.

Two more views read `$FM_HOME/facts/`: `facts` (topic, line, id, fact, since, source, summary) and `retired` (line, old, new, since, who, source).

`FM_ROLE` names the writer, and a session can set it to another role's name. The rules on who may close or reassign guard against accidents and stop no session set on getting past them. The log sits outside `state/` and the views read nothing else, so the mail and delegation logs keep their own readers. `bin/db --selftest` runs the pilot's checks against a throwaway folder.

### Facts and retired phrases (pilot)

`$FM_HOME/facts/` holds one tab-separated file per topic, each with an owner, and `facts/README.md` describes them. Notes and memories cite a fact's id instead of copying it.

```bash
founder-mode summary --dry      # the org chart's "What the company is today" block, from the facts marked summary=yes
founder-mode retire 'our first sensor only' 'several sensors (facts/product.tsv)' --by engineering --source 'notes/call.md:12' --dry
```

`retire` without `--dry` adds the row to `facts/retired.tsv`, writes the list of places to `work/<coordinator>/retired/` and opens a pending item for each owner. It prints paths and counts, never a file's text. Retire a wrong claim, never a phrase that stays true of part of the company.

### Relay instead of compacting (pilot)

A role with a row in `relay.tsv` gets `hooks/relay-threshold.sh`, which warns once its context passes the threshold. When it closes the topic, the role writes a relay from `relay.md` and sends its path to the coordinator, which closes the old session and relaunches the role with `--new`. The new session reads the relay and searches the old conversation with `founder-mode find-conversation "<text>"`, which returns capped fragments of the role's own transcripts; the coordinator can pass `--role`, and an advisor's or the isolated role's conversations are never searched. No authorization carries over, and compaction stays as the safety net.

## Quick start

You need Claude Code 2.1.295 or later (tested with 2.1.296 and 2.1.303), bash, jq and node, and python3 for the pilots (`db`, `summary`, `retire` and `find-conversation`). Every session signs in with your own Claude account, so one account means one person. Make sure the terms of your plan cover what you do with it: the consumer plans (Free, Pro and Max) are meant for individual use, and in the European consumer terms they exclude business use; Team, Enterprise and API accounts come under the commercial terms.

```bash
git clone <this repository> ~/founder-mode
mkdir -p ~/.local/bin && ln -s ~/founder-mode/bin/founder-mode ~/.local/bin/founder-mode
export PATH="$HOME/.local/bin:$PATH"    # add this line to your shell profile too, unless it's already there
founder-mode init                       # templates into ~/.founder-mode; existing files are kept
${EDITOR:-nano} ~/.founder-mode/roles.tsv     # names, models, folders
${EDITOR:-nano} ~/.founder-mode/ORGCHART.md   # your founders, areas and rules
mkdir -p ~/company/product ~/company/admin ~/outreach   # the folders roles.tsv names
mkdir -p ~/.claude/agents && cp ~/founder-mode/agents/*.md ~/.claude/agents/
FM_DRY_RUN=1 founder-mode coordinator   # read the command first
founder-mode coordinator                # then one terminal per role
```

Each row of `roles.tsv` holds the role, the session name, the model, the effort, the working folder, the kind (`-` for a member, `coordinator`, `advisor` or `isolated`), the compaction window and the role file, separated by tabs. Every folder must exist, and the first launch in a new folder asks you to trust it. `bash tests/smoke.sh` runs the launcher dry against a throwaway home folder, launches it against a stand-in `claude`, feeds the hooks sample calls and runs this quick start in a clean home folder.

Sessions talk through Claude Code's cross-session messaging: `SendMessage`, addressed by the name set with `-n`. Claude Code holds a message for your approval when the sender and the receiver differ on bypassing permission prompts. Set `crossSessionInbound` in `settings/<role file>.json` to change that for a role.

## Rules and lessons

The rules live in markdown you edit: `ORGCHART.md` for every session, `roles/*.md` for each role and `BOARD.md` for the board. [LESSONS.md](LESSONS.md) holds the lessons behind them.

## Skills we use most

Counted on 26-10-2026 over several hundred local Claude Code transcripts: each call to the Skill tool, plus each direct read of a skill's `SKILL.md`. Internal skills are left out.

| Skill | Uses | What we use it for | Source | Licence |
|---|---|---|---|---|
| stop-slop | 45 | Every text that leaves the company: web copy, documents, emails, commits | [hardikpandya/stop-slop](https://github.com/hardikpandya/stop-slop/tree/8da1f030185bdfe8471220585162991eaeb970e9) | MIT |
| loop | 8 | Rounds that pace themselves overnight; on top of that, `/loop` was typed 185 times | Built into Claude Code | |
| paper-lookup | 7 | Finding papers and DOIs with a traceable source | [K-Dense-AI/scientific-agent-skills](https://github.com/K-Dense-AI/scientific-agent-skills/tree/5f2bc0341354fd5590aef76a533ada1e1e5b4e62/skills/paper-lookup) | MIT |
| claude-api | 5 | Model ids, prices and limits, checked instead of remembered | Built into Claude Code | |
| peer-review | 4 | Reviewing a paper before it goes out | [K-Dense-AI/scientific-agent-skills](https://github.com/K-Dense-AI/scientific-agent-skills/tree/5f2bc0341354fd5590aef76a533ada1e1e5b4e62/skills/peer-review) | MIT |
| logo-design | 3 | Logo work from a brief to vector files | [kaankiziltug/logo-design-skill](https://github.com/kaankiziltug/logo-design-skill/tree/0ecf52e9a4b3ac92b714f7cc6e3148ab8c774134/skills/logo-design) | MIT |
| update-config | 3 | Hooks and settings | Built into Claude Code | |
| frontend-design | 2 | Web interface work | [anthropics/skills](https://github.com/anthropics/skills/tree/dbd4588f9e1033efb41dad4bef2f7947c8993d44/skills/frontend-design) | Apache-2.0 |
| artifact-design | 2 | Pages published as artifacts | Built into Claude Code | |
| web-design-guidelines | 1 | Auditing a page against interface guidelines | [vercel-labs/agent-skills](https://github.com/vercel-labs/agent-skills/tree/1a2c79d4e6c4a2283dc2c614b6538cbe1ed5ca62/skills/web-design-guidelines) | No licence file |

Two plugins run in every session without being called, so a count of calls misses them: [caveman](https://github.com/juliusbrussee/caveman/tree/9b68f7ed12b05e7efaff18e65c5a3fc2849fd0a4) (Apache-2.0), which keeps chat between sessions short, and [ponytail](https://github.com/DietrichGebert/ponytail/tree/09c434ab73ca43761c5d8b0c5d341926c2fba710) (MIT), which pushes for the smallest change that works.

[SKILLS.md](SKILLS.md) lists every skill, plugin, font and tool a role uses, with its pinned source, its licence and where to install it. Founder Mode installs none of them.

## Limits

- **The guard is a list of patterns.** A session set on getting past it can wrap the command in a script, and any session with a shell can edit the hooks. These pass:
  - a `gh` extension, a `gh` alias you define, and a command group newer than the guard's list;
  - a push that doesn't name main (a bare `git push` or `HEAD`) from a checkout of main;
  - a tag pushed by its bare name (`git push origin v1.2`), which the guard can't tell from a branch;
  - a branch, or a `git` or `docker` subcommand, that a variable, a substitution or a brace expansion supplies (`git push origin ${BRANCH:-main}`, `git push origin {main,}`);
  - a command written as a list for another language (`subprocess.run(['gh', 'pr', 'merge', '1'])`);
  - package registries and deploy tools (`npm publish`, `docker push`), which aren't on the list;
  - `rm -rf` on a worktree folder.

  Put the hard stops on the server, with protection rules for branches and tags, and scoped tokens.
- **Quoted text and heredocs.** The guard reads quoted text and heredocs as part of the command. It blocks a commit message, a `git log --grep` pattern or a heredoc that names a blocked command, and `gh pr merge --help` too, and the session asks a founder. Write example commands to a file with the Write or Edit tool instead of `cat <<EOF`.
- **Internal files.** The ownership check, the open check and `stalled` read Claude Code's local transcripts and session registry, which aren't a public interface. A new version can break them, and the smoke test won't notice, since it fakes those files.
- **Launcher only.** Starting `claude` by hand skips every check. Inside a session, `/resume` can open another role's conversation, and `/teleport` and `/desktop` hand the conversation to the cloud or the desktop app, outside the launcher's lock and checks. A founder relaunches the role with `founder-mode <role> -r <id>` instead. A shell function in your `~/.bashrc` keeps plain `claude` out of the role folders:

  ```bash
  claude() { case $PWD/ in "$HOME"/company/*|"$HOME"/outreach/*|"$HOME"/.founder-mode/board/*) echo "use founder-mode <role>" >&2; return 1 ;; esac; command claude "$@"; }
  ```

  A session can start `claude` from its own shell too, and that child gets none of the launcher's settings: no guard, no weekly cap, no tool denials, and every connector of the account. The guard stops `claude -p` and `founder-mode <role>` from any session but the coordinator, and a shell write to `weekly-cap` from any session. Both checks catch an accident, not a session set on getting past it. The real boundary is a managed settings file (`/etc/claude-code/managed-settings.json` on Linux), which no session can override: its deny rules and hooks apply to every `claude` on the machine.

- **Shell commands only.** The guard sees Bash and Monitor. A connector, or a built-in tool such as `RemoteTrigger`, acts without it: `settings/all.json` denies the mail connectors and `RemoteTrigger` to member roles. Deny there any other tool that writes outside, such as sharing a file or creating an event, or keep member roles out of bypass mode.
- **Agent view.** The role sessions can't open agent view or move to the background. Open `claude agents` from another terminal.
- **Two launchers on one dead lock.** If a launcher dies and two new ones start for the same role in the same instant, both get through.
- **No scheduler.** You open each role in a terminal, and the coordinator relays work by message.
- **Versions.** Claude Code 2.1.290 and 2.1.295 closed ways around `--restricted` and `--tools`, so the launcher checks `claude --version` before a real launch and refuses anything older than 2.1.295. Tested on Linux with bash 5.3. The mail scripts use GNU options, `date -d`, `stat -c` and `\L` in a sed replacement, that the BSD tools on macOS don't accept.

## Forks and variants

Founder Mode is as much a template as a tool. If you adapt it to another kind of team, say a film crew or a hardware shop, and publish the result, please do three things. None of them is a condition of the licence.

- Fork this repository on GitHub instead of copying the files. Your version then appears in the [list of forks](https://github.com/RHerAle/FounderMode/forks) and keeps the link back here.
- Add the topic `founder-mode` to your repository, so that a search for the topic finds every variant, forked or not.
- Open a pull request that adds one line to [VARIANTS.md](VARIANTS.md): the name of your variant, who it is for, and the link.

Say where your version comes from, whatever you call it. This line near the top of your README is enough:

> Based on [Founder Mode](https://github.com/RHerAle/FounderMode) by RHerAle (Apache License 2.0). This version: one sentence on what changed.

The licence itself asks for less: keep the copyright lines and the NOTICE file, and mark the files you changed (section 4 of the Apache License).

## The name

The name comes from Paul Graham's essay [Founder Mode](https://paulgraham.com/foundermode.html), September 2024. Here it means the founders keep the last word on everything a session can't undo.

"Founder Mode" is the name of this project. Use it for unmodified copies and to say that your work is based on it. Give a modified version a name of its own, so that nobody takes your rules for these ones; "based on Founder Mode" in your README does the rest.

Founder Mode is the name of this project and nothing more. It is not affiliated with Paul Graham or Y Combinator, nor with any company that uses the phrase as a trademark.

## License

Apache License 2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE). Copyright 2026 RHerAle.

You can use Founder Mode in anything, including closed products, and you can copy and adapt the templates. If you redistribute a file from this repository, modified or not, keep its copyright line and the NOTICE file, and mark what you changed. If you send a contribution, you license it under the same terms (section 5 of the Apache License). If you publish an adapted version, see [Forks and variants](#forks-and-variants).
