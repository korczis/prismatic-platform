# ExDoc Docs Portal — Failure Behavior, Expected File Scope & Implementation Sequence

---
prompt-spec:
  id: "exdoc-docs-portal-11-failure-behavior-files-sequence"
  name: "ExDoc Docs Portal: Failure Behavior, File Scope & Phased Sequence"
  version: "1.0.0"
  category: "development"
  description: "Deterministic build-time/runtime failure semantics, the expected (narrow) set of touched files, and the mandatory 8-phase incremental implementation sequence with per-phase validation."
  parent_mission: "exdoc-docs-portal"
  index: ".aiad/prompts/exdoc-docs-portal/README.md"
  tags: ["exdoc", "failure-behavior", "scope", "implementation-phases", "incremental-delivery"]
---

## 20. Failure behavior

Define deterministic failure semantics.

### Build time

Fail when:

* ExDoc generation fails,
* output validation fails,
* required metadata cannot be generated under strict CI mode,
* release packaging omits docs,
* route conflict is detected,
* generated links are invalid beyond accepted baseline.

### Runtime

When docs are disabled:

```text
404
```

is preferred over `500`.

When docs are enabled but artifact is missing:

* log a high-severity structured error,
* expose a safe `503` or `404` according to existing policy,
* never crash the entire endpoint,
* fail startup only if the repository's production invariants require artifact presence.

Choose and document the behavior.

When a file is missing:

```text
404
```

Do not redirect to the application homepage.

---

## 21. Files likely to change

Determine exact paths through discovery. Expected categories include:

```text
mix.exs
apps/<primary_web_app>/mix.exs
apps/<primary_web_app>/lib/.../endpoint.ex
apps/<primary_web_app>/lib/.../router.ex
apps/<primary_web_app>/lib/.../components/...
apps/<primary_web_app>/lib/.../developer_docs*.ex
apps/<primary_web_app>/test/...
config/runtime.exs
config/test.exs
Dockerfile
justfile
CI configuration
e2e-playwright/...
docs/development/...
lib/mix/tasks/...
```

Do not touch every listed file automatically.

Keep scope narrow.

Do not refactor unrelated routing, navigation, Docker, or release code.

---

## 22. Implementation sequence

Execute incrementally.

### Phase 1: Baseline and architecture

* inspect repository,
* run baseline checks,
* map current docs/build/release/UI topology,
* identify route and authorization policy,
* write architecture decision.

### Phase 2: Canonical docs build

* normalize ExDoc configuration,
* implement canonical build task,
* implement verification task,
* add DX commands,
* generate and validate locally.

### Phase 3: Static serving

* package output into release-owned `priv`,
* implement static serving,
* add runtime configuration,
* add UI navigation,
* add unit and integration tests.

### Phase 4: Release integration

* build production release,
* verify artifact inclusion,
* start release,
* run HTTP smoke tests.

### Phase 5: Docker integration

* update builder/runtime stages,
* optimize caching,
* build image,
* run container smoke tests,
* inspect image delta.

### Phase 6: CI/CD

* add generation and verification jobs,
* add release/Docker smoke gates,
* configure artifacts and change rules,
* prove pipeline commands locally where possible.

### Phase 7: Browser validation

* add Playwright flow,
* validate desktop and mobile,
* verify refresh and deep links,
* check console/network errors.

### Phase 8: Documentation and cleanup

* write canonical guide,
* remove temporary artifacts,
* run formatting,
* run complete scoped validation,
* inspect diff for unrelated changes,
* create final implementation report.

At the end of every phase, run the smallest relevant tests before continuing.

Do not defer all validation until the end, where defects traditionally gather for their annual conference.
