---
name: garden
description: Mine garden/ — the archive of 100+ legacy reference repos (git submodules, 20+ years of history) — for prior art, patterns, and what was already tried before building something new. Load for /garden search|lookup|explore|extract|history|sync.
argument-hint: [search|lookup|explore|extract|history|sync|status] [target]
---

# /garden — Garden Archive Hub

Jednotný vstupní bod pro práci s `garden/` — archivem starších/referenčních repozitářů uložených
jako git submoduly. Nahrazuje 10 dřívějších úzce zaměřených skillů (garden-analyze,
garden-energy-saver, garden-explore, garden-extract, garden-inspire, garden-quick-lookup,
garden-search, garden-sync, garden-what-tried-where, gardener) jedním routerem podle vzoru
`.claude/skills/git/SKILL.md` a `.claude/skills/quality/SKILL.md`.

## Submodule caveat (READ FIRST)

`garden/` je strom git submodulů (viz `.gitmodules`, sekce `garden/*`). **Nikdy** není součástí
cleanup/dedup/hygiene sweepů — to platí i pro `data/reference`. V čerstvém checkoutu bývají
submoduly neinicializované (jen `garden/README.md`, `garden/GARDEN_CATALOG.yaml`,
`garden/GITHUB_GARDEN_CATALOG.yaml`, `garden/GARDEN_ANALYSIS.md` existují bez obsahu repozitářů):

```bash
git submodule update --init --recursive garden/
```

Repozitáře v `garden/` jsou READ-ONLY reference — nikdy je needituj přímo, nikdy force-push/reset.

## Subcommand Routing

Parsuj `$ARGS`. Bez argumentu = `status`.

| Input | Action |
|-------|--------|
| `/garden` or `/garden status` | Run **STATUS** below |
| `/garden search <pattern>` | Run **SEARCH** below |
| `/garden lookup <need>` | Run **LOOKUP** below |
| `/garden explore <topic>` | Run **EXPLORE** below |
| `/garden extract <component>` | Run **EXTRACT** below |
| `/garden history <topic>` | Run **HISTORY** below |
| `/garden sync [repo\|all]` | Run **SYNC** below |

---

## STATUS (default)

Přehled stavu archivu — kolik submodulů, které jsou inicializované, které mají lokální změny:

```bash
git submodule status garden/ | head -30
grep -c '^\[submodule "garden/' .gitmodules
```

Pro popis katalogu a tierů (production/beta/archive) čti `garden/README.md` a
`garden/GARDEN_CATALOG.yaml` — to jsou živé zdroje pravdy, ne čísla vepsaná v tomto souboru
(repozitářů přibývá/ubývá, hardcoded počty rychle zastarají).

---

## SEARCH

Rychlé prohledání všech repozitářů v `garden/` na vzor/pattern:

```bash
rg "$1" garden/ -n --heading -C 2 --glob '!_build' --glob '!deps' --glob '!node_modules' --glob '!.git'
```

Pokud `rg` nic nenajde, zkus širší grep bez typových omezení. Vždy vylučuj `_build/`, `deps/`,
`node_modules/`, `.git/` a binární soubory.

---

## LOOKUP

Než se něco staví od nuly, over, jestli to už v gardenu neexistuje ("energy saver" použití).
Postup:

1. Zkontroluj `garden/GARDEN_CATALOG.yaml` a `.aiad/knowledge/garden-knowledge-base.kb.md` —
   obsahují aktuální mapování repo → doména (OSINT, LLM middleware, grafové DB, web scraping, …).
2. Spusť cílený `SEARCH` (viz výše) na klíčové slovo funkce, kterou chceš stavět.
3. Pokud najdeš shodu, over stáří implementace (`git -C garden/<repo> log -1 --format=%ci`) —
   staré závislosti (HTTPoison, Distillery, Poison, Mochiweb) jsou deprecated, viz **HISTORY**.
4. Vrať: primární zdroj, alternativu, a zda jde o přímou extrakci nebo jen inspiraci.

---

## EXPLORE

Hloubková explorace tématu/patternu napříč repozitáři — spojuje dřívější garden-explore,
garden-analyze a garden-inspire do jednoho workflow:

1. **Search** — `SEARCH` napříč gardenem na dané téma.
2. **Read** — přečti nalezené soubory v plném kontextu (moduly, závislosti, error handling, testy).
3. **Compare** — porovnej implementace naprosto stejného patternu napříč repozitáři (tabulka:
   aspekt / repo A / repo B).
4. **Synthesize** — doporuč přístup pro Prismatic Platform, s implementačním plánem a
   starter kódem přizpůsobeným cílovému namespace.

Constraint: READ-ONLY vůči `garden/`. Výstup je inspirace/plán, ne přímá kopie.

---

## EXTRACT

Přenos komponenty z `garden/<repo>` do `apps/<target>` s adaptací namespace:

1. Lokalizuj komponentu (`SEARCH` + ruční ověření hranic modulu).
2. Zmapuj interní i externí závislosti, zkontroluj konflikty jmen.
3. Ukaž preview: soubory k extrakci, namespace transformace, závislosti do `mix.exs`, testy
   k migraci — a počkej na potvrzení, než cokoliv zapíšeš do `apps/`.
4. Po potvrzení zkopíruj, přejmenuj namespace (např. `Sig.` → `Prismatic.`), migruj testy.
5. Over kompilaci (`mix compile --warnings-as-errors`) a spusť migrované testy.

Zdrojový repozitář v `garden/` se při extrakci nikdy needituje — kopíruje se ven.

---

## HISTORY

Co už bylo v gardenu vyzkoušeno a s jakým výsledkem — než něco znovu objevuješ:

```bash
rg "$1" garden/ -n --heading -C 2 -g '*.md' -g 'CHANGELOG*' -g 'mix.lock'
```

Doplň ruční kontrolou `git -C garden/<repo> log --oneline --all | grep -i "$1"`. Nahlas: kde to
bylo zkoušeno, jaký byl výsledek, je-li to znovupoužitelné, a jestli náhradní technologie mezitím
zastarala (typicky: HTTPoison → Req, Distillery → `mix release`, Poison → Jason).

---

## SYNC

Stav a aktualizace submodulů v `garden/`:

```bash
git submodule status garden/                              # stav (default)
git submodule update --remote garden/<repo>                # konkrétní repo
git submodule update --remote --merge garden/               # vše
```

Bezpečnost: nikdy force-push/reset, vždy uveď commit hash před/po, uprozorni na lokální změny
v submodulu před update.

---

## Rules

- Tento skill je ROUTER nad `garden/` — nepřidávej novou enforcement vrstvu.
- `garden/` a `data/reference` jsou submoduly — nikdy je nezahrnuj do cleanup/dedup/hygiene sweepů.
- Repo počty a tier tabulky žij v `garden/README.md` / `garden/GARDEN_CATALOG.yaml` /
  `.aiad/knowledge/garden-knowledge-base.kb.md` — needituj je duplicitně sem, jen na ně odkazuj.
- EXPLORE i EXTRACT jsou vůči zdrojovým repozitářům READ-ONLY; zápis směřuje jen do `apps/`.
