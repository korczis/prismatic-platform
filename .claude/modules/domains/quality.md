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
