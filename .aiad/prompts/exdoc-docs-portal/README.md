# ExDoc Documentation Portal — Mission Prompt Set

> 🇨🇿 **Účel**: Tato složka obsahuje prompty pro misi "Production-Grade ExDoc Documentation Portal
> Integrated into Prismatic UI" rozdělené do samostatných, dále rozvíjitelných souborů. Zadání bylo
> extrahováno z jednoho velkého mission briefu (27 sekcí) a rozděleno po tematických celcích, aby
> šel každý díl iterovat/spouštět samostatně, aniž by se ztratil kontext celé mise.

**Zdroj**: Jeden souvislý mission brief dodaný uživatelem (2026-07-12), zachován 1:1 (bez parafráze)
napříč všemi soubory níže — pouze rozdělen na hranicích původních číslovaných sekcí (1–27).

**Cíl mise** (shrnutí, plné znění viz [01](./01-mission-outcome-and-protocol.prompt.md)): umožnit
přihlášenému uživateli Prismatic UI navigovat na staticky generovanou ExDoc dokumentaci servírovanou
nasazenou Phoenix aplikací — funkční napříč local dev, testy/CI, Docker multi-stage buildy,
produkčními Elixir releasy, reverse proxy, immutable filesystémy, rolling deploymenty a deep linky.

## Pořadí souborů (mapuje se na původní sekce 1–27)

| # | Soubor | Původní sekce | Téma |
|---|--------|----------------|------|
| 01 | [01-mission-outcome-and-protocol.prompt.md](./01-mission-outcome-and-protocol.prompt.md) | 1–2 | Cílový user journey + povinný discovery/compliance protokol před editací kódu |
| 02 | [02-discovery-phase.prompt.md](./02-discovery-phase.prompt.md) | 3 (3.1–3.5) | Audit ExDoc/Mix configu, Phoenix static serving topologie, release/Docker topologie, konflikty route, authz exposure policy |
| 03 | [03-architecture-decision-and-artifact.prompt.md](./03-architecture-decision-and-artifact.prompt.md) | 4–5 | ADR (options A–D) + kanonický, reprodukovatelný build artefakt |
| 04 | [04-exdoc-config-and-mix-tasks.prompt.md](./04-exdoc-config-and-mix-tasks.prompt.md) | 6–7 | Normalizace ExDoc metadat/coverage/quality gate + `mix prismatic.docs.*` příkazy a DX watch mode |
| 05 | [05-phoenix-serving-and-basepath.prompt.md](./05-phoenix-serving-and-basepath.prompt.md) | 8–9 | Stabilní route, UI link, serving mechanika, MIME/security headers, cache policy, reverse-proxy base-path |
| 06 | [06-release-and-docker.prompt.md](./06-release-and-docker.prompt.md) | 10–11 | Balení do Elixir release (`priv` ownership) + multi-stage Docker builder/runtime/smoke-test |
| 07 | [07-cicd-integration.prompt.md](./07-cicd-integration.prompt.md) | 12 | CI/CD joby (build/verify/release-smoke/docker-smoke), triggery, artefakty, deployment gating |
| 08 | [08-configuration-and-auth.prompt.md](./08-configuration-and-auth.prompt.md) | 13–14 | Runtime konfigurační boundary + reálný autorizační model (ne jen skryté UI) |
| 09 | [09-testing-and-link-validation.prompt.md](./09-testing-and-link-validation.prompt.md) | 15–16 | Unit/plug/LiveView/build/release/Docker/Playwright testovací matice + link/artefakt validátor |
| 10 | [10-dx-observability-performance.prompt.md](./10-dx-observability-performance.prompt.md) | 17–19 | Developer experience & canonical guide, observabilita bez přebujelého logování, performance/size guardrails |
| 11 | [11-failure-behavior-files-sequence.prompt.md](./11-failure-behavior-files-sequence.prompt.md) | 20–22 | Deterministické failure chování, očekávaný (úzký) file scope, povinná 8fázová implementační sekvence |
| 12 | [12-acceptance-validation-deliverables-format.prompt.md](./12-acceptance-validation-deliverables-format.prompt.md) | 23–26 | Acceptance criteria checklist, povinné validační příkazy s evidencí, deliverables, formát finální zprávy |
| 13 | [13-prohibitions.prompt.md](./13-prohibitions.prompt.md) | 27 | Tvrdé zákazy — poslední gate před prohlášením mise za hotovou |

## Jak s tímto setem pracovat

* **Spustit celou misi najednou**: seřaď soubory 01→13 do jednoho promptu (nebo je nech agentovi
  přečíst v pořadí) — dohromady tvoří kompletní původní brief.
* **Rozvíjet po částech**: každý soubor je samostatně editovatelný a nese vlastní `prompt-spec`
  frontmatter (`id`, `category`, `tags`) pro budoucí registraci/parametrizaci podle konvence
  [.aiad/prompts/PROMPT_REGISTRY.md](../PROMPT_REGISTRY.md).
* **Fázové provádění**: soubor [11](./11-failure-behavior-files-sequence.prompt.md) obsahuje
  8fázovou implementační sekvenci (Phase 1: Baseline → Phase 8: Docs & cleanup) — lze ji použít jako
  checklist pro postupné PR/commity, s validací na konci každé fáze.
* **Neztrácet acceptance bar**: [12](./12-acceptance-validation-deliverables-format.prompt.md) a
  [13](./13-prohibitions.prompt.md) platí napříč všemi fázemi — kontroluj proti nim před tvrzením
  "hotovo".

## Status

Toto je zatím pouze **extrahovaný a strukturovaný prompt set** — mise samotná (implementace ExDoc
portálu) nebyla tímto commitem spuštěna ani provedena. Až bude po ruce worktree/branch pro
implementaci, spusť prompty v pořadí výše, počínaje `02-discovery-phase.prompt.md` (discovery musí
proběhnout před jakoukoliv editací kódu, viz [01](./01-mission-outcome-and-protocol.prompt.md)).
