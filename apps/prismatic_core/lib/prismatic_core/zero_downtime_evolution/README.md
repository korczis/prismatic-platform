# zero_downtime_evolution/ - Live System Transformation

Infrastructure for evolving the running system without downtime -- hot code upgrades, schema migrations, architecture evolution, and rollback capabilities.

## Modules

| Module | Purpose |
|--------|---------|
| `architecture_evolution.ex` | High-level architecture transformation orchestration |
| `checkpoint_manager.ex` | System state capture and restore -- enables bulletproof rollback |
| `health_monitor.ex` | Continuous health monitoring during evolution operations |
| `module_evolution.ex` | Individual module hot-swap and code reloading |
| `rollback_system.ex` | Multi-level rollback: module, schema, architecture |
| `safety_system.ex` | Safety gates and invariant enforcement during evolution |
| `schema_evolution.ex` | Database schema migration during live operation |

## Evolution Pipeline

```
Pre-Check ──▶ Checkpoint ──▶ Evolution ──▶ Health Check ──▶ Commit
    │              │             │              │
    └── Abort      └── Restore   └── Rollback   └── Rollback
```

## Checkpoint Types

| Type | Scope | Storage |
|------|-------|---------|
| **System** | Full application state, supervision trees, configs | ETS (dev) / Disk (prod) |
| **Operation** | Single operation with params and rollback instructions | In-memory |
| **Schema** | Database schema state with migration tracking | Persistent |

## Safety System

- Pre-evolution invariant checks
- Continuous health monitoring during transformation
- Automatic rollback on health degradation
- Post-evolution verification with configurable thresholds
- Immutable checkpoint history for forensic analysis

## Application

- Zero-downtime deployments on Fly.io
- Live schema migrations without service interruption
- Module hot-swap for bug fixes in production
- Architecture evolution (e.g., adding new subsystems) without restart
