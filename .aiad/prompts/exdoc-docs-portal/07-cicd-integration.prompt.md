# ExDoc Docs Portal — CI/CD Integration

---
prompt-spec:
  id: "exdoc-docs-portal-07-cicd-integration"
  name: "ExDoc Docs Portal: CI/CD Integration"
  version: "1.0.0"
  category: "infrastructure"
  description: "Wire documentation generation, quality verification, release packaging, and Docker smoke-testing into the repository's authoritative CI/CD pipeline, with sane triggers, artifacts, and deployment gating."
  parent_mission: "exdoc-docs-portal"
  index: ".aiad/prompts/exdoc-docs-portal/README.md"
  tags: ["exdoc", "ci", "cd", "gitlab-ci", "github-actions", "deployment-gating"]
---

## 12. CI/CD integration

Integrate documentation validation into the actual CI system or systems used by the repository.

Do not add dead configuration to every possible CI vendor just because directories exist.

Identify the authoritative pipeline.

### 12.1 Required CI jobs

Create or extend jobs for:

#### Documentation generation

```text
docs:build
```

Responsibilities:

* fetch appropriate dependencies,
* generate docs,
* fail on generation errors,
* run structural verification,
* archive the static output where useful.

#### Documentation quality

```text
docs:verify
```

Responsibilities:

* unresolved reference checks,
* internal link checks,
* required-page checks,
* metadata checks,
* prohibited-content checks if required,
* deterministic build checks where practical.

#### Release packaging

```text
release:docs-smoke
```

Responsibilities:

* build the production release,
* prove docs are inside it,
* start the release,
* execute HTTP smoke tests.

#### Docker integration

```text
docker:docs-smoke
```

Responsibilities:

* build the real production image,
* start the container,
* test UI link destination and static files,
* inspect headers,
* shut down cleanly,
* collect logs on failure.

Combine jobs if the current CI policy favors fewer jobs, but preserve each responsibility.

### 12.2 Pipeline triggers

Run lightweight documentation generation when relevant files change:

```text
mix.exs
mix.lock
apps/**/*.ex
apps/**/*.exs
README.md
docs/**/*.md
Dockerfile
config/**
relevant scripts and Mix tasks
```

Run release and Docker smoke tests on:

* merge requests touching relevant files,
* default branch,
* release tags,
* deployment pipeline.

Do not run an expensive full Docker build for completely unrelated text changes unless repository policy mandates it.

### 12.3 Artifacts

Where useful, publish:

* generated ExDoc HTML,
* link-check report,
* metadata manifest,
* Docker smoke logs,
* screenshots only if an existing visual-testing system is used.

Set sensible retention.

Do not publish internal documentation as a publicly accessible CI artifact if the repository is private or the docs contain sensitive internals.

### 12.4 Deployment gating

A production deployment must fail before rollout if:

* docs are enabled but absent,
* docs metadata does not match the release,
* the UI points to a missing route,
* the Docker smoke test fails,
* static assets return incorrect MIME types,
* authorization policy is violated.

When docs are explicitly disabled, their absence may be allowed only if this is the selected build policy.

Prefer always building the artifact and controlling exposure at runtime, unless image-size or confidentiality analysis proves otherwise.
