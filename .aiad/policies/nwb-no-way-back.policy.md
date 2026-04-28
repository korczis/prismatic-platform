# NWB — Žádná cesta zpět (No Way Back Policy)

**Policy ID**: NWB-001
**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Autorita**: COSMIC CLEARANCE
**Vynucování**: PERMANENTNÍ

## 🇨🇿 Manažerské shrnutí

Politika NWB („No Way Back" — žádná cesta zpět) zakazuje zpětnou kompatibilitu a vyžaduje, aby každá změna byla navržena jako permanentní řešení. Hlavní princip: pokud platforma něco rozhodne, nezačne to později vypínat ani přepisovat zpět; jediný směr je vpřed, do dalšího lepšího stavu.

V praxi to znamená: žádné kompatibilní vrstvy pro starý kód, žádné feature flagy které dovolují vypnout nové chování, žádné dual-write mechanismy během přechodu. Změny se dělají naráz, čistě, bez sítě bezpečnostních kompromisů. Tato disciplína má dva přínosy — zaprvé udržuje kódovou základnu jednoduchou (žádný legacy-cleanup batch nikdy nevisí v backlogu), zadruhé nutí navrhovat změny rozumně dopředu, protože se ví, že není cesta zpět.

NWB se uplatňuje při refaktorech, migracích datových modelů, změnách API, přejmenování identifikátorů a každém zásahu do veřejných rozhraní. Pro každou breaking change platí pravidlo „udělat to dobře jednou", ne „udělat dvě verze a postupně migrovat". Architektonické revize MUSÍ ověřovat NWB compliance — bez tohoto pravidla by platforma během několika let zarostla feature flagy, conditional logikou a backwards-compat shimmy.

## Overview
NWB mandates permanent solutions with no backwards compatibility, ensuring forward-only evolution and irreversible improvements.

## Permanent Solution Requirements

### Architecture Principles
- **Permanent Design**: All solutions designed for permanence
- **No Rollback**: Architecture prevents rollback scenarios
- **Progressive Enhancement**: Each change permanently improves the system

### Implementation Standards
- **Clean Breaks**: Prefer clean breaks over compatibility shims
- **Forward Evolution**: All changes must advance the platform
- **Irreversible Improvements**: Changes cannot be undone without system breakage

### Backwards Compatibility
- **FORBIDDEN**: No backwards compatibility measures
- **Breaking Changes**: Encouraged when they improve the system
- **Migration Only**: One-way migrations, no downgrade paths

## Enforcement Mechanisms

### Architecture Validation
```bash
# NWB Architecture Check
check_backwards_compatibility() {
    if grep -r "deprecated\|legacy\|backwards\|compat" lib/; then
        echo "❌ NWB VIOLATION: Backwards compatibility detected"
        return 1
    fi
}

check_permanent_design() {
    # Validate architecture decisions are permanent
    mix nwb.validate-architecture
}
```

### Migration Standards
- **One-way Migrations**: Database migrations cannot be rolled back
- **Data Evolution**: Data structures evolve forward only
- **API Evolution**: API versions advance, never regress

## Compliance Validation
```bash
mix nwb.validate           # Validate NWB compliance
mix nwb.architecture-check # Check architecture permanence
mix nwb.migration-audit    # Audit migration irreversibility
```

**VIOLATION RESPONSE**: Architecture review and mandatory redesign
**AUTHORITY**: NO WAY BACK | PERMANENT PROGRESS ONLY
