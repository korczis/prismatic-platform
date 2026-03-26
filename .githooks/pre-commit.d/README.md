# Pre-Commit Hooks

Pre-commit validation pipeline for the 18-pillar doctrine enforcement system.

## Navigation

- **Parent**: [Git Hooks](../README.md)

## Hooks (execution order)

| # | Hook | Doctrine | Mode |
|---|------|----------|------|
| 01 | universal-doctrine-enforcement | 3NL+NMND+NWB | BLOCKING |
| 05 | nmnd-enforcement | NMND | BLOCKING |
| 10 | fllm-compliance | FLLM | BLOCKING |
| 10 | javascript-production | JS Quality | BLOCKING |
| 15 | m5m-enforcement | M5M | BLOCKING |
| 20 | tach-enforcement | TACH | BLOCKING |
| 22 | zero-enforcement | ZERO | BLOCKING |
| 24 | perf-enforcement | PERF | BLOCKING |
| 26 | seal-enforcement | SEAL | BLOCKING |
| 28 | deps-enforcement | DEPS | BLOCKING |
| 30 | docs-enforcement | DOCS | BLOCKING |
| 32 | otel-enforcement | OTEL | BLOCKING |
| 34 | gitl-enforcement | GITL | BLOCKING |
| 36 | know-enforcement | KNOW | BLOCKING |
| 38 | rdme-enforcement | RDME | BLOCKING |
| 50 | apple-metadata-prevention | Metadata | BLOCKING |
| 75 | perf-doctrine-enhanced | PERF+ | BLOCKING |
| 95 | nclb-validation | NCLB | BLOCKING |
