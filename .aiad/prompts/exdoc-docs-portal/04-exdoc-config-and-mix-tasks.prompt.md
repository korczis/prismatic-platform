# ExDoc Docs Portal — ExDoc Configuration & Mix Tasks / DX Commands

---
prompt-spec:
  id: "exdoc-docs-portal-04-exdoc-config-and-mix-tasks"
  name: "ExDoc Docs Portal: ExDoc Configuration & Mix Tasks"
  version: "1.0.0"
  category: "development"
  description: "Normalize umbrella ExDoc metadata/coverage/quality gates and implement the canonical mix task surface (build/clean/verify/open) plus watch-mode DX."
  parent_mission: "exdoc-docs-portal"
  index: ".aiad/prompts/exdoc-docs-portal/README.md"
  tags: ["exdoc", "mix-tasks", "developer-experience", "documentation-quality"]
---

## 6. ExDoc configuration

Normalize the umbrella ExDoc configuration so that the generated portal is useful rather than a raw landfill of modules.

### 6.1 Required metadata

Configure or verify:

```elixir
docs: [
  main: "...",
  name: "Prismatic",
  source_url: "...",
  source_ref: "...",
  extras: [...],
  groups_for_extras: [...],
  groups_for_modules: [...],
  before_closing_body_tag: ...,
  before_closing_head_tag: ...
]
```

Only use options supported by the installed ExDoc version.

Resolve `source_ref` from CI or Git metadata without shell injection.

When source control metadata is unavailable, degrade predictably.

### 6.2 Umbrella coverage

Determine which applications should appear in the documentation portal.

Do not blindly expose all modules.

Define explicit inclusion/exclusion rules for:

* public platform APIs,
* shared behaviours and protocols,
* core data structures,
* orchestration surfaces,
* developer extension points,
* internal implementation modules,
* generated modules,
* test support,
* migrations,
* web endpoints,
* schemas,
* temporary or experimental applications.

Prefer a documented allowlist or principled grouping over a giant undocumented exclusion regex.

### 6.3 Main page

Create or reuse a high-quality ExDoc landing page that contains:

* what the documentation covers,
* version and Git revision,
* how to navigate umbrella applications,
* architecture entry points,
* core developer workflows,
* links back to the running Prismatic application,
* links to repository documentation where appropriate,
* a warning when the portal documents internal APIs,
* generation metadata.

Do not duplicate the entire repository README.

### 6.4 Documentation quality gate

Run ExDoc with warnings treated as failures if supported by the current setup.

At minimum fail CI on:

* unresolved references,
* missing extras,
* invalid module links,
* duplicate IDs,
* documentation generation errors,
* absent `index.html`,
* empty module index.

Do not attempt to repair thousands of unrelated documentation warnings under this mission. Establish a measured baseline and either:

* fix warnings caused by this implementation, or
* create a narrowly scoped, documented baseline mechanism consistent with repository policy.

No silent suppression.

---

## 7. Mix tasks and developer commands

Implement an ergonomic, canonical command surface.

Prefer one custom Mix task as the source of truth, for example:

```text
mix prismatic.docs.build
```

Use the repository's existing task namespace if another canonical namespace already exists.

The task should:

1. validate prerequisites,
2. determine version and Git revision,
3. remove stale staging output,
4. invoke ExDoc through supported APIs or `Mix.Task.run("docs", ...)`,
5. generate into an explicit output directory,
6. validate required output,
7. write build metadata,
8. copy or atomically publish files into the release-owned destination,
9. print the final filesystem location,
10. print the local browser URL when applicable,
11. return non-zero on any failure.

Add complementary commands only when they provide real value:

```text
mix prismatic.docs.build
mix prismatic.docs.clean
mix prismatic.docs.verify
mix prismatic.docs.open
```

Do not create six wrappers that all call each other and turn one command into archaeology.

Add aliases or `just` recipes consistent with the repository:

```text
just docs
just docs-open
just docs-verify
```

Potential local workflow:

```bash
just docs
just serve
open http://localhost:4000/docs
```

The exact commands must follow discovered repository conventions.

### 7.1 Developer watch mode

Evaluate a DX-oriented watch mode.

Possible behavior:

* watch changes to `lib/**/*.ex`, `README.md`, selected `docs/**/*.md`, and `mix.exs`,
* debounce changes,
* rebuild documentation,
* retain the last valid artifact if a rebuild fails,
* print concise failure output,
* avoid restarting Phoenix unnecessarily.

Implement only if it can be done using existing tooling without creating a fragile daemon.

A simple documented two-terminal workflow is acceptable if it is more reliable.

### 7.2 Local opening

`mix ...docs.open` or `just docs-open` should:

* build documentation if missing or stale,
* resolve `PHX_HOST`, `PORT`, and docs path,
* open the correct URL on macOS/Linux where supported,
* otherwise print the URL,
* never depend on a hard-coded developer home directory.
