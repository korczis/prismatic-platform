# GitLab projection and reconciliation

Modules: `Prismatic.Milestones.GitLab.Projection`, `Prismatic.Milestones.GitLab.Reconcile`,
`Prismatic.Milestones.GitLab.Cache`, `Prismatic.Milestones.Render`, `Prismatic.Milestones.Marker`.
Transport: the canonical adapter `Prismatic.Issues.Adapters.GitLab` (Req), extended with milestone
find/create/update, raw issue create/update/get/list (paginated), issue links, an `auth_scheme`
(`PRIVATE-TOKEN` for personal access tokens, `Authorization: Bearer` for OAuth tokens) and injectable
`req_options` (tests use `plug: {Req.Test, …}`). The adapter's application config is only set in
production, so the `mix milestone.*` tasks pass credentials from the environment: `GITLAB_TOKEN`,
`GITLAB_PROJECT_ID`, optional `GITLAB_API_BASE`, optional `GITLAB_AUTH_SCHEME=bearer|private_token`
(a 64-hex OAuth token — what `glab auth status --show-token` prints after a browser login — is
detected and sent as Bearer automatically).

## Levels

| Level | Command | Network | Mutation |
|---|---|---|---|
| preview | `mix milestone.sync <key> --bodies` (dry run) | reads | none |
| plan | `mix milestone.sync <key>` (dry run) | reads | none |
| apply | `mix milestone.sync <key> --apply` | reads + writes | milestone, issues, labels, links, cache file |
| reconcile | `mix milestone.inspect <key> --remote` | reads | none |

`apply` refuses a spec with `:error` findings. It runs the plan operation by operation
(`create_milestone`, `update_milestone`, `create_issue`, `update_issue`, `relabel_issue`, `link`,
`skip`, `noop`), stops at the first failure and reports the failing operation, then runs a second pass
that refreshes dependency lines with the now-known `#iid`s, attaches issues created before the
milestone existed and links deferred edges. The cache is written only after every identity is
confirmed. An exclusive lock file (`<key>.gitlab.json.lock`) serialises applies of one spec from the
same checkout (`{:error, {:sync_in_progress, path}}`; the file records the holder's pid and time;
it is removed on any normal or exceptional exit and survives only a killed VM — delete it then, as the
task's error message says); applies from
different machines are **not** protected — GitLab has no conditional create — so the guarantee is
"sequential retries converge", not "concurrency-safe". Issue listings that would exceed the page
budget fail closed (`{:error, {:pagination_truncated, page}}`) instead of silently omitting issues.

## What is projected

**Milestone**: title = spec title; description = specification region + status region (below);
`due_date`.

**Issue**: title = spec title; labels = `type/<type>`, `scope/<scope_label>`, `priority/<P>`, extra
`labels`; description = one managed region with
`## Summary` (objective), optional Context / Current State / Desired State, `## Scope`,
`## Dependencies`, `## Acceptance Criteria` (checkboxes with verification commands), `## Required
Validation` (declared commands + `mix check.doctrines --pillar <p> --changed` for universal/applicable
wired pillars), optional Regression / Evidence / Risks, `## Doctrine Applicability` (table with
rationales and the list of unclassified wired pillars), `## Execution` (kind, capabilities, autonomy
level, estimate), `## Completion Report` (placeholder for the executor).

**Links**: one `relates_to` link per `requires` edge (navigation only; `blocks`/`is_blocked_by` need
GitLab Premium). The canonical dependency record is the `## Dependencies` block.

Managed labels are `type/*`, `scope/*` and `priority/*`: the projection adds the wanted ones and
removes stale managed ones, and never touches other labels. Readiness is **never** written back as a
label (a projected `blocked` label read back as a signal would freeze readiness); it lives in the
milestone's status region and in `mix milestone.inspect`. `status/*` labels are owned by humans and
executors; a human blocks an issue with `blocked` or `status/blocked`, which is read back as an
external block. GITL names (`status/review`, `status/todo`) and the older `status/in-review` are
both understood.
Only a **closed** issue counts as done for dependency resolution: an open issue labelled
`status/done` is reported as `completed` (claimed, awaiting verification and closure) and does not
unblock its dependents.

## Correlation marker and managed regions

```markdown
<!-- prismatic-milestone:begin {"spec":"ares-rate-limiting","issue":"token-bucket","rev":1} -->
…generated Markdown…
<!-- prismatic-milestone:end -->
```

The begin marker (JSON with fixed key order) identifies the spec, the issue key and the spec revision
that rendered the region. HTML comments are invisible in GitLab. The milestone description carries a
second region, `<!-- prismatic-milestone-status:begin/end -->`, holding derived state (`# Current
Status`, the issue index) that is regenerated on every sync.

## Idempotency and reconciliation

`Reconcile.fetch/2` locates the milestone by its marker: exact title first, then a description
search for the marker JSON, so a milestone renamed in GitLab is still recognised (`title_changed`
drift; the spec title is restored once the spec revision advances). A milestone with the spec title
and no marker is adopted (legacy); one carrying another spec's marker is a hard error
(`{:error, {:milestone_title_taken, title, iid}}`) — GitLab rejects duplicate milestone titles and
silently updating it would let one spec overwrite another. Issues are found by marker (project-wide
search `prismatic-milestone:begin` in descriptions, filtered to this spec key) plus every issue in the
milestone; an issue with **no** marker is matched by exact title (legacy adoption), an issue with a
foreign marker never is. Duplicated matches and unmatched issues are reported
(`unmatched_remote_issue`), never guessed; an issue sitting outside the milestone is reported as
`milestone_mismatch` and attached on apply.

Known limitation: the managed region includes the doctrine applicability table, whose *universal*
row set is derived from `mix.exs` at render time. When the pre-commit pillar set changes, every
region differs at an unchanged spec revision and is reported as `managed_region_edited`; re-sync with
`--force-managed` or bump the revision.

Decision table for an existing description at spec revision *R*:

| Remote description | Action |
|---|---|
| empty | write the region |
| no marker (legacy body) | place the region on top, keep the legacy text below |
| marker rev < R | regenerate the region, keep text outside it |
| marker rev = R, region byte-identical | nothing |
| marker rev = R, region differs only by `#iid` references | refresh (our own earlier render) |
| marker rev = R, region differs otherwise | **skip** and report `managed_region_edited` (a human edited inside the block); `--force-managed` overrides |
| marker rev > R | **skip** and report `revision_ahead` (update the spec first) |

Titles follow the same rule: renamed in GitLab at the current revision → kept (`title_changed` drift);
spec revision advanced → the spec title wins. Retrying after a partial failure converges because every
already-created issue is found by its marker.

## The cache

`.aiad/milestones/<key>.gitlab.json` records `{spec, revision, project, milestone {id, iid, title,
web_url}, issues {key: {id, iid, web_url}}, synced_at}`. It is advisory: `inspect` uses it for `#iid`
display when `--remote` is not given, and reconciliation never trusts it over GitLab.

## Telemetry

`[:prismatic, :milestones, :validate | :sync | :reconcile, :start | :stop | :exception]` spans and
`[:prismatic, :milestones, :projection, :op]` per operation, with keys and counts only — never bodies
or tokens.

## Security notes

- Credentials come from the adapter configuration (environment variables); nothing is logged or
  written to the cache, the spec or GitLab bodies.
- No shell is spawned; all calls are Req requests through the adapter.
- Issue bodies are rendered from spec fields as Markdown; spec content is trusted repository content.
  Untrusted remote content (human edits) is compared and preserved, never executed or re-rendered.

## Closure is not ours to perform

The projection has no closure capability at all: there is no `state_event` anywhere in
`Prismatic.Milestones`, and adding one needs the reasoning below answered first, not a flag.

A closed issue is the one signal a dependent issue's readiness rests on, so a wrong closure does not
merely mislabel one ticket — it unblocks work whose prerequisite was never met. Closure is therefore
a human act informed by evidence, and the planning plane only ever *observes* it:

- **Closed is an observation, never a conclusion.** `Reconcile.status/1` maps a closed issue to
  `:done` because GitLab says so, not because anything was verified.
- **Absence of evidence is not evidence.** A commit mentioning `#IID`, a file that exists, or a
  checkbox in the body are not verification. An unverifiable requirement stays unverified.
- **Fail closed.** When the state cannot be established, the issue stays open.

On 2026-08-31 an unauthorized script (`work_item_reconciliation_engine.py`, removed; git blob
`1270e6200cf7838578d5a2f18dbc9208125e2b57`) closed 118 issues in one loop, stamping each with a
verification report whose requirement verdicts were generated from the issue's own checkboxes and
whose quoted test result was a hardcoded string no test run produced. Every branch in it was a
closing branch — it had no code path that could leave an issue open. The state was restored from
GitLab's `resource_state_events` / `resource_label_events` by `scripts/gitlab_incident_restore.py`,
which is read-only until `--apply` and refuses to act on an empty or unexpected plan.
