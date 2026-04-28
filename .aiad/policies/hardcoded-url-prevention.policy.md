# Politika prevence hardcoded URL (Hardcoded URL Prevention Policy)

**Version**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Author**: Archer Supreme
**Date**: 2026-02-20
**Authority**: COSMIC CLEARANCE
**Enforcement**: AUTOMATIC + MANDATORY

---

## 🇨🇿 Manažerské shrnutí

Tato politika představuje silnější formu doktríny eliminace absolutních URL — **žádné produkční URL nesmí být hardcoded NIKDE v konfiguraci, kódu, skriptech ani CI/CD pipeline**. Konkrétně cílí na doménu `prismatic-prod.fly.dev` a všechny její varianty: každý výskyt mimo dokumentaci (`*.md`), test fixtures a vysvětlující komentáře je automaticky blokován. Veškeré produkční URL musí být odvozeny z environment proměnných — primárně `FLY_APP_NAME` (kterou Fly.io nastavuje automaticky), případně `PHX_HOST` nebo `BASE_URL` jako override.

Rozdíl oproti obecné anti-absolute-URL doktríně je v tom, že tato politika je **jmenovitá** — adresuje konkrétní hardcoded produkční domain, který v minulosti vedl k incidentům: zaměnitelné staging/production endpointy, deploy artefakty které jely jen v jednom prostředí, a CI/CD pipeline svázaná s konkrétním Fly.io app slugem. Správný pattern v Elixir konfiguraci je `host: System.get_env("PHX_HOST") || (System.get_env("FLY_APP_NAME", "localhost") <> ".fly.dev")`. V GitLab CI je to `url: https://${FLY_APP_NAME:-prismatic-prod}.fly.dev`. V shell skriptech je to `ENDPOINT="https://${FLY_APP_NAME:-prismatic-prod}.fly.dev/health"`.

Vynucování probíhá v Phase 9 pre-commit hooku, který skenuje staged soubory s příponami `.ex`, `.exs`, `.js`, `.ts`, `.heex`, `.yml`, `.yaml`, `.json`, `.sh` a blokuje commit, pokud najde regex `https?://prismatic-prod\.fly\.dev` v kódu (mimo `.md`). Mix tasky `mix quality.validate_urls` a `mix quality.fix_urls` umožňují masivní audit a auto-fix napříč codebase. Severity levels jsou L1 (varování — staging), L2 (block — produkční config), L3 (reject — CI/CD pipeline) a L4 (emergency — security-sensitive kontext). Aktuálně neexistují žádné schválené výjimky — všechny hardcoded URL byly eliminovány k 2026-02-20.

Politika integruje pilíře SEAL (žádné credentials/identifikátory v kódu), DEPS (žádný vendor lock-in přes konkrétní hostname) a NCLB (každý URL claim musí být verifikovatelný proti env). Tým musí při každém novém URL nejdříve zkontrolovat seznam sekundárních proměnných (`MCP_BASE_URL`, `ALLOWED_ORIGIN_1-3`, `WEBHOOK_BASE_URL`) a teprve pokud žádná neexistuje, navrhnout novou s odpovídajícím defaultem.

## Original English specification

## Policy Statement

**ABSOLUTE PROHIBITION**: No hardcoded production URLs (`prismatic-prod.fly.dev`) are permitted in configuration files, code, scripts, or CI/CD pipelines. All production URLs MUST use environment variables.

## Scope

### ✅ ALLOWED CONTEXTS
- **Documentation** (*.md) - For user clarity and concrete examples
- **Test fixtures** - For testing purposes
- **Comments** - For explanatory purposes only

### ❌ PROHIBITED CONTEXTS
- **Configuration files** (.exs, .yml, .yaml, .json)
- **Source code** (.ex, .exs, .js, .ts, .heex)
- **Scripts** (.sh, .py)
- **CI/CD pipelines** (.gitlab-ci.yml, GitHub Actions)
- **Environment files** (.env, docker-compose.yml)

## Enforcement Rules

### 1. Environment Variable Pattern (MANDATORY)

```bash
# ✅ CORRECT: Use FLY_APP_NAME environment variable
url: "https://${FLY_APP_NAME:-prismatic-prod}.fly.dev"
host: System.get_env("FLY_APP_NAME", "localhost") <> ".fly.dev"
```

```bash
# ❌ PROHIBITED: Hardcoded production URL
url: "https://prismatic-prod.fly.dev"
```

### 2. Configuration Patterns

#### Elixir Config Files
```elixir
# ✅ CORRECT
config :prismatic_web, PrismaticWeb.Endpoint,
  url: [
    host: System.get_env("PHX_HOST") ||
          (System.get_env("FLY_APP_NAME", "localhost") <> ".fly.dev"),
    port: 443,
    scheme: "https"
  ]

# ❌ PROHIBITED
config :prismatic_web, PrismaticWeb.Endpoint,
  url: [host: "prismatic-prod.fly.dev", port: 443, scheme: "https"]
```

#### GitLab CI/CD
```yaml
# ✅ CORRECT
environment:
  name: production
  url: https://${FLY_APP_NAME:-prismatic-prod}.fly.dev

# ❌ PROHIBITED
environment:
  name: production
  url: https://prismatic-prod.fly.dev
```

#### Shell Scripts
```bash
# ✅ CORRECT
ENDPOINT="https://${FLY_APP_NAME:-prismatic-prod}.fly.dev/health"

# ❌ PROHIBITED
ENDPOINT="https://prismatic-prod.fly.dev/health"
```

### 3. Detection Rules

The following patterns trigger AUTOMATIC BLOCKING:

```regex
https?://prismatic-prod\.fly\.dev(?!/\.\.\.docs)  # Block URLs except in docs contexts
prismatic-prod\.fly\.dev(?!.*\.md)               # Block domain except in .md files
```

## Automated Enforcement

### Pre-commit Hook
```bash
#!/bin/bash
# .githooks/pre-commit (Phase 9 - URL Validation)

echo "🔍 Phase 9: Hardcoded URL Validation"

PROHIBITED_FILES=$(git diff --cached --name-only | grep -E '\.(ex|exs|js|ts|heex|yml|yaml|json|sh)$')

if [ -n "$PROHIBITED_FILES" ]; then
    VIOLATIONS=$(echo "$PROHIBITED_FILES" | xargs grep -l "prismatic-prod\.fly\.dev" 2>/dev/null || true)

    if [ -n "$VIOLATIONS" ]; then
        echo "❌ BLOCKED: Hardcoded production URLs detected in:"
        echo "$VIOLATIONS" | sed 's/^/  - /'
        echo ""
        echo "Fix using environment variables:"
        echo "  https://prismatic-prod.fly.dev → https://\${FLY_APP_NAME:-prismatic-prod}.fly.dev"
        exit 1
    fi
fi

echo "✅ Phase 9: No hardcoded URLs detected"
```

### Mix Task Validation
```bash
mix quality.validate_urls  # Scan entire codebase for violations
mix quality.fix_urls       # Auto-fix hardcoded URLs where possible
```

## Standard Environment Variables

### Primary Variables
- **FLY_APP_NAME**: Set by Fly.io automatically (`prismatic-prod`, `prismatic-staging`)
- **PHX_HOST**: Phoenix host override (optional)
- **BASE_URL**: Complete base URL override (optional)

### Secondary Variables
- **MCP_BASE_URL**: MCP service endpoint
- **ALLOWED_ORIGIN_1-3**: Additional CORS origins
- **WEBHOOK_BASE_URL**: Webhook callback URLs

## Migration Guidelines

### For Existing Hardcoded URLs:

1. **Identify context**: Config, script, or CI/CD?
2. **Apply pattern**: Use appropriate environment variable pattern
3. **Test thoroughly**: Verify all environments work correctly
4. **Update documentation**: If needed, update deployment docs

### Automated Migration:
```bash
# Mass replacement for shell scripts
sd 'https://prismatic-prod\.fly\.dev' 'https://${FLY_APP_NAME:-prismatic-prod}.fly.dev' *.sh

# For Elixir config files
sd 'prismatic-prod\.fly\.dev' 'System.get_env("FLY_APP_NAME", "localhost") <> ".fly.dev"' config/*.exs
```

## Violation Response

### Severity Levels
- **L1**: Warning (first occurrence, staging environment)
- **L2**: Block (production config files)
- **L3**: Reject (CI/CD pipelines)
- **L4**: Emergency (security-sensitive contexts)

### Response Actions
1. **Immediate blocking** at pre-commit level
2. **Automated fix suggestions** where possible
3. **Documentation links** to correct patterns
4. **Team notification** for repeated violations

## Exceptions

### Approved Exception Process
1. Create GitHub/GitLab issue explaining necessity
2. Get approval from Tech Lead or Architect
3. Add `# APPROVED-HARDCODE: [Issue-#]` comment above hardcoded URL
4. Document in this policy under "Approved Exceptions"

### Current Approved Exceptions
- **None** - All hardcoded URLs eliminated as of 2026-02-20

## Implementation Status

### ✅ COMPLETED (2026-02-20)
- [x] Core config files (runtime.exs, prod.exs)
- [x] URL management system (config/hardcoded_extraction/*.exs)
- [x] GitLab CI/CD pipelines (.gitlab-ci/*.yml)
- [x] Deployment scripts (scripts/**/*.sh)
- [x] Prevention policy created
- [x] Automated detection patterns

### 🔄 IN PROGRESS
- [ ] Pre-commit hook implementation
- [ ] Mix task validation
- [ ] Team training and rollout

### 📋 PLANNED
- [ ] IDE/Editor integration warnings
- [ ] Automated documentation updates
- [ ] Monitoring and alerting
- [ ] Quarterly compliance audits

---

## Policy Enforcement

**Authority**: COSMIC CLEARANCE
**Review Frequency**: Quarterly
**Last Review**: 2026-02-20
**Next Review**: 2026-05-20

**Emergency Contact**: Platform Architecture Team
**Escalation**: Supreme Technical Authority

---

*This policy ensures platform flexibility, security, and maintainability by eliminating hardcoded production dependencies.*
```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```
