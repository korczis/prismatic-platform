# ExDoc Docs Portal — Testing Requirements & Link/Artifact Validation

---
prompt-spec:
  id: "exdoc-docs-portal-09-testing-and-link-validation"
  name: "ExDoc Docs Portal: Testing & Link/Artifact Validation"
  version: "1.0.0"
  category: "quality"
  description: "Unit/plug/LiveView/build/release/Docker/browser E2E test matrix for the docs portal, plus a lightweight static link/artifact verifier."
  parent_mission: "exdoc-docs-portal"
  index: ".aiad/prompts/exdoc-docs-portal/README.md"
  tags: ["exdoc", "testing", "playwright", "e2e", "link-validation", "path-traversal"]
---

## 15. Testing requirements

Implement tests at several levels.

### 15.1 Unit tests

Test:

* docs path normalization,
* invalid prefixes,
* boolean configuration parsing,
* filesystem root resolution,
* metadata reading,
* path containment,
* cache policy selection,
* MIME selection if custom,
* enabled/disabled behavior.

Include adversarial cases:

```text
../
%2e%2e/
%252e%252e/
..%2f
%00
double slashes
backslashes
absolute paths
Unicode normalization edge cases where relevant
```

### 15.2 Plug/controller tests

Test:

* `/docs`,
* `/docs/`,
* known HTML file,
* known CSS/JS asset,
* `HEAD`,
* unsupported method,
* missing file,
* traversal attempts,
* disabled state,
* unauthenticated state,
* unauthorized role,
* authorized role,
* cache headers,
* security headers,
* MIME types.

Use a small static fixture for unit-level serving tests rather than requiring full ExDoc generation for every test.

### 15.3 UI/LiveView tests

Test:

* navigation item is visible when enabled and authorized,
* hidden when disabled,
* hidden or disabled when unauthorized,
* correct `href`,
* normal anchor semantics,
* accessible text,
* mobile navigation rendering,
* no LiveView patch/navigate attribute for the static destination.

### 15.4 Build integration test

Run the actual documentation task and verify:

* success exit status,
* `index.html`,
* at least one known module page,
* search data,
* static assets,
* metadata,
* no stale sentinel file,
* repeat build is idempotent.

### 15.5 Release integration test

Build a release and start it using an isolated port.

Test real HTTP responses.

Do not mock release filesystem resolution.

### 15.6 Docker integration test

Use the actual production Dockerfile.

Test the container from the host network namespace.

Collect container logs on failure.

### 15.7 Browser E2E test

Extend the existing Playwright suite.

Flow:

1. authenticate using the existing test fixture,
2. open the application,
3. locate the documentation navigation item,
4. click it,
5. assert ExDoc title/header,
6. navigate to a known module,
7. use ExDoc search,
8. refresh the module page,
9. verify CSS and JavaScript load without console errors,
10. test at least one mobile viewport,
11. verify back-navigation to Prismatic if implemented.

Do not create a separate Playwright installation.

---

## 16. Link and artifact validation

Implement a lightweight static verifier.

It should check:

* every local `href` target exists where statically resolvable,
* every local `src` target exists,
* no links point to `_build/dev`,
* no links point to a developer home directory,
* no `file://` URLs,
* no `localhost` production links unless explicitly allowed,
* no absolute paths such as `/Users/...`,
* no unresolved ExDoc references,
* no empty `href`,
* required title and metadata tags exist.

Use an existing HTML parser dependency or repository tool.

Do not parse arbitrary HTML using one heroic regular expression. Humanity has suffered enough.

External URL checking should be optional or separated because network-dependent CI tests become flaky.
