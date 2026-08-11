# ExDoc Docs Portal — Phoenix Serving Implementation & Reverse-Proxy Base-Path Compatibility

---
prompt-spec:
  id: "exdoc-docs-portal-05-phoenix-serving-and-basepath"
  name: "ExDoc Docs Portal: Phoenix Serving & Base-Path Compatibility"
  version: "1.0.0"
  category: "development"
  description: "Implement the stable route, UI navigation link, disabled-state handling, serving mechanics, index/deep-link behavior, MIME/security headers, cache policy, compression, and reverse-proxy base-path support."
  parent_mission: "exdoc-docs-portal"
  index: ".aiad/prompts/exdoc-docs-portal/README.md"
  tags: ["exdoc", "phoenix", "plug", "routing", "csp", "cache-control", "reverse-proxy"]
---

## 8. Phoenix serving implementation

### 8.1 Stable route

Expose documentation under one canonical configurable prefix.

Preferred:

```text
/docs
```

Normalize the configured value:

* must begin with `/`,
* must not end with `/` except root, which is forbidden,
* must not contain `..`,
* must not contain query strings or fragments,
* must not collide with application routes,
* must not permit arbitrary filesystem traversal.

Fail fast on invalid configuration.

### 8.2 Link from the UI

Add the documentation entry to the correct existing navigation surface.

Requirements:

* follow the existing component system,
* use Tailwind and Flowbite only where applicable,
* no inline styles,
* no duplicate navigation component,
* use the platform's human-language policy,
* include an accessible label,
* include an appropriate icon from the existing icon system,
* provide visible keyboard focus,
* meet mobile touch-target requirements,
* work in collapsed and expanded navigation,
* work in desktop and mobile layouts,
* preserve current active-navigation behavior.

Use a normal anchor for static documentation:

```heex
<a href={docs_path}>...</a>
```

Do not use `navigate`, `patch`, or LiveView client routing for a static ExDoc document.

If documentation opens in a new tab, apply:

```text
target="_blank"
rel="noopener noreferrer"
```

Opening in the same tab is preferred unless existing product behavior dictates otherwise.

### 8.3 Disabled state

When documentation is disabled:

* hide the navigation item, or
* render a clearly disabled operator-only item if the existing UX requires discoverability.

Do not expose a clickable dead link.

The same runtime configuration must control both:

* UI visibility,
* server-side availability.

Avoid configuration drift where the link appears but the route is disabled.

### 8.4 Serving mechanics

For unauthenticated public static serving, prefer Phoenix's normal static path where possible.

For authenticated serving, implement a narrowly scoped Plug or controller with:

* authorization before file access,
* strict URI decoding,
* path traversal protection,
* null-byte rejection,
* directory-index behavior,
* MIME type resolution,
* `HEAD` support,
* `GET` only,
* proper `404`,
* no arbitrary file serving,
* no symlink escape,
* bounded file operations,
* correct content length,
* no dynamic HTML rewriting unless strictly necessary.

Never concatenate a request path directly onto a filesystem path without normalization and containment verification.

Verify the resolved path remains beneath the canonical documentation root.

### 8.5 Index behavior

Support:

```text
GET /docs
GET /docs/
```

Both should resolve consistently to the portal entry point.

Choose one canonical URL and use either:

* a permanent redirect from `/docs` to `/docs/`, or
* direct serving with correct relative-asset semantics.

ExDoc commonly uses relative asset references. Test this explicitly.

Avoid redirect loops behind a proxy.

### 8.6 Deep links

Ensure that actual generated pages resolve exactly.

Do not implement SPA-style fallback of all unknown paths to `index.html`; ExDoc is a static multi-page site.

Unknown files must return `404`.

### 8.7 MIME types

Verify correct responses for at least:

* `.html`,
* `.css`,
* `.js`,
* `.json`,
* `.svg`,
* `.png`,
* `.woff`,
* `.woff2`,
* `.map` if generated.

No asset may be served as `text/html` due to a fallback route.

### 8.8 Security headers

Preserve or explicitly set appropriate headers:

```text
X-Content-Type-Options: nosniff
Referrer-Policy
Content-Security-Policy
X-Frame-Options or CSP frame-ancestors
```

Do not weaken the entire application CSP simply to make generated documentation work.

Inspect ExDoc's actual inline scripts/styles and choose the narrowest safe policy.

Potential strategies:

1. use the existing application CSP if compatible,
2. apply a dedicated documentation CSP,
3. configure ExDoc/custom assets to avoid incompatible inline content.

Do not add `'unsafe-eval'`.

Do not add broad wildcard origins without evidence.

### 8.9 Cache policy

Use differentiated caching.

Suggested semantics:

For HTML:

```text
Cache-Control: public, max-age=0, must-revalidate
```

For content-addressed/fingerprinted static assets:

```text
Cache-Control: public, max-age=31536000, immutable
```

For non-fingerprinted assets:

```text
Cache-Control: public, max-age=3600
```

Do not mark changing `index.html` immutable.

Support ETag or `Last-Modified` through the existing static-serving implementation where available.

### 8.10 Compression

Ensure production supports existing gzip/Brotli behavior through Phoenix, Bandit, proxy, CDN, or ingress.

Do not add application-level compression if the deployment layer already handles it.

Validate compressed and uncompressed responses in the actual deployment topology.

---

## 9. Base-path and reverse-proxy compatibility

The application may be deployed:

* at the domain root,
* behind an ingress,
* under a path prefix,
* behind TLS termination,
* with forwarded host/proto headers.

Inspect current `url`, `check_origin`, proxy headers and endpoint configuration.

The documentation portal must not hard-code:

```text
http://localhost:4000
```

into generated production pages.

Determine whether ExDoc supports the required base URL semantics directly.

If the application is deployed under a prefix such as:

```text
/platform/docs
```

verify:

* generated asset links,
* module links,
* search,
* logo links,
* navigation back to the application.

Do not implement brittle post-generation regex replacement across arbitrary HTML unless no supported alternative exists. If rewriting is unavoidable:

* parse HTML safely,
* limit changes to known attributes,
* test idempotency,
* document the reason.
