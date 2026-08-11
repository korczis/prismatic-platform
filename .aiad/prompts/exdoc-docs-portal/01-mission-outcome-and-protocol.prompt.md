# ExDoc Docs Portal — Mission Outcome & Operating Protocol

---
prompt-spec:
  id: "exdoc-docs-portal-01-mission-outcome-and-protocol"
  name: "ExDoc Docs Portal: Mission Outcome & Operating Protocol"
  version: "1.0.0"
  category: "development"
  description: "Defines the target user journey/acceptance bar for the ExDoc documentation portal integration and the mandatory pre-work discovery/compliance protocol before touching code."
  parent_mission: "exdoc-docs-portal"
  index: ".aiad/prompts/exdoc-docs-portal/README.md"
  tags: ["exdoc", "documentation", "phoenix", "mission-outcome", "protocol", "worktree"]
---

## 1. Mission outcome

Deliver a documentation portal with the following user journey:

1. A developer or authorized operator opens the Prismatic UI.
2. The application navigation contains a clearly labeled documentation entry, such as:

   * `Developer Documentation`
   * `API Documentation`
   * or the existing Czech UI equivalent required by the platform language doctrine.
3. Clicking the entry navigates to the generated ExDoc portal.
4. The documentation is served from the same deployed application origin under a stable path, preferably:

```text
/docs
```

or, if `/docs` is already occupied:

```text
/developer/docs
```

5. Direct deep links work:

```text
/docs/Prismatic.SomeModule.html
/docs/search.html?q=module
/docs/assets/dist/app-*.js
```

6. Refreshing any valid documentation page works without redirect loops or Phoenix route errors.
7. Invalid documentation paths return a proper static `404`, not the application dashboard, an HTML exception page, or a misleading `200`.
8. The documentation artifact is generated during the build and copied into the production release.
9. Production does not require Mix, source code, Hex, Git, Node.js, or ExDoc at runtime.
10. Documentation availability can be controlled through explicit configuration.
11. CI verifies that documentation generation, packaging, routing, assets, links, and Docker deployment all work.

Do not mark this task complete until the full build-to-browser path is proven.

---

## 2. Mandatory operating protocol

Before modifying code:

1. Read the repository-level operational instructions:

   * `CLAUDE.md`
   * `AGENTS.md`
   * relevant `.claude/modules/...` documentation
   * relevant `.aiad/policies/...` files
   * application-level `CLAUDE.md` files for every touched application
   * deployment and worktree documentation
   * current session context
2. Follow the repository's worktree operating system.
3. Create or use a dedicated worktree and branch for this mission.
4. Declare the intended path scope before editing.
5. Inspect the repository rather than assuming a standard Phoenix layout.
6. Use repository-native discovery commands, especially Git Trees where available.
7. Run the prescribed pre-change validation baseline.
8. Record:

   * current branch and commit,
   * dirty state,
   * relevant existing routes,
   * existing documentation aliases and Mix tasks,
   * current release structure,
   * current Docker build stages,
   * current endpoint static configuration,
   * CI systems present,
   * existing UI navigation components,
   * existing authorization model.

Do not modify the shared root working copy for non-trivial work.

Do not bypass hooks.

Do not use `--no-verify`.

Do not fabricate missing commands, agents, policies, applications, or quality gates. Discover their actual names.
