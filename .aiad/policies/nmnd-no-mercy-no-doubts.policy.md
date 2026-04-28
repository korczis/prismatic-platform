# NMND — Žádná milost, žádné pochyby (No Mercy, No Doubts Policy)

**Policy ID**: NMND-001
**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Autorita**: COSMIC CLEARANCE
**Vynucování**: ABSOLUTNÍ

## 🇨🇿 Manažerské shrnutí

Tato politika je alternativní specifikací NMND pilíře (vedle podrobnější `no-mercy-no-doubts-enforcement.policy.md`). Definuje krátký a jasný core: nulová tolerance vůči zástupným implementacím, decisive action místo váhání, kompletní implementace místo polovičatých řešení.

V praxi NMND znamená, že vývojář nesmí napsat `# TODO: implement later` v `lib/` kódu a commitnout to. Nesmí napsat `def fetch_user(_), do: %{name: "stub"}` jako placeholder. Nesmí říct „toto je MVP, doplníme" — buď je feature implementována kompletně, nebo není v platformě. Pre-commit hook scanuje staged files pro typické zástupné vzory (TODO, FIXME, HACK, placeholder, stub, mock v lib/) a blokuje commit při nálezu.

Pro AI asistenty platí stejná disciplína: žádné odpovědi typu „doplňte si tuto část", žádné simulované implementace, žádné fake data v produkčních cestách. Každý generovaný kód musí být plně funkční a otestovaný. Pokud AI nemá dost kontextu pro úplnou implementaci, musí se zeptat — ne hádat.

Filozofický základ: technický dluh je metastáza. Začíná malým TODO, pokračuje placeholderem v adjacent funkci, končí ekosystémem fake implementací, na kterých nelze nic stavět. NMND tuto kaskádu zastavuje na nejnižší úrovni — u prvního commitu. Pokud něco nelze implementovat kompletně teď, počkáme s commitem až to bude možné.

## Overview
NMND enforces zero-tolerance execution standards with decisive action and complete implementations across all platform operations.

## Zero Tolerance Standards

### Implementation Requirements
- **NO Shortcuts**: No placeholders, stubs, mocks, or temporary solutions
- **NO Half-measures**: All features must be complete upon delivery
- **NO Compromises**: Quality standards are non-negotiable

### Quality Gates
- **100% Test Coverage**: All code must have comprehensive tests
- **Zero Warnings**: No compilation warnings permitted
- **Zero Technical Debt**: Technical debt accumulation forbidden

### Execution Standards
- **Decisive Action**: All decisions implemented immediately upon consensus
- **Complete Solutions**: Partial implementations rejected automatically
- **Permanent Architecture**: All solutions built for permanence

## Enforcement Mechanisms

### Pre-commit Validation
```bash
#!/bin/bash
# NMND Pre-commit Hook
if grep -r "TODO\|FIXME\|HACK\|XXX" lib/; then
    echo "❌ NMND VIOLATION: Shortcuts detected in production code"
    exit 1
fi

if ! mix test --cover --min-coverage 100; then
    echo "❌ NMND VIOLATION: Test coverage below 100%"
    exit 1
fi
```

### Runtime Enforcement
- **Quality Monitoring**: Continuous quality metrics monitoring
- **Automatic Rejection**: Non-compliant code rejected automatically
- **Zero Degradation**: No backwards-compatible compromises

## Compliance Commands
```bash
mix nmnd.validate           # Validate NMND compliance
mix nmnd.enforce --strict   # Enforce with zero tolerance
mix nmnd.audit             # Audit current compliance status
```

**VIOLATION RESPONSE**: Immediate deployment halt and rollback
**AUTHORITY**: NO EXCEPTIONS | NO MERCY | NO DOUBTS
