# ExDoc Docs Portal — Discovery Phase

---
prompt-spec:
  id: "exdoc-docs-portal-02-discovery-phase"
  name: "ExDoc Docs Portal: Discovery Phase"
  version: "1.0.0"
  category: "development"
  description: "Focused architecture audit of ExDoc/Mix config, Phoenix static-serving topology, release/Docker topology, route conflicts, and authorization/exposure policy — must run before any implementation."
  parent_mission: "exdoc-docs-portal"
  index: ".aiad/prompts/exdoc-docs-portal/README.md"
  tags: ["exdoc", "discovery", "audit", "phoenix", "docker", "routes", "authz"]
---

## 3. Discovery phase

Perform a focused architecture audit before implementation.

### 3.1 ExDoc and Mix configuration

Inspect:

```text
mix.exs
apps/*/mix.exs
mix.lock
Makefile
justfile
scripts/
lib/mix/tasks/
```

Determine:

* where `:ex_doc` is declared,
* in which Mix environments it is available,
* whether umbrella-level `docs_config/0` already exists,
* which umbrella applications are included in the current documentation,
* whether documentation is currently generated as one umbrella portal or separately per application,
* current `source_url`, `source_ref`, `main`, `extras`, `groups_for_modules`, `groups_for_extras`, logos and assets,
* whether private/internal modules are intentionally excluded,
* whether warnings currently occur during `mix docs`,
* whether source links point to the correct repository and commit,
* whether documentation generation already has aliases, scripts, or CI jobs.

Do not duplicate an existing documentation pipeline. Extend or normalize it.

### 3.2 Phoenix static-serving topology

Inspect the actual web application responsible for the primary UI, likely but not assumed to be `apps/prismatic_web`.

Inspect:

```text
lib/*_web/endpoint.ex
lib/*_web/router.ex
lib/*_web/components/
lib/*_web/components/layouts*
lib/*_web/live/
priv/static/
config/config.exs
config/dev.exs
config/test.exs
config/prod.exs
config/runtime.exs
```

Determine:

* the primary endpoint,
* current `Plug.Static` configuration,
* current `static_paths/0` or equivalent,
* whether static paths are compile-time or runtime configurable,
* existing path prefixes,
* existing authentication pipelines,
* existing navigation components,
* existing development or admin menus,
* how external links and normal anchors are rendered,
* whether LiveView navigation is incorrectly used for non-LiveView static resources,
* CSP, security header, cache-control and content-type behavior,
* whether a reverse proxy base path is supported.

### 3.3 Release and Docker topology

Inspect:

```text
Dockerfile
docker-compose*.yml
rel/
config/runtime.exs
mix.exs release configuration
scripts/deploy/
lib/mix/tasks/deploy/
.github/workflows/
.gitlab-ci.yml
.gitlab-ci/
fly.toml
fly.*.toml
Helm/Kubernetes manifests if present
```

Determine:

* which application release is built,
* the build and runtime images,
* where `priv/static` is copied,
* whether release overlays exist,
* whether documentation can be generated in the builder stage,
* whether dev-only dependencies are currently available in the relevant build stage,
* whether the production dependency pass uses `MIX_ENV=prod`,
* whether ExDoc is excluded in production,
* whether generated documentation survives `mix release`,
* whether `mix phx.digest` currently includes the intended directory,
* whether the runtime image copies the complete release,
* whether the deployment uses a read-only filesystem,
* whether CI builds the same Dockerfile used in production.

### 3.4 Existing route conflicts

Search for all uses of:

```text
/docs
/documentation
/developer
/api-docs
/openapi
/swagger
/redoc
```

Do not claim `/docs` before proving it is available.

If `/docs` is occupied, select one canonical route and document the decision.

Do not create multiple aliases unless there is a demonstrated compatibility requirement.

### 3.5 Authorization and exposure policy

Determine whether generated source documentation may contain:

* internal-only modules,
* operational details,
* source links,
* file paths,
* internal hostnames,
* security-sensitive APIs,
* experimental modules,
* admin-only functionality.

Establish one explicit exposure model:

#### Preferred default

Documentation is built into the image but access is disabled in production unless explicitly enabled.

Example runtime variables:

```text
PRISMATIC_DOCS_ENABLED=true|false
PRISMATIC_DOCS_REQUIRE_AUTH=true|false
PRISMATIC_DOCS_PATH=/docs
```

Do not invent these exact names if the repository has a standard environment-variable naming scheme. Use the existing convention.

If authorization is required, do not assume `Plug.Static` alone can enforce it. Select a serving design that applies authorization correctly.
