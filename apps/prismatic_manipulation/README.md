# Prismatic Manipulation
## Abstrakt

Komplexní framework pro detekci a prevenci manipulace v komunikaci a médiích. `prismatic_manipulation` identifikuje vzorce psychologické manipulace (gaslighting, koercitivní kontrola, emoční zneužívání), chrání uživatele před manipulačními pokusy a podporuje akademický výzkum manipulačních technik v sandboxovaném prostředí Prismatic Platform.



> Komplexní framework pro detekci a prevenci manipulace v komunikační a mediální analýze.

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-alpha-orange.svg)]()
[![Domain](https://img.shields.io/badge/Domain-intelligence-blue.svg)]()

---

## Navigace

| Úroveň | Dokument | Popis |
|--------|----------|-------|
| **Platforma** | [CLAUDE.md](../../CLAUDE.md) | Kompletní dokumentace platformy |
| **Repozitář** | [README.md](../../README.md) | Vývojářský setup a rychlý start |
| **Agenti** | [AGENTS.md](../../AGENTS.md) | Ekosystém platformních agentů |

### Dokumentace aplikace

| Dokument | Účel |
|----------|------|
| [README.md](./README.md) | Uživatelský přehled (tento soubor) |
| [CLAUDE.md](./CLAUDE.md) | Vývojářský a architektonický průvodce |
| [AGENTS.md](./AGENTS.md) | Vzory nasazení agentů |

### Související aplikace

| Aplikace | Vztah | Popis |
|----------|-------|-------|
| [prismatic_storage_core](../prismatic_storage_core/) | Závislost | Storage traits |
| [prismatic_bifurcation](../prismatic_bifurcation/) | Závislost | DIL integrace |
| [prismatic_safety](../prismatic_safety/) | Závislost | Bezpečnostní infrastruktura |
| [prismatic_agents](../prismatic_agents/) | Závislost | Runtime agentů |

---

## Přehled

`prismatic_manipulation` je framework pro detekci a prevenci manipulace navržený pro:

- **Detekce**: Identifikace manipulativních vzorců v komunikaci a médiích
- **Prevence**: Ochrana uživatelů před manipulačními pokusy
- **Výzkum**: Akademické studium manipulačních technik

### Klíčové vlastnosti

- **Detekce vzorců** — Identifikace kognitivní, emoční, sociální, informační a technické manipulace
- **Ochrana obsahu** — Štít pro uživatele před manipulačními pokusy
- **Generování upozornění** — Notifikace o detekované manipulaci v reálném čase
- **Podpora výzkumu** — Sandboxovaná analýza pro akademické studium

---

## Etické varianty

| Varianta | Účel | Autorizace |
|----------|------|------------|
| **WHITE** (výchozí) | Detekce, upozornění, ochrana | Bez speciální autorizace |
| **GRAY** (výzkum) | Sandboxované modelování, simulace | Vyžadováno schválení etické komise (IRB) |
| **BLACK** (forenzní) | Lov hrozeb, sběr důkazů | Bezpečnostní prověrka + právní povolení |

---

## Rychlý start

### Detekce manipulace (varianta WHITE)

```elixir
{:ok, result} = PrismaticManipulation.detect(content)
# => %{detected: true, techniques: [:emotional_appeal, :false_urgency], confidence: 0.85}
```elixir

### Ochrana obsahu

```elixir
{:ok, protected} = PrismaticManipulation.protect(content)
# => %{original: content, warnings: [...], recommendations: [...]}
```text

### Generování upozornění

```elixir
{:ok, alert} = PrismaticManipulation.alert(detection)
# => %{severity: :high, type: :manipulation_detected, ...}
```text

---

## Bezpečnostní vrstvy

1. **Autorizace** — Ověření varianty a role
2. **Kontrola weaponizace** — Analýza vzorců pro zneužití
3. **Trinity Gate** — Formální verifikace
4. **Rate limiting** — Prevence zneužití
5. **Auditní stopa** — Kompletní logování
6. **Circuit breaker** — Nouzové vypnutí

---

## Zakázané operace

Tyto operace jsou **NEMOŽNÉ** bez ohledu na autorizaci:

- Vytváření manipulativního obsahu
- Nasazení proti reálným cílům
- Zesilování manipulačních efektů
- Obcházení bezpečnostních bran

---


---

## 5. Integrace s platformou

Tato aplikace je hluboce integrována do ekosystému Prismatic Platform:

- **[Glosář (docs/PLATFORM_GLOSSARY.md)]**: Technická terminologie použitá v této aplikaci je definována v centrálním platformním glosáři.
- **[Prismatic Academy (/academy)]**: Interaktivní vzdělávací cesty a tutoriály pro tuto komponentu jsou k dispozici v Akademii.
- **[Prismatic Labs (/labs)]**: Experimentální konfigurace a zátěžové scénáře pro tuto aplikaci lze spustit v Labs.
- **[Prismatic IDE (/ide)]**: Otevřete zdrojový kód této aplikace v integrovaném vývojovém prostředí pro živé úpravy.

## Testování

```bash
cd apps/prismatic_manipulation
mix test
```

---

## Výkon

| Operace | P50 | P95 | P99 |
|---------|-----|-----|-----|
| Detekce | 50ms | 200ms | 500ms |
| Analýza | 500ms | 2000ms | 5000ms |

---

## Závislosti

- `prismatic_storage_core` — Storage traits
- `prismatic_bifurcation` — DIL integrace
- `prismatic_safety` — Bezpečnostní infrastruktura
- `prismatic_agents` — Runtime agentů

---

## Odkazy

- **[Vývojářský průvodce](./CLAUDE.md)** — Architektura a detaily vývoje
- **[Nasazení agentů](./AGENTS.md)** — Vzory koordinace agentů
- **[Architektonický dokument](../../docs/architecture/PRISMATIC_MANIPULATION_ARCHITECTURE.md)** — Plná architektura
- **[Dokumentace platformy](../../CLAUDE.md)** — Hlavní platformní dokumentace

---

**NO MERCY, NO DOUBTS** — Tento systém manipulaci detekuje a brání jí. Nevytváří ji, ani ji nenasazuje.

**Součást [Prismatic Platform](../../README.md)** — Sjednocená platforma zpravodajských operací podnikové úrovně.

---
---
---
---
---

## Spojte se a přispějte

**Vytvořil [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source pod licencí [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Kontakt](mailto:korczis@gmail.com)
- [Vývojářský portál](/developers/) | [Architektura](/architecture/) | [Seznamte se s autorem](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_agents`](../prismatic_agents/README.md)
- [`prismatic_bifurcation`](../prismatic_bifurcation/README.md)
- [`prismatic_safety`](../prismatic_safety/README.md)
- [`prismatic_storage_core`](../prismatic_storage_core/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_web`](../prismatic_web/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Mix.Tasks.Manipulation`
- `Mix.Tasks.Manipulation.Analyze`
- `Mix.Tasks.Manipulation.Detect`
- `Mix.Tasks.Manipulation.Status`
- `Mix.Tasks.Manipulation.Techniques`
- `PrismaticManipulation`
- `PrismaticManipulation.Analysis.Engine`
- `PrismaticManipulation.Analysis.Forensics`
- `PrismaticManipulation.Application`
- `PrismaticManipulation.Cache`
- `PrismaticManipulation.Core.Countermeasure`
- `PrismaticManipulation.Core.Countermeasures`
- `PrismaticManipulation.Core.Indicator`
- `PrismaticManipulation.Core.Signature`
- `PrismaticManipulation.Core.Taxonomy`
- `PrismaticManipulation.Core.Technique`
- `PrismaticManipulation.DIL.Envelope`
- `PrismaticManipulation.Detection.Engine`
- `PrismaticManipulation.Detection.Patterns`
- `PrismaticManipulation.Safety.Authorization`
- `PrismaticManipulation.Safety.Gate`
- `PrismaticManipulation.Safety.TrinityIntegration`
- `PrismaticManipulation.Telemetry.Handlers`
- `PrismaticManipulation.Variants.Behaviour`
- `PrismaticManipulation.Variants.Black`
- `PrismaticManipulation.Variants.Gray`
- `PrismaticManipulation.Variants.White`
<!-- /RDME:MODULE-INDEX -->
