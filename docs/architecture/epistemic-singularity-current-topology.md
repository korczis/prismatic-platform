# Epistemic Singularity — Current Topology (as-is)

> Grounded v [evidence ledger](./epistemic-singularity-consolidation-evidence.md). Diagramy
> odrážejí ověřený kód, ne záměr.

## Live vs. dead (verified)

```mermaid
flowchart TB
  subgraph LIVE["✅ LIVE — supervised (application_supervisor.ex:181-184 + runtime_supervisor.ex:221)"]
    EI["ErrorIntelligence.Incident/Remediation<br/>Postgres · CANONICAL Finding/Case (ADR-025 D1)"]
    ING["ErrorIntelligence.IngestionServer+Fingerprinter+Classifier<br/>sup runtime_supervisor.ex:221 · observe→normalize→correlate→classify"]
    PT["ErrorLedger.PatternTracker<br/>ETS · broadcasts error_patterns"]
    RR["Singularity.RemediationRegistry<br/>ETS · subscribes error_patterns"]
    LL["Singularity.LessonsLearned<br/>ETS outcomes"]
    SI["Singularity.SupervisionIntrospector<br/>ETS OTP snapshot"]
    EV["ErrorLedger.Event<br/>ingestion source (NOT the Finding)"]
    W["ErrorLedger.Writer / LoggerBackend"]
  end
  subgraph DEAD["❌ DEAD / THEATER — not supervised"]
    SG["Prismatic.Singularity<br/>coherence 0.98/24h · hardcoded 0.95/0.85 · 490 ř."]
    SGUI["singularity_live.ex<br/>:rand.uniform theater · 468 ř."]
    EL["Singularity.EpistemicLayers<br/>orphan · 705 ř."]
    AH["Prismatic.AutoHealing<br/>not supervised · 890 ř."]
  end
  subgraph FAKE["⚠️ FAKE-WORK — real shell-outs, no real change"]
    AC["Auto.Coordinator<br/>:implementing = log only"]
    AE["Auto.Executor"]
    ACM["Auto.Committer<br/>git add -A · checkout main"]
    UNI["Evolution.Unified<br/>counts issues AS fixes · 756 ř."]
  end
  W --> EV --> PT --> RR --> LL
  SI -.snapshot.-> RR
  RR --> ACT["restart_process · clear_ets_cache · run_disk_cleanup"]
  PT --> UIA["error_feed_live · supervision_tree_live"]
```

## Target loop (to-be) — see ADR-025

```mermaid
flowchart LR
  OBS[OBSERVE] --> NRM[NORMALIZE] --> COR[CORRELATE] --> CLS[CLASSIFY] --> ASS[ASSESS]
  ASS --> PLN[PLAN] --> AUT[AUTHORIZE] --> EXE[EXECUTE] --> VER[VERIFY] --> REC[RECORD] --> LRN[LEARN] --> OBS
  subgraph adapters["Adapters → Finding"]
    RUN[Runtime] & CODE[Code/Test] & DOC[Docs] & DOCT[Doctrine] & DEP[Deps]
  end
  adapters --> OBS
  AUT -.FORBIDDEN.-> HUM[Human review]
  EXE -.isolated.-> WT[worktree]
  VER -.independent of.-> PLN
```

## Persistence reality

Vše v subsystémech je **ETS** (nepřežije restart). **Durable páteř JIŽ EXISTUJE**: Ecto Repo
(`repo.ex`, 104 migrací) s tabulkami `error_tracker_*` (`20250916210053`, `20251016014449`) a
`error_intelligence_*` (`20260328100000`). Kanonická perzistence = reuse těchto tabulek, ne nový store.
