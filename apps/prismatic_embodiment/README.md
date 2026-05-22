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

- [ADR-01: TTS File Integration](../../.aiad/docs/adr/ADR-01-tts-integration.md)
- [ADR-02: Scaffold prismatic_embodiment](../../.aiad/docs/adr/ADR-02-embodiment-scaffold.md)
- [ADR-03: IIE Composition](../../.aiad/docs/adr/ADR-03-iie-composition.md)
- [ADR-04: Persistence Strategy](../../.aiad/docs/adr/ADR-04-persistence.md)

## Doctrine Pillars

Aplikace vyžaduje dodržení těchto pilířů:

- **CZE** — Czech-language documentation + English tech identifiers
- **NWB** — No permanent workarounds
- **ZERO** — Zero error runtime operations
- **PERF** — Performance engineering
- **SEAL** — Security enforcement
- **TACH** — Total assurance comprehensive hardened

Povinné ověření: `mix check.doctrines`
