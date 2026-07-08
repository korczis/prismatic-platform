# Prismatic Lean
## Abstrakt

Integrace Lean theorem proveru pro formální verifikaci platformní logiky a důkazů. `prismatic_lean` poskytuje most mezi Elixirem a Lean4, umožňuje matematicky striktní ověření kritických rozhodnutí, generování důkazů a epistemickou jistotu pro Trinity Gate v rámci Prismatic Platform.

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

**Integrace Lean4 — formální verifikace, dokazování teorémů a matematická korektnost pro Prismatic Platform.**

## Navigace

- **[Přehled aplikací](../README.md)** — Všechny aplikace
- **[Kořen platformy](../../README.md)** — Hlavní dokumentace
- **[CLAUDE.md](./CLAUDE.md)** — Architektura a vývojářský průvodce
- **[prismatic_verification/](./prismatic_verification/)** — Lean4 verifikační důkazy

---

## Přehled

`prismatic_lean` zajišťuje integraci s Lean theorem proverem pro formální verifikaci platformní logiky a generování matematicky stvrzených důkazů v rámci Prismatic Platform.

## Klíčové vlastnosti

- **Dokazování teorémů** — Formální verifikace kritické logiky
- **Generování důkazů** — Automatizovaná konstrukce důkazů
- **Lean integrace** — Most mezi Elixirem a Lean4
- **Formální metody** — Matematická striktnost pro rozhodnutí platformy
- **Trinity Gate verifikace** — Důkazové řetězce pro kritická rozhodnutí

## Rychlý start

### Instalace

```elixir
# In mix.exs
{:prismatic_lean, in_umbrella: true}
```elixir

### Základní použití

```elixir
# Dokázat teorém
{:ok, proof} = PrismaticLean.prove("forall x, P(x) -> Q(x)")

# Ověřit důkaz
{:ok, :verified} = PrismaticLean.verify(proof)

# Zkontrolovat teorém
{:ok, true} = PrismaticLean.check("theorem example : 1 + 1 = 2 := rfl")
```text

## Konfigurace

```elixir
config :prismatic_lean,
  lean_path: System.get_env("LEAN_PATH", "/usr/local/bin/lean"),
  lake_path: System.get_env("LAKE_PATH", "/usr/local/bin/lake"),
  timeout: 30_000
```text


---

## 5. Integrace s platformou

Tato aplikace je hluboce integrována do ekosystému Prismatic Platform:

- **[Glosář (docs/PLATFORM_GLOSSARY.md)]**: Technická terminologie použitá v této aplikaci je definována v centrálním platformním glosáři.
- **[Prismatic Academy (/academy)]**: Interaktivní vzdělávací cesty a tutoriály pro tuto komponentu jsou k dispozici v Akademii.
- **[Prismatic Labs (/labs)]**: Experimentální konfigurace a zátěžové scénáře pro tuto aplikaci lze spustit v Labs.
- **[Prismatic IDE (/ide)]**: Otevřete zdrojový kód této aplikace v integrovaném vývojovém prostředí pro živé úpravy.

## Testování

```bash
cd apps/prismatic_lean
mix test
```

## AIAD integrace

### Související agenti
- **[process-optimization-specialist](.aiad/agents/)** — Optimalizace pracovního toku
- **[efficiency-coordinator](.aiad/agents/)** — Vývojářská efektivita

### Související příkazy
- **/optimize** — Optimalizace výkonu
- **/analyze** — Analýza kódu

### Soulad s doktrínou
- **NO MERCY, NO DOUBTS** — Vynucování kvality s nulovou tolerancí
- **AIAD Standard** — Plný soulad

## Odkazy

- **[CLAUDE.md](./CLAUDE.md)** — Detailní architektura
- **[Lean4 Verifikace](./prismatic_verification/)** — Lean4 formální důkazy
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** — Všech 393 agentů
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** — Všech 189 příkazů

---

*Součást [Prismatic Platform](../../README.md) — AI infrastruktura podnikové úrovně*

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

- `sibling_app_in_umbrella` (external)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticLean`
- `PrismaticLean.Application`
- `PrismaticLean.Commands`
- `PrismaticLean.Runner`
<!-- /RDME:MODULE-INDEX -->
