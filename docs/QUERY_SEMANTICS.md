# Query and completion semantics

Status: proposed contract, with an experimental opt-in evidence-preserving read implemented
on top of [PR 350](https://github.com/notactuallytreyanastasio/deciduous/pull/350).
The contract distinguishes implemented behavior from future changes. It does
not migrate existing records or authorize a cleanup run.

## What a query promises

A query returns recorded evidence that helps answer a question. It identifies
the records, relationships, scope, and omissions a caller needs to inspect.
The caller must still judge whether the evidence establishes the answer.

A graph records assertions about a system. Connectivity, a recent timestamp,
or a completed status does not independently establish that an assertion is
true or still applies. A title can omit a qualification in its description.

## Separate the meanings

| Dimension | Meaning | Example |
| --- | --- | --- |
| Execution | Whether an obligation was fulfilled | An implementation action is complete after its acceptance check |
| Applicability | Where and when a decision governs | A protocol decision applies to API v2, while v1 retains the earlier format |
| Relevance | Whether a record helps answer this question | A rejected option helps explain why a design was selected |

Keep the existing node vocabulary. Goals and actions describe work;
options, decisions, and revisits describe reasoning; observations and outcomes
provide evidence. These categories guide interpretation, rather than creating
three separate stores. Evidence may support several decisions.

The current status field remains recorded lifecycle information. A completed
decision can still govern. An abandoned experiment can contain relevant
evidence. A pending option with an explicit `chosen` relationship was selected,
even if nobody updated its status. Do not normalize those records on read.

## Relationships and scope

Use existing typed relationships where their meaning fits. `chosen` and
`rejected` carry selection and rejection reasons. `requires` and `blocks`
express dependencies. `leads_to` alone does not establish ownership, acceptance,
or replacement. Reachability never authorizes a cascading status update.

The target model must be able to express:

- The options considered, the choice made, and its rationale.
- The assumptions or constraints supporting that choice.
- Evidence that supports or challenges those assumptions.
- The component, version, environment, and effective period where the choice applies.
- A replacement decision and the scope in which it supersedes an earlier choice.

This change does not add those relationships to the schema. Existing revisits,
metadata, and descriptions remain evidence. If prose says a decision replaced
another but no replacement edge exists, report that distinction. Do not invent
an edge or resolve a conflict solely by selecting the newest node.

## Query contracts

| Intent | Evidence the answer needs | Unsupported shortcut |
| --- | --- | --- |
| Resume work | Open obligations, blockers, recent relevant outcomes | Treat every descendant as unfinished work |
| Explain current design | Decision, applicable scope, rationale, known challenges | Treat `active` as the only applicable status |
| Reconsider a choice | Alternatives, rejection reasons, assumptions, changed evidence | Remove historical failures because they are retired |
| Explain history | Choices, replacements, and the observations motivating them | Infer a causal sequence from timestamps alone |

These are evaluation contracts, not four new API modes. `ask_graph` still uses
its existing retrieval routes. The new projection does not claim to resolve
scope, infer assumptions, or synthesize a natural-language answer.

## Implemented response projection

`ask_graph` accepts `evidence_mode: "legacy" | "preserve"`. The default is
`legacy`, retaining PR 350's behavior. In `preserve` mode:

- `include_retired: false` can remove retired observations from result
  candidates. Historical supporting context remains available.
- Connected records carry their original status and stable change ID. Their
  response role is supporting evidence, not a current recommendation.
- Lean context favors explicit choices, dependencies, and revisits ahead of
  generic chronology. This is a deterministic heuristic; it cannot guarantee
  that a selected edge is decisive.
- Omission counts distinguish the raw context from the returned context.
  A description truncation flag and exact `show_node` call allow inspection.
- Expansion uses the node's actual workspace. The existing workspace access
  checks still apply, including pinned clients.
- A request without context says context was not requested; it does not
  report the absent context as an empty graph.

The edge cap is still a budget. A caller that needs the full explanation must
follow the expansion handle. Preservation improves inspectability; it does not
make the initial result semantically complete.

An initial private ten-question comparison found that both lean projections
lost qualifying text that expansion recovered. The semantic edge priority
also omitted one required record that legacy ordering retained. This mode is
an experiment, not a recommended default. Evidence selection needs evaluation
against the question's requirements; edge type alone is insufficient.

### Trying the read mode

On a 1.2.0 server, call `ask_graph` with your normal workspace and question,
adding these arguments for the experiment:

```json
{
  "detail": "lean",
  "include_retired": false,
  "evidence_mode": "preserve"
}
```

Inspect `description_truncated` and `context_coverage`, then follow the supplied
expansion calls when evidence is missing. Compare with the same question using
`detail: "full"`, `include_retired: true`, and `evidence_mode: "legacy"`.
These per-call arguments do not change deployment defaults or graph records.
The experiment measures evidence availability; it performs no formal proof.

## Completion contract for cleanup clients

A merge establishes integration into a target branch. It does not by itself
establish deployment, installation, production validation, or completion of
the containing goal. A cleanup client should:

1. Record the merge fact with repository, PR, merge commit, timestamp, and
   evidence source. Deduplicate by repository, PR, and merge commit. Keep
   deployment and validation as distinct evidence.
2. Identify the exact obligation and its explicit acceptance rule. A rule
   may accept `pr_merged` for an implementation action. Deployment or manual
   acceptance requires its own evidence.
3. Propose a completion only when the rule is satisfied and no unresolved
   prerequisite, conflicting evidence, or later follow-up blocks it. Otherwise
   preserve the existing state and explain what needs review.
4. Apply any approved change using an expected prior status and the evidence
   revision the plan evaluated. Recheck before writing. A successful status
   compare-and-set alone does not prove the description or relationships are unchanged.
5. Undo only the change made by that run, and refuse to overwrite intervening
   updates. Keep the audit trail.

An unselected option remains unselected unless the record establishes that it
was rejected or deferred. A retired handoff can contain an unresolved obligation;
extract and link that obligation before expiring the coordination note.

Existing ambiguous goals belong in a review queue. Do not fabricate acceptance
rules to make old work fit the automation. Preserve unrecognized metadata and
recorded status while mapping the legacy graph.

Worktree removal is an independent resource policy. Use fresh Git checks for
cleanliness, retained commits, checkout identity, and the workflow's age and
ownership conditions. A status in this graph never proves that a checkout is
safe to remove. This repository change performs no worktree cleanup.

## Evaluation and rollout

Use the same frozen graph snapshot and fixed questions for full, legacy lean,
and evidence-preserving lean reads. Keep private snapshots outside this public
repository. Public regression fixtures must be explicitly synthetic.

Run the comparison against an existing migrated local test database:

```sh
MIX_ENV=test mix deciduous.evidence_eval \
  --snapshot /private/graph.json \
  --questions /private/questions.json \
  --json /private/report.json
```

The task imports into a disposable SQL-sandbox workspace and rolls it back.
It refuses remote database hosts. Inputs and reports remain outside the source
repository. The question file supplies required change IDs, directed edges,
exact fact strings, expected conclusions, and forbidden inferences. Expansions
follow only disclosed IDs, never missing gold IDs. The default is at most
100 `show_node` calls per question and mode; use `--max-expansions` to set a
smaller budget. This measures a bounded one-hop strategy, not an optimized
agent or the full-query expansion handle.

The three modes share one imported workspace per run. Import regenerates
server IDs, so ties may order differently between separate runs. Keep the
source revision, runtime versions, input hashes, and any uncommitted diff with
the report. Treat small rank changes across runs as a measurement question,
not automatic evidence that one mode is better.

Measure initial and expanded evidence coverage, required relationship
rationales, exact fact retention, response bytes, and expansion calls. Bytes
are not tokens. Token measurements require a named tokenizer. Mechanical
coverage does not adjudicate a natural-language answer: reviewers separately
check supported conclusions, forbidden inferences, and uncertainty.

Test empty and adversarial-only sets, missing evidence, late revisions,
retired observations, partial goals, contradictory records, and pinned
workspaces. Report failures as well as gains. Do not enable a server-wide
default solely because output got smaller.

Adopt the read mode explicitly first. Integrate the completion policy into the
cleanup client's read-only planner, review its output, then run a bounded
canary after authorization. Broad historical backfills and production settings
remain separate rollout steps.
