# ExDoc Docs Portal — Release Packaging & Docker Implementation

---
prompt-spec:
  id: "exdoc-docs-portal-06-release-and-docker"
  name: "ExDoc Docs Portal: Release Packaging & Docker Implementation"
  version: "1.0.0"
  category: "infrastructure"
  description: "Ensure the generated documentation is packaged into the Elixir release with runtime independence, and update the multi-stage Docker build (builder/runtime/cache/smoke-test) accordingly."
  parent_mission: "exdoc-docs-portal"
  index: ".aiad/prompts/exdoc-docs-portal/README.md"
  tags: ["exdoc", "mix-release", "docker", "multi-stage-build", "priv-dir", "smoke-test"]
---

## 10. Release packaging

The generated documentation must be present in the Elixir release.

### 10.1 Preferred release ownership

Place the final generated artifact beneath the `priv` directory of the OTP application that owns the serving endpoint.

At runtime resolve it with:

```elixir
:code.priv_dir(:application_name)
```

or the repository's established equivalent.

Do not rely on:

```elixir
File.cwd!()
```

Do not assume the release starts from a particular working directory.

### 10.2 Release verification

After `mix release`, inspect the release tree and prove the presence of:

```text
lib/<web_app>-<version>/priv/.../docs/index.html
```

The exact location depends on the selected architecture.

Add an automated verifier that opens the assembled release tree and checks:

* index exists,
* asset directory exists,
* metadata matches the build,
* no staging files remain,
* file count exceeds a sensible minimum,
* no broken symlinks exist.

### 10.3 Runtime independence

Start the release in an environment where:

* source files are unavailable,
* Mix is unavailable,
* Hex is unavailable,
* Node.js is unavailable,
* the filesystem is read-only except known runtime paths.

The documentation must remain available.

---

## 11. Docker implementation

Update the production Docker build using the existing multi-stage architecture.

### 11.1 Builder stage

The builder must:

1. install/fetch the dependencies necessary to generate docs,
2. compile only what is required,
3. generate ExDoc,
4. validate the output,
5. package the output into the release,
6. avoid leaking build credentials or Git tokens.

Potential complication:

```elixir
{:ex_doc, ..., only: :dev, runtime: false}
```

while the release build uses:

```bash
MIX_ENV=prod
mix deps.get --only prod
```

Resolve this cleanly.

Acceptable strategies include:

#### Strategy A: dedicated docs build environment

Generate docs in a separate stage using `MIX_ENV=dev`, then copy only the generated static artifact into the production builder before release assembly.

#### Strategy B: make ExDoc available in a dedicated build environment

Use a custom environment or dependency configuration if supported by repository conventions.

#### Strategy C: CI-generated artifact copied into Docker context

Use only if the existing CI architecture already supports trusted deterministic artifact handoff.

Preferred default: a dedicated documentation builder stage that produces only static output, followed by a normal production release build.

Do not include ExDoc or development dependencies in the runtime release merely for convenience.

### 11.2 Docker cache efficiency

Order Docker steps to preserve caching:

1. copy Mix manifests,
2. fetch dependencies,
3. compile dependencies,
4. copy source and documentation inputs,
5. generate docs,
6. build assets,
7. digest assets,
8. assemble release.

Account for the fact that documentation changes should invalidate the docs layer but not necessarily every dependency layer.

Use BuildKit cache mounts only if the existing Dockerfile already supports them or CI reliably enables them.

### 11.3 Runtime image

The runtime image must:

* contain the release and generated documentation,
* contain no compiler toolchain solely for docs,
* contain no Hex cache,
* contain no source tree unless already required,
* use the established non-root user,
* retain existing health checks,
* support the existing read-only filesystem posture,
* not write into the documentation directory.

### 11.4 Docker smoke test

Build the actual production image:

```bash
docker build ...
```

Start it with production-like environment variables.

Verify from outside the container:

```bash
curl -fsSI http://127.0.0.1:<port>/docs/
curl -fsS http://127.0.0.1:<port>/docs/ | grep ...
curl -fsSI http://127.0.0.1:<port>/docs/<known-module>.html
curl -fsSI http://127.0.0.1:<port>/docs/<known-asset>.css
```

Also verify:

* disabled configuration returns `404` or the selected secure response,
* unauthenticated access is denied when auth is required,
* valid authentication grants access,
* path traversal is rejected,
* unknown paths return `404`,
* asset MIME types are correct,
* no internal filesystem paths appear in errors.
