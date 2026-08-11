# ExDoc Docs Portal — Acceptance Criteria, Validation Commands, Deliverables & Final Response Format

---
prompt-spec:
  id: "exdoc-docs-portal-12-acceptance-validation-deliverables-format"
  name: "ExDoc Docs Portal: Acceptance, Validation, Deliverables & Response Format"
  version: "1.0.0"
  category: "quality"
  description: "The full checklist bar for calling the mission done, the exact validation commands that must actually be run with evidence, the required deliverable set, and the mandated final report structure."
  parent_mission: "exdoc-docs-portal"
  index: ".aiad/prompts/exdoc-docs-portal/README.md"
  tags: ["exdoc", "acceptance-criteria", "validation-evidence", "deliverables", "final-report"]
---

## 23. Acceptance criteria

The implementation is complete only when every applicable criterion is proven.

### Build

* [ ] One canonical command generates the ExDoc portal.
* [ ] Generation starts from a clean staging directory.
* [ ] Output validation is automatic.
* [ ] Repeated builds are idempotent.
* [ ] Source revision and version are included.
* [ ] No machine-specific URLs or paths are present.
* [ ] Documentation warnings introduced by the change are zero.

### UI

* [ ] Documentation is reachable from the correct application navigation.
* [ ] The link uses a normal anchor.
* [ ] The item obeys runtime enablement.
* [ ] The item obeys authorization.
* [ ] Desktop and mobile layouts work.
* [ ] Keyboard and screen-reader semantics are correct.
* [ ] No duplicate navigation implementation was created.

### HTTP serving

* [ ] `/docs` and `/docs/` behave consistently.
* [ ] Known module deep links work.
* [ ] Browser refresh works.
* [ ] Search works.
* [ ] Static assets have correct MIME types.
* [ ] Missing files return `404`.
* [ ] Traversal attempts are rejected.
* [ ] Unsupported methods are rejected appropriately.
* [ ] Cache headers are correct.
* [ ] Security headers are not weakened.

### Release

* [ ] Documentation exists inside the assembled release.
* [ ] Runtime does not need Mix or ExDoc.
* [ ] Release works from an arbitrary working directory.
* [ ] Release works with a read-only documentation tree.
* [ ] Release smoke tests pass.

### Docker

* [ ] Production image builds from a clean checkout.
* [ ] Documentation is generated during the build or supplied through an existing trusted artifact mechanism.
* [ ] Runtime image contains no documentation build toolchain.
* [ ] Container smoke tests pass.
* [ ] Disabled and authenticated modes behave correctly.
* [ ] Image-size delta is measured and reasonable.

### CI/CD

* [ ] Docs generation is gated.
* [ ] Structural/link verification is gated.
* [ ] Release packaging is gated.
* [ ] Docker serving is gated.
* [ ] CI uses production-representative commands.
* [ ] Internal docs are not accidentally published as public CI artifacts.

### Quality

* [ ] Formatting passes.
* [ ] Compilation passes with the repository's required warning policy.
* [ ] Scoped tests pass.
* [ ] Relevant doctrine checks pass.
* [ ] Security analysis passes.
* [ ] No hook is bypassed.
* [ ] No unrelated files are changed.
* [ ] No TODO, placeholder, stub, fake implementation, or temporary workaround remains.

---

## 24. Required validation commands

Discover and use the repository's actual command names.

At minimum, execute the equivalent of:

```bash
mix format --check-formatted
mix compile --warnings-as-errors
mix test <scoped test paths>
mix credo --strict
mix docs
mix <canonical-docs-verifier>
mix release
docker build ...
docker run ...
curl ...
npx playwright test <docs test>
```

Also run the repository-required:

* fast doctrine gate,
* dependency checks,
* documentation checks,
* security checks,
* release checks,
* worktree checks,
* pre-commit validation.

Do not claim a command passed unless it was actually executed and its exit status was zero.

If a full repository gate fails due to a proven unrelated baseline issue:

1. capture the exact command,
2. capture the exact failure,
3. prove the failure exists outside the changed scope,
4. run all narrower relevant checks,
5. report the limitation explicitly.

Do not reclassify a new failure as "pre-existing" merely because fixing it would be inconvenient.

---

## 25. Required deliverables

Produce:

1. working implementation,
2. tests,
3. production release integration,
4. Docker integration,
5. CI/CD integration,
6. Playwright coverage,
7. canonical developer documentation,
8. architecture decision record,
9. final validation report,
10. concise final summary.

The final report must include:

```text
Architecture selected
Canonical documentation URL
Authorization model
Runtime configuration
Generated artifact location
Release artifact location
Docker stages changed
CI jobs changed
Tests added
Commands executed
Pass/fail results
Release size delta
Docker image size delta
Known limitations
Exact remaining work
```

If no remaining work exists, state that explicitly and support it with executed validation evidence.

---

## 26. Final response format

When implementation is complete, respond with:

### Result

A brief factual summary of what now works.

### Architecture

The selected serving and packaging design and why.

### Changed files

Grouped by:

* build,
* web/runtime,
* release/Docker,
* CI,
* tests,
* documentation.

### Developer workflow

Exact commands to:

```text
build docs
serve locally
open docs
verify docs
build release
build Docker image
run smoke tests
```

### Runtime configuration

Exact environment variables, defaults and security semantics.

### Validation evidence

A table containing:

```text
Command | Result | Relevant output
```

### Deployment behavior

Explain:

* local development,
* release,
* Docker,
* reverse proxy,
* enabled/disabled state,
* authenticated/unauthenticated state.

### Remaining limitations

Only real limitations. No ceremonial backlog generation.
