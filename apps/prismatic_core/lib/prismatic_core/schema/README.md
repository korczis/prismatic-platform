# schema/ - Ecto Schemas & Validation

Shared Ecto schemas and validation infrastructure used across the platform.

## Subdirectories

| Directory | Purpose |
|-----------|---------|
| `agent/` | Agent domain schemas (registry, execution tracking) |
| `llm/` | LLM domain schemas (agent config, memory, prompts) |
| `storage/` | Storage domain schemas (adapter configuration) |

## Top-Level Modules

| Module | Purpose |
|--------|---------|
| `investigation.ex` | OSINT investigation schema -- target, type, status, progress, findings, risk scores |
| `lean4_validation.ex` | Lean4 formal proof validation integration |
| `prolog_validation.ex` | Prolog-based logical validation |
| `nabla_confidence_score.ex` | NABLA framework confidence score schema |
| `validation_audit_log.ex` | Audit trail for validation operations |
| `validation_chain.ex` | Multi-step validation chain orchestration |
| `validation_request.ex` | Inbound validation request schema |
| `validation_result.ex` | Validation outcome with pass/fail and evidence |
| `validation_session.ex` | Validation session tracking and state management |

## Investigation Schema

Core schema for OSINT investigations with fields for:

- Target identification (email, domain, company)
- Investigation type and status
- Progress tracking (0--100%)
- Structured findings with risk scores
- Full audit trail with timestamps

## Validation Pipeline

```
ValidationRequest ──▶ ValidationChain ──▶ ValidationResult
                            │                     │
                     Lean4Validation          AuditLog
                     PrologValidation
                     NablaConfidenceScore
```

The validation chain composes multiple validators (structural, logical, formal) into a single pipeline with audit logging.
