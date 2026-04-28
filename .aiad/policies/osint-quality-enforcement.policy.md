# Politika vynucování kvality OSINT (OSINT Quality Enforcement Policy)

**Policy ID**: `osint-quality-enforcement`
**Verze**: 2.1.0 (CZE bilingual upgrade 2026-04-28)
**Autorita**: ABSOLUTE SUPREME
**Vynucování**: POVINNÉ (MANDATORY)
**Doktrína**: NO MERCY, NO DOUBTS

---

## 🇨🇿 Manažerské shrnutí

Politika definuje **zero-tolerance** kvalitativní rámec pro OSINT (Open Source Intelligence) komponenty platformy Prismatic. Veškeré změny ovlivňující OSINT kód musí projít **pětivrstvými quality gates** předtím, než jsou commitnuty do repository. Politika se vztahuje na `apps/prismatic_osint_core/`, `apps/prismatic_osint_sources/` (157+ self-registering tool adapterů), OSINT LiveView komponenty, jakýkoliv soubor obsahující `register_tool` nebo `use PrismaticOsintCore.Tool`, a všechny OSINT routes, controllery a API endpointy.

**Layer 1 (Static Analysis)** vynucuje nulové kompilační warningy s `--warnings-as-errors`, nulové Dialyzer chyby (success typing), nulové Credo issues v strict módu a typespec coverage >90 % pro OSINT moduly. **Layer 2 (Unit Testing)** vyžaduje 100% pass rate kontraktů všech registrovaných nástrojů, validace ETS operací registru, behaviour testy a validní konfigurace. **Layer 3 (Integration Testing)** validuje async/sync execution workflows, real-time PubSub event broadcasting, dual storage (ETS + PostgreSQL) a LiveView integraci. **Layer 4 (Performance Gates)** vynucuje kritické prahy: registry access <1 ms, tool listing <10 ms, search operace <50 ms, 20+ souběžně běžících nástrojů. **Layer 5 (System Integration)** ověřuje self-registraci všech 157+ nástrojů, automatickou expozici přes PrismaticAPI, dynamicky generované formuláře z konfigurací a celosystémové health checks.

OSINT-specifické validace zahrnují **kontrolu konfigurace nástrojů** (slug v kebab-case, validní category atom, povinný `auth_env_var` při `requires_auth: true`, validní `input_fields` struktura), **bezpečnostně kritickou kontrolu autentizace** (povinné ENV variable jméno, runtime validace API klíče), a **automatickou detekci memory safety vzorů** (nekonečná rekurze blokuje commit, nebounded streamy a memory leaks generují varování). Telemetry je povinná na úrovni adapter execution (`:telemetry.span` wrap), source attribution musí být v evidence chain a citation rank tracking je požadován.

Vynucovací infrastruktura zahrnuje pre-commit hook (`.githooks/pre-commit-osint-quality`), Mix task `mix quality.osint` (s `--blocking`, `--fix`, `--report`, `--layer`, `--verbose`), a CI/CD pipeline gates v GitLab CI. **Standardní výjimky neexistují** — autorita je ABSOLUTE SUPREME a žádné bypass není povoleno. Pouze emergency override pro P0 produkční incident vyžaduje explicitní autorizaci Supreme autority, je časově omezen na maximálně 24 hodin a vyžaduje plný remediation plán. Quality metriky (layer pass rates, performance metriky, violation counts) jsou automaticky sbírány a denně reportovány. Měsíční audity, čtvrtletní revize a roční hodnocení zajišťují trvalou shodu.

---

## Original English specification

### Overview

This policy defines zero-tolerance quality enforcement for the OSINT (Open Source Intelligence) platform components within the Prismatic ecosystem. All OSINT-related code changes MUST pass 5-layer quality gates before being committed to the repository.

## Policy Scope

**Applies to all changes affecting**:
- `apps/prismatic_osint_core/` - Core OSINT framework
- `apps/prismatic_osint_sources/` - 157+ self-registering tool adapters
- `apps/prismatic_web/lib/prismatic_web/live/osint/` - OSINT LiveView components
- Any file containing `register_tool` or `use PrismaticOsintCore.Tool`
- OSINT-related routes, controllers, and API endpoints

## 5-Layer Quality Gates

### Layer 1: Static Analysis (L1)
**Enforcement Level**: BLOCKING - No exceptions

| Check | Requirement | Violation Response |
|-------|-------------|-------------------|
| **Compilation** | Zero warnings with `--warnings-as-errors` | ❌ BLOCK COMMIT |
| **Dialyzer** | Success typing, zero violations | ❌ BLOCK COMMIT |
| **Credo** | Strict mode, zero issues | ❌ BLOCK COMMIT |
| **Typespec Coverage** | >90% for OSINT modules | ⚠️ WARNING |

### Layer 2: Unit Testing (L2)
**Enforcement Level**: BLOCKING - No exceptions

| Check | Requirement | Violation Response |
|-------|-------------|-------------------|
| **Tool Contracts** | 100% pass rate for all registered tools | ❌ BLOCK COMMIT |
| **Registry Tests** | All ETS operations validated | ❌ BLOCK COMMIT |
| **Behaviour Tests** | Tool macro and interface compliance | ❌ BLOCK COMMIT |
| **Configuration Tests** | All tool configs valid | ❌ BLOCK COMMIT |

### Layer 3: Integration Testing (L3)
**Enforcement Level**: BLOCKING - No exceptions

| Check | Requirement | Violation Response |
|-------|-------------|-------------------|
| **Tool Execution** | Async/sync execution workflows | ❌ BLOCK COMMIT |
| **PubSub Streaming** | Real-time event broadcasting | ❌ BLOCK COMMIT |
| **Dual Storage** | ETS + PostgreSQL persistence | ❌ BLOCK COMMIT |
| **LiveView Integration** | Component rendering and interaction | ❌ BLOCK COMMIT |

### Layer 4: Performance Gates (L4)
**Enforcement Level**: CRITICAL THRESHOLDS

| Metric | Threshold | Violation Response |
|--------|-----------|-------------------|
| **Registry Access** | <1ms for `get_tool/1` | ❌ BLOCK COMMIT |
| **Tool Listing** | <10ms for `list_tools/0` | ❌ BLOCK COMMIT |
| **Search Operations** | <50ms for complex queries | ❌ BLOCK COMMIT |
| **Concurrent Execution** | 20+ tools execute without failure | ⚠️ WARNING → ❌ BLOCK |

### Layer 5: System Integration (L5)
**Enforcement Level**: END-TO-END VALIDATION

| Check | Requirement | Violation Response |
|-------|-------------|-------------------|
| **Tool Registration** | All 157+ tools self-register correctly | ❌ BLOCK COMMIT |
| **API Exposure** | Tools auto-exposed via PrismaticAPI | ❌ BLOCK COMMIT |
| **UI Generation** | Dynamic forms render from configs | ❌ BLOCK COMMIT |
| **Health Checks** | System-wide OSINT health validation | ❌ BLOCK COMMIT |

## OSINT-Specific Validations

### Tool Configuration Compliance
**Enforcement**: MANDATORY - No exceptions

```elixir
# ✅ COMPLIANT - All required fields present
register_tool(%{
  slug: "valid-tool-name",        # kebab-case, lowercase
  name: "Valid Tool Name",        # human-readable
  description: "Clear description", # optional but recommended
  category: :czech,               # valid category atom
  api_style: :search,            # :search or :provider
  requires_auth: true,           # boolean
  auth_env_var: "TOOL_API_KEY",  # required if requires_auth: true
  input_fields: [                # optional but recommended
    %{name: :query, type: :text, label: "Query", required: true}
  ],
  tags: ["czech", "business"]    # optional, list of strings
})

# ❌ VIOLATIONS - Will be blocked
register_tool(%{
  slug: "Invalid_Slug",          # Uppercase/underscore not allowed
  name: "Tool",                  # Missing description
  category: :invalid,            # Invalid category
  api_style: :unknown,           # Invalid API style
  requires_auth: true,           # Missing auth_env_var
  input_fields: "not a list"     # Invalid structure
})
```

### Authentication Configuration
**Enforcement**: SECURITY-CRITICAL

| Configuration | Requirement | Validation |
|---------------|-------------|------------|
| `requires_auth: true` | MUST have `auth_env_var` | ❌ BLOCK if missing |
| `auth_env_var` | MUST be valid ENV var name | ❌ BLOCK if invalid |
| API key validation | Runtime validation in tool | ⚠️ WARN if missing |

### Memory Safety Patterns
**Enforcement**: AUTOMATIC DETECTION

| Pattern | Risk Level | Response |
|---------|------------|----------|
| Infinite recursion | CRITICAL | ❌ BLOCK COMMIT |
| Unbounded streams | HIGH | ⚠️ WARNING + REVIEW |
| Memory leaks in loops | MEDIUM | ⚠️ WARNING |

## Enforcement Mechanisms

### Pre-commit Hook Integration
```bash
# Automatic execution on OSINT file changes
.githooks/pre-commit-osint-quality
```

### Mix Task Integration
```bash
# Manual quality enforcement
mix quality.osint                    # Full enforcement
mix quality.osint --layer 1          # Specific layer
mix quality.osint --blocking         # Exit 1 on violations
```

### CI/CD Pipeline Gates
```yaml
# GitLab CI integration
osint_quality_gates:
  script:
    - mix quality.osint --blocking
  only:
    changes:
      - "apps/prismatic_osint_*/**/*"
      - "**/*osint*"
```

## Violation Response Protocol

### Immediate Actions
1. **BLOCK COMMIT** - Prevent code from entering repository
2. **LOG VIOLATION** - Record violation details and context
3. **NOTIFY DEVELOPER** - Clear error message with fix guidance
4. **PREVENT MERGE** - Block pull request until resolved

### Escalation Path
| Violation Count | Response | Authority |
|-----------------|----------|-----------|
| 1-2 violations | Developer fix required | Local |
| 3-5 violations | Team lead review | Supervisor |
| 5+ violations | Architecture review | SUPREME |

### Fix Guidance
```bash
# Auto-fix where possible
mix quality.osint --fix

# Detailed violation report
mix quality.osint --report

# Layer-specific debugging
mix quality.osint --layer 1 --verbose

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Performance Requirements

### Registry Performance
- **Tool lookup**: <1ms (sub-millisecond ETS access)
- **Tool listing**: <10ms (all 157+ tools)
- **Search operations**: <50ms (complex queries)
- **Statistics generation**: <5ms (category counts, auth stats)

### Execution Performance
- **Sync execution**: <30s timeout (individual tools)
- **Async execution**: Non-blocking (PubSub events)
- **Concurrent scaling**: 20+ tools simultaneously
- **Memory stability**: <50MB growth per session

### Integration Performance
- **LiveView rendering**: <150ms (tool detail pages)
- **Form generation**: <100ms (from tool configs)
- **API exposure**: <10ms (auto-discovery)
- **Database operations**: <100ms (run persistence)

## Quality Metrics Tracking

### Automated Collection
```elixir
# Quality metrics structure
%{
  timestamp: DateTime.utc_now(),
  tools_registered: 127,
  layer_pass_rates: %{l1: 100.0, l2: 100.0, l3: 99.8, l4: 98.5, l5: 100.0},
  performance_metrics: %{
    registry_avg_ms: 0.8,
    search_avg_ms: 23.4,
    execution_success_rate: 99.2
  },
  violation_counts: %{critical: 0, high: 1, medium: 3, low: 7}
}
```

### Reporting Dashboard
- **Daily quality reports** - Automated generation
- **Trend analysis** - Quality metrics over time
- **Violation tracking** - Root cause analysis
- **Performance monitoring** - Regression detection

## Exemption Process

### Standard Exemptions: NONE
**Authority**: ABSOLUTE SUPREME
**Exemptions**: ZERO GRANTED
**Bypass**: FORBIDDEN

### Emergency Override
**Requirements**:
1. **P0 Production Issue** - Service degradation or outage
2. **Supreme Authority Approval** - Explicit authorization required
3. **Time-bounded** - Maximum 24 hours
4. **Full Remediation Plan** - Quality gates must be satisfied post-emergency

**Process**:
```bash
# Emergency override (SUPREME AUTHORITY ONLY)
EMERGENCY_OVERRIDE=true mix quality.osint --emergency-bypass
```

## Policy Updates

### Version History
- **v1.0.0** - Initial OSINT quality enforcement
- **v2.0.0** - 5-layer architecture, absolute enforcement

### Amendment Process
1. **Architecture Review** - Impact analysis required
2. **Quality Impact Assessment** - No degradation allowed
3. **SUPREME APPROVAL** - Final authority required
4. **Documentation Update** - Policy and implementation

## Compliance Verification

### Audit Requirements
- **Monthly quality audits** - Automated compliance checking
- **Quarterly reviews** - Manual policy effectiveness
- **Annual assessments** - Strategic quality alignment

### Success Metrics
- **Zero quality violations** - 100% compliance target
- **Performance within thresholds** - All metrics green
- **Developer satisfaction** - Clear guidance, fast feedback
- **System reliability** - Quality translates to stability

---

## Implementation Status

**Status**: ✅ ACTIVE
**Implementation Date**: 2026-02-23
**Last Review**: 2026-02-23
**Next Review**: 2026-03-23

**Enforcement Tools**:
- ✅ Pre-commit hook (`.githooks/pre-commit-osint-quality`)
- ✅ Mix task (`mix quality.osint`)
- ✅ Contract tests (`tool_contract_test.exs`)
- ✅ Performance benchmarks (`tool_performance_test.exs`)
- ✅ Integration with main quality system

**Authority**: ABSOLUTE SUPREME | **Bypass**: FORBIDDEN | **Exceptions**: NONE

**NO MERCY, NO DOUBTS - QUALITY FIRST, ALWAYS**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
