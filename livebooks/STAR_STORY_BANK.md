# STAR Story Bank — rychlý recall (30 s každá)

> **Účel**: behaviorální otázky chtějí příběh, ne přednášku. Každá story = **S**ituation · **T**ask · **A**ction · **R**esult, ~30 s mluvená.
> Všechny z **reálné, git-ověřitelné Prismatic evidence** (cesty dole). Mluvená linka EN, rámec CZ.
> **Jak používat**: zapamatuj 1-větný **trigger** každé story. V pohovoru: poznej typ otázky → vytáhni trigger → odvyprávěj STAR → zastav (nech follow-up).

---

## MAPA: která story na kterou otázku / koho

| # | Story (trigger) | Nejlíp na | Behaviorální otázka, kterou pokrývá |
|---|-----------------|-----------|-------------------------------------|
| **S1** | "Lineage vs entity — kdo vlastní metadata" | **Ondřej** | aligning teams · ownership conflict · separation of concerns |
| **S2** | "130 adaptérů zabilo centrální registr" | **Ondřej / Anuj** | changed my mind · wrong assumption · scaling ceiling |
| **S3** | "Boot-order race = zero tools v produkci" | **Anuj** | production incident · debugging · defensive design |
| **S4** | "Confidence se musí zasloužit" | **Ondřej** | design principle · trust/governance · saying no to authority |
| **S5** | "Pattern jsem ověřil druhým použitím" | **Anuj / Ivan** | de-risking a bet · technical judgment · how you decide |
| **S6** | "Schema drift jako event, ne chyba" | **Ondřej** | governance under uncertainty · fail-loud philosophy |

---

## S1 — Lineage vs Entity (ownership conflict)
**Trigger**: *"Two teams wanted to own the same metadata; I split the layer."*

- **S**: On Prismatic, entity team owned the canonical model (what a person/company *is*); a second concern was lineage — where every attribute came from.
- **T**: Both instincts said embed provenance *into* the entity. I had to prevent a model that couldn't evolve.
- **A**: Split it — `Entity.Canonical` owns *what it is*, a separate `DataProvenance` layer owns *how it got here*, linked only by ID.
- **R**: Entity team added new types without touching lineage; we evolved provenance without a single entity migration. Turf war became a layering decision.

**Co to dokazuje**: provenance reflex · separation of concerns · vliv bez autority
📂 `apps/app_ai_transparency/lib/ai_transparency/data_provenance.ex` · `apps/prismatic_nexus/lib/prismatic_nexus/entity/`

---

## S2 — 130 adaptérů zabilo centrální registr (changed my mind)
**Trigger**: *"My central-registry model collapsed at scale; I inverted it to self-registration."*

- **S**: I built the OSINT adapter registry as a central list, discovered at startup. Fine at 10 tools.
- **T**: We scaled to 130+ adapters across 7 categories; every new tool meant editing a central file + hardcoding UI fields elsewhere.
- **A**: Inverted the model — each adapter declares its own contract via a `register_tool/1` macro; an `@after_compile` hook extracts it into ETS at compile time. Adapter owns its metadata; registry just discovers.
- **R**: Adding a tool became one self-contained declaration. Zero central edits. The wrong assumption was that metadata should be *pulled into* a center.

**Co to dokazuje**: learning velocity · inverze řízení · "design for assumptions being wrong"
📂 commit **`aa214e6cff`** · `apps/prismatic_osint_core/lib/prismatic_osint_core/tool.ex`

---

## S3 — Boot-order race = zero tools (production incident)
**Trigger**: *"Non-deterministic boot order made the registry find zero tools in production."*

- **S**: After the self-registration redesign, the registry worked in dev but discovered *zero* tools in a release build.
- **T**: Find why, without a crash to point at — it failed silently with an empty index.
- **A**: Root cause: release boot order is non-deterministic; registry came up before the adapter app loaded. I caught it from a zero-count signal, not an exception. Fix was defensive — if discovery finds nothing at init, retry at 3s and 10s.
- **R**: Cold-start reliability restored. Lesson: never trust implicit ordering you didn't enforce; instrument for the silent-empty case, not just the crash.

**Co to dokazuje**: debugging · observable degradation · defensive design (Anuj jádro)
📂 `apps/prismatic_osint_core/lib/prismatic_osint_core/tool_registry.ex` (delayed re-discovery) · Issue #1461

---

## S4 — Confidence se musí zasloužit (design principle / saying no)
**Trigger**: *"I made confidence skepticism-first — earned, not granted by source authority."*

- **S**: On the epistemic layer, the easy path was: trust a claim because its source looks authoritative.
- **T**: I argued the opposite — a single observation, single modality, or contradicted claim must stay low-confidence regardless of who said it.
- **A**: Built `Confidence` as a separate module (skepticism-first, earned through convergent evidence over time) decoupled from the store that persists it — confidence *meaning* vs confidence *storage*, neither references the other.
- **R**: Confidence became a first-class, swappable primitive. We could change the calculation without touching persistence, and the system stopped being confidently-wrong on thin evidence.

**Co to dokazuje**: trust/governance reflex · confidence as primitive · ochota říct ne pohodlnému řešení
📂 `apps/prismatic_nabla/lib/prismatic_nabla/confidence.ex` · `.../unified_epistemic_store.ex`

> 🎯 Zrcadlí Ondřejovu tezi *"AI is only as powerful as the trust behind it."*

---

## S5 — Pattern jsem ověřil druhým použitím (de-risking a bet)
**Trigger**: *"I don't call a pattern a standard until it earns a second, unrelated use."*

- **S**: After the self-registration redesign, the open question was whether the new model had its own hidden ceiling.
- **T**: De-risk the architectural bet before declaring it the platform standard.
- **A**: Replicated the exact pattern in an unrelated domain — the glossary, 890+ terms — using the same `register_term/1` + `@after_compile` mechanism.
- **R**: It survived a second domain at an order of magnitude more entries. That's when I trusted it as general, not a one-off. I make a pattern earn a second use before it becomes the standard.

**Co to dokazuje**: technical judgment · how you decide · evidence over conviction
📂 `apps/prismatic/lib/prismatic/glossary/term.ex` (replikace OSINT patternu)

---

## S6 — Schema drift jako event (governance under uncertainty)
**Trigger**: *"I treat a source schema change as an event to surface, never to swallow."*

- **S**: Sources silently change their schema; downstream consumers break with confidently-wrong data.
- **T**: Decide what the platform does when observed schema diverges from the declared contract.
- **A**: Made drift an explicit event — compare observed vs declared on every run. Additive drift → flag as inferred/provisional, never auto-promote. Breaking drift → stop, alert, fall back to last-known-good. Inferred and authoritative are different trust levels; only authoritative feeds governed answers.
- **R**: No silent divergence. The contract stayed honest; humans promoted inferred → authoritative on review, logged with who and why.

**Co to dokazuje**: governance under uncertainty · inferred vs authoritative · fail-loud
📂 confidence/epistemic layer (drift jako event) · viz S4 moduly

---

## RYCHLÝ TAH — pokud zapomeneš STAR strukturu

Drž se 4 vět, jedna na písmeno:
1. **S** — "On Prismatic, [kdo/co byl problém]."
2. **T** — "I had to [rozhodnutí, které jen ty]."
3. **A** — "So I [konkrétní akce, 1 sloveso]."
4. **R** — "Result: [měřitelný/strukturální dopad] — the lesson I kept is [1 věta]."

**Nikdy**: nevyprávěj víc než 4 věty bez nadechnutí. Nech follow-up. Ticho po R je síla, ne mezera.

---

## ZRCADLENÍ PODLE OSOBY

| Osoba | Otevři story slovem | Zavři lekcí o |
|-------|---------------------|---------------|
| **Ondřej** (metadata/trust) | "ownership / lineage / contract / inferred-vs-authoritative" | governance, provenance, "earned not granted" |
| **Anuj** (infra/ops/clarity) | "production / boot order / signal / observable" | defensive design, signals not surprises, de-risking |
| **Ivan** (VP/strategy) | "scale / the model collapsed / inverted" | architecture that survives, trust as the moat |

---

**Pravidlo banky**: Před pohovorem si zapamatuj **6 triggerů** (jedna věta každý). To je vše, co potřebuješ unést v hlavě — STAR struktura se dopočítá. Reálné cesty máš dole pro 5min ověření, ať uneseš drill-down.
