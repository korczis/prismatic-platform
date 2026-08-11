# ExDoc Docs Portal — Non-Negotiable Prohibitions

---
prompt-spec:
  id: "exdoc-docs-portal-13-prohibitions"
  name: "ExDoc Docs Portal: Non-Negotiable Prohibitions"
  version: "1.0.0"
  category: "quality"
  description: "The hard-banned patterns for this mission — read this last as the final gate before declaring the vertical slice done."
  parent_mission: "exdoc-docs-portal"
  index: ".aiad/prompts/exdoc-docs-portal/README.md"
  tags: ["exdoc", "prohibitions", "guardrails", "anti-patterns"]
---

## 27. Non-negotiable prohibitions

Do not:

* serve documentation from `_build/dev`,
* generate documentation at application runtime,
* require Mix in the production container,
* add ExDoc as a runtime production dependency,
* hard-code localhost or a developer filesystem path,
* expose internal docs publicly by accident,
* use LiveView navigation for static ExDoc pages,
* weaken global CSP without evidence,
* add wildcard static file serving,
* permit path traversal,
* return the dashboard for missing documentation files,
* silently ignore ExDoc warnings,
* commit generated docs without repository policy,
* duplicate existing Mix tasks or navigation components,
* add custom CSS where the existing design system suffices,
* bypass worktree, hooks, tests, or quality gates,
* claim production readiness after testing only `mix phx.server` in development.

Complete the entire vertical slice from source documentation to production browser access. Stop only when the UI link, generated artifact, release package, Docker image, authorization boundary, CI gates and deep-link behavior are all demonstrated with evidence.
