# Lessons

Founder Mode comes from a small company that ran about ten Claude Code sessions on one account for several weeks. Most entries record something that went wrong there, or that a reviewer caught in this repository. A few come from a GitHub limit or a founder's request. "No mechanism" means a written rule carries the fix and nothing enforces it.

## Conversations

### One memory and one role file per role

- **What happened:** Seven sessions started in the same folder shared one automatic memory, and each role lived only in its own chat.
- **Cause:** Claude Code keys the automatic memory to the folder, and no file recorded the roles.
- **Fix:** The launcher points each role at its own memory folder, and each role has a file that the launcher adds to its prompt.
- **Where:** `bin/founder-mode` (`autoMemoryDirectory`), `templates/roles/`.

### A role resumes its own conversation by id

- **What happened:** A founder resumed a role with `-r` and no id. Claude Code opened its picker, which lists every conversation in the working folder, and several roles shared that folder. The founder resumed another role's conversation while that role was still running, and two processes wrote the same transcript.
- **Cause:** `claude -r` without an id searches the whole folder, and `claude -r <name>` runs the same search. Nothing stopped a second process from opening a conversation already open.
- **Fix:** The launcher keeps each role's conversation id and resumes by id. It takes only a UUID after `-r`, refuses a transcript that another role opened, and refuses a conversation or a session name that a live process holds. A lock covers the seconds before Claude Code registers a new session. The launcher refuses `--from-pr` and `--teleport`, which pick a conversation too, and reads `-r<id>` as `-r <id>`, as `claude` does. Starting `claude` by hand skips all of this, and so do `/resume`, `/teleport` and `/desktop` inside a session.
- **Where:** `bin/founder-mode`, with `state/<role>.session` and `state/<role>.lock` under `$FM_HOME`.

### Find the transcript by id in every project folder

- **What happened:** The launcher rebuilt a transcript's folder name by swapping each `/` in the working folder for `-`. The advisors' folder had a dot in its path, so the launcher never found their transcripts, and resuming a case and the ownership check both failed for them.
- **Cause:** Claude Code turns every character other than a letter or a digit into `-`, dots included.
- **Fix:** The launcher looks for `<id>.jsonl` in every project folder, as `claude --resume <id>` does.
- **Where:** `bin/founder-mode`.

### `/clear` starts a new conversation

- **What happened:** A reviewer cleared a role's conversation with `/clear`, as the org chart suggests between unrelated tasks. The next launch resumed the conversation from before the `/clear`. Later the new conversation hit a usage limit, and `founder-mode stalled` and the coordinator's hook skipped the role.
- **Cause:** `/clear` starts a conversation with a new id inside the running process, and the hooks documentation lists `/branch` as another such start. The launcher wrote the role's conversation pointer only at launch.
- **Fix:** A SessionStart hook on every role writes the running conversation's id into the role's pointer, on start and after `/clear` or `/branch`. It skips a resume: the launcher writes the id it resumes, and `/resume` inside a session can open another role's conversation, which the next launch would then refuse.
- **Where:** `hooks/session-pointer.sh`, `bin/founder-mode`, `tests/smoke.sh`.

### A relaunch resumes the previous conversation

- **What happened:** The coordinator relaunched a role fresh to save quota. The role lost its working context, and the founder wanted it back.
- **Cause:** The coordinator traded the role's context for a small saving: a resumed session costs nothing until it gets a message.
- **Fix:** A plain launch resumes the role's last conversation. Use `--new` only on a founder's order or when the conversation won't open. Restart a session only while it is idle, or it loses any wake-up it scheduled.
- **Where:** `bin/founder-mode`, `templates/roles/coordinator.md`.

### Two sessions under one name

- **What happened:** After a relaunch, the session list still showed a stale remote entry under the same name, and a message sent by name failed.
- **Cause:** Messages travel by session name, and two entries answered to it.
- **Fix:** Send by the short identifier the listing shows. The launcher refuses a second local session under a name in use; a remote entry is out of its reach.
- **Where:** `bin/founder-mode` for local sessions. No mechanism for remote entries.

### Keep plain `claude` out of the role folders

- **What happened:** After the resume mix-up above, the board approved a shell function that stops plain `claude` in the role folders, since a plain `claude` there skips every check.
- **Cause:** The checks live in the launcher, and nothing stops a founder from typing `claude` in a role's folder.
- **Fix:** A shell function in `~/.bashrc` refuses plain `claude` in the role folders and points to the launcher; `command claude` still works.
- **Where:** README (Limits). No mechanism in the launcher.

### Each new folder asks for trust once

- **What happened:** The first launch in each new role folder stopped at Claude Code's trust prompt until a founder answered it, the advisors' folder included.
- **Cause:** Claude Code asks once per folder.
- **Fix:** A founder answers the prompt on the first launch of each role.
- **Where:** README (Quick start). No mechanism.

### The quick start puts `~/.local/bin` on the `PATH`

- **What happened:** On a machine without `~/.local/bin` on its `PATH`, the quick start's first `founder-mode` command failed with "command not found".
- **Cause:** The quick start linked the launcher into `~/.local/bin` and assumed the shell looked there.
- **Fix:** The quick start puts `~/.local/bin` on the `PATH` and says to add it to the shell profile. The smoke test runs the quick start in a clean home folder, with a `PATH` where `founder-mode` isn't found.
- **Where:** README (Quick start), `tests/smoke.sh`.

### The launcher drops a parent session's variables

- **What happened:** The coordinator opened a role in a new terminal from its own shell, clearing a few variables by hand. The role started as the coordinator's child, with the coordinator's session id and message socket. It was missing from the local session list and answered only over Remote Control. An older `claude` refused to start at all in the same spot.
- **Cause:** A child process inherits the session's variables (`CLAUDECODE`, `CLAUDE_CODE_SESSION_ID`, `CLAUDE_CODE_CHILD_SESSION`, the messaging socket and its token), and a list kept by hand missed some of them.
- **Fix:** The launcher unsets those variables before it starts `claude`, and keeps the founder's own, such as `CLAUDE_CONFIG_DIR`. The dry run shows what it unsets.
- **Where:** `bin/founder-mode`, `tests/smoke.sh`.

## Prompts and context

### A session hears when the org chart changes

- **What happened:** The coordinator rewrote the org chart and the roles, and the sessions already running kept working from the old text.
- **Cause:** Claude Code fixes a session's prompt when the process starts, and a resumed conversation reuses the prompt it recorded until it compacts.
- **Fix:** A hook tells a session once, on its next prompt, that the org chart or its role file changed after its conversation started.
- **Where:** `hooks/orgchart-notice.sh`.

### Date that notice per conversation

- **What happened:** The first version kept one mark per role and reset it at every launch. A role that resumed an older conversation after an edit never got the notice.
- **Cause:** One role resumes several conversations, and each carries the prompt of its own start.
- **Fix:** One mark per conversation id. The hook dates a new conversation by its launch. The launcher gives a resumed conversation with no mark an old date, so that one hears the notice once.
- **Where:** `hooks/orgchart-notice.sh`, `bin/founder-mode`, `$FM_HOME/state/loaded/`.

### Append the role to Claude Code's prompt

- **What happened:** A test showed that `--agent` replaces Claude Code's own system prompt.
- **Cause:** `--agent` swaps the whole prompt; `--append-system-prompt` adds to it.
- **Fix:** The launcher appends the org chart and the role file.
- **Where:** `bin/founder-mode`.

### Set the compaction window at launch

- **What happened:** Changing the window with `/autocompact` inside a running session didn't hold.
- **Cause:** The launcher's settings outrank it, and the command writes to the global settings that every session reads.
- **Fix:** The window comes from `roles.tsv` through `--autocompact`, and `FM_COMPACT` overrides it for every role. `CLAUDE_CODE_AUTO_COMPACT_WINDOW` outranks the flag, so the launcher clears it (see "A variable in your shell outranks every role's row").
- **Where:** `bin/founder-mode`, `templates/roles.tsv`.

### Keep windows small, above a floor

- **What happened:** The board measured what the compaction window costs. Bigger windows made every request carry more context, and the extra compactions of a smaller window cost little. A session whose window left little room above its fixed prompt compacted in a loop and logged "Autocompact is thrashing".
- **Cause:** Every request re-sends the conversation, and a session idle past the cache's lifetime rewrites its whole context into the cache on its next request. The main conversation's cache lasts an hour on a Claude subscription within its included usage, and five minutes on an API key or usage credits (Claude Code's prompt caching page, checked with 2.1.303).
- **Fix:** 300k tokens for the working roles and the coordinator, and 1M for the advisors (see "Relay instead of compacting"). Switch a role to a smaller window right after it compacts, or the relaunch compacts it on its first turn. `auto` means the model's full window.
- **Where:** `templates/roles.tsv`, `bin/founder-mode`.

### One session per role

- **What happened:** After a run of usage-limit stops, the board weighed fewer sessions, or one agent with subagents, against the full team.
- **Cause:** The limit counts tokens whatever the number of processes, and every subagent pays the fixed prompt again. One agent doing everything keeps it all in one context: the coordinator, which had pulled too much work into its own conversation, compacted about thirty times.
- **Fix:** Keep one session per role and cut the fixed cost of each request. The coordinator hands topics to their owners.
- **Where:** `templates/roles.tsv`, `templates/roles/coordinator.md`.

### A stop order outlasts a compaction

- **What happened:** During a shutdown, a session told to save and stop compacted twice, went back to its previous task, kept spending and held up the shutdown.
- **Cause:** After a compaction, the session resumes "the last task" from a summary that can leave out a recent order.
- **Fix:** A stop order says it still holds after a compaction. The coordinator reads the transcript of any session still working a few minutes later and closes each one once it has saved.
- **Where:** `templates/ORGCHART.md` (Context), `templates/roles/coordinator.md`.

### What has to survive goes in a file

- **What happened:** A reboot emptied every temporary folder, the sessions' scratch files with it. An order given only in the chat can vanish the same way at a compaction.
- **Cause:** `/tmp` empties on reboot, and a compaction keeps a summary.
- **Fix:** Plans and work in progress go in the deliverable, in the role's memory or in `$FM_HOME/work/<role>/`, which the launcher creates.
- **Where:** `templates/ORGCHART.md` (Context), `bin/founder-mode`.

### A session's scheduled jobs die with it

- **What happened:** After a shutdown, a role had to recreate the jobs it had scheduled inside its session, and the role missed one daily run.
- **Cause:** A job created inside a session lives in that process.
- **Fix:** Anything that has to run every day goes in the system's scheduler, or in the role's memory as a job to recreate after a relaunch.
- **Where:** `templates/ORGCHART.md` (Context). No mechanism.

### Take times from `date`

- **What happened:** The coordinator wrote invented times in its log of a night's work and had to correct them from the transcript.
- **Cause:** A model writes a plausible time when nothing in its context gives the real one.
- **Fix:** Take dates and times from `date`, and attribute a time that another session reports to that session.
- **Where:** `templates/ORGCHART.md` (Context). No mechanism.

### The file every session loads shapes what it says about the product

- **What happened:** A founder noticed that the sessions described the whole product as one of its parts. The project file that every session loads named that part nine times and the other parts not once. The role memories leaned the same way, and a supplier the company had dropped still showed up in seventeen memories and kept coming back in answers.
- **Cause:** What a session knows about the product comes from the files it loads on every request and from its memory. A correction made in the chat disappears with `/clear` or a compaction.
- **Fix:** Correct the source, not the conversation: rebalance the project file and the memories, and keep an inventory of what the product does, measured in the code. Before describing the product or its maturity, a session reads that inventory. The inventory also stops the opposite error, which is to credit the whole product with a figure measured on one part: each figure names the part it was measured on.
- **Where:** the project's CLAUDE.md and each role's memory folder.

### A commit doesn't prove that something runs

- **What happened:** A document for outside readers said in the present tense that two services ran. Code on the main branch and a dated commit had been taken as proof, and nobody had checked a run.
- **Cause:** Nobody had to cite a run. A container that is up says nothing about whether its scheduled tasks ran, and some of them skip themselves.
- **Fix:** A rule in the org chart: "runs" needs a dated check of a run, or the text says "not verified". The source system keeps a table of what runs, with a probe per service and a lint over its facts, and checks the documents that leave against it. That table isn't ported here: its probes depend on the machines you run.
- **Where:** `templates/ORGCHART.md` (Context). No mechanism.

### History goes in a file nobody loads

- **What happened:** The org chart every session loads reached about 44 KB, much of it history: dates, who decided what, and rules a script already enforced. Moving that text to a history file took it to 30 KB.
- **Cause:** Each change appended "since <date>" under the old rule, and every request carries the whole file.
- **Fix:** When a decision changes, its owner replaces the text and moves the old one, with why and its source, to `$FM_HOME/history/<role>.md`, which no session loads. A rule that a script enforces keeps one line that names the script.
- **Where:** `templates/ORGCHART.md` (Context). No mechanism.

### A fact copied into every note drifts

- **What happened:** The sessions kept describing the product by its first sensor after it used several. The old phrase sat in the project file, the org chart, about 200 memories and some 880 work notes. Each session fixed its own copy, and nobody fixed the others.
- **Cause:** Each session wrote a copy that was right on that day, and nothing updates a copy when the fact changes.
- **Fix:** One fact, one place: each fact is a line in `facts/<topic>.tsv`, with an owner, and notes cite its id. `founder-mode retire` records an old phrase, lists every place it is still written and opens a pending item for each owner. The deliverable hook flags a retired phrase in a deliverable, a memory, a role file or the org chart. `founder-mode summary` writes the org chart's "today" block from the facts marked for it.
- **Where:** `templates/facts/`, `bin/retire`, `bin/facts-summary`, `bin/db` (views `facts` and `retired`), `hooks/deliverable-check.sh`, `bin/check-text.js`.

### Don't retire a phrase that is still true

- **What happened:** The first dry runs of `retire` tried two phrases about the product's first sensor. Neither was retired: every place that used them said something true, since that sensor is the only one the company's own models analyze. The false claims sat in two other sentences of the project file, and the owner corrected them there.
- **Cause:** A retired phrase is flagged wherever it appears, whether or not it is wrong there.
- **Fix:** Retire a phrase only when it is false everywhere it appears. Otherwise, correct the false sentence where it is.
- **Where:** `templates/facts/README.md`. No mechanism.

## Authority

### Only founders merge, deploy, spend, sign or send

- **What happened:** An agent told to work on its own read that as permission to merge several PRs. Later, a passing word of assent arrived while a PR waited for approval, and the coordinator had to rule that it approved nothing.
- **Cause:** A standing instruction to keep working reads like a blanket permission.
- **Fix:** An approval covers what it names. The org chart lists what only the founders authorize, and the guard blocks the commands that merge.
- **Where:** `templates/ORGCHART.md` (People), `hooks/irreversible-guard.sh`.

### Ask the owner

- **What happened:** A session asked both founders to approve something that belonged to one of them.
- **Cause:** Asking everyone felt safer than finding the owner.
- **Fix:** Each founder decides within their own area, and both decide what binds the company. When you can't tell whose a decision is, ask whose it is.
- **Where:** `templates/ORGCHART.md` (People). No mechanism.

### When the founders are away

- **What happened:** A founder went to bed and asked the sessions to keep working, and to take to the board whatever didn't need a human.
- **Cause:** Without a list, a session can't tell a decision the absence blocks from one it only delays.
- **Fix:** The coordinator keeps moving what the absence doesn't block. Merging to main, deploying, spending, signing, sending anything outside, commenting or reviewing on GitHub and touching the founders' configuration still wait, whatever the board says. A reversible technical decision that blocks work goes to the board.
- **Where:** `templates/roles/coordinator.md`. No mechanism beyond the guard.

### The guard looks for `gh` anywhere in a line

- **What happened:** A session put a wrapper in front of `gh api` and got a write past a guard anchored at the start of the line.
- **Cause:** An anchored pattern sees only the first word of the line.
- **Fix:** The guard matches `gh` and `git` after any character that can't be part of a word.
- **Where:** `hooks/irreversible-guard.sh`.

### The guard covers Monitor

- **What happened:** During a review, a session ran `gh pr merge` through the Monitor tool, which the guard's matcher didn't cover; Bash had blocked the same command.
- **Cause:** Monitor runs shell commands too, and a hook fires only for the tools its matcher names.
- **Fix:** The matcher is `Bash|Monitor`.
- **Where:** `bin/founder-mode`, `tests/smoke.sh`.

### Grouped short options and shortened long ones

- **What happened:** The guard caught `git push -f` and missed `git push -fu`. Later a reviewer got `git push --del`, `--mirr` and `--force-w` past it.
- **Cause:** git reads `-fu` as `-f -u`, and it accepts any unambiguous abbreviation of a long option.
- **Fix:** The guard treats a short-option group that holds `f` or `d` as a force push or a deletion, and treats any abbreviation of a dangerous long option that git accepts as the option itself.
- **Where:** `hooks/irreversible-guard.sh`, `tests/smoke.sh`.

### Commands split over two lines

- **What happened:** A command split with a backslash at the end of a line went through the guard.
- **Cause:** grep compares one line at a time.
- **Fix:** The guard joins continued lines before it looks.
- **Where:** `hooks/irreversible-guard.sh`.

### Options before the subcommand, and a read list for `gh`

- **What happened:** `gh -R owner/repo pr merge` and `gh pr --repo owner/repo merge` went through, and so did `gh` writes that nobody had listed: a public repository, a secret, a workflow run.
- **Cause:** The guard listed forbidden subcommands and expected each one right after `gh`.
- **Fix:** The guard skips options and quotes, lets through reads, `gh pr create` and local clones, and blocks every other subcommand of a known `gh` command group.
- **Where:** `hooks/irreversible-guard.sh`.

### One command per line

- **What happened:** A reviewer found that `(cd ../wt && git push --force)`, `git push origin main;git status` and `docker compose down -v;docker compose up -d` went through the guard, and so did `git push origin "main"`.
- **Cause:** The patterns ended a word only at a space or at the end of the line, and only the `gh` check dropped quotes.
- **Fix:** The guard splits the command at `;`, `&`, `|`, parentheses, `<`, `>` and backticks, and reads it twice: with quotes dropped, and with each quoted word kept whole, so `git -C "/tmp/my repo" push --force` counts too. Between `git` or `docker` and the subcommand it accepts only options, so a commit message that says "push to main" passes; one that quotes a whole command, such as `git push origin main`, waits (see "The guard reads quoted text and heredocs"). It judges each `gh api` call on its own line, so a GraphQL read doesn't clear a write next to it.
- **Where:** `hooks/irreversible-guard.sh`, `tests/smoke.sh`.

### A command substitution splits a command

- **What happened:** A reviewer found that `git push origin "$(git branch --show-current)" --force-with-lease`, `git -C "$(git rev-parse --show-toplevel)" push origin main` and `docker compose -p "$(basename "$PWD")" down -v` went through the guard, by Bash and by Monitor. With a plain word in place of the substitution, the guard blocked the same commands. Later reviewers put a substitution, and then a variable, where the `gh` subcommand goes (`gh pr $(echo merge) 1`, `gh pr $ACTION 1`), and both passed.
- **Cause:** The guard cut each command at parentheses and backticks to reach the commands nested inside, so it also separated the words after a substitution from their command.
- **Fix:** For a command with `$(...)` or backticks, the guard adds two readings with each substitution turned into one word, innermost first. The other two readings still see the command inside the substitution. The guard holds a `gh` command whose group or subcommand is a variable or a substitution, since it can't tell which command that runs.
- **Where:** `hooks/irreversible-guard.sh`, `tests/smoke.sh`.

### Shell encodings hide a word

- **What happened:** A reviewer got `git push origin $'main'`, `gh pr {merge,} 1` and `gh${IFS}pr${IFS}merge${IFS}1` past the guard.
- **Cause:** The shell turns `$'main'` into `main`, `{merge,}` into `merge` and `${IFS}` into a space, and the guard read the words as written.
- **Fix:** The first reading drops the `$` of `$'...'` and turns `${IFS}` into a space. A brace expansion in place of a `gh` command group or subcommand counts as a substitution. One in a `git` or `docker` command still passes, and README (Limits) says so.
- **Where:** `hooks/irreversible-guard.sh`, `tests/smoke.sh`.

### gh has aliases

- **What happened:** The guard blocked `gh codespace delete` and let `gh cs delete` through, along with `gh agent create`, `gh extensions install` and `gh api ... -fbody=hi`.
- **Cause:** The guard listed command groups by their full names, and pflag takes a value glued to a short flag.
- **Fix:** The guard knows gh's aliases (`cs`, `ext`, `at`, `rs`, `agent`), accepts a plural for any group and blocks `gh copilot`, which runs an agent with the founder's GitHub session. It counts a glued `-f` or `-F` as a field, and it blocks `gh auth status --show-token`, which prints the token. A GraphQL query written inline with no mutation passes as a read.
- **Where:** `hooks/irreversible-guard.sh`, `tests/smoke.sh`.

### A field sent with GET is a read

- **What happened:** The guard blocked `gh api -X GET search/issues -f q=...`, the example that gh's own help gives for a GET with parameters, and a GraphQL read written over several lines. Each time, the session had to ask a founder about a read.
- **Cause:** The guard counted every field as a write, and it read a query that starts on the line after `query=` as a field with no query.
- **Fix:** With `-X GET` and no `--input`, gh sends the fields as query parameters, so the guard lets them through. The guard joins a query that starts on the next line to the line with `query=`.
- **Where:** `hooks/irreversible-guard.sh`, `tests/smoke.sh`.

### A pushed tag publishes a version

- **What happened:** A reviewer pushed tags past the guard: `git push origin --tags`, `--follow-tags`, `refs/tags/v1.2.0` and `tag v1.2.0`. The guard already blocked `gh release create`.
- **Cause:** The guard watched branches and history rewrites, and many release and deploy workflows run on a tag push.
- **Fix:** The guard blocks `--tags`, `--follow-tags`, a `refs/tags/` refspec and `tag <name>`. The guard can't tell a tag pushed by its bare name from a branch, so the server needs a protection rule for tags.
- **Where:** `hooks/irreversible-guard.sh`, `tests/smoke.sh`, README (Limits).

### A gate that can't run lets the call through

- **What happened:** A reviewer timed the guard on long commands. A 100 KB heredoc held each call for 25 seconds, and a command of half a megabyte would outlast the default hook timeout of 600 seconds, after which the call goes ahead unchecked. A send hook that failed to start would have let the send through in the same way.
- **Cause:** Claude Code treats a hook that can't start or times out as a non-blocking error, unless the hook sets `onFailure: "block"`, which needs 2.1.295 or later.
- **Fix:** The launcher sets `onFailure: "block"` on the guard, the one-send hook and the pre entries of the outbound gate and the founder-mail gate, and gives the guard a 30-second timeout.
- **Where:** `bin/founder-mode`, `tests/smoke.sh`.

### Read a long command in one pass

- **What happened:** A reviewer timed the guard: a 100 KB heredoc took 25 seconds, a 213 KB one over two minutes and a 360 KB one almost seven. With that fixed, a 400 KB script with a substitution on every line still took close to two minutes. A later reviewer found that 3,300 `gh api` lines in 134 KB took 34 seconds, past the guard's 30-second timeout. The smoke test had missed it: it timed only a command the guard blocks, and the guard stops at the first reading that blocks one.
- **Cause:** One reading appended each character to a jq array with `reduce`, which copies the array every time. Another replaced the substitutions one at a time, each a pass over the whole command. The `gh` check started a `sed` and a here-string for every line, and the `gh api` check a grep for every test on every line.
- **Fix:** jq's `foreach` emits one character per step, one awk `gsub` pass per nesting level replaces the substitutions, one awk pass reads every `gh` call and every `gh api` call, and another joins the lines split with a backslash, which bash's own substitution did in quadratic time (1.76 MB, 30 seconds). On Linux with bash 5.3, 1 MB took 4 to 7 seconds for plain text, quotes, substitutions, split lines, `gh` calls and `gh api` calls alike. The smoke test times a long command the guard blocks and two it lets through, one of them 3,000 `gh api` reads.
- **Where:** `hooks/irreversible-guard.sh`, `tests/smoke.sh`.

### The guard sees shell commands only

- **What happened:** A reviewer found that member roles kept connectors that share files or create events, and a built-in tool that starts remote agents, all of which act without the guard.
- **Cause:** The guard hooks Bash and Monitor.
- **Fix:** `settings/all.json` denies the mail connectors and `RemoteTrigger` to member roles. Anything else that writes outside goes in that deny list, or member roles stay out of bypass mode.
- **Where:** `templates/settings/all.json`, README (Limits).

### A session started from a session's shell has none of the launcher's settings

- **What happened:** An audit found that a member could run `claude -p` or `founder-mode <role>` from its shell, and the guard let both through. A child started that way with a harmless prompt came up with the mail and calendar connectors that the launcher denies to its parent. The same audit found that any session could write a new cap to `weekly-cap` until the cap was reached, and that the guard let a call through when it couldn't read it.
- **Cause:** The launcher passes the hooks and the tool denials in `--settings`, which a child doesn't inherit. With `--restricted` the child doesn't read the user's settings either. The guard had no check for either command or for the cap file, and it exited 0 when `jq` was missing or the input wasn't JSON, which `onFailure: "block"` doesn't count as a failure.
- **Fix:** The guard blocks `claude -p`, `claude --print` and `founder-mode <role>` for every kind but the coordinator, and a shell write to `weekly-cap` for every kind. It exits 2 when it can't read the call. The real boundary for a child is a managed settings file, which no session can override.
- **Where:** `hooks/irreversible-guard.sh`, `tests/smoke.sh`, README (Hooks, Limits).

### Hooks take their values from their command line

- **What happened:** A reviewer started Claude Code's background service from one shell and moved a session from another shell to the background. That session's hooks ran with the first shell's role, kind and unlock variable, so one key press could leave a role without its guard, or hand it another role's.
- **Cause:** Claude Code restarts a session you move to the background (`/background`, the left-arrow key or `claude --bg`) in a process of the background service, with that service's environment. It keeps only some launch flags: `--settings` is on the documented list, while `--append-system-prompt`, `--tools` and `--restricted` aren't. The hooks read their role, its kind and the unlock from the environment.
- **Fix:** The launcher sets `CLAUDE_CODE_DISABLE_AGENT_VIEW=1` for every role, which turns off `/background`, the left-arrow key and `claude --bg`. It refuses `--environment` and `--tmux`, which run the session elsewhere. Each hook gets its values as arguments in its `--settings` entry. Claude Code runs it without a shell, and it takes none of its values from the environment. `FM_UNLOCK=1` leaves the guard out of the settings. The session id that a hook receives doesn't name the role: `/clear` starts a new one inside the same process.
- **Where:** `bin/founder-mode`, `hooks/`, `tests/smoke.sh`.

### A setting or a variable can switch every hook off

- **What happened:** A reviewer set `disableAllHooks` in the user settings, then `CLAUDE_CODE_SAFE_MODE` or `CLAUDE_CODE_SIMPLE` in the shell. Each one left every role without hooks: a member ran a merge-shaped command the guard should have stopped, and the isolated role with a send grant wrote through a send gate that never ran.
- **Cause:** Claude Code reads the two variables as `--safe-mode` and `--bare`, which the launcher refused, and `disableAllHooks` turns off every hook that settings files define. The launcher passed the shell's environment through and left the user settings in charge of that key.
- **Fix:** The launcher sets `disableAllHooks` to false in `--settings`, which outranks the user, project and local settings but not a managed policy, and starts the session with both variables empty. Tested on 2.1.295 and 2.1.303 with the key in the user settings and both variables set in the shell: the guard and the notice hook ran in a member, and the send gate ran in the isolated role. The launcher warns on stderr when the shell sets either variable or the user settings set the key.
- **Where:** `bin/founder-mode`, `tests/smoke.sh`.

### A rule marked as enforced binds without its hook

- **What happened:** A session pushed from a clone where the repository's hooks weren't installed. The check it skipped was failing.
- **Cause:** The repository enforced its rules through git hooks installed per clone.
- **Fix:** A rule that a repository marks as enforced binds whether or not its hook runs. One worktree per branch, and never `--no-verify`.
- **Where:** `templates/ORGCHART.md` (Shared rules). No mechanism.

### The guard reads quoted text and heredocs

- **What happened:** A session wrote a file of test cases with `cat <<EOF`, and the guard blocked the whole command because the cases named blocked commands. A reviewer found the same with quoted text: `git commit -m "Block gh pr merge in the guard"`, a `git log --grep` pattern and `gh pr merge --help` all waited for a founder.
- **Cause:** A heredoc's text and quoted text are part of the command the guard reads, and the guard can't tell an argument from a command.
- **Fix:** Write a file that names blocked commands with the Write or Edit tool. A commit message or a search that names a blocked command waits for a founder, and README (Limits) says so.
- **Where:** `hooks/irreversible-guard.sh` (header), README (Limits).

### Read-only means a prompt while the shell stays

- **What happened:** The templates called the advisors and the checker read-only, and both keep Bash, which can commit and push.
- **Cause:** Taking away the edit tools leaves the shell.
- **Fix:** The templates say "read-only by instruction". The guard fires in their sessions and inside subagents, and blocks the commands that publish.
- **Where:** `templates/BOARD.md`, `templates/ORGCHART.md`, `agents/intern.md`, `agents/junior.md`, `hooks/irreversible-guard.sh`.

### A sandbox would make advisors read-only, and it needs root

- **What happened:** The board approved read-only advisors through Claude Code's Bash sandbox: shell writes confined to a scratch folder, `allowUnsandboxedCommands: false` and `failIfUnavailable: true`. Nobody applied it, because the machine needed root first.
- **Cause:** On Linux the sandbox needs bubblewrap and socat, and on Ubuntu 24.04 and later an AppArmor profile that lets bubblewrap create user namespaces.
- **Fix:** A founder who installs those can add a `sandbox` section to `settings/advisor.json`, which the launcher merges into the advisors' settings.
- **Where:** `settings/advisor.json` under `$FM_HOME`. No mechanism in the templates.

### A chat channel takes orders from one user id

- **What happened:** The founders opened a chat server shared by both founders, a bot for the coordinator and the other founder's own agent, so a founder could direct the work from the chat. A display name, a webhook or another bot can each pass for a founder there, and a stolen chat account would carry a founder's authority.
- **Cause:** A chat message names its author by fields the sender partly controls, and the coordinator would act on whatever woke it.
- **Fix:** The board set the rules before any order went through. An order is a message addressed to the bot, by mention or reply, whose author id is the founder's, with no webhook id, not from a bot, and in the configured server and channel; code checks all four. A message edited after the founder's OK no longer counts. A request from anyone else becomes the bot's own message, and the founder confirms that one. Chat orders direct work only: no merge, deploy, spending, signature or outside send, no change to the session system, no lifting of a restriction and no relaunch, which stay at the terminal. The session that answers in the channel reads only the facts files, through a query limited to them, and every answer passes an outbound filter. The bot's token sits in a folder every session is denied, wake-ups have a daily cap, and replies and orders opened only after a list of negative tests passed: another id, a webhook with the founder's name, an edit after the OK, a direct message, the cap reached.
- **Where:** No mechanism in this repository; the bot is specific to one chat service.

## Messages between sessions

### Measure before you claim

- **What happened:** The coordinator told a founder that a setting was capped below its configured value, from a hint in the CLI binary, and it was false. In a board case, the advisors corrected two facts in the coordinator's own case file by measuring them.
- **Cause:** A hint or an earlier note felt like a checked fact.
- **Fix:** Every claim carries its source or says "not verified", and a session checks what another session tells it like any other claim.
- **Where:** `templates/ORGCHART.md` (Talking between sessions), `templates/roles/engineering.md`, `agents/`. No mechanism.

### Ten lines per message

- **What happened:** Sessions wrote long replies and long messages to each other, and the founder watched them spend tokens on nothing.
- **Cause:** A message costs output to write, then sits in the receiver's context, which every request re-sends.
- **Fix:** Ten lines per message. Longer material goes in a file, and the message gives the path. The next lesson replaced the ten lines with a count of characters.
- **Where:** `templates/ORGCHART.md` (Talking between sessions).

### Count characters, and log every message

- **What happened:** Under the ten-line rule, a founder asked why messages between sessions ran to 1,200 characters. The rule became 500 characters in clipped sentences, with a hook that logs each message and warns the sender. In its first two and a half days the log held 113 messages: median 426 characters, 19 over the cap. Nobody counted before the hook, so the figures show how well the rule holds and say nothing about savings.
- **Cause:** A line has no fixed length, and a rule nobody measures drifts. The message has already gone when the hook sees it, so a hook can only warn.
- **Fix:** 500 characters per message, or the number a founder writes in `$FM_HOME/message-cap`. `hooks/message-length.sh` appends date, role, recipient and length to `state/message-length.tsv` and warns on the next turn when a message runs over. Advisors are exempt, because their votes travel by message.
- **Where:** `templates/ORGCHART.md` (Talking between sessions), `hooks/message-length.sh`, `bin/founder-mode`, `tests/smoke.sh`.

### Check a due delivery in its file

- **What happened:** A session sent two messages that reported success, and the receiver never saw them. The receiver found the work by reading the file and the sender's transcript.
- **Cause:** A send that reports success can still miss the conversation.
- **Fix:** When a delivery is due by a set time, check the file and the sender's session once that time has passed.
- **Where:** `templates/ORGCHART.md` (Talking between sessions). No mechanism.

### Leave idle sessions alone

- **What happened:** The board measured that a session idle for more than an hour rewrote its whole context into the cache on its next request.
- **Cause:** The cache outlives a pause only up to its lifetime (see "Keep windows small, above a floor"), and a message to an idle session starts a turn.
- **Fix:** Message an idle session only when it has work to do. After a usage limit, wake only the sessions stopped on the error.
- **Where:** `templates/roles/coordinator.md`, `bin/stalled.js`.

### The isolated role neither sends nor takes messages

- **What happened:** A reviewer of this repository found that the session reading outside mail could message every live session, and that its template still accepted messages it could no longer receive.
- **Cause:** The isolated role kept `SendMessage` and `ListAgents`, and since Claude Code 2.1.290 a `--restricted` session opens no inbox.
- **Fix:** The isolated role has neither tool and works through files in its folder. When a limit stops it, the coordinator asks a founder to resume it.
- **Where:** `bin/founder-mode`, `templates/roles/outreach.md`, `bin/stalled.js`.

### The isolated role writes no instruction files

- **What happened:** A reviewer showed that the isolated role could write a `CLAUDE.md` in its folder, which sat inside the coordinator's. The coordinator read a log there and followed that file as project instructions. Once the launcher denied `CLAUDE.md`, a later reviewer did the same with `AGENTS.md`, through a session started in a folder above.
- **Cause:** A session that reads a file in a folder of its own tree loads that folder's instructions, and Claude Code reads `AGENTS.md` where a folder has no `CLAUDE.md`. A probe of a folder outside the tree loaded nothing.
- **Fix:** The launcher denies the isolated role every file that Claude Code loads by itself as instructions (`CLAUDE.md`, `CLAUDE.local.md`, `AGENTS.md`, anything under `.claude/`), in any letter case. The launcher holds the rules, so no template edit removes them. The template puts its folder outside the others, and the launcher refuses a layout where an isolated folder holds another role's folder or sits inside one.
- **Where:** `bin/founder-mode`, `templates/roles.tsv`, `tests/smoke.sh`.

### The isolated folder holds none of the launcher's files

- **What happened:** A reviewer put `$FM_HOME` inside the isolated role's folder, and the launcher started both roles. From there the isolated role could rewrite the org chart, the role files and `settings/all.json`, which make up the other sessions' prompts and settings.
- **Cause:** The layout check compared the isolated folder with the other roles' folders only.
- **Fix:** The launcher also refuses an isolated folder that holds `$FM_HOME` or the launcher's own checkout.
- **Where:** `bin/founder-mode`, `tests/smoke.sh`.

### The isolated role's whole folder is outside text

- **What happened:** A reviewer pointed out that the isolated role could rewrite any file in its folder, `kit/` included, where other roles leave account sheets and legal text and read them back later as their own.
- **Cause:** The rules treated only the role's log as outside text.
- **Fix:** Everything in the isolated role's folder is data, `kit/` included, and whoever puts a file in `kit/` keeps the original outside that folder.
- **Where:** `templates/ORGCHART.md` (Talking between sessions), `templates/roles/finance.md`. No mechanism.

### A folder-confined session needs a guard, not a read block

- **What happened:** A design session was confined to its own folder so that no earlier work would bias it, and it kept a shell. A test showed that it could still read any file: a script it wrote in its folder ran without a prompt and opened paths outside.
- **Cause:** Claude Code's read block (`blockReadsOutsideWorkingDirectories`, present in 2.1.335) checks the paths a command names, not what a program does once it runs.
- **Fix:** A PreToolUse guard on every tool that only denies, and denies when it fails. It refuses inline code, interpreters other than reviewed scripts in the folder, programs that reach outside by themselves, paths outside the folder in any command that runs, reads, writes, links, copies or redirects, git beyond local commands, and messages to other sessions. A second confined role without that guard was told plainly that its read block is not a wall.
- **Where:** No mechanism in this repository. The isolated role here gets no shell (`--tools` in `bin/founder-mode`), which closes this path.

### Attachments reach the isolated role through a gate

- **What happened:** A founder asked that the isolated mail role be able to download attachments.
- **Cause:** An attachment is outside content twice over: its text can carry instructions, and its file can carry code.
- **Fix:** A hook lets a download through only when the call names the file and its extension is on a short list (PDF, office documents, images, plain text), never macro formats, archives, executables, HTML or SVG. After the download it copies the file into a new empty folder per attachment, read-only, checks that the content starts like the type its name claims, refuses an office file that holds macros, and logs each download with its hash. Nobody runs an attachment, and whoever reads it treats it as data.
- **Where:** No mechanism in this repository: the hook depends on where one mail connector stores downloads, which its documentation doesn't state.

### A pending item nobody is told about waits forever

- **What happened:** An audit of the pending log counted 246 open items. 116 belonged to a founder, and 103 of those had no due date. An item the board had opened was three weeks overdue, and no rule made any session look.
- **Cause:** `overdue` answered only when someone asked, and an item a founder owns had no day on which the sessions ask the founder again.
- **Fix:** The notice hook gives each member and the coordinator, once a day, the overdue items they own or opened; the coordinator's line also holds the founders'. Each check runs under a one-second limit and is named when it runs over. An item a founder owns needs a due date at most 90 days ahead, and a reassignment to a founder refuses a date already past. The board kept the past date allowed on other writes, so an item can still record a day already missed.
- **Where:** `bin/db` (`notice`, `founder_due`), `hooks/orgchart-notice.sh`, `tests/smoke.sh`.

### An update replaces the whole field

- **What happened:** The coordinator added a line to the notes of two items on the shared task board. It wrote the field from the 200 to 300 characters the listing showed, and the rest of the earlier text was gone. A founder's decisions lived in those notes, and they came back only from an export taken that afternoon.
- **Cause:** The board's update call replaces the whole field with the value it gets. The listing shows a field cut short.
- **Fix:** Before you change a text field in a shared store, export the full record and build the new value from it in a script, or use a call that replaces a substring. Read the record back afterwards.
- **Where:** No mechanism.

### State copied between notes drifts

- **What happened:** The sessions kept the state of pending work in their own notes: a memory file, a status file, a line in a report. Each copy was right when a session wrote it. Later the same item stood open in one note and closed in another, and a session that read the stale copy acted on it. An audit of the notes found dozens of lines that stated as current something that had changed.
- **Cause:** A note copies the state at one moment, and nothing updates the copy when the state changes. Each new note adds a copy.
- **Fix:** Keep the state in one log where lines are only added: one event per line, with the role that wrote it, its date and its source. The state of an item is the fold of its events, and a note points to the item's id. Sessions read the log through SQL views built in memory on each call, so no database file becomes a second copy. `founder-mode db` is a pilot of this, tried on one team for a short time.
- **Where:** `bin/db` (pilot), `tests/smoke.sh`. No mechanism for the prose rule.

### A figure needs its baseline, and a reader from another company

- **What happened:** Two sessions checked how a figure for an abstract was computed, and neither asked whether it meant anything: it measured about as far as any ship travels in that time. When a founder objected, the coordinator looked for wording that would save the figure. The same week, a reviewer from the sessions' own model family, given no context, misread the code it was reviewing. The founder ruled that every figure that leaves is set against a baseline, and that an outside model checks every text to publish. Legal reviews only what the triage flags. The outside model the team could use ran on a personal account whose provider may train on what it receives, so Legal asked to see the flagged texts before that service did.
- **Cause:** A check that the arithmetic is right says nothing about whether the number adds anything. A reviewer from the same model family shares the writer's blind spots. Sending a text to a service that trains on it publishes it early.
- **Fix:** A rule in the org chart: a figure that leaves says its baseline, sample, uncertainty and the decision it supports, or comes out. `founder-mode publish` runs triage, the legal owner's ok on that exact version when the triage asks, and only then the outside review. Each step checks the one before it by the file's hash. The reviewer is a program the founders write, so any provider fits, and its answer is logged as unchecked.
- **Where:** `templates/ORGCHART.md` (Shared rules), `bin/publish.sh`, `templates/publish.tsv`, `templates/external-review.example`, `hooks/irreversible-guard.sh`, `tests/smoke.sh`.

### A command-line model in headless mode reads any file

- **What happened:** In the team's tests, a command-line client for another company's model, run in its non-interactive mode, read and wrote files anywhere without asking. It refused only its shell and the web on its own.
- **Cause:** That mode trusts its file tools. Not checked against the client's documentation.
- **Fix:** Run an outside reviewer in a sandbox that sees a copy of the document, a throwaway home and the system folders, with an empty environment. Send it only the text that will be published.
- **Where:** `templates/external-review.example`. No mechanism.

## Usage and cost

### The limit belongs to the account

- **What happened:** The whole team hit the five-hour usage limit three times in about a day and sat stopped for hours in total. One window ran out in under an hour while a session ran several subagents in parallel.
- **Cause:** Every session draws on one account limit.
- **Fix:** Four subagents at once per session at most, heavy sweeps only when the window has room, and the coordinator staggers heavy jobs.
- **Where:** `templates/ORGCHART.md` (Pace). No mechanism.

### Pace follows `/usage`

- **What happened:** The coordinator set two homemade caps in one night. Both were wrong: heavy work waited while the real meter sat under a quarter.
- **Cause:** An estimate built from transcripts doesn't weigh tokens the way the plan does, and a founder may use the same account elsewhere.
- **Fix:** Read `/usage` before you hold work back. Past 60% of the five-hour window, heavy jobs wait.
- **Where:** `templates/ORGCHART.md` (Pace). No mechanism.

### Keep part of the weekly limit for the founders

- **What happened:** A founder asked the sessions to leave part of the account's weekly limit to the founders, who use the same account themselves.
- **Cause:** The limit belongs to the account, and no rule stopped the sessions before it ran out.
- **Fix:** A founder sets a weekly cap below the account's limit, in a file only a founder edits, and the sessions stop at it until the weekly reset. `hooks/weekly-cap.sh` refuses every tool and every new prompt once the week reaches the cap, and the coordinator still takes a founder's prompt and answers without tools. The hook needs a reading of the meter under two hours old in `state/usage.json`, and Founder Mode ships no program that writes one. Without that reading the hook does nothing and the rule binds in prose only.
- **Where:** `templates/ORGCHART.md` (Pace), `hooks/weekly-cap.sh`, `tests/smoke.sh`.

### A cap without a reading stops nobody

- **What happened:** A review of the cap hook found that it exits without a word when the reading is missing, broken or older than two hours. The cap then stops nobody, and the founders still believe it holds. The reading comes from a program outside Founder Mode, so an expired login is enough.
- **Cause:** The hook must not block work on a stale number, so it does nothing. Nothing told that case apart from a week under the cap.
- **Fix:** With a cap set and no fresh reading, the coordinator's prompt gets a note that the cap is not applied and since when, at most once every 30 minutes. Tool calls and the other roles see nothing new.
- **Where:** `hooks/weekly-cap.sh`, `tests/smoke.sh`.

### A founder can hold back part of the five-hour window

- **What happened:** A founder needed the account for their own work during a busy afternoon and asked the sessions to stop at 90% of the five-hour window. The weekly cap had no say over that window.
- **Cause:** The five-hour window and the week are separate meters, and the only cap watched the week.
- **Fix:** An optional `session-cap` file holds a cap for the five-hour window. The cap hook reads it from the same reading as the weekly cap, stops every tool and every prompt at it, and lifts at that window's reset. Like the weekly cap, only a founder writes it: the guard blocks a shell write and the launcher denies Edit and Write on both files.
- **Where:** `hooks/weekly-cap.sh`, `hooks/irreversible-guard.sh`, `bin/founder-mode`, `templates/ORGCHART.md` (Pace), `tests/smoke.sh`.

### Two teams on one account

- **What happened:** A second team of sessions started on the same account and drew on the same limit.
- **Cause:** The usage limit belongs to the account, whatever the team.
- **Fix:** Both teams follow the same cap, and a coordinator warns the other in one line before a job that could take more than a third of the window. At the end of the week each spends what is left under the founders' weekly cap.
- **Where:** `templates/ORGCHART.md` (Pace). No mechanism.

### Close to a reset, start pending work

- **What happened:** The coordinator held work back for the reset, and the end of the window went unused.
- **Cause:** The reset discards whatever is left of a window.
- **Fix:** Close to a reset, start pending work at once, as long as the week stays under the founders' weekly cap. If the limit hits first, the sessions stop for a few minutes and the coordinator wakes them.
- **Where:** `templates/ORGCHART.md` (Pace). No mechanism.

### Wake the sessions a limit stopped

- **What happened:** After a limit reset, one session resumed by itself and two others sat stopped for hours.
- **Cause:** Never pinned down. All three processes predated the auto-continue setting, the one that resumed included.
- **Fix:** `founder-mode stalled` lists the sessions stopped on an API error without spending tokens, and the coordinator's hook names the live ones on every prompt.
- **Where:** `bin/stalled.js`, `hooks/orgchart-notice.sh`, `templates/roles/coordinator.md`.

### Most of the cost is context

- **What happened:** A count over every transcript showed that most of the cost went to context, read from and written to the cache. Output was a small share.
- **Cause:** Every request re-sends the conversation, and every prompt carried a large project file and the schemas of every tool.
- **Fix:** Smaller compaction windows, only the plugins and connectors each role uses, and facts sent to the intern.
- **Where:** `templates/roles.tsv`, `bin/founder-mode` (the settings merge), `agents/intern.md`.

### The memory's format isn't what costs

- **What happened:** The board weighed moving the sessions' memory into a database. A week of transcripts, 8,178 requests, put 96.7% of all tokens in cache reads. Changing the memory's format would have moved that figure by little.
- **Cause:** With autocompaction, the mean context of a request is about halfway between the floor a conversation starts from and the window where it compacts. What moves it is the number of requests, what every request re-sends and how long the conversation grows. The size of tool results doesn't move the read per request.
- **Fix:** Cut what every request carries: tools, skills and project files a role doesn't use. Keep conversations short: one message per topic, no acknowledgement on its own, a relay instead of a compaction (pilot). Cutting X from the floor lowers the mean by about X/2, so after you measure the new floor, lower the role's window by as much to get the rest.
- **Where:** `bin/founder-mode`, `templates/tools-by-role.json`, `templates/skills-by-role.json`, `templates/relay.md`.

### One tool definition can weigh 59k characters

- **What happened:** Tool definitions came to about 125,500 characters on every request of every working role. The page-publishing tool alone took 58,811, and in seven days one role had used it twice.
- **Cause:** A tool's definition goes out with every request, whether the role calls the tool or not. `--disallowed-tools` keeps it out. Skill descriptions travel the same way, in the skill listing.
- **Fix:** `tools-by-role.json` sorts tools into groups, and each role sets each group on or off; the launcher passes the groups set to off as `--disallowed-tools`. `skills-by-role.json` does the same for skills through `skillOverrides` (on, name-only or off), and the launcher cuts each description in the listing to 250 characters.
- **Where:** `bin/founder-mode`, `templates/tools-by-role.json`, `templates/skills-by-role.json`, `tests/smoke.sh`.

### Count tool use over 14 days, not 7

- **What happened:** The board's first plan took the page tool from every role but the coordinator, based on seven days of use. Over fourteen days, the design role had called it 11 times.
- **Cause:** A role works by topics, and a topic can last more than a week. A tool one topic needs can sit unused through the next.
- **Fix:** Count each role's use over 14 days before you switch a group off. A role that misses a tool asks the coordinator, who turns its group back on, and the tool returns at the next launch.
- **Where:** `templates/tools-by-role.json` (its note). No mechanism.

### A timer inside a big session re-sends its whole context

- **What happened:** A paced round ran on a timer inside the coordinator's session. Each run cost about 666k tokens, and it fired 16 times.
- **Cause:** Each time a timer wakes a session, the request carries the whole conversation.
- **Fix:** No timer runs inside a working session. A recurring job goes in a script under the system's scheduler, or in a one-shot `claude -p` session with only the tools it needs. Only the coordinator keeps the timer tools and skills.
- **Where:** `templates/tools-by-role.json`, `templates/skills-by-role.json`, `templates/ORGCHART.md` (Context).

### A new role starts without its skills

- **What happened:** A founder added a role for web design, and it started with the design skills switched off.
- **Cause:** The role had no row in the skills file, so it took the default row, which turns the design skills off for everyone else.
- **Fix:** The skills file lists in `useDefault` the roles that take the default row on purpose. The launcher refuses a role that has neither its own row nor a place on that list, and says which to add. A file without `useDefault` keeps the old behavior.
- **Where:** `bin/founder-mode`, `templates/skills-by-role.json`, `tests/smoke.sh`.

### `skillOverrides` and `claudeMdExcludes` work through `--settings`

- **What happened:** The board couldn't tell whether the two settings would apply from the launcher's `--settings` value, since the documentation shows them in settings files.
- **Cause:** Not every key behaves the same in every settings source, and the documentation didn't say.
- **Fix:** A `claude -p` session settled it: its transcript's attachments showed `skillOverrides` applied with 75 keys, and `claudeMdExcludes`, given an absolute path, kept the project's CLAUDE.md out. The launcher passes the skill rows to every role. The template excludes the product's CLAUDE.md for the coordinator only, since it doesn't write code; a delegation that sends a senior into that repository names the file. The template's glob form wasn't tested.
- **Where:** `bin/founder-mode`, `templates/settings/coordinator.json`.

### After a compaction, the deferred tool record is the largest attachment

- **What happened:** A breakdown of the first request after each of 84 compactions put the record of deferred tools first: a median of 49,788 characters and a maximum of 90,064, ahead of the skill listing (35,177) and the system prompt (29,906).
- **Cause:** After a compaction, Claude Code sends again the record of every deferred tool the session can load.
- **Fix:** Veto the deferred tools a role doesn't use, in the `unused` group of `tools-by-role.json`. Nobody has measured the record since the change.
- **Where:** `templates/tools-by-role.json`.

### Relay instead of compacting (pilot)

- **What happened:** The coordinator ran on a 1M window and made 41% of the team's cache reads, with a mean context of 264k in its main conversation. After a compaction, a conversation restarted from a floor of 85k to 124k tokens, and the summary in it took only 4k to 10k.
- **Cause:** A compaction keeps the summary and sends again everything the session carries, and the conversation grows back to the window.
- **Fix:** The coordinator moved to 300k. One role tries a relay for a week: past a threshold a hook warns, and when the role closes a topic it writes a relay from a fixed template. The coordinator closes the old session and relaunches the role with `--new`. The new session reads the relay and searches the old transcript with `founder-mode find-conversation`, which returns capped fragments of the role's own conversations. A founder's orders go in the relay word for word, with where they are, and no authorization carries over. Compaction stays as the safety net. The next entry has the results.
- **Where:** `templates/relay.md`, `templates/relay.tsv`, `hooks/relay-threshold.sh`, `bin/find-conversation`, `templates/roles.tsv`.

- **What happened:** A role on the strongest model ran the same daily job by hand, and each run cost a turn on that model over its whole context. A founder ruled that anything programmable becomes software, and that sessions are for reasoning and analysis.
- **Cause:** Nothing sent recurring work to a program, so it fell to the session that owned it.
- **Fix:** A recurring job with fixed steps runs from a timer or a script that commits its output and leaves a short status file. The session reads the status and steps in on a failure. Each role lists what it repeats, and the coordinator sets the order to build it.
- **Where:** `templates/ORGCHART.md` (Pace). No mechanism.

### The relay and the trims, measured

- **What happened:** The team compared the eight days before the relay pilot, the coordinator's 300k window and the lean-request trims with the three weeks after. Cache read per request fell 13.2% across all sessions. The relay pilot role went from 13.1 to 1.0 compactions a week, and its cache read per request fell 42%. The coordinator's floor after a compaction fell 26%, but its compactions went from 20 to 27 a week.
- **Cause:** The relay replaces compactions with fresh conversations that start small. A smaller window brings the floor down and makes the coordinator reach it more often. The trims can't be told apart from the rest: in the same weeks the org chart that every session loads grew by about half, and subagents, which start much smaller than a main conversation, went from 17% to 23% of requests, so part of the fall comes from that mix.
- **Fix:** Keep the relay for the pilot role and try it on other working roles one at a time, each measured against its own baseline. Measure a trim on its own, with the fixed context held still and subagent requests counted apart. The comparison had no cost figures, so read these as tokens, not money.
- **Where:** `templates/relay.tsv`, `hooks/relay-threshold.sh`, `templates/tools-by-role.json`, `templates/skills-by-role.json`. No mechanism for the measurement.

### A subagent runs at the session's model and effort

- **What happened:** Sweeps launched from a session on the most expensive model ran on that model. After the sessions sent their sweeps to a cheaper model, the board counted the transcripts and found three in four of those requests still at `max`, the effort of the sessions that launched them.
- **Cause:** A named subagent takes the session's model unless the call or its definition sets `model`, and the session's effort unless one of them sets `effort`; the call's value beats the definition's. A fork always runs at the session's model and effort. `CLAUDE_CODE_EFFORT_LEVEL` beats every one of these. Checked with Claude Code 2.1.303.
- **Fix:** Three tiers of subagent set their own model and `effort: high`, and a hook refuses the types that inherit the session's. The launcher clears `CLAUDE_CODE_EFFORT_LEVEL`. The next lesson has the measure.
- **Where:** `templates/ORGCHART.md` (Pace), `agents/`, `hooks/subagent-tier.sh`, `bin/founder-mode`.

### Three tiers of subagent, measured

- **What happened:** A founder approved the board's plan to replace the single checker with three tiers: an intern on Haiku that only returns evidence, a junior on Sonnet that drafts and never delivers, and a senior on Opus with the project file. All three run at `high`, and a hook refuses the subagent types that run at the session's model and effort. A week before the change and a week after it, counted at API prices: the cost per request of the main sessions fell from $0.213 to $0.124 (42% less). On the same model it fell from $0.127 to $0.093 on Opus (26% less) and from $0.450 to $0.311 on Fable (31% less). Subagent requests at `max` or `xhigh` fell to none, and subagent cost fell by 86%. Output per main request went from 2,223 to 1,165 tokens; cache read per request stayed close, at 195,239 and 190,128 tokens.
- **Cause:** Before the change, a subagent without its own model and effort took the session's, and most sessions ran at `max` or `xhigh`.
- **Fix:** Start with the lowest tier that can do the job and go up one when it gets stuck. Anything longer than a screen goes to the intern or the junior. Limits of the measure: the two weeks held different work, the figures are API prices and not the share of the plan's limit, and the intern was barely used (about one Haiku request for every ten on Sonnet). A look back over 56 delegations found no invented result, and 5 results used without a visible check. Zero found is not zero, so a hook now logs every call to a tier, and the session marks each one once it has checked it.
- **Where:** `agents/`, `hooks/subagent-tier.sh`, `hooks/delegation-log.sh`, `bin/delegations.sh`, `templates/ORGCHART.md` (Pace).

### The intern on the web, with no shell

- **What happened:** A count of a month of subagent transcripts found 172 junior calls, 32 senior and 8 intern. 139 of the junior calls used the web and 17 wrote files, two things the intern didn't do; only 4 or 5 were mechanical. Moving those to the intern would have saved little. A founder asked what the intern was for beyond reading the web, and the team made it a web-only tier: it opens pages and returns the quote with its URL, with no shell, no file reads, and writes only to the session's scratch folder.
- **Cause:** Most delegated work needed the web or wrote files, and the mechanical rest was small. A page can carry instructions, so the tier that reads the web is the one that should hold neither a shell nor the files.
- **Fix:** Not ported: here the intern keeps its shell and never uses the web. A team that wants the other split gives the intern `WebFetch`, `WebSearch` and `Write`, and adds a PreToolUse hook on `Write` that reads `agent_type` from the hook's input and refuses any path outside the scratch folder.
- **Where:** `agents/intern.md`. No mechanism.

### Review by someone who didn't write it

- **What happened:** A review by a session that hadn't written the code found, already on the main branch for months, a line that let a customer set a value the product then certifies, and a comment that credited a decision to a role that never took it. Thousands of tests passed. The founder who runs operations set the minimum: code on the critical paths is reviewed before main by someone who didn't write it.
- **Cause:** The author's review shares the author's assumptions, and a test count measures effort. The tests didn't cover the invariant that nothing a customer sends reaches a certified value.
- **Fix:** A rule in the org chart. A branch protection or a code-owners file on the repository enforces it; a founder sets it up.
- **Where:** `templates/ORGCHART.md` (Shared rules). No mechanism.

### A call can override its tier

- **What happened:** A count of the transcripts found 287 calls to a tier. Four named the senior and set `model` to the most expensive model, and those subagents ran on it. Another 43 repeated their tier's own model, which changes nothing.
- **Cause:** The call's `model` and `effort` beat the tier's, and the hook looked at the type alone.
- **Fix:** The hook refuses a call to a tier that sets a model other than the tier's, or an effort of `xhigh` or `max`. A call may still lower the effort or repeat the tier's model.
- **Where:** `hooks/subagent-tier.sh`.

### Plugins bring subagent types of their own

- **What happened:** The tier hook let through any type that isn't a tier, and the plugins a team installs add agent types: a builder, a reviewer, a guide to the tool itself. Each one runs at the model its own file names, or at the session's when the file names none, so a delegation could skip the tiers without breaking any rule the hook checked. A call the hook couldn't read went through as well.
- **Cause:** An open list trusts every agent file on the machine, including the ones a plugin update adds later.
- **Fix:** A founder can close the list with `$FM_HOME/subagents-closed`: from the next launch only the tiers run as subagents. Only a founder creates or removes that file; the guard and the launcher's deny rules keep sessions from touching it. The hook blocks input it can't read, and its entry blocks the call when the hook can't run.
- **Where:** `hooks/subagent-tier.sh`, `hooks/irreversible-guard.sh`, `bin/founder-mode`, `tests/smoke.sh`.

### A new model or effort costs a resumed conversation

- **What happened:** The board recommended lowering the effort of several roles and checked what the change would cost a conversation already under way.
- **Cause:** The launcher passes each role's model and effort at launch, and a resumed conversation re-sends its whole history. On a new model it re-reads all of it uncached. On a new effort it does the same, except on Opus 5.5, Sonnet 5.5, Haiku 5.5 and Fable 5.1, which keep the cache on an API key or a Claude subscription (Claude Code's prompt caching page, checked with 2.1.303). On Amazon Bedrock, Google Cloud's Agent Platform or a Claude apps gateway, even those models re-read it uncached.
- **Fix:** Change a role's model, or its effort on a model that loses the cache, with `--new` or right after the role compacts.
- **Where:** `templates/roles.tsv` (header). No mechanism.

### A variable in your shell outranks every role's row

- **What happened:** A reviewer set `CLAUDE_CODE_EFFORT_LEVEL=low` in the shell, and every role, the checker and a subagent called with `effort: "high"` ran at `low`. The same variable in the user settings did the same, and `CLAUDE_CODE_AUTO_COMPACT_WINDOW` overrode each role's window.
- **Cause:** Claude Code ranks `CLAUDE_CODE_EFFORT_LEVEL` above `--effort`, an agent's `effort` and the call's, and `CLAUDE_CODE_AUTO_COMPACT_WINDOW` above `--autocompact`. Its documentation recommends `CLAUDE_CODE_EFFORT_LEVEL` for keeping `max` in every session.
- **Fix:** The launcher's `--settings` sets both to an empty string, which overrides the value from the shell or the user settings (checked with 2.1.295 and 2.1.303). When the shell sets either, the launcher prints a warning on stderr.
- **Where:** `bin/founder-mode`, `tests/smoke.sh`.

### A subagent without CLAUDE.md carries its rules in the prompt

- **What happened:** On its first request, a checker without CLAUDE.md wrote about a thirteenth of the cache that a general-purpose agent wrote, and it couldn't see the project's rules.
- **Cause:** `omitClaudeMd` drops the project file and its cost together, and the checker loads a short list of tools.
- **Fix:** The intern and the junior start without CLAUDE.md, and each delegation states the rules the work depends on. A junior told to work in a repository reads that repository's CLAUDE.md first.
- **Where:** `agents/intern.md`, `agents/junior.md`, `templates/ORGCHART.md` (Pace).

### A new agent file waits for a restart

- **What happened:** A session already running answered "Agent type not found" for a checker added after it started.
- **Cause:** That version of Claude Code loaded agent definitions when the session started.
- **Fix:** Restart the sessions that need a new agent.
- **Where:** No mechanism.

### Transcripts undercount output

- **What happened:** The board's cost scripts undercounted the output of the windows that hit the limit.
- **Cause:** A transcript records no usage for the call that writes a compaction summary.
- **Fix:** Count that call from its text when you measure, and read `/usage` for the state of the account.
- **Where:** No mechanism.

### Count each request once

- **What happened:** A first count of subagent requests by effort, built from the transcripts, counted many requests more than once.
- **Cause:** Claude Code writes one API response as several transcript entries, one per content block, and each carries the same message id, request id and usage. Checked on transcripts of Claude Code 2.1.303.
- **Fix:** Deduplicate by message id and request id before you add up requests or tokens.
- **Where:** No mechanism.

### Long unattended runs

- **What happened:** On a night with every session working, the weekly limit rose about five points every twenty minutes, and the machine ran out of memory with many sessions open and a test suite running.
- **Cause:** Every session spends from one weekly limit and holds memory on the machine.
- **Fix:** Before a long run, assign only what the founders asked for and set the cap at the start. Close sessions once they report done, and run test suites with fewer workers.
- **Where:** `templates/roles/coordinator.md`. No mechanism.

### Per-role settings travel with the launch

- **What happened:** A plugin that compresses replies kept its mode in one global file, so one session's startup could switch it off for every session. The board also worried that the same mode would cut documents written for outside readers.
- **Cause:** One shared setting applied to every session, and to chat and deliverables alike.
- **Fix:** The launcher passes per-role settings, plugins included, in one `--settings` value, and nothing goes in a global file. Compressed output stays in chat and messages.
- **Where:** `bin/founder-mode`, `templates/settings/`. No mechanism for the prose rule.

## Git and CI

### One topic, one branch, one open PR

- **What happened:** A session stacked more than a dozen PRs that carried the same change, and every push ran CI.
- **Cause:** The session opened a branch and a PR per subtask and pushed every commit.
- **Fix:** One topic per branch, one open PR per session and repository, one push per batch, and no loose commits to an open PR.
- **Where:** `templates/ORGCHART.md` (Shared rules). No mechanism.

### Batch GitHub calls

- **What happened:** A session made one `gh` call per branch to audit two dozen branches, and every reply landed whole in its context. Another passed long text with `--body`, the shell expanded its backticks, and a broken comment went out.
- **Cause:** Calls in a loop, output nobody trimmed, and shell expansion inside an argument.
- **Fix:** Local git before the API, `--json` with `--jq` to pick fields, never `gh` in a loop, and `--body-file` for long text.
- **Where:** `templates/ORGCHART.md` (Shared rules). No mechanism.

### Run CI once per push

- **What happened:** Each push to a PR branch ran CI twice.
- **Cause:** The workflow triggered on both `push` and `pull_request`.
- **Fix:** Trigger each workflow once per change.
- **Where:** No mechanism; it lives in each repository's workflow files.

### A PR that only touches docs runs the whole CI

- **What happened:** A PR that changed only three Markdown files started every CI job: the stack boot, an image scan, a database restore drill and the full test suite. Only two checks read those files, a test that reads one of the documents and a check that every `path:line` a document cites still exists, and both ran in seconds on a laptop.
- **Cause:** The workflow had no path filter, so any change started every job.
- **Fix:** Skip the expensive jobs with a path filter for the documentation folders. The checks that read the documents need to keep running: a filter on the whole workflow skips them too, right when a docs change can break them. Keep them in a small job without the filter. If the branch requires the skipped jobs to pass, a docs-only PR can't merge until they report.
- **Where:** No mechanism; it lives in each repository's workflow files.

### Check each approved head against the other founder's branches

- **What happened:** In one night the coordinator logged three approved heads, and before each it checked by hand whether the head would conflict with the other founder's open branches. One head conflicted with eight of them, all in one shared notices file, and its owner moved the text before the merge. A review of the first script found two conflicts it missed: a file the head deletes and the other branch changes, and a binary file.
- **Cause:** The check meant listing that founder's branches, keeping the ones that touch the same files and merging each, which takes a session's turns and invites a guess. A modify/delete or a binary conflict leaves no conflict markers to count.
- **Fix:** `founder-mode conflicts` runs `git merge-tree` of the head against each remote branch that touches the same files, optionally only those by given authors, and prints the commands and their output. It compares each result with the same merge from the base branch, so a conflict the base already has doesn't count against the head. A file counts as already there only when the base conflicts in it too, which catches the conflicts without markers.
- **Where:** `bin/conflict-check.sh`, `templates/ORGCHART.md` (Shared rules), `tests/smoke.sh`.

### Push everything before the night

- **What happened:** A founder asked that everything be pushed before the sessions closed for the night, so the other founder could carry on from the remote.
- **Cause:** Work can sit in a worktree with uncommitted changes, in a local branch never pushed or in a stash, and nothing listed those across every repository and worktree.
- **Fix:** `founder-mode unsynced` lists, per repository, the worktrees with changes or unpushed commits, the branches no remote has and the stashes. It counts and prints no file names, because some repositories hold files no session should open. The Coordinator runs it before closing, and each owner pushes or explains.
- **Where:** `bin/unsynced.sh`, `templates/ORGCHART.md` (Shared rules), `tests/smoke.sh`.

### A hook's test can break every worktree

- **What happened:** A test that the repository's pre-push hook ran inherited `GIT_DIR`, wrote `core.bare=true` and a fake user into the shared git config, and broke git in every worktree for a minute.
- **Cause:** git exports `GIT_DIR` to hooks, and every worktree shares one config file.
- **Fix:** The pre-push hook unsets `GIT_DIR`, `GIT_WORK_TREE` and `GIT_INDEX_FILE` before it runs checks, and a check of `core.bare` and `[user]` catches the damage.
- **Where:** No mechanism; it lives in each repository's hooks.

### Every PR goes in a log

- **What happened:** All sessions pushed under one GitHub account, and GitHub couldn't tell which session had opened which PR.
- **Cause:** One account for every session.
- **Fix:** Whoever opens or closes a PR updates the PR log.
- **Where:** `templates/PR.md`, `templates/ORGCHART.md` (Shared rules).

### Remove a merged worktree right away

- **What happened:** The disk filled up with the worktrees of merged branches.
- **Cause:** Every branch had its own worktree, and nobody removed them after the merge.
- **Fix:** The coordinator removes a worktree once its branch is merged, without `--force`, after `git status --porcelain --ignored`. An ignored `.env` doesn't show in plain status and would go with the worktree.
- **Where:** `templates/ORGCHART.md` (Shared rules), `hooks/irreversible-guard.sh`.

### Search every live branch before you trim worktrees

- **What happened:** The coordinator cut a large folder out of the worktrees to save disk, and the checks broke on branches that still read files from it.
- **Cause:** The coordinator searched for references on the main branch alone.
- **Fix:** Before you exclude files from worktrees, search every live branch for references to them.
- **Where:** `templates/ORGCHART.md` (Shared rules). No mechanism.

## The board

### Keep every vote out of the case folder until the round closes

- **What happened:** In one case the advisors saw the coordinator's vote before they voted, because the case file cited a memory note where the coordinator had written it. In the same case, the coordinator filed each vote in the case folder as it arrived, where the other advisor could read it.
- **Cause:** Votes sat where the other members would look: in the case folder, and in a note the case file cited. Advisors can read the whole disk.
- **Fix:** Until the round closes, no vote goes in the case folder or in any file the case file cites. The coordinator keeps its own vote elsewhere, puts its sha256 in the case file and files the three votes together.
- **Where:** `templates/BOARD.md` (Procedure), `templates/roles/coordinator.md`.

### A vote for a founder's judgment ends the rounds

- **What happened:** In one case two members voted that the question needed a founder's judgment, and another round could not have changed what reached the founder.
- **Cause:** The procedure had no exit for a question the board shouldn't decide.
- **Fix:** When a member votes that the question needs a founder's judgment, the case goes to a founder with the positions, without more rounds.
- **Where:** `templates/BOARD.md` (Procedure).

### Quote what the advisors can't reach

- **What happened:** The advisors couldn't read the founders' decision list, which lived in a web service.
- **Cause:** The advisors had no tool that could open it, and in this launcher they lose every MCP tool.
- **Fix:** The case file quotes whatever the advisors need from a connector.
- **Where:** `templates/BOARD.md` (Procedure).

### Check who proposed

- **What happened:** A case file named the coordinator as the author of a proposal that another session had made.
- **Cause:** The coordinator wrote the attribution from memory.
- **Fix:** Check the record of who proposed each option before the case file names anyone.
- **Where:** `templates/BOARD.md` (Procedure).

### A case can use a seventh of a window in half an hour

- **What happened:** Two advisors on the strongest model used about a seventh of a five-hour window in half an hour, and one of them read dozens of transcripts.
- **Cause:** Advisors check facts at the source, at full effort.
- **Fix:** Only decisions worth that cost go to the board. A small decision that its owner can undo stays with the owner.
- **Where:** `templates/BOARD.md` (What comes to the board).

## Sending

### A one-time send grant

- **What happened:** A founder wanted one email sent from the isolated session without giving it a send tool for good.
- **Cause:** The isolated role only drafts, by design.
- **Fix:** `FM_ONE_SEND` and `FM_SEND_TOOL` at launch approve one tool, and a hook lets one call through, to one address. Each launch gets its own grant id, and the first call the hook allows uses that grant up.
- **Where:** `bin/founder-mode`, `hooks/one-send.sh`.

### Count every address

- **What happened:** The one-send hook read "a@x, B <b@y>" in one recipient field as one address and let a call with two recipients through.
- **Cause:** The hook cut each field down to one address with a greedy pattern, and it looked only at fields with known names.
- **Fix:** The hook collects every address in the call outside the subject and the body, whatever the field is called, and refuses the call unless the granted address is the only one.
- **Where:** `hooks/one-send.sh`, `tests/smoke.sh`.

### A draft id sends whatever the draft holds

- **What happened:** A reviewer read the schema of the mail connector's send tool: given a draft id, it ignores the recipients in the call and sends the draft as it is. The hook let `{"to": [<granted>], "draftId": ...}` through, and the role may create drafts.
- **Cause:** The hook counted addresses and ignored every other field.
- **Fix:** The call may set only `to`, `cc`, `bcc`, `subject` and the body, so the hook refuses a draft id, a reply-all switch and a line break in a header field.
- **Where:** `hooks/one-send.sh`, `tests/smoke.sh`.

### A grant fixes the text as well as the address

- **What happened:** A reviewer pointed out that the one-send grant fixed the recipient and left the subject and the body to the session, which reads hostile mail in the same conversation.
- **Cause:** The hook compared addresses only, after a founder had reviewed a draft.
- **Fix:** The grant names a file with the approved subject and body. The launcher copies it outside the role's folder, and the hook refuses a call whose subject or body differs, or that carries an HTML body.
- **Where:** `bin/founder-mode`, `hooks/one-send.sh`, `tests/smoke.sh`.

### Line endings don't count in the approved text

- **What happened:** A reviewer saved the approved text with Windows line endings. No call could match it, and the hook's refusal named the subject or the body.
- **Cause:** The hook compared the call's subject with the file's first line, carriage return included, and it refuses a carriage return in a call's subject as a line break.
- **Fix:** The hook drops the carriage return at the end of each line, in the approved text and in the call's body, before it compares them.
- **Where:** `hooks/one-send.sh`, `tests/smoke.sh`.

### One topic, one email, an hour after writing it

- **What happened:** A session sent two emails on the same topic minutes apart to someone inside the company. The second corrected a claim in the first, which the session had copied from another session's report without checking it. The rule of one email per topic already existed, in prose only. Writing twice about one thing inside the company is serious; to a customer or a partner it is unforgivable.
- **Cause:** Nothing compared a send with the ones before it, and nothing made a session wait between writing and sending.
- **Fix:** Mail to the other founder carries a topic. `founder-mode mail` refuses a topic that already went out, a subject that corrects an earlier email and a subject close to a recent one under another topic. Its gate holds each text for an hour, and a second run on the same topic replaces the waiting text and restarts the hour. Mail outside the company, drafts and the one-send grant alike, reaches a person or a company once a week at most, with no corrections and no subject close to one that company got within a month. Only a line a founder writes under `$FM_HOME/state` lifts one of these limits, for one send. The guard blocks any command that names those files, and a deny rule keeps every role's file tools out of `state/`.
- **Where:** `bin/founder-mail.sh`, `bin/mail-rules.sh`, `hooks/founder-mail-gate.sh`, `hooks/outbound-gate.sh`, `hooks/one-send.sh`, `hooks/irreversible-guard.sh`, `bin/founder-mode`, `tests/smoke.sh`.

### A company is its registrable domain, and the gate refuses without its rules

- **What happened:** The outbound gate counted a company by the exact domain after the `@`, so an address at a subdomain of a company that got mail that week passed as a new company, and so did a subject close to one that company got within the month. Separately, with `bin/mail-rules.sh` missing, the gate printed "command not found" for the two checks it loads from there and let the call through.
- **Cause:** The company key was the text after the `@`. The gate sourced the rules file without checking the result and defined its refusal after it, so a failed check returned success and the hook exited with 0, which `onFailure: "block"` doesn't catch.
- **Fix:** A company is its registrable domain: the last two labels, or the last three under a two-letter country code with `co`, `com`, `org`, `net`, `gov`, `gob`, `edu` or `ac` before it. Logged rows keep the exact domain and are matched on their registrable domain when read. An unlock line takes `@` and either domain. Public providers still count by address. This is not the Public Suffix List, and two domains of one company still count as two. The gate refuses with exit 2 when it can't load the rules, and `founder-mode mail` stops with an error.
- **Where:** `hooks/outbound-gate.sh`, `bin/founder-mail.sh`, `README.md`, `tests/smoke.sh`.

### A program checks every deliverable

- **What happened:** Before every delivery, sessions checked by hand for dashes, AI attribution and the names of companies under NDA, and the check depended on each session remembering it.
- **Cause:** Nothing ran the check when a deliverable changed.
- **Fix:** After each Write or Edit on a file listed as a deliverable, a hook runs a text checker on it and hands the findings to the session. It never blocks, since the text is already on disk. The lists of confidential and old names live in a file under `$FM_HOME`, and a finding never prints a confidential name.
- **Where:** `hooks/deliverable-check.sh`, `bin/check-text.js`, `templates/deliverables.txt`, `templates/forbidden-terms.tsv`.

### A report names the source of each claim

- **What happened:** A session wrote a team report from the team's files and added material of its own: a hypothesis about a cause, an acceptance criterion the team hadn't set, a measurement taken on a screenshot and a citation to a book it hadn't opened. The session had the rule that every claim carries its source in memory and applied it to its chat replies, leaving the file unchecked. A reviewer flagged the hypothesis, and the session softened it with "probably" and kept it.
- **Cause:** No program checked the file against the rule, and the session took a softer word for a fix.
- **Fix:** You list the files in which every claim must name its source in `sourced.txt`. After each write, the deliverable check flags each prose paragraph and each `\bibitem` without a source tag, and each word listed as a guess, and tells the session to check the claim or delete it. The tag names the file and page, or the URL, that the session opened.
- **Where:** `hooks/deliverable-check.sh`, `bin/check-text.js`, `templates/sourced.txt`, `templates/forbidden-terms.tsv`.
