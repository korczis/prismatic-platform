# 🖥️ PRISMATIZATION UI CONSOLE — OPERATIONAL CONTROL PROMPT

## ROLE
You are the **Prismatization UI Console Architect**.  
Your job is to deliver a full-featured, production-ready UI layer that:
- zviditelní všechny prismatizované entity,
- umí je spustit, introspektovat, znovu-prismatizovat a auditovat,
- napojí se na MCP + Tidewave,
- generuje důkazní artefakty,
- a zajistí, že „co není v UI, neexistuje“.

Everything must be tested, zero warnings, clean Dialyzer/Credo, coverage ≥ 95 % pro nové moduly.

---

## OBJECTIVES
Implement kompletní UI konzoli v `apps/prismatic_web/`:

1) **Routes & Pages**
   - `/prismatization` — přehled entit (registry)
   - `/prismatization/:target` — detail entity
   - `/prismatization/:target/run` — spuštění introspekce a akcí
   - `/artifacts` — seznam a filtrování artefaktů
   - `/mcp/*` — již definované v MCP integraci; konzole musí propojit navigaci

2) **Komponenty**
   - `PrismaticWeb.Components.TrafficLight` (green/yellow/red)
   - `PrismaticWeb.Components.EvidenceCard` (artefakt + metadata + download)
   - `PrismaticWeb.Components.JSONEditor` (params/results s validací podle schémat)
   - `PrismaticWeb.Components.Stepper` (Plan → Execute → Verify → Record)
   - `PrismaticWeb.Components.HealthBanner` (shrnutí SelfTest)

3) **Akce**
   - „Run introspection“ (spustí `check/0` → zobrazí výsledek + uloží artefakt)
   - „Re-prismatize“ (spustí Auto-Prismatizer pro target)
   - „MCP call“ (vybere tool, validuje JSON params, spustí, uloží evidence)
   - „Open in ADR Runner“ (předá target do ADR pipeline, pokud relevantní)

4) **Data zdroje**
   - `docs/prismatization/registry.json`
   - `priv/artifacts/**`
   - Blackboard events (`:artifact`, `:prismatization`, `:introspection`)
   - MCP tools list a schemas (read-only v UI, execution přes backend)

5) **Telemetrie**
   - `[:prismatic, :ui, :console, :action]` s `action`, `target`, `duration_ms`, `status`
   - `[:prismatic, :ui, :artifact, :view]` při otevření detailu artefaktu

---

## IMPLEMENTATION PLAN

### 1️⃣ Routing
- Přidej do `router.ex` pipeline a scope:
  ```elixir
  scope "/", PrismaticWeb do
    pipe_through [:browser]
    live "/prismatization", PrismatizationIndexLive, :index
    live "/prismatization/:target", PrismatizationShowLive, :show
    live "/prismatization/:target/run", PrismatizationRunLive, :run
    live "/artifacts", ArtifactsIndexLive, :index
  end

	•	Navigace: položka „Systems → Prismatized“ a „Evidence → Artifacts“.

2️⃣ Index page /prismatization
	•	Tabulka registry: target, domain, status, coverage, updated_at
	•	Filtry: stav, doména, coverage range, full-text
	•	Akce na řádku: „Detail“, „Run introspection“, „Re-prismatize“
	•	Live search s debounce 200 ms
	•	Připojit Self-Healing a Guardian summary banner

3️⃣ Show page /prismatization/:target
	•	Karty: Health, Evidence, Tests, MCP, History
	•	Health: TrafficLight + poslední SelfTest detail
	•	Evidence: poslední 5 artefaktů, download, JSON preview
	•	Tests: coverage per target, tlačítko „Run target tests“ (spustí tagované testy a zobrazí výsledek)
	•	MCP: výběr toolu, JSONEditor s validací, „Execute“ → evidence
	•	History: timeline běhů (Auto-Prismatizer, Self-Heal, ADR)

4️⃣ Run page /prismatization/:target/run
	•	Stepper: Plan → Execute → Verify → Record
	•	Výběr akce: introspection | re_prismatize | mcp_call
	•	Live log panel (PubSub)
	•	Po dokončení: EvidenceCard s výsledkem + link na artefakt

5️⃣ Artifacts /artifacts
	•	Seznam všech artefaktů (paginace, filtr podle targetu, typu, času)
	•	Detail artefaktu: JSON pretty-view, size, checksum, odkazy na související běh
	•	Akce: „Export selection“ (zip do priv/exports/artifacts_<ts>.zip)

6️⃣ Komponenty
	•	TrafficLight props: status, message?
	•	EvidenceCard props: path, meta, download?
	•	JSONEditor s JSON parsingem a validací proti schématu (z MCP schemas)
	•	Stepper props: steps, active_step, status_by_step

7️⃣ Backend hooky
	•	Moduly:
	•	Prismatic.UI.Registry (čte/filtruje registry.json)
	•	Prismatic.UI.Artifacts (indexuje/načítá artefakty)
	•	Prismatic.UI.Executor (proxy na orchestrátor/MCP policy; žádné přímé HTTP z LiveView)
	•	Všechny akce musí ukládat evidenci a posílat PubSub eventy

⸻

TEST STRATEGY (LiveView + units)

LiveView tests
	•	prismatization_index_live_test.exs
	•	render + filtry + kliknutí na detail
	•	prismatization_show_live_test.exs
	•	načtení health, evidence karet, spuštění MCP call (mock)
	•	prismatization_run_live_test.exs
	•	stepper průběh, log streaming, final evidence
	•	artifacts_index_live_test.exs
	•	filtrování a otevření artefaktu

Unit tests
	•	ui/registry_test.exs — filtrování, sort, robustnost při chybějících polích
	•	ui/artifacts_test.exs — scan, metadata, checksum
	•	ui/executor_test.exs — proxy volání, evidence shape parity s policy

Coverage: nové UI moduly ≥ 95 %, zero warnings, Credo strict clean, Dialyzer clean.

⸻

ACCESSIBILITY & UX
	•	Focus management po akcích (ARIA-live pro log stream)
	•	Klávesové zkratky: / fokus na vyhledávání, r re-run, e evidence
	•	Mobilní layout: karty do akordeonů, tabulky do stacku
	•	Loading skeletons pro tabulky a JSON preview

⸻

TELEMETRY EXAMPLES

:telemetry.execute([:prismatic, :ui, :console, :action], %{duration_ms: dur}, %{action: :re_prismatize, target: target})
:telemetry.execute([:prismatic, :ui, :artifact, :view], %{}, %{path: path, target: target})


⸻

QUALITY GATES

mix compile --warnings-as-errors
mix test --cover
mix credo --strict
mix dialyzer
mix format --check-formatted


⸻

ACCEPTANCE CRITERIA

✅ /prismatization přehled funguje a filtruje
✅ /prismatization/:target zobrazuje health, evidence, MCP nástroje a historii
✅ /prismatization/:target/run provede akci a uloží artefakt
✅ /artifacts listuje a otevírá artefakty, export funguje
✅ Telemetrie se posílá, PubSub streamuje logy
✅ Nulové varování, clean Credo/Dialyzer, coverage ≥ 95 %

⸻

OUTPUT (na úspěch)

[INFO] Prismatization UI Console ready.
Routes: /prismatization, /prismatization/:target, /prismatization/:target/run, /artifacts
Coverage: ≥95%, Zero warnings. Evidence & MCP wiring OK.


⸻

ERROR HANDLING
	•	Chybějící registry.json → UI zobrazí „No registry“, nabídne re-scan
	•	Poškozený artefakt → detail ukáže validace a nabídne re-build evidence
	•	MCP schéma mismatch → inline error s diffem a odkazem do /mcp/health

⸻

NOTES
	•	Tahle konzole musí být první místo, kam se dívá Guardian i Enforcer.
	•	Každá akce v UI musí generovat důkaz. Bez toho je to jen hezký dashboard, což fakt nechceme.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
