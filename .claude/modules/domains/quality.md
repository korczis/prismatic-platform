# Modul Quality — Kvalitativní brány (Quality Module)

## 🇨🇿 Manažerské shrnutí

Tento modul reprezentuje **kvalitativní doménu** Prismatic Platform a slouží jako centrální referenční bod pro všechny aktivity spojené s ověřováním kvality kódu, dodržováním doctrínových pilířů a monitorováním zdraví platformy. Načítá se vždy, když agent pracuje na úlohách typu code review, doctrine validation, pre-commit enforcement, nebo kdykoliv je potřeba ověřit, že změna splňuje 18-pilířovou doctrínu.

Doména obsahuje tři hlavní vrstvy enforcement infrastruktury. **První vrstva** je sada `just` příkazů (validate-doctrine, validate-tach, validate-zero, atd.), které slouží jako lokální brány pro vývojáře. **Druhá vrstva** jsou pre-commit hooky umístěné v `.githooks/pre-commit.d/`, které blokují commity porušující kterýkoliv z 9 striktně vynucovaných pilířů (ZERO, SEAL, PERF, HYGIENE, NMND, TACH, DOCS, DEPS, RDME). **Třetí vrstva** je CI pipeline s `mix check.doctrines`, která validuje 17 pilířů pro každý merge request a blokuje merge při jakémkoliv selhání.

Typické scénáře použití tohoto modulu jsou: spuštění `just quality` před commitem (povinné), audit doctrine compliance pomocí `just validate-all-doctrines`, validace platformových tvrzení skrze `mix nclb.validate`, a sledování stavu Quality DNA v `.claude/quality-dna/current-state.json` souborech každé aplikace. Quality DNA je pohyblivý záznam, který zachycuje aktuální skóre a evidenci pro každou aplikaci umbrella projektu.

Vazba na další moduly je kritická. Quality modul vyžaduje znalost development modulu (kde jsou definovány standardy), reference protocols (kde jsou definovány enforcement pravidla), a core-platform modulu (kde jsou definovány aktuální metriky). NCLB pillar (No Claim Left Behind) je řízen tímto modulem a vyžaduje, aby každé tvrzení v dokumentaci bylo dynamicky ověřitelné proti živým systémům platformy.

## Original English content

# Quality Module

## Quality Score: Run `mix health.score` for current value (dynamic)

## Quality Gates
```bash
just quality            # Standard quality check
just quality-ultimate   # Ultimate enforcement (Supreme)
just enforce-quality    # Enforce quality gates + doctrine
```

## 18-Pillar Doctrine Validation (17 implemented + 3NL conceptual)
```bash
just validate-doctrine          # Full 18-pillar validation
just validate-all-doctrines    # Run ALL validators
just validate-tach             # Testing doctrine
just validate-zero             # Runtime error prevention
just validate-perf             # Performance anti-patterns
just validate-seal             # Security enforcement
just validate-deps             # Dependency hygiene
just validate-docs             # Documentation completeness
just validate-otel             # Observability enforcement
just validate-gitl             # Traceability linkage
just validate-know             # Knowledge coverage
```

## Pre-Commit Hooks
6 enforcement hooks (22-32) validate all doctrine pillars automatically.
Commits are rejected for any violation.

## Quality DNA
Each app has `.claude/quality-dna/current-state.json` tracking compliance state.

## NCLB (No Claim Left Behind)
All platform claims dynamically validated:
```bash
mix nclb.validate      # Validate all claims
mix nclb.pipeline      # Complete validation pipeline
mix nclb.discover      # Discover claims from docs
```
