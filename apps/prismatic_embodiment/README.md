# PrismaticEmbodiment

Subsystém pro správu identity avatarů a detekci tónového driftu.

## Přehled

`prismatic_embodiment` poskytuje:

- **Persona Signature Management** — Schémata pro reprezentaci 4D tónových vektorů (formality, warmth, directness, certainty_style)
- **Identity Invariant Engine (IIE)** — Skládaný subsystém garantující stabilitu identity prostřednictvím:
  - PersonaDriftDetector — Page-Hinkley detekce změn tónového vektoru
  - PersonaRollbackManager — Rozhodovací logika pro rollback při detekci driftu
  - StabilityMonitor — Kontinuální skórování stability identity
- **Cross-Session Persistence** — PostgreSQL schémata (AvatarIdentity, AvatarEpisodicEvent) pro zachování identity mezi sezeními
- **ETS Hot Caching** — Sub-milisekundové lookup identity pomocí pojmenované ETS tabulky

## Modulová struktura

```
lib/prismatic/embodiment/
├── application.ex                              # OTP Application + ETS init
├── embodiment.ex                               # Root module
├── persona_signature.ex                        # Ecto schema (4D tónový vektor)
├── persona_cache.ex                            # ETS cache layer
├── avatar_identity.ex                          # Entity pro cross-session avatary
├── avatar_episodic_event.ex                    # Log sezením-scoped eventů
└── identity_invariant_engine/
    ├── identity_invariant_engine.ex            # Supervisor pro IIE
    ├── persona_drift_detector.ex               # GenServer drift detection
    ├── persona_rollback_manager.ex             # GenServer rollback decisions
    └── stability_monitor.ex                    # GenServer stability scoring
```

## Telemetry Events

- `[:prismatic, :embodiment, :identity, :drift_detected]` — Drift detekován
- `[:prismatic, :embodiment, :identity, :rollback]` — Rollback spouštěn
- `[:prismatic, :embodiment, :identity, :stability]` — Skóre stability (každých 5s)

## Storage

### ETS Tables

- `:prismatic_embodiment_persona_cache` — Cached personas s TTL
- `:prismatic_embodiment_identity_cache` — Avatar identity cache
- `:prismatic_embodiment_drift_window` — Rolling okno drift observation

### PostgreSQL Tables

- `avatar_identities` — Persistent avatar entities
- `avatar_persona_signatures` — Tónové vektory s historií
- `avatar_episodic_events` — Sezením-scoped event log

## Spuštění testů

```bash
mix test apps/prismatic_embodiment/test/
```

## Reference

Architectural decision records are documented in commit messages and [CLAUDE.md](../../CLAUDE.md). Key design decisions:

- **Identity Invariant Engine** — Composed supervision with drift detection and rollback safeguards
- **ETS Caching** — Sub-millisecond identity lookup for high-frequency session access
- **PostgreSQL Persistence** — Cross-session avatar identity with episodic event logging
- **Telemetry Events** — Complete observability for drift detection and stability monitoring

## Doctrine Pillars

Aplikace vyžaduje dodržení těchto pilířů:

- **CZE** — Czech-language documentation + English tech identifiers
- **NWB** — No permanent workarounds
- **ZERO** — Zero error runtime operations
- **PERF** — Performance engineering
- **SEAL** — Security enforcement
- **TACH** — Total assurance comprehensive hardened

Povinné ověření: `mix check.doctrines`

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticEmbodiment`
- `PrismaticEmbodiment.Application`
- `PrismaticEmbodiment.AvatarEpisodicEvent`
- `PrismaticEmbodiment.AvatarIdentity`
- `PrismaticEmbodiment.IdentityInvariantEngine`
- `PrismaticEmbodiment.IdentityInvariantEngine.PersonaDriftDetector`
- `PrismaticEmbodiment.IdentityInvariantEngine.PersonaRollbackManager`
- `PrismaticEmbodiment.IdentityInvariantEngine.StabilityMonitor`
- `PrismaticEmbodiment.PersonaCache`
- `PrismaticEmbodiment.PersonaSignature`
- `State`
<!-- /RDME:MODULE-INDEX -->
