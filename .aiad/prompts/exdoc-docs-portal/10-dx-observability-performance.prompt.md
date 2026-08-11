# ExDoc Docs Portal — Developer Experience, Observability & Performance/Size

---
prompt-spec:
  id: "exdoc-docs-portal-10-dx-observability-performance"
  name: "ExDoc Docs Portal: DX, Observability & Performance"
  version: "1.0.0"
  category: "development"
  description: "Frictionless developer workflow and canonical guide, minimal useful observability (no surveillance-grade logging), and size/performance guardrails for the generated artifact and image."
  parent_mission: "exdoc-docs-portal"
  index: ".aiad/prompts/exdoc-docs-portal/README.md"
  tags: ["exdoc", "developer-experience", "observability", "telemetry", "performance", "image-size"]
---

## 17. Developer experience

The completed integration should provide a frictionless workflow.

### Required DX

A new developer should be able to discover and run:

```bash
just docs
just serve
```

and then visit:

```text
http://localhost:<resolved-port>/docs/
```

The command output should clearly state:

* what is being generated,
* source revision,
* output destination,
* served URL,
* whether access requires login,
* how to clean or rebuild.

### Documentation

Add or update one canonical developer document covering:

* purpose,
* architecture,
* local generation,
* local serving,
* release packaging,
* Docker build,
* runtime configuration,
* authorization,
* CI jobs,
* troubleshooting,
* how to add an ExDoc extra,
* how to change module grouping,
* how to diagnose missing assets,
* how to validate the release artifact.

Do not create five overlapping README files.

Update existing navigation/index documentation so developers can find this guide.

### Troubleshooting commands

Document repository-valid equivalents of:

```bash
mix prismatic.docs.build
mix prismatic.docs.verify
mix release
find _build/prod/rel/... -path '*docs/index.html'
curl -I http://localhost:4000/docs/
docker build ...
docker run ...
```

Include common failure modes:

* `mix docs` unavailable in `MIX_ENV=prod`,
* documentation generated but absent from release,
* `404` for nested pages,
* assets served as HTML,
* broken relative paths,
* docs link shown while route disabled,
* CSP blocking ExDoc scripts,
* stale browser cache,
* reverse-proxy prefix mismatch,
* unauthorized static bypass,
* Docker layer missing generated files.

---

## 18. Observability

Add minimal, useful observability without logging every CSS request like a nervous surveillance appliance.

Track or log:

* documentation feature enabled/disabled at startup,
* selected public path,
* documentation build revision,
* missing artifact at startup when enabled,
* authorization denial using existing audit conventions,
* static `404` counts if existing telemetry architecture supports it.

Do not log:

* session tokens,
* cookies,
* sensitive query parameters,
* full filesystem paths in user-visible responses.

If a metadata endpoint is useful, prefer an authenticated endpoint or existing diagnostics surface, for example:

```text
/docs-build.json
```

Only expose non-sensitive fields.

---

## 19. Performance and size

Measure:

* generated documentation size,
* file count,
* release size delta,
* Docker image size delta,
* first HTML response,
* cached asset response.

Establish reasonable guards.

Do not fail because docs grew by one normal module, but detect accidental inclusion of:

* source archives,
* test fixtures,
* `_build`,
* dependency docs,
* large datasets,
* node modules,
* duplicate generated trees.

A size manifest should list:

```text
total bytes
file count
largest files
build revision
```
