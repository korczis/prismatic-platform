# ABSOLUTE URL ELIMINATION DOCTRINE

**Policy ID**: absolute-url-elimination-doctrine
**Authority**: ARCHER SUPREME - COSMIC CLEARANCE
**Version**: 1.0.0
**Status**: ACTIVE
**Enforcement**: MANDATORY

---

## Doctrine Statement

**NO ABSOLUTE URLS** except where **ABSOLUTELY NECESSARY**

Internal links MUST be relative for portability, performance, and environment flexibility.

---

## Core Principles

### 1. Relative URL First

| Context | Rule | Example |
|---------|------|---------|
| **Internal navigation** | RELATIVE ONLY | `href="/"` NOT `href="https://domain.com/"` |
| **Internal assets** | RELATIVE preferred | `src="/js/app.js"` NOT `src="https://domain.com/js/app.js"` |
| **Internal API calls** | RELATIVE ONLY | `fetch("/api/data")` NOT `fetch("http://localhost:4000/api/data")` |

### 2. Absolute URLs - Exceptions Only

| Context | Justification | Example |
|---------|---------------|---------|
| **Meta tags (SEO)** | Required by spec | `<meta property="og:url" content="https://domain.com/page">` |
| **Email links** | External context | `<a href="https://domain.com/verify">Click here</a>` |
| **External references** | Different domain | `<a href="https://github.com/project">GitHub</a>` |
| **Canonical URLs** | SEO requirement | `<link rel="canonical" href="https://domain.com/page">` |

### 3. Configuration Over Hardcoding

| Anti-pattern | Doctrine Pattern |
|--------------|------------------|
| `https://prismatic-reality.com/page` | `https://${DOMAIN:-prismatic-reality.com}/page` |
| `http://localhost:4000/api` | `${API_BASE_URL:-http://localhost:4000}/api` |
| `127.0.0.1:1111` | `${DEV_SERVER:-127.0.0.1:1111}` |

---

## Enforcement Mechanisms

### 1. Automated Detection

```bash
# Pre-commit hook
./scripts/eliminate-absolute-urls.sh --check-only
```

### 2. Template Validation

```bash
# Promo site template validation
grep -r "{{ config\.base_url }}" templates/ | grep -v "og:" | grep -v "twitter:"
```

### 3. Code Review Gates

- [ ] No hardcoded `http://localhost` URLs
- [ ] No hardcoded `https://prismatic-reality.com` in navigation
- [ ] All internal links use relative paths
- [ ] Meta tags preserve absolute URLs where required

---

## Violations and Consequences

| Level | Violation | Consequence |
|-------|-----------|-------------|
| **L1** | Single hardcoded localhost URL | Warning + automatic fix |
| **L2** | Multiple hardcoded URLs | Block merge + manual review |
| **L3** | Systemic absolute URL usage | Architecture review required |
| **L4** | Breaking portability | Supreme intervention |

---

## Implementation Patterns

### Promo Site Templates (Zola)

```html
<!-- ✅ COMPLIANT -->
<a href="/agents/">View Agents</a>
<meta property="og:url" content="{{ config.base_url }}/agents/">

<!-- ❌ VIOLATION -->
<a href="{{ config.base_url }}/agents/">View Agents</a>
```

### Elixir Applications

```elixir
# ✅ COMPLIANT
@api_base_url Application.get_env(:my_app, :api_base_url, "http://localhost:4000")

# ❌ VIOLATION
@api_base_url "http://localhost:4000"
```

### Documentation

```markdown
<!-- ✅ COMPLIANT -->
Visit the [health check](/health) endpoint.
For production: `curl https://prod.domain.com/health`

<!-- ❌ VIOLATION -->
Visit `http://localhost:4000/health` for development.
```

---

## Migration Strategy

### Phase 1: Detection (COMPLETE)
- [x] Platform-wide absolute URL audit
- [x] Categorization of violations
- [x] Impact assessment

### Phase 2: Elimination (COMPLETE)
- [x] Promo site template fixes
- [x] Script configuration variables
- [x] Documentation cleanup

### Phase 3: Prevention (ACTIVE)
- [ ] Pre-commit hook integration
- [ ] CI/CD validation gates
- [ ] Developer documentation update

---

## Monitoring and Metrics

### Success Metrics
- **Zero internal absolute URLs** in promo site templates
- **Configurable URLs** in all scripts and applications
- **Clean pre-commit checks** on all repositories

### Quality Gates
- Pre-commit: Block absolute URL violations
- Code review: Flag hardcoded URLs
- CI/CD: Validate template compliance

---

## Related Policies

- [Forbidden Patterns Enforcement](forbidden-patterns-enforcement.policy.md)
- [Code Quality Standards](code-quality-standards.policy.md)
- [Development Environment Configuration](dev-env-config.policy.md)

---

**Authority**: ARCHER SUPREME | COSMIC CLEARANCE
**Doctrine**: NO MERCY, NO DOUBTS - eliminate absolutely, enforce absolutely
**Created**: 2026-02-22
**Last Updated**: 2026-02-22

---

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
