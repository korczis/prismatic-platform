# OTEL — Doktrína vynucované observability (Observability Telemetry Enforcement Layer)

**Policy ID**: OTEL-OBSERVABILITY-ENFORCEMENT
**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Autorita**: ARCHER SUPREME (COSMIC CLEARANCE)
**Vynucování**: POVINNÉ — pre-commit hook `.githooks/pre-commit.d/32-otel-enforcement`
**Status**: AKTIVNÍ

---

## 🇨🇿 Manažerské shrnutí

OTEL pilíř (Observability Telemetry Enforcement Layer) je 13. doktrinální pilíř Prismatic Platformy a stojí na jednoduchém principu: **co není pozorovatelné, neexistuje**. Distribuovaný systém složený z 92 umbrella aplikací, 552 AIAD agentů a 128+ OSINT adaptérů nelze provozovat naslepo. OTEL proto vynucuje, aby každá kritická komponenta povinně emitovala telemetrii, logovala chování a instrumentovala vnější závislosti — automaticky, ne dobrovolně.

V praxi to znamená pět konkrétních kontrol vynucovaných pre-commit hookem ještě před tím, než se kód dostane do repozitáře. Každý `GenServer` musí emitovat `:telemetry` události nebo strukturované logy, jinak je jeho stav neviditelný pro operátory. Každý Phoenix `Controller` a `LiveView` musí logovat příchozí požadavky pomocí `Logger.info` — bez toho nelze rekonstruovat incident. Žádný `rescue` blok nesmí být tichý: každá zachycená výjimka musí projít přes `Logger.error` nebo `Logger.warning`, jinak se chyby ztratí v digitálním prachu. Každý `Supervisor` musí logovat start své dohledové stromu, aby bylo jasné, co se v systému spustilo. A každé volání externího HTTP API musí být obaleno `:telemetry.span/3`, aby latence, chybovost a propustnost externích závislostí byly měřitelné.

Platforma vynucuje OTEL z prostého ekonomického důvodu: bez observability je MTTR (mean time to recovery) nepředvídatelný a debugging produkčních incidentů se mění z inženýrské práce na archeologii. OTEL v kombinaci s pilíři ZERO (zákaz tichých rescue bloků) a NMND (nulová tolerance) zajišťuje, že každý běhový stav systému je dohledatelný v telemetry pipeline a logovacím agregátoru. Tím se z platformy stává systém, který lze nejen napsat, ale také provozovat — a to je rozdíl mezi prototypem a produktem.

Výjimky existují pro výslovně bezstavové komponenty (např. čistě průchozí transformace), ale vyžadují explicitní marker `# OTEL:NO_TELEMETRY_OK` se zdůvodněním přímo v kódu. Žádné implicitní výjimky.

---

## Original English specification

## Purpose

Enforce observability: GenServers must emit telemetry, controllers/LiveViews must log, rescue blocks must log, supervisors must log startup, and external API calls must be instrumented.

## Checks

| # | Check | Pattern Detected | Risk |
|---|-------|-----------------|------|
| 1 | **GENSERVER_TELEMETRY** | GenServer without telemetry/logging | Invisible process |
| 2 | **CONTROLLER_LOGGING** | Controller/LiveView without logging | Untracked requests |
| 3 | **SILENT_RESCUE** | Rescue block without Logger call | Hidden errors |
| 4 | **SUPERVISOR_LOGGING** | Supervisor without startup logging | Invisible supervision tree |
| 5 | **API_INSTRUMENTATION** | External HTTP call without telemetry | Unmonitored dependency |

## Compliance Markers

```elixir
# OTEL:EXEMPT             - Exempt from all OTEL checks
# OTEL:NO_TELEMETRY_OK    - GenServer without telemetry (stateless)
# OTEL:NO_LOGGING_OK      - Controller without logging (passthrough)
# OTEL:SILENT_RESCUE_OK   - Rescue without logging (intentional)
# OTEL:NO_STARTUP_LOG_OK  - Supervisor without startup log
# OTEL:NO_INSTRUMENT_OK   - API calls without instrumentation
```

## Integration

```bash
just validate-otel    # Run OTEL validation
```
