# ExDoc Docs Portal — Configuration Model & Authentication/Authorization

---
prompt-spec:
  id: "exdoc-docs-portal-08-configuration-and-auth"
  name: "ExDoc Docs Portal: Configuration Model & Auth"
  version: "1.0.0"
  category: "development"
  description: "Define the runtime configuration boundary (enabled/require_auth/path/filesystem_root) and the authorization model reusing the existing auth mechanism, with a real access-control pipeline rather than link-hiding."
  parent_mission: "exdoc-docs-portal"
  index: ".aiad/prompts/exdoc-docs-portal/README.md"
  tags: ["exdoc", "configuration", "runtime-exs", "authorization", "rbac"]
---

## 13. Configuration model

Create one configuration module or extend an existing appropriate configuration boundary.

Conceptual API:

```elixir
PrismaticWeb.DeveloperDocs.enabled?()
PrismaticWeb.DeveloperDocs.require_auth?()
PrismaticWeb.DeveloperDocs.web_path()
PrismaticWeb.DeveloperDocs.filesystem_root()
```

Use names consistent with the discovered codebase.

Requirements:

* runtime environment parsing in `runtime.exs`,
* strict boolean parsing,
* path validation,
* safe defaults,
* startup-time validation,
* no repeated raw `System.get_env/1` calls throughout UI and Plug code,
* no compile-time capture of runtime-only values,
* test overrides through application environment,
* no secrets logged.

Suggested defaults:

```text
development:
  enabled = true
  require_auth = true or existing dev policy
  path = /docs

test:
  enabled = true for integration tests

production:
  enabled = false unless explicitly enabled
  require_auth = true
```

Adapt these defaults to existing platform security policy.

---

## 14. Authentication and authorization

If documentation requires authentication:

1. Reuse the existing authentication mechanism.
2. Define the required role or permission.
3. Prefer an explicit capability such as:

   * developer,
   * operator,
   * administrator,
   * internal documentation access.
4. Do not equate "logged in" with "allowed to inspect internal source APIs" unless current policy does.
5. Add authorization tests.
6. Ensure unauthenticated requests do not reveal whether particular module pages exist if that matters to the threat model.
7. Handle expired sessions consistently.
8. Do not rely only on hiding the navigation item.

If a custom static Plug is mounted before session/authentication plugs, fix the pipeline ordering. A hidden link is not access control, despite the web industry's recurring attempts to treat CSS as a security boundary.
