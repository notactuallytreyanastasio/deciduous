# Changelog

## [1.2.0] - 2026-12-03

A graph written by following the shipped instructions could not say what was open: on this repository's own, 1,462 of 1,477 nodes were `pending`, 499 of them outcomes and observations, and `pulse` printed 1,991 lines under "Active Goals". Reported against 0.16.0 in #208; still true in 1.1.0.

### Changed
- **An outcome or an observation is born `completed`.** They record what already happened. Everything else is still born `pending`. An action a transcript import derives is born `completed` too: the edit or commit happened. The CLI, the local MCP server and the graph server's `add_node` agree; the server's `log_observation` and `capture_conversation_turn` wrote observations as `active`, which never closed either. A status given explicitly still wins.
- **`pulse` lists open work.** "Open Goals" are goals that are `pending` or `active`, most recently touched first, each with its open descendants and a count of the closed ones. Ten goals and eight descendants each by default (`--goals`, `--children`, `--all`); orphans and coverage gaps are capped at fifteen and limited to open nodes. `--json` is never cut and gains `closed_children` and `last_activity` per goal. On this repository: 142 lines.

### Added
- **An experimental evidence-preserving projection for `ask_graph`.** Opt in with `evidence_mode: "preserve"`, alongside either `detail` setting. Candidate filtering still follows `include_retired`, but the supporting context keeps retired notes, identifies each neighbor by `change_id`, type and status, and retains edge types and rationales. Lean context prioritizes choice, dependency and revisit evidence before its five-edge cap. Responses distinguish candidates from supporting evidence, report context omissions and description truncation, and supply expansion arguments. Applicability is explicitly not inferred. Existing callers keep the existing response format and defaults.
- **`mix deciduous.evidence_eval` compares full, lean and preserve reads on an external snapshot.** It imports live nodes and edges into one disposable local test workspace, runs fixed external questions, then rolls back. The report measures required node and edge availability, exact text facts, UTF-8 response bytes and recovery through `show_node` calls for IDs actually disclosed by the response. It does not fetch missing gold IDs. Deleted records and excluded documents/themes are reported, original timestamps are required, and output stays outside the source repository. Semantic correctness remains unassessed and requires human review.
- **A proposed query and completion contract** in `docs/QUERY_SEMANTICS.md` separates work completion, decision applicability and query relevance. Typed relationships, scope, conflicting evidence and acceptance rules must support an answer or a completion proposal; graph reachability alone does not authorize closing work.
- **`deciduous nodes --status <s>`, `--open`, `--json`.** `--open` is `pending` or `active`. `--json` prints an array with `metadata` as an object, not the escaped string `graph` carries. `--type` is accepted for `--node-type`, which the documents have always written. A status or type nothing can have is an error, not "No nodes found".
- **`deciduous audit` with no action reports what drifted**: statuses no command accepts, outcomes and observations still open, open actions that carry a commit, open goals with an outcome and nothing open beneath them, nodes with no edge, option -> decision edges typed `leads_to`. `--close-records` and `--close-committed` apply the two fixes that need no judgement (`--dry-run` lists them; without a terminal, `--yes` is required). `--json` for the report.
- **The instructions teach closing.** The trigger table every harness gets (Claude Code, OpenCode, Windsurf; local and remote) gains a status row, the six statuses with what each means, and when to use `chosen`, `rejected`, `blocks` and `enables` instead of `leads_to`.

- **`deciduous init --no-server`** (and `remote setup --no-server`, and a fifth choice in the setup menu): the graph lives in `.deciduous/graph.json`, committed with the code, and nothing is installed or run. The choice is written to `.deciduous/config.toml` as `[graph] server = "none"`, so `update` stops asking, `init` and `update` no longer exit 1 without a terminal on such a project, and writes stop printing the "no shared server" note. A project that never chose still gets the note. `DECIDUOUS_NO_SERVER=1` is unchanged and remembers nothing.

- **A session imports itself.** `init` and `update` add a `SessionEnd` hook to `.claude/settings.json` that runs `deciduous transcript import --hook`: Claude Code hands the hook the session's `transcript_path` (checked against 2.1.325), and the goal, actions and outcomes of the session are in the graph when it ends, whether or not the agent logged anything. `--hook` prints nothing on stdout and always exits 0. `[transcript] auto_import = false` in `.deciduous/config.toml` turns it off: `--hook` reads it and imports nothing, so a hook entry in a `settings.json` somebody else committed does nothing, and `update` neither adds the entry nor writes it into a `settings.json` it creates. This is not one of the logging hooks 1.0.3 removed: those blocked edits until the agent logged; this asks nothing of the agent.
- **The import defers to what the agent logged, and "ok do it" is not a goal.** Three things the review of the import found. (1) A goal the agent logged was matched to a prompt by its words and its time alone, so a second session sent the same words in the same minutes hung its work under it too. A goal is now a prompt's only when that session's transcript shows a goal being logged in that turn: by the id in `Created node 12 (type: goal, ...`, else by the words, and never when another session's derived work is already under it. (2) An agent that logged its own actions and outcomes got each twice, its "Add the status column" beside a derived "Edited src/db.rs". In a turn where the agent logged an action the import derives no action, and the same for outcomes; this session's transcript reports `70 actions and outcomes the agent logged itself not derived again`. It is per kind and per turn: a turn with a logged action and no logged outcome still gets its test runs with their exit, and a turn with one logged outcome gets none of them. (3) "ok do it", "sure" and "retry" became goals of their own. A prompt of at most six words, all from a fixed list of go-ahead words, is joined to the prompt before it: the goal is the ask, and the go-ahead is kept in `metadata.follow_ups`.
- **A prompt is a goal only when it changed something.** The import made a goal of every prompt, born `pending`: three of this project's sessions gave 20 open goals, among them "yeah kill that" and "why is my internet so so so slow", each verbatim in the git-tracked `graph.json`. A prompt's turn now has to hold an edit, a commit, or a test or build run; one that does not adds nothing (`8 prompts changed nothing and are not goals`). The goals that are made are born `completed`: the work is in the same transcript, so it is a record and not open work. A session of 12 prompts here gives 4 goals, and `transcript list` shows a session with none as `no work`. A goal the agent logged is still where the work hangs.
- **deciduous's own model calls are not sessions to import.** `doc attach --ai-describe` and the viewer's Ask panel run `claude -p`, whose `SessionEnd` hook imported the call: a goal titled "Analyze this file and provide a concise 1-2 sentence description…" holding the first 2,000 characters of the file. Both set `DECIDUOUS_DERIVING` in the child's environment now, as `transcript decisions` did, and the hook does nothing under it.
- **An import attaches to the goal the agent logged.** A session whose agent logged its goal (`add goal -p "<prompt>"`) and was then imported got two goals per prompt: one with the agent's options and decisions, one with the transcript's actions and outcomes. A logged goal whose `metadata.prompt` is the prompt verbatim, created after the prompt was sent and before the next one, is now the goal the import hangs its work under. The report says `attached_to_logged_goals`; `transcript list` shows such a session as imported.

- **`deciduous why <file>`**, also `<file>:<line>` and `<file>:<start>-<end>`: the decisions behind a file. It does not look for nodes that name the file, because almost none do (on this repository 166 of 1,491 nodes, and one decision of 127): a decision is made before anyone knows what it will touch. It takes the commits that touched the file or the lines, as `git log --follow` or `git log -L` gives them, finds the nodes that carry those commits, and climbs each one's incoming edges to the decisions on the way and the goal at the top, with every decision's options as chosen, rejected (with the edge's rationale) or neither. Nodes that name the file in `files` or `file_hashes` count for a whole-file question. The first line says how much of the file's history the graph can explain: `web/src/App.tsx: 14 of 24 commits that touched it are in the graph; 26 nodes`. `--json`, `--goals <n>`, `--all`.

- **`why` names what replaced a superseded decision.** A decision that is `superseded` or `abandoned` is followed forward through the observation and revisit `archaeology pivot` writes, to the decision that took its place: `replaced by 22 Sessions are the source of truth`.
- **`bench/`: a benchmark of whether the record of a decision changes what an agent does.** Four scenarios, each built with no record, with ADR files, and with the graph (the first two runs had a fourth arm, the graph with a pre-edit hook, since removed); real Claude Code sessions, scored by what they wrote. On claude-sonnet-5-5 every session with a record of any kind followed the earlier decision (20 of 20 with ADR files, 46 of 46 with the graph), 13 of 19 did without one, and the graph arms cost 1.6 to 1.9 times the ADR arm. It does not show the graph beating a directory of markdown files. Three more scenarios in which nothing in the code gives the answer away, with 60 unrelated decisions beside the one that matters, on two models: without a record claude-sonnet-5-5 repeated the rejected approach in 23 of 24 sessions and claude-fable-5-2 in 6 of 12 (it worked two of the four out from a revert in `git log`); with ADR files or with the graph no session of 72 did. `bench/README.md` has the tables and what is wrong with them.

- **`deciduous transcript decisions <session>`: the decisions nobody logged.** The import derives what a tool call proves; a decision is a judgement about prose, so a model makes it (`claude -p`, no tools, no MCP servers, no saved session). It is shown each turn's prompt, what the assistant said and one line per tool call, and returns the choices between approaches it finds, each with a quote. The quote is the check: a proposal whose quote is not in that turn, character for character once whitespace is collapsed, is dropped and named in the report, as is one without both a chosen and a rejected option. What survives goes to `.deciduous/proposals.json`, not the graph. Run on the session that built it, Sonnet proposed three decisions from five turns in six seconds and none was dropped.
- **`deciduous proposals`**, `proposals accept <n>|--all`, `proposals reject <n>|--all`. Accepting writes goal -> options -> decision with `chosen` and `rejected` edges carrying the rationale, puts the decision above the turn's actions that followed the quoted words (or, when it was said in the closing report, above the actions that touched the files it names), and marks every node `evidence: inferred, source: transcript-model` with the quote. That placement is what lets `deciduous why` reach it from a file. Accepting twice adds nothing; a rejected proposal stays in the file so the same words are not proposed again.
- **`[transcript] derive_decisions = "propose"`** (or `"accept"`) in `.deciduous/config.toml` makes the SessionEnd hook read each session for decisions, in a background process so the hook's timeout is not spent on a model call. Off unless set: it is a model call per session. `decisions_model` names the model.

- **The viewer shows status, and what is open.** Every tree row has a status chip; closed nodes are dimmed and rejected, superseded and abandoned ones struck through. A narrative card shows its root's status and how many of its nodes are open, and "Open only" keeps the narratives whose root is `pending` or `active`. The viewer knew four of the six statuses.
- **The viewer reloads when the graph changes.** Under `deciduous serve` it asks `/api/graph/version` every three seconds and loads the graph again only when the answer differs; selection, focus and what is expanded survive. A static export shows no "live" mark and asks nothing.
- **Evidence and `why` in the viewer.** A transcript-derived node shows whether it is proven or inferred, the quote a model-proposed decision rests on, and the hashes of the files it touched. Each file a node names has a `why` button that asks the new `/api/why?path=` for the decisions behind it; every line of the answer selects its node.

- **A token per person on the graph server.** The server had one bearer token, shared by everyone, so nothing it recorded could say who wrote and taking one person's access away meant changing it for all. `deciduous remote token create <name>` issues a named token (printed once; the server keeps its SHA-256), `remote token list` shows each with when it was last used, and `remote token revoke <name>` stops one working. Only the server's own token, the one in `DECIDUOUS_MCP_TOKEN`, can do those three; a named token is refused with 403. A revoked name is never issued again, because the name is what the record carries.
- **`check_activity` says who.** Every MCP write and every CLI batch is recorded with the name of the token it came in on (`actor`; null for the server's own token). Two people pushing from clones of one repository used to be one row, keyed by the repository's root commit; they are two.
- Migration `20261114120000_named_tokens` adds `api_tokens` and `write_activity.actor`. `STRUCTURE.sql` carries both.

- **`ask_graph` and `query_nodes` can return less.** `ask_graph` takes `detail: "lean"`: each description is cut to 400 characters (`description_truncated: true` when it was cut), `metadata` and `ranks` are left out, and `connects_to` and `connected_from` keep their first five entries with `connects_to_total` and `connected_from_total` giving the full counts. `include_retired: false` leaves out retired notes, meaning observations whose status is `superseded` or `abandoned` (handoff and scratch notes), from the results and from each result's edges, except on a history question, which always keeps them. It never hides a decision, option, goal, action, outcome or revisit, whatever its status: a superseded decision is still part of why the code is the way it is. `query_nodes` takes `exclude_retired: true`, which leaves the same retired notes out before `limit` unless a `status` is given, and its `file` form follows the same rule. Retrieval and ranking are untouched: this is rendering. The answers gain `detail` and `retired_omitted` (`ask_graph`) and `exclude_retired` (`query_nodes`). With no argument and no setting, everything else is what it was. Two server settings change the defaults for a deployment: `DECIDUOUS_ASK_DETAIL_DEFAULT` (`full` or `lean`, default `full`) and `DECIDUOUS_HIDE_RETIRED_DEFAULT` (`true` or `false`, default `false`); anything else stops the server at boot, naming the setting. An argument a caller passes always wins. `mix deciduous.eval` prints the default score and the lean score (`--mode default|lean|both`).

### Fixed
- **The default-versus-lean evaluation covers every suite.** Regression checks include the main, held-out, probe and rare-term suites; adversarial-only runs handle absent recall metrics, and `--mode both --json` retains both reports instead of overwriting the first.
- **Server dependencies receive further patch updates:** Plug 1.20.4, db_connection 2.10.3 and telemetry 1.4.3. These accompany the earlier bandit and ecto security updates below.
- **`close_thread` writes its lesson observation `completed`.** It wrote it `active`, which never closed: an observation records what already happened.
- **The server `remote setup --local` installs starts on Linux.** The systemd user unit put `WorkingDirectory` in double quotes, which systemd refuses as "path is not absolute", a fatal error that stops the unit from loading. The path is now written verbatim, spaces included, with `%` escaped as `%%`. macOS was not affected. Also `--database-url`.
- **The local MCP server's `add_node` takes `parent_id`.** Every CLAUDE.md since 1.0.10 tells the agent to "create and link in one call: `add_node` with `parent_id`", which is the graph server's tool. On a project with no server the local tool had no such argument and refused the call as an unknown argument. It now takes `parent_id` (local id or change_id prefix), `edge_type`, `rationale` and `status`, and checks all four before writing: an unknown parent, edge type or status creates nothing.
- **The viewer's graph pane can be reached in a narrow window.** The list panel was never narrower than 500px and the graph pane never narrower than 300px, inside a row with `overflow: hidden`: at 390px wide the graph pane began at x=504 and nothing scrolled to it (#213, found and first fixed by Marcus R. Brown in #214). The row now scrolls sideways, and the panel is no wider than the window, so its rows are not cut off either. The header still does not fit a phone: it wraps to about half the screen's height and is 533px wide at 390.
- **Selecting a node in the viewer's tree highlights that node.** Each row was handed the root's selection flag, so choosing the root lit every row and choosing any other lit none.
- **`mix hex.audit` is clean again.** bandit 1.13.1 to 1.14.1 (EEF-CVE-2026-110499) and ecto 3.14.2 to 3.14.3 (EEF-CVE-2026-118391); either would have failed the server build at the next release.
- **A command run outside a project fails.** `deciduous nodes` in a directory with no `.deciduous` above it printed "No nodes found", exited 0 and left a new database behind; `add` succeeded against it. Both now exit 1 naming `deciduous init`. #208 found writes from a subdirectory of the wrong repository this way.
- **DOT labels break the line.** A node with a confidence was drawn as `Ship it\n(90%)`: the label wrote `\n` and `escape_dot` escaped it again.
- **`deciduous completion zsh | head -1` no longer panics** on the closed pipe.
- **`deciduous backup` writes to `.deciduous/backups/`**, which ignores itself, instead of the working directory, where each backup sat in `git status`. `-o` is unchanged.
- **`themes create` of a name that exists** says so instead of `UNIQUE constraint failed: themes.name`.
- **`writeup` of nodes that match nothing** is an error, not an empty document with a test plan.
- **`prompt` on a node that does not exist** says that, without first warning that the prompt looks like a summary.
- **The crate carries what builds it.** `deciduous_demo` (a 13 MB recording), `decid_demo.cast`, `Formula/`, `deploy/`, `bindings/`, `tester/` and the harness directories are excluded; the package is 920 KB. `homepage` is deciduous.dev, not the GitHub Pages site that still teaches 0.x.

### Not done
- The preserve projection is experimental, not a recommended default. It can still omit necessary evidence under a lean cap, and expansion can cost more than the first response. Evidence coverage is not a correctness score; neither projection establishes that a decision still applies. No new graph relationships, cleanup client or automatic bulk closure are implemented by this contract.
- A named token is an identity, not a permission: it can read and write every workspace the server's own token can. There are no per-workspace or read-only tokens.
- `actor` is on `write_activity`, which `check_activity` reads for the last five minutes and which keeps one row per branch and session. It is not a history: a node does not record who created it, and the `audit_log` and `users` tables the server has had since its first migration are still written by nothing.
- `remote token` is checked by a run against a server started from source, not by a test in the Rust suite. `DEPLOY.md` does not describe named tokens until they are released.
- Backup is still `pg_dump`, as `DEPLOY.md` describes. There is no `deciduous remote backup`.
- Nodes already in a graph keep the status they have. `deciduous audit --close-records --close-committed` is the migration, and it is not run for you.
- Whether an open goal with nothing open beneath it is done or dropped is a judgement; `audit` names the goals and stops.
- The viewer has no automated tests (`npm test` finds no test files). The changes here were checked by driving the built page in headless Chrome against `deciduous serve`.
- The viewer's live reload is a poll of the local server. The graph server's WebSocket events are not used, and the static demo's `graph-data.json` is still the hand-made export from 2026-09-04.
- The viewer is not usable on a phone, and #206 is not re-landed.
- The guides still describe 1.1.0: `init --no-server` is not in the README or docs/ until it is released.
- The hook is Claude Code only, and only `SessionEnd`: a session that runs for weeks is imported when it ends, not as it goes. `Stop` carries the same `transcript_path` every turn and would do it; it is not installed.
- A logged goal is matched by its prompt, verbatim. An agent that logged a summary as the prompt still gets a second goal.
- The local and server MCP tools still differ everywhere else: `link_nodes` against `add_edge`, `update_status` against `update_node`, no `capture_conversation_turn`, `log_decision`, `close_thread` or `ask_graph` locally, and no `change_id` on the local `add_node` to make a retry safe.
- Two sessions that sent the same words can both hang their work under one logged goal: the window in which a logged goal belongs to a prompt runs to the session's next prompt, or 24 hours after its last, and nothing records that a goal was already claimed.
- An agent that logs its actions and outcomes and is then imported has each twice: the import matches goals to what was logged, not actions or outcomes.
- A short follow-up ("ok do it") that did work is its own goal, not part of the one it continues.
- In a project with a `[remote]`, a goal logged through the MCP tools is on the server and may not be in the local cache the import matches against; not run, the only server here is live.
- `deciduous tag 1 perf` is still `unrecognized subcommand`; it is `tag add 1 perf`.
- A quote that is in the transcript proves the words were said, not that the model read them correctly. Of the three proposals from this session one was a preference about the order of work, not a decision about the code. Nothing measures how often that happens.
- A decision made in the assistant's thinking and never said is not in what the model is shown. Text longer than 4,000 characters is cut in the middle, and a decision there is missed.
- The same decision quoted by two different sentences on two runs (`--again`) is proposed twice.
- `proposals` numbers are positions in the file; there is no `proposals show`, and no way to edit a proposal before accepting it.
- `why` answers from commits, so it is as good as the graph's commit coverage: 0 of the 3 commits to `src/transcript.rs` are on a node here, and `why src/transcript.rs` says so and nothing else. Only decisions above a node are reported; one that hangs beside the action under the same goal is not.
- `why <file>:<lines>` reads the lines as they stand in HEAD, not in an edited working tree.
- `why` is the CLI only: no MCP tool, and the graph server cannot answer it at all, having no checkout to ask git about.
- Nothing tells an agent about a decision before it edits a file. A `PreToolUse` hook that ran `deciduous why` on the first edit of each file was built, shown to work in one real session, and then measured in `bench/`: of the sessions that had the graph, 10 or 11 of 12 ran `deciduous` before editing with the hook and without it, and both arms followed the decision every time. It was removed before any release, with `why --hook` and `[why] hook`. The scenarios are small repositories; on a large one the answer could differ, and nothing here measures that.
- CI still runs `cargo test --lib` and `--test cli_integration` by name in `type-check.yml`; eleven of twenty-one Rust test files run nowhere. Replacing the two steps with `cargo test` needs a push with the `workflow` scope.

## [1.1.0] - 2026-10-24

The agent does not have to log anything for a session to be in the graph. Claude Code already wrote the whole session to a JSONL transcript; 1.1.0 reads it.

### Added
- **`deciduous transcript import <path|session-id>...`** derives a graph from a Claude Code transcript: each prompt a `goal` with the prompt verbatim; each run of `Edit`/`Write` calls, or a shell command Claude Code saw change files, an `action` naming the files; each `git commit` an `action` carrying the hash; each build, test or lint run (`cargo test`, `npm run build`, `pytest`, `mix compile`, `make`...) an `outcome` with its exit and summary (`212 passed, 0 failed`); `gh pr create` an `outcome` with the PR; the assistant's closing text an `outcome` (or an `observation` for a turn that only answered). One session is one tree under the first prompt. On a three-week session that had logged nine nodes through MCP, the import found 119 actions, 67 command outcomes and 68 verbatim prompts.
- **Every derived node says what it is backed by.** `metadata.evidence.kind` is `proven` (a tool call and its result, or the user's own words, with the entry uuids and tool_use ids) or `inferred` (the assistant said so). `deciduous show` prints it. The assistant's "all tests pass" and the `cargo test` result sit side by side, labelled.
- **The read trail, from the transcript.** Each action lists in `metadata.consulted` the files the agent `Read` since the previous action: the evidence trail a filesystem watcher would give, without one, on every platform.
- **File hashes on actions.** Files an action touched are hashed at import time into `metadata.file_hashes` as git blob ids (`git:<sha1>`, the id `git log --find-object` takes), `sha256:` without git. `--no-hash` skips it.
- **Idempotent and machine-independent.** Change ids are derived from the session and entry uuids, so a second import adds nothing and two machines importing the same transcript produce the same nodes for `sync` to merge. `--dry-run` shows the counts and writes nothing; `--json` prints the report.
- **`deciduous transcript list`** shows this project's transcripts (`~/.claude/projects/<slug>/`) with title, prompt count, date, and whether each is already imported. `import` takes a session id prefix as well as a path.
- `docs/transcripts.md`, including a `SessionEnd` hook that imports the transcript when a session ends.

### Fixed
- **The docs assume your PostgreSQL on 5432, not a server on 4000.** docs/remote.html, docs/remote-graph.md, docs/index.html, docs/mcp.html, the tutorial and DEPLOY.md still told the 1.0.0 story (SQLite per project, `remote login` then `remote init <url>`, a Docker deploy). They now show what `deciduous init` asks since 1.0.11 and the native server against the PostgreSQL already on localhost:5432; the wizard says how to get a PostgreSQL when nothing answers there. 4000 is the port inside the container only.
- **CI builds again on a tree that had not changed.** Stable Rust moved and deprecated `AtomicUsize::fetch_update`, and clippy 1.99 reports `redundant_field_names` on field declarations inside diesel's `QueryableByName` derive; with warnings denied, every job went red. The slot counter uses a `compare_exchange_weak` loop and the toolchain is pinned to 1.92.0 (`rust-toolchain.toml` and the workflows). Four Hex advisories published against bandit, plug_crypto and decimal made `mix hex.audit` refuse the server build, as mint did to 1.0.10; the three are updated (#317).

### Not done
- Decisions and options are not derived: a choice between approaches is a judgement about prose. The material is in each action's description (what the assistant said it was about to do); the pass that writes `option` and `decision` nodes belongs to an agent reading the imported graph.
- Subagent transcripts (`<session>/subagents/*.jsonl`) are counted and skipped, not imported as subtrees.
- Only Claude Code's transcript format is read.
- The web viewer does not yet show evidence kind or file hashes; `show` and `show --json` do.

## [1.0.12] - 2026-09-28

A customer case study reproduced six defects on 1.0.10, each of which lost or misrepresented work without saying so. 1.0.12 fixes them, plus two found while releasing.

### Fixed
- **`update` keeps what you wrote.** On a project with a `[remote]`, `update` rewrote hand-written server-model instructions back to the git model and left a doubled `<!-- deciduous:start -->`. A section or command file you edited is now kept on every project, and anything left alone gets its would-be template written to `.deciduous/update-templates/<path>` for `diff`. Projects with a `[remote]` get remote-aware templates (`remote pull`, `remote status`, no graph.json or merge driver) and are never appended to. A second `update` is a no-op (#304).
- **A write says where it went.** A git worktree whose config lacks `[remote]` now sends to its main checkout's server (same repository, one workspace) instead of keeping writes only in its local cache; `remote push --seed` works from a worktree. With no server anywhere, a write prints one stderr line naming `remote setup` (`DECIDUOUS_QUIET_LOCAL_ONLY=1` turns it off). A detached checkout holding only the 0.17 record store now says why `sync` did not fold it (#306).
- **History keeps its dates.** Legacy-log re-emits, record-store migrations, graph.json merges and the server's `/import` re-stamped `created_at`; a migration now moves a node's date earlier, never later. `/import` refuses an unreadable timestamp instead of stamping the arrival time, and reports how many dates it had to infer (#307).
- **`remote status` and `remote push --seed` agree about edges**: both identify a server edge by the nodes it joins, not by copied ids that can drift (#309).
- **A large replay no longer looks like loss.** Ops go in batches of 200, a batch is not started when it cannot finish in the time left, a timeout says the server may already have applied the writes and that resending is safe, and explicit commands resend it. `DECIDUOUS_OPS_TIMEOUT` sets the per-request timeout (#309).
- **A specific word outranks a common one in `ask_graph`.** Anchors are ordered by how rare their decisive terms are (a version string, an identifier), so "why did the 1.0.10 release not publish?" finds its answer at rank 3 instead of 25 on a copy of the real graph. MRR rises on every eval set (original .726 → .752, held-out .647 → .696, probe .872 → .949, a new rare-term set .770 → 1.000) (#305).
- **A server booted while PostgreSQL was down broadcasts the first write after it.** Its event listener took its starting point on the first readable pass, after the write (#308).

### Not done
- Per-field versions: a record still has one `updated_at`, so a stale clone's write to one field can still win another.
- A graph already re-stamped by earlier migrations is not re-dated; re-dating from linked commits is scoped, not built.
- OpenCode and Windsurf files have no remote-aware versions.
- The server keeps drifted edge id copies; `/export` does not derive them.

## [1.0.11] - 2026-09-28

1.0.10 was tagged but never published: after 1.0.9 shipped, three security advisories were published against `mint` 1.10.1, and every self-contained server build refuses packages with advisories. 1.0.11 carries everything 1.0.10 had, plus the fix for that, a branch-scoped local graph, and a local server that no longer needs Docker.

### Changed
- **A server on this machine needs PostgreSQL, not Docker.** `remote setup --local` (and `init` with no remote) now runs the release's self-contained server as a background service (a launchd LaunchAgent on macOS, a systemd user unit on Linux) against the system PostgreSQL on localhost:5432, as the current user, database `deciduous`. The executable is verified against the release's `checksums.txt`, listens on 127.0.0.1 only, and creates its database and migrates before it listens. The wizard offers a PostgreSQL URL of your own (the password asked separately and never printed), a new PostgreSQL and server in Docker, or someone else's server; a database that refuses is reported in its own words and the menu comes back. Flags: `--database-url`, `--docker-postgres`, `--docker`. `update` upgrades an older native server in place. Installs made by earlier versions are recognised and stay on Docker (#301).
- **The local database follows graph.json.** A node added on one branch no longer appears on every branch after `sync`. A checkout, reset, pull or stash is followed by every command; writes the file never got (on a detached HEAD) are kept and published later. `sync --check` no longer fails after every branch switch (#280).

### Fixed
- **`mint` 1.11.0** clears EEF-CVE-2026-91043 (HIGH), -92103 and -94194 in the server's HTTP client (#297).
- **`sync` refuses what `add` and `link` refuse**: unknown node types, statuses and edge types, self-loops and 2-cycles in a hand-edited graph.json are skipped and named; `feedback` and `done` are still accepted because the server holds them (#298).
- **Ops that arrive through git carry the time of the edit**, not of the sync that queued them, so an edit made before a delete no longer brings the node back, and a delete arriving through git no longer makes the server refuse edits made after it (#300).
- **`/events?since=` replays an event that committed after a higher one**, and neither the socket nor `deciduous remote watch` drops it as a duplicate (#299).

### Not done
- A write made on a branch while a server is configured is on the server for every branch: the server has no branches.
- Server compare-and-set can refuse a revival whose op says it replaced a value set before the delete.
- The model battery still fails intermittently with a status mismatch on some seeds (3 of 12 on the commit before #300); under investigation.

## [1.0.10] - 2026-09-26 (tagged, not published)

The v1.0.10 release run stopped at the self-contained server builds (security advisories against `mint`, fixed in 1.0.11), so no binaries, crate or Homebrew formula were published. Everything below ships in 1.0.11.

`ask_graph` used to match question words with ILIKE, rank by insert time and return 25 nodes whatever it found: recall@10 0.611 and MRR 0.264 on a 43-question eval, 0 of 7 questions about things never recorded answered as such. 1.0.10 rebuilds it on ideas from the Jev-Mem paper (arXiv 2609.23986), deterministically, with no model calls, and fixes five convergence bugs the integration battery kept hitting.

### Added (server)
- **Closed-loop `ask_graph`.** Anchors from trigram and full-text rankings fused by reciprocal rank; routes chosen by question shape (rationale, history, dependency, outcome) with a budget and a depth cap; every result says how it was reached; the answer says why retrieval stopped. Recall@10 0.889 and MRR 0.726 on the original questions; 0.826 on 28 held-out questions written without the routing cue words. 5-11 queries per question instead of 72-152.
- **Absent topics.** When a question names something the graph never recorded (a word written as a name, or not common English by SCOWL size 35), `ask_graph` returns at most three nodes, `stop_reason: "distinctive_term_unmatched"` and the words. Strict adversarial passes: 6/7 original, 4/4 held-out, 11/15 on a probe set.
- **File and commit links.** Nodes that name the same file or commit are related at read time, never stored as edges: `show_node` lists them, `query_nodes` takes `file`, and `ask_graph` follows them. Paths are normalised; a 7-character and a 40-character hash of one commit match; `HEAD` is not a commit.
- **Parent suggestions.** `add_node` without `parent_id` (for anything but a goal) answers with up to five ranked candidates and the signals behind each; `find_orphans` takes `suggest_parents`. Replayed over real writes, the right parent is in the top five 79% of the time on deciduous and 72% on blimp.
- **`consolidation_report`.** Read-only: likely duplicate goals, competing decisions with no revisit, stale pending actions, and parentless nodes with a suggested parent.
- **An eval**: `mix deciduous.eval` in the server, with original, held-out and probe question sets and both adversarial criteria.

### Fixed
- **A status write no longer reverts an agent's retitle.** `remote pull` merged server rows with no base, so the later-stamped record took every differing field; it now merges against what this clone last knew the server held (#284).
- **The git merge driver keeps a status set on a node that reached both clones only by pull**, using the pulled copy as the ancestor for a field only when that is sound (#293).
- **An edit that changes nothing does not bring a deleted node back** (#294).
- **The stdio MCP server never answers with a line that is not JSON**: an id holding a raw control character is no longer echoed verbatim (#291).
- **Live events survive a database outage and out-of-order commits.** The listener catches up from `graph_events`, and a socket no longer drops a lower seq that commits late (#295).

### Not done
- A client resuming `/events?since=` still misses an event that commits after a higher seq it already saw; that needs a visibility horizon per event row.
- `ask_graph` still misses absent topics named by a common word (notifications, dark mode), and tells two answerable questions ("latency", "browser") that nothing was recorded, though the right node is among the three it returns.
- A clone that pulled before an agent's retitle and then wrote another field still wins the title (one `updated_at` per record); per-field versions are the fix.
- Git-origin ops are dated when queued, not when the edit was made.

## [1.0.9] - 2026-09-26

Agents running in parallel had nowhere in deciduous to talk. They wrote to a scratch markdown file, which nobody could query, which worktrees did not share, and which vanished with the session. 1.0.9 gives them a message board in the same store as the graph.

### Added
- **Message board.** `post_message` and `read_messages`, with identical schemas on the Elixir server and the stdio server; `deciduous board post|read|show [--json]` on the CLI. `@label` in a subject or body addresses the message (emails are not mentions); `reply_to` answers one. `read_messages` filters by `since_id`, `author`, `to`, `unanswered_for` (mentions of a label it has not replied to), full-text `query`, `branch` and `id`, ascending, at most 200 per call.
- **Where it lives.** With a `[remote]`, in the server's Postgres (`agent_messages`, one migration; a reply into another workspace is refused by a foreign key). Without one, in the main worktree's SQLite database, so every worktree of a repository reads the same board, also when a worktree sets `DECIDUOUS_DB_PATH`. Messages are coordination, not decisions: they are never in `graph.json`, `docs/graph-data.json`, `graph` or `dot`.
- **Server HTTP.** `POST /messages` and `GET /messages`, with the same auth and workspace pinning as `/export`. Posts are `message_posted` events on `/events`, and `deciduous remote watch` prints them.
- **`board-mentions.sh` hook** on SessionStart and UserPromptSubmit. With `DECIDUOUS_AGENT_LABEL` set, it shows that label's unanswered messages at start and only newer ones after; without it, or with nothing waiting, it prints nothing. `update` adds its entries to `.claude/settings.json` only if missing and keeps yours.

### Changed
- **Every template teaches the board.** CLAUDE.md, `/decision`, `/work`, `/recover` (which now reads what is unanswered for you), `/sync`, `/decision-graph`, the pulse, narratives and archaeology skills, `agents.toml`, the Windsurf rules, every OpenCode command, skill and agent, and `/demo-swarm` (the board is the record; direct messages are for interrupts). A test fails if any of them stops mentioning it.

### Not done
- The local `query` filter is a case-insensitive substring match; the server's is stemmed full-text search.
- Messages are never edited, deleted or pruned.
- The hook reaches separate sessions (swarm panes, `DECIDUOUS_AGENT_LABEL=w1 claude`), not Task subagents, which get the rule from their instructions. It is silent when the `deciduous` on PATH predates 1.0.9.
- With a `[remote]`, the board needs a 1.0.9 server; an older one answers 404 and the CLI says so instead of writing locally.

## [1.0.8] - 2026-09-23

1.0.7 sent a CLI write to the server as whole nodes: the ones the server lacked, plus the one the command touched. `status` put back an agent's title every time it changed a status, an edit made offline to a node the server already had was never sent by `remote push`, and deletes and unlinks were not sent at all. 1.0.8 sends each write as the write it was.

### Changed
- **CLI writes go through a log.** Every write the CLI makes to its database is appended to `.deciduous/remote-log.jsonl` (ignored by git) and replayed on the server through `POST /ops`, one field at a time, each op at most once. An edit made while the server is down waits and goes with the next write or `deciduous remote push`. An update carries the value it replaced, and the server applies it only over that value, so a queued edit never overwrites a newer agent edit to the same field; it is refused by name instead. `delete`, `unlink`, archaeology `pivot` and `supersede`, `commit`, and writes through `deciduous mcp` all reach the server. `deciduous serve` still sends its writes only with the next CLI write.
- **`remote status` compares content.** It lists nodes and edges only here, only on the server, deleted on the server, and differing field by field, with the queue and anything refused, says which command fixes each, and exits 1 when anything differs. `remote push --seed` sends history the log never had (documents with their bytes); `remote push --repair` sends this copy's fields for nodes that differ; `--drop-rejected` discards refused writes.
- **A workspace belongs to its repository.** The server records the root commits of the first repository to write to a workspace and refuses an unrelated one, on `/ops`, `/import`, `/export` and `/claim`. `remote init` records the workspace in `.deciduous/config.toml`; a worktree uses its main repository's; a project renamed since 1.0.7 finds the workspace that holds its nodes (`POST /locate`). A shallow clone sends no roots and is not checked. A 1.0.7 client is not checked either, so it is not locked out of its own workspace.

### Fixed
- **Server deletes reach the local graph.** `/export` carries deleted nodes as tombstones with no content. `remote pull` deletes them locally, even when the node was edited here after the delete (the server refuses that edit), empties the local tombstone, and drops refused writes that touch it. `/import` and `--seed` no longer write into deleted rows.
- **The server keeps a pinned client in its workspace** on every route that names one (`/mcp` tools by id and by name, `/import`, `/ops`, `/claim`, `/locate`, `/export`, `/documents`), including a pin to a workspace that does not exist yet, and answers a deleted node in another workspace like a live one.
- **Deleted nodes are gone from every tool**: reads, writes, traversal, `find_orphans` (which also finds a cycle stranded by a delete), `list_workspaces` counts and document downloads.
- **Bad input gets a sentence, not a 500.** Every tool's advertised schema is enforced with bounded strings; `/import` checks types, NUL and metadata before writing anything; malformed JSON-RPC gets the answer the protocol prescribes under the request's own id; a notification with bad params is dropped. `*` cannot be created as a workspace, reads never create one, and neither does a write that fails. `update_node` merges metadata. `close_thread` is all or nothing and stays in its workspace. Search terms are literal.
- **graph.json keeps every edit.** Fields a newer version wrote survive every write; an edit to a future-dated node or under a skewed clock is stamped after the version it replaces; a relinked edge's rationale reaches clones; a failed merge driver is noticed via `MERGE_HEAD` and finished by `sync`; a merge whose ancestor will not parse is refused rather than decided by timestamp; `remote pull` merges into graph.json instead of overwriting it. An edit is refused while graph.json cannot be read, instead of being reverted by the next sync. `sync --check` fails while edges wait or records are unreadable.
- **A digit-only change_id prefix is a change_id**, also over MCP, and an id that does not fit in 32 bits is refused instead of wrapped onto another node.
- **SQLite and graph.json hold under load.** SQLite waits for its write lock in WAL mode; every graph.json write happens under a file lock against the file as it is now; a long-lived MCP or API process starts writing graph.json once `sync` creates it.
- **The local MCP server and API daemon**: `attach_document` reads only regular files inside the project, up to 25 MiB, and checks the file it opened; documents and the session file live next to the database; every request gets a reply to its own id, and invalid UTF-8 no longer kills the server; `resume_session` reopens what it says it resumed; `/query` stops after 5 s and 8 MiB and cannot ATTACH; `serve --api` needs a data dir and a token a client can send; export node specs refuse what they cannot parse; a writeup's descriptions cannot swallow the rest of it.
- **`/demo-swarm` asks for trust once**, in the lead pane, and the workers wait for the answer.
- **The log survives a crash.** A logged write and its op commit in one SQLite transaction (a `remote_outbox` row, moved into the log after the commit), so a kill between the two loses neither; a torn last line of the log is set aside, not glued to the next write; the log's lock is released when its holder dies; compaction syncs the new file before and after the rename. `DECIDUOUS_DB_PATH=deciduous.db` queues its writes like any other path, and the log is replayed as its database's project, not the working directory's.
- **One bad op no longer blocks the rest.** The server rejects an op it cannot store (a NUL, an over-long id, a weight past the float range) alone and applies the ones after it. The CLI retries a single 500 once and sets an op aside only when the server fails on it and not on others; three failures in a row are an outage, and nothing is set aside. A write holding a NUL is refused before it is made, and `remote push --seed` withholds such rows by name and sends the rest. The replay after a write gets 10 s in all, and a stdio MCP server exits within 3 s of stdin closing; a tool result says when its write was not queued or was refused.
- **Queued edits respect newer ones.** A delete says what the node held and is refused if the server's copy changed since; an unlink leaves a tombstone on the server and in `/export`, so an agent's unlink reaches clones and a stale link replayed later does not put the edge back; an edit made after a delete brings the node back, whichever reached the server first. Edits that came through git are queued for the server, documents go through the log, `remote pull` takes a field the server refused, `--repair` never writes over a field the server changed, and `remote push` exits 1 on a refusal still standing and drops one that has settled.
- **The server trusts no client.** Every MCP tool refuses an argument or nested key it does not declare, naming the one it meant; `/ops` and `/import` hold creates, updates and edges to the bounds MCP holds them to, counted in codepoints; no path writes a 2-cycle; racing creates answer `exists`; a change_id is one node on every path; a batch or import that writes nothing creates no workspace and claims none. `serverInfo.version` comes from mix.exs.
- **The CLI says what it did.** `unlink` removes one edge and refuses to guess between two; a duplicate `link` is refused by name; a node can be named by the server id agents quote; `add --commit` stores a full hash or refuses; `add`, `sync` and `remote pull` on a detached commit leave its graph.json alone (G7); `sync --check` in a clone with no database no longer creates one; `/query` runs in a child process killed at 5 s with a 64 MB heap.

### Not fixed
- A node added on one branch still shows on every branch (G6): the one local database has no branch semantics yet. Whether a resurrected node's edges come back is undecided (G9).
- A field set back to its ancestor's value loses git's merge to a stale pulled copy (MODEL-7833): fixing it needs a timestamp per field in graph.json, which changes the file's format.
- An `/import` whose every row is already a tombstone still claims the workspace, and a create that passes the server's checks and then fails at the insert still leaves the workspace it created.
- A short server-id prefix is resolved as a local change_id prefix first when both match; quote 8 or more characters.
- Two MCP servers resuming the same session from the session file share it.

## [1.0.7] - 2026-09-23

A local write that the server never saw was invisible to the agents, and nothing said so. One workspace held 502 nodes and 462 edges in its local database against 0 and 0 on the server it was configured to use.

### Fixed
- **Writes from the CLI reach the server.** `add`, `link`, `status` and `prompt` write locally, then send what the server lacks, plus the node just touched. A server that cannot be reached leaves a warning that names `deciduous remote push` and says plainly that until then the local graph and the graph the agents read are different graphs; the write itself still succeeded, so the CLI stays usable offline. `remote push` is unchanged and still the way to send a backlog.
- **`delete` and `unlink` say they are local only.** The server's `/import` applies additions and edits, not removals, so a node deleted locally stays on the server. They now print that instead of appearing to have converged.

### Changed
- **The local server's port is chosen, not assumed.** `remote setup --local` suggests a free port in 20000–32767 and takes any port you name; `--port` and `DECIDUOUS_PORT` answer for scripts. Before this, setup put every install on 4000, which is Phoenix's default: on a Phoenix project the graph server squatted the port of the dev server of the very project being logged. An install that already has a port keeps it. Port 0 is refused, because the URL written into the project's config would not survive a restart.
- **`/demo-swarm` explains the error it cannot avoid.** The command file travels through a repository, so it can reach a machine whose deciduous is older than 1.0.4, the first release with the subcommand, and clap answers `unrecognized subcommand 'demo-swarm'`. The template now names the cause, including a second deciduous earlier on PATH than `~/.cargo/bin`, and the checks that tell which.

## [1.0.6] - 2026-09-23

### Changed
- **`init` and `update` ask where the graph lives instead of choosing for you.** In 1.0.5 a project with no `[remote]` got a local Docker server without being asked. Now, in a terminal, they run the `deciduous remote setup` questions: this machine (PostgreSQL and the server in Docker), or a server someone else runs (URL and token). They continue once the project points at a server that answers. With no terminal they stop with exit 1 and name `deciduous remote setup --local` and `--url <url>`, so a script says which it wants. A project that already has a `[remote]` is only checked, as before.

## [1.0.5] - 2026-09-23

A project is not set up until it points at a server that answers. Since 1.0.3 agents write through the HTTP MCP server, so a project with no server gives its agents nowhere to write, and `init` used to finish without one.

### Changed
- **`deciduous init` and `deciduous update` set up or check the shared graph server, and fail if they cannot.** They write their files first, then:
  - A project with `[remote] url` is checked. On `init` the server must answer and accept the stored token; on `update` it must answer and a token must be stored. `update --all` checks every project.
  - A project without a remote gets this machine's local server. If one is running (`~/.config/deciduous/server/.env`, `/health` answering), the project is pointed at it. If not, `init` downloads the `deciduous-mcp-docker.tar.gz` for its own version and checks it against the release's `checksums.txt`. It then runs the bundle's `scripts/setup.sh`, which starts PostgreSQL 17 and the server on `127.0.0.1:4000` with credentials in that `.env` (mode 0600). It stores the token, writes `[remote]`, and registers the server with Claude Code at user scope unless a `deciduous` server is already registered there. A token the machine already has becomes the local server's token, so a machine never holds two.
  - No Docker, Docker not running, a checksum mismatch, or a server that does not answer is an error with the fix in it, exit 1. The project files are already written by then. Measured: the first `init` on a machine takes 1 min 35 s (image build); the next project finds the running server in 1.2 s.
  - `DECIDUOUS_NO_SERVER=1` skips the step, for tests and CI. `DECIDUOUS_SERVER_BUNDLE` points at a local bundle, for builds that are not releases.

### Added
- **`deciduous remote setup`, a wizard.** It asks whether the graph lives on this machine (PostgreSQL and the server in Docker, set up if needed) or on a server someone else runs (URL and token, the token read with echo off). A project that already has a remote is asked "Keep it?" first. It ends where `init`'s server step ends. A token is checked against the server before anything is stored or written; a wrong one leaves the credentials and config untouched. `--local` and `--url <url>` answer the question for scripts; with neither and no terminal it stops and names them.

### Removed
- **GitHub Pages.** The graph lives on the shared server, so `init` no longer writes the Pages viewer (`docs/index.html`), `docs/graph-data.json`, `docs/.nojekyll`, `.github/workflows/deploy-pages.yml` or the `/sync-graph` command (Claude Code and OpenCode). `deciduous sync` only reconciles `.deciduous/graph.json` with the local database; it no longer exports `docs/graph-data.json` and `docs/git-history.json`. `--no-pages` and `--output` are accepted and ignored, so existing scripts keep working. `update` removes `/sync-graph` and `deploy-pages.yml` when deciduous wrote them, keeps them when someone edited them, and leaves `docs/` alone. The PR image cleanup workflow stays; `dot --auto` and `writeup --png` still use it. Browse a graph with `deciduous serve`.

### Fixed
- **The README's Claude Code MCP setup never connected anything.** It put `mcpServers` in `.claude/settings.local.json`, which Claude Code does not read for MCP. It now uses `claude mcp add`. The README also gains a first-time setup section.

## [1.0.4] - 2026-09-23

Agents are told how to log by the server itself, on every connection, in place of the hook 1.0.3 removed. The release also adds a multi-agent demonstration and fixes `update --help`.

### Added
- **The MCP server sends logging instructions on `initialize`.** MCP's `InitializeResult` has an optional `instructions` string, which Claude Code and other clients put in the model's context for the whole session. Upstream Hermes never sends it; a fifth vendored patch does. The text (`DeciduousMcp.MCP.Instructions`) says when to write (a request, a fork, a choice, a change, a result, a fact that changes the plan), names `capture_conversation_turn` as the one-call step and `add_node` with `parent_id` for single nodes, and asks for `workspace` and `branch` on every write. It reaches every client with no project configuration, which is where the hook was weakest, and it cannot block anything.
- **`/demo-swarm`, a multi-agent demonstration for iTerm2 and Ghostty.** `deciduous demo-swarm` (hidden from `--help`) creates a fresh repository and opens one window. An Opus lead walks through the setup, then four Sonnet workers start, each in its own worktree: the functional core, the imperative shell, the view and QA. They build one Tetris and share one deciduous workspace; each worker's goal links to the lead's assignment node, so the edges cross branches. The team works to five rules: functional core and imperative shell, tests first under `node --test`, Playwright tests that reproduce user errors, JSDoc types checked by `tsc --checkJs` (the page runs from disk with no build step), and simple over easy. The lead merges only when all three checks pass. Splits are native AppleScript in both terminals. Every pane runs under `script -r` with a pinned session id, so a run can be replayed from `.swarm/rec/`. Any other terminal gets a one-line refusal and exit 1. `deciduous demo-swarm --preview` plays the walkthrough alone in the current terminal, creating and starting nothing.

### Fixed
- **`deciduous update --help` said it did not touch settings files.** It has edited `.claude/settings.json` since 1.0.2; it now says what it does there (removes the logging hooks earlier versions installed, keeping the user's entries and key order), what it backs up, and what it leaves alone with and without a `[remote]`.

## [1.0.3] - 2026-09-23

`deciduous update` no longer destroys what it did not write. Upgrading the 86 projects on one machine to 1.0.2 took a script that backed everything up, restored what `update` wrote outside its own files, and put back 59 files it had replaced: a project's own `build-test` command, hand-edited hook scripts, a staged edit. That script is now the update.

### Removed
- **The log-loop hook is gone.** 1.0.2's `deciduous log-loop` counted an agent's actions between graph writes and denied its next tool call after ten, or after an unlogged commit. In practice it stopped a session cold when the reset stopped reaching it: a `PreToolUse` for one call runs before the `PostToolUse` of the graph write sent beside it, a session whose settings changed underneath it kept counting with no way to reset, and `DECIDUOUS_LOG_LOOP=off` typed into the session never reaches hook processes, which inherit the environment Claude Code started with. A rule that blocks work has to be one the agent can satisfy every time, and this one could not. `init` installs no logging hooks now, for Claude Code, Windsurf or OpenCode; `update` deletes the hook scripts and plugins deciduous wrote (a user's own are kept, with their `settings.json` entries), and takes every `deciduous log-loop` command out of `.claude/settings.json`, dropping entries and events it leaves empty. `deciduous log-loop` stays as a hidden command that exits 0, so a 1.0.2 project is quiet until its next update. Logging is encouraged by the `CLAUDE.md` section and the MCP tools' own descriptions and replies instead.

### Changed
- **`update` keeps what it did not write.** A harness file (command, skill, hook script, `agents.toml`, OpenCode and Windsurf files) is replaced only when deciduous wrote it: its hash is recorded in `.deciduous/harness.json` when written, and for older installs it is recognised against every template text deciduous ever shipped (234, from the repository's whole history, embedded in the binary). A Markdown file someone else wrote is kept, with the new text appended in a `<!-- deciduous:start -->` block that later updates replace on their own; a script, TOML or other file someone else wrote is left untouched.
- **Everything `update` changes is backed up first**, to `.deciduous/update-backups/<unix-time>/`, and the run prints where.
- **On a project with `[remote]` configured, `update` leaves `.gitignore`, `.gitattributes`, `.git/config` and `graph.json` alone.** The graph lives on the server; the `graph.json` sync only wrote into files that belong to the project.
- **`.claude/settings.json` keeps its key order** when `update` edits it; before, it came back alphabetised.
- **`remote push` sends only what the server does not have.** The server's import replaces a row it already holds, so pushing a whole local graph overwrote anything changed on the server since with the stale local copy. Edges are matched through the local node map, because an older database's stored edge change ids can be stale or missing: matched by those alone, one 7,805-node workspace looked like 51,092 missing edges, all of which the server had. `--overwrite` restores the old behaviour.

### Added
- **`deciduous update --all <dir>`** updates every deciduous project directly under `<dir>` (and `<dir>` itself), one after another, reporting each and continuing past failures.

### Not in this release
- OpenCode command files are generated from the Claude templates at run time, so older generated copies are not in the embedded list: an OpenCode project's first 1.0.3 update appends to them instead of replacing them. Later updates recognise them by the hash recorded on write.

## [1.0.2] - 2026-09-23

The shared graph server can be installed without Erlang, Elixir or a hand-built database, and no MCP call can hang long enough for Claude Code to background it. Both packages move to 1.0.2 together; the release workflow refuses to publish a tag that Cargo.toml and deciduous_mcp/mix.exs do not both declare.

### Added
- **The server ships as a single executable.** Burrito wraps the release with ERTS and Elixir for macOS (arm64, x86_64), Linux (arm64, x86_64) and Windows (x86_64). A native install bootstraps an empty PostgreSQL from the release's `STRUCTURE.sql`.
- **One-command Docker setup.** `deciduous_mcp/scripts/setup.sh` generates private credentials, starts PostgreSQL 17 on a persistent volume, applies migrations and waits for readiness. It can use an existing database instead, and a repeat run keeps the saved token and password byte for byte.
- **`GET /ready`** answers 200 only when the database responds and every required migration is applied, and 503 until then. `/health` stays unauthenticated liveness.
- **`deciduous log-loop`: agents log as they work.** The Claude Code hook that `init` installs counts what an agent does between graph writes and denies its next tool call after ten unlogged actions, or straight after an unlogged `git commit`, naming what went unlogged and the exact `add_node` call; a turn cannot end with three or more unlogged actions. A write through the MCP tools or `deciduous add|link|...` resets it; read-only shell commands (`git diff`, `cat`, `grep`, ...) and the CLI graph writes are never counted or denied, only a real `git commit`/`git merge` counts as a commit, the Stop check counts the current turn only, and parallel tool calls cannot lose a reset. `deciduous update` brings existing projects onto it: the two hook scripts become wrappers around the binary, and `.claude/settings.json` is merged, keeping every hook you added. `DECIDUOUS_LOG_LOOP=off` turns it off. The hook it replaces checked the local database, which never sees MCP writes, and looked for output `deciduous nodes` has never printed, so it never blocked anything.
- **`add_node` creates and links in one call.** `parent_id` (with optional `edge_type` and `rationale`) adds the incoming edge in the same transaction; if the parent is not a node in the workspace, nothing is created. The two-step form made an agent write the second call before it had the first answer, and it did: `add_edge` sent alongside `add_node` with `"PLACEHOLDER"` where the new id belonged, five times in one night. Such an id is now refused with a pointer to `parent_id`, and the installed instructions and the log-loop hook teach the one-call form.
- **Trigram indexes** (`pg_trgm` GIN) on node title, description and `metadata::text`. `query_nodes(search:)` and `ask_graph` were `ILIKE '%term%'` over every row: 84.5 ms on production across 30,249 nodes, now 3.0 ms, and 1.6 ms within one workspace.

### Fixed
- **A tool call that ran long was left to the client's timeout.** The transport waited up to four minutes, longer than Cloudflare's 100-second origin cut and Claude Code's 120-second background move. Hermes.Server.Base now stops any handler still running at 60 seconds, which rolls back its open transaction, and answers the request under its own id: `list_workspaces did not finish within 60s and was stopped; nothing it had not committed was kept`. The transport's own timeout is 90 seconds, as a backstop. The heaviest call measured on production is 7.2 seconds.
- **The server never logged its own failures.** `Hermes.Logging.should_log?/1` compared log levels backwards, so at `:info` every warning and error Hermes emitted (`request_handler_crashed`, `server_call_failed`) was dropped before it reached Logger.
- **`ask_graph` searched every workspace on the server.** Its search terms were added with `or_where`, which Ecto renders as `(workspace AND not deleted AND scope) OR term...`, so a question in one workspace returned nodes from others, deleted ones included.
- **A 16-character node id crashed the tool call.** `Ecto.UUID.cast/1` accepts any 16-byte binary as a raw UUID, so `"PLACEHOLDER_SKIP"` passed the id check and failed in the query. Only the 36-character form is accepted now.
- **`query_nodes` with `limit` below 1** reached Postgres as `LIMIT -5` and came back as a raw Postgrex error. It is now `limit must be at least 1, got -5`.
- **The events listener recovers after a database outage**, and `DB_SSL=true` now verifies the certificate and hostname by default.

### Changed
- **`DB_SSL=true` now verifies the database server, in libpq's three levels.** 1.0.1 encrypted without checking who answered. `DB_SSL_VERIFY=full` (the default; `peer` still accepted) checks the chain and that the certificate names the host, including an IP address through an IP subjectAltName; `ca` checks the chain only, for a certificate that does not name the address you connect to; `none` encrypts without authenticating and says so in a warning at every boot. `DB_SSL_CA_FILE` trusts a private CA and is checked at boot: a missing file or one without a certificate stops the server with a sentence, where before it ran with every connection failing (a missing file logged nothing at all). Each boot logs the mode in effect. Verified against a TLS PostgreSQL 17 with a private CA: full over DNS and over IP connect, ca connects to a certificate naming another host, and a wrong CA is refused under both full and ca. Upgrading from 1.0.1 with `DB_SSL=true` and a private CA: set `DB_SSL_CA_FILE`, plus `DB_SSL_VERIFY=ca` if the certificate does not name the address.
- **`/ready` waits for a pooled connection** (up to one second) instead of answering 503 whenever every connection was busy, which made a loaded server look down to healthchecks.
- **`STRUCTURE.sql` bootstraps PostgreSQL 16 as well as 17.** The dump no longer carries `SET transaction_timeout`, which exists only in 17; checked by applying it to empty 16 and 17 databases.

### Not in this release
- Sessions still live in server memory, so a restart logs every client out. Claude Code reconnects and retries automatically, in about 0.3 s on production.
- The CLI still keeps a local SQLite cache. Removing it is next.

## [1.0.0] - 2026-09-22

The shared server is the product now. 0.19.0 put every project's graph in one Postgres; 1.0.0 is what happens when several agents write to it at once. The proof is the tetris arena: ten Claude Code sessions in ten git worktrees, one workspace, told to read each other's code and reasoning. Twenty-six minutes later there were ten playable games, 386 nodes, and 170 borrowed ideas with provenance. Write-up: https://notactuallytreyanastasio.github.io/tetris-arena/

### Added
- **`took_from` edge type.** A borrow is an edge, not a sentence: `from` is the node you took from, `to` is your node that used it, and it crosses branches on purpose. `log_observation` takes `took_from` (a node UUID or a full change_id) and `why` (the edge's rationale) and writes the observation and the edge in one call; `related_to` accepts a change_id too. `add_edge` and `deciduous link -t took_from` take it directly; the web viewer source draws it dash-dot, and the DOT export colours it violet. The viewer embedded in the binary is a separate build that has not been refreshed since 0.14.0; it draws the edge as a plain line until it is. In the arena zero of 471 edges crossed a branch, and the borrow counts in the write-up came from a regular expression over observation titles.
- **`check_activity` returns `branches`:** the last node on each of the twenty most recently written branches (type, title, change_id, created_at) with who holds its lock; `branches: N` widens it and `branches_total` counts them all. A workspace that has had sixty branches since 2025 should not hand all sixty to an agent asking what is happening now. The arena's agents polled `query_nodes` for decisions because the lock list was all the tool returned.
- **`deciduous remote watch` connects.** One line per write, quoting the branch, the operation, the node type and the title: `04:47:15  agent-7  observation  "Took the step-reset for lock delay from agent-8's decision, …"`. Edges, with `--edges`, print as `agent-3  edge chosen  a1b2c3d4 -> e5f6a7b8`. It reconnects with backoff when the socket closes. `--types`, `--branch`, `--json`; `--url` prints the socket URL for another client and `--claude-code` adds a `Monitor(...)` call to paste. It quotes rather than counts because a watcher in the arena kept a tally, counted updates as inserts, and reported a "second goal" convention that did not exist.
- **Event frames carry the node's `title` and `status`**, and edge frames carry the branch of their source node. Edges have no branch of their own, so before this a watcher could not tell whose edge it was looking at.

### Fixed
- **The events socket closed every subscriber after sixty seconds** with code 1002, whether or not any frame had been sent. `GraphSocket` was upgraded with no options, so Bandit's default idle timeout applied. The server now sends a ping every thirty seconds; the client's pong resets the timer, and a client that stops answering is still reaped.
- **`update_node`, `delete_node` and `delete_edge` never claimed the branch lock.** The 0.19 commit that said it closed this gap had added the `branch` argument to their schemas, but the tools called the graph directly and never went through `Scope.write_workspace_id/2`. They now resolve the node's workspace and claim the lock before touching anything.
- **Every MCP call from a long-lived Claude Code session hung for 300 seconds.** Hermes expires a session after thirty idle minutes, and a restart drops every session at once. The next call with the old `mcp-session-id` got a `200` carrying `"Server not initialized"` under a freshly generated id, not the request's id, so the client could never match it and waited until its own timeout. The client log says exactly this: `Received a response for an unknown message ID: {"id":"err_GNei6oQr…"}`. The server now answers a dead session with `404` and JSON-RPC error `-32001 Session not found` under the request's id, the shape the MCP spec and the reference SDK use, so the client fails in milliseconds and re-initializes. The idle timeout is 24 hours.
- **Every connection from Claude Code paid five seconds before its first call.** The client opens with a version-negotiation probe, a request named `server/discover` that Hermes does not know; Hermes stripped the method and answered `202` as if it were a notification, so the client waited five seconds for a reply to that id before falling back to the legacy handshake. Captured through a logging relay: probe at 19.68s, handshake at 24.69s. The server now answers any request whose method it does not implement with `-32601 Method not found` under the request's id, and the same client connects in 35 milliseconds.

### Changed
- The site leads with the multi-agent story alongside the two things it already did: memory that survives a session (`/recover`, the graph) and discovery over what was already decided (`ask_graph`, `query_nodes` across every workspace, `/decision-graph`). `docs/remote.html#alongside` documents locks, `check_activity`, events, `remote watch` and `took_from` together.
- The MCP server behind the shared graph reports version 1.0.0.

### Not in this release
- Nothing writes back from the server to SQLite except `remote pull`. The local database is a cache.
- The event stream is advisory: a `NOTIFY` that fires while the listener is down is lost, and a reconnect races new `LISTEN`s against notifications issued at the same moment. A gap is not proof of silence; `check_activity` and `query_nodes` are how a subscriber catches up.
- Locks are advisory too. A client that ignores the refusal and writes anyway still can.

## [0.19.0] - 2026-09-21

This entry was written for 1.0.0; 0.19.0 shipped with release notes in `src/changelog.rs` and none here.

### Added
- **`deciduous remote`** points a repository at a shared graph server. One Postgres holds every project's graph, one workspace per repository, and the local database becomes a cache of it. `remote init <url>` verifies the server and the token before writing anything; `remote status` reports which side has drifted; `remote pull` refreshes the cache; `remote push` seeds a workspace or carries history that predates the server.
- **`remote login`** stores the token at `~/.config/deciduous/credentials`, mode 0600, outside every repository. It is never written to `config.toml`; committing that file leaks a hostname and nothing else.
- **`remote adopt <dir>`** configures many projects at once and never repoints one already aimed somewhere else.
- **An MCP endpoint over HTTP** (`deciduous_mcp/`, Elixir and Postgres) serves the graph to Claude from any directory. Read tools accept `workspace: "*"` for the cross-project view; writes refuse it, because a node has to land somewhere. A repository can pin its workspace with an `X-Deciduous-Workspace` header and then no tool call can write its nodes anywhere else.
- **Documents live in Postgres**, keyed by sha256, so a file attached in several projects is stored once.
- **Advisory write locks** per `(workspace, branch)`, ten second lease renewed by every write from the same session, and `check_activity` to report the holders. Two agents on different branches never contend; a workspace can set `lock_scope: "workspace"` to make them.
- **Live events.** Postgres triggers fire `NOTIFY` on every node insert or update and edge insert; `GET /events` streams one JSON frame per write over a WebSocket, scoped to a workspace or `"*"`. Claude Code's `Monitor` tool can sit on it.
- **`deciduous remote watch`** printed the events URL with the token and workspace resolved. (In 1.0.0 it connects.)

### Fixed
- Edges resolve by their integer endpoint before the denormalized change_id. The copies go stale: 9,185 of 51,158 edges in one graph carried a change_id belonging to no node, and preferring the portable-looking identifier silently dropped 11% of an archive on import.
- `GET /mcp` returns 405. Cloudflare buffers SSE, so the server-to-client stream Claude Code waits on never opened, and every tool call hung for 300 seconds against a server answering the same POST in 88ms.

### Security
- Never put a literal token in `.mcp.json`. Use `${DECIDUOUS_MCP_TOKEN}`, which Claude Code expands from the environment and names when it is missing.

## [0.18.0] - 2026-09-18

### Changed
- **The shared graph is one file again: `.deciduous/graph.json`.** It holds every node, edge, theme, and tag, keyed by `change_id`. 0.17's `.deciduous/sync/` directory of per-record files is folded into it once by the next `sync`, `init`, or `update`, and then deleted — `git rm -r .deciduous/sync` afterwards. A record the file already holds in a *newer* version is not overwritten by the older file, so folding in a directory that arrived with a pull does not lose the pulled work.
- **Why the per-record store was undone.** The design was sound — two people adding records touch different files, so git merges them with no conflict — and the bill was 2,781 files and 11MB of directory overhead for a graph whose actual content is ~1MB. `git status` after a sync was a wall of paths, a PR touching the graph was hundreds of files, and a rename could put a record in a file named after a different one.
- **The merge driver is now the mechanism, not a nicety.** One file means every concurrent change conflicts in git, so `deciduous merge-record` runs on every merge. It merges the two documents record by record: a record only one side has survives (both people's new nodes are kept), and a record both sides changed still merges field by field with the ancestor as the tiebreak. `deciduous sync` repairs a file left with conflict markers by a clone that has no driver registered.
- `.gitignore` now tracks `.deciduous/graph.json` and `.gitattributes` routes it through `merge=deciduous`. `deciduous update` replaces the 0.17 rules rather than stacking on them.

### Fixed
- A `graph.json` that will not parse stops a sync instead of reading as an empty graph — which would have exported every local row over whatever was actually in the file.
- A sync that exports thousands of records writes the file once, not once per record.

### Added
- `RecordStore::batch` — apply many writes with a single write-through at the end.

## [0.17.1] - 2026-09-04

### Fixed
- `deciduous nodes` panicked on an observation whose description contains multibyte characters (an ellipsis, for instance).

## [0.17.0] - 2026-09-04

### Changed
- **One multi-user sync mechanism.** `.deciduous/sync/` held one JSON record per node, edge, theme, and tag, tracked in git. The event log, checkpoint, and patch export were removed. (Superseded by the single graph file in 0.18.0.)
- Records were written by the database layer, so CLI, MCP, and HTTP API all published automatically.
- `deciduous sync` reconciled both ways then exported `docs/graph-data.json`; `--check` exited 1 if anything was pending.
- Node references accept a `change_id` prefix everywhere (CLI and MCP).
- Concurrent edits of one record merge field by field through the `deciduous merge-record` git merge driver, registered by `init`/`update`/`sync`.
- Legacy JSONL event logs are imported once (tolerating corrupted lines) and removed; `deciduous events` became a deprecated alias.

## [0.16.0] - 2026-07-17

### Added
- **Multi-graph HTTP API daemon (`deciduous serve --api`)** — serves many independent decision graphs to remote clients over HTTP with bearer-token auth, one SQLite file per graph. This is what lets a graph live centrally and be written to by clients that have no local `.deciduous/` (e.g. a federated fleet all pointing at one daemon).
- **`GET /health`** — unauthenticated, side-effect-free liveness endpoint for reverse proxies and uptime probes.
- **`DECIDUOUS_API_DATA_DIR`** env var as an alternative to `--data-dir` (joining the existing `DECIDUOUS_API_TOKEN`), for clean container/systemd configuration.
- **Deployment artifacts** (`Dockerfile`, `deploy/`) — a container + Caddy auto-TLS reverse proxy, WAL-safe backup script, and a runbook for running the daemon behind a public subdomain.

### Security
- **The HTTP API is append-and-read only.** `delete_node`, `unlink_nodes`, `update_status`, and `update_prompt` are refused at the daemon (403), so a shared graph reachable by a bearer token cannot have its history erased or rewritten by any token holder.
- **`graph_id` is validated before any filesystem access**, closing a latent path-handling surface.

### Fixed
- **Cache/disk wedge** — a graph whose data directory was deleted under a running daemon left `PUT` answering 201 while every subsequent write 404'd forever. The filesystem is authoritative now: a vanished graph is re-created instead of wedging.


## [0.3.5] - 2025-12-10

### Fixed
- **Critical: Database path resolution now walks up directory tree** - Previously, `deciduous` used relative paths based on current working directory. Running commands from subdirectories or different directories would use/create a different database, making it appear like data was lost. Now `deciduous` walks up the directory tree to find `.deciduous/` folder, similar to how `git` finds `.git/`. This means:
  - Running `deciduous nodes` from `project/src/` correctly uses `project/.deciduous/deciduous.db`
  - Running commands from any subdirectory of an initialized project works correctly
  - No more "phantom" databases created in wrong directories

### Technical Details
- Modified `get_db_path()` in `src/db.rs` to traverse parent directories
- `DECIDUOUS_DB_PATH` env var still takes priority if set
- If no `.deciduous/` found anywhere up the tree, defaults to current directory (for `deciduous init`)

## [0.3.4] - 2025-12-10

### Added
- `deciduous sync` exports to `docs/graph-data.json` for GitHub Pages integration

## [0.3.3] - 2025-12-09

### Added
- `deciduous dot` command for DOT/PNG graph export
- `deciduous writeup` command for PR writeup generation
- `--auto` flag for branch-specific filenames

## [0.3.2] - 2025-12-09

### Added
- Initial public release
- Core decision graph functionality
- Web viewer with multiple visualization modes
- GitHub Pages deployment support
