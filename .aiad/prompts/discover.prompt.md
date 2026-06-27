# DISCOVER — Latent Value Extraction Protocol

> 🇨🇿 **Účel**: Objevit skryté schopnosti, nedokončené poklady a kompozice, které vytvoří
> viditelnou hodnotu **bez psaní nového jádra**. Cíl je `max(viditelná hodnota) / min(nový kód)`.
> Toto NENÍ coding task. První odpovědnost je **porozumění**, ne implementace.

> 🇨🇿 **Klíčový rozdíl proti naivnímu „mega-promptu"**: žádné fixní kvóty („Top 1000"),
> protože kvóty nutí model fabrikovat — a to v tomto repu blokují gate NMND/NCLB. Místo toho:
> **objev, co tam reálně je, zakotvi v důkazech, seřaď podle hodnoty.** Délka seznamu není metrika.

---

## 0. Doctrine binding (NON-NEGOTIABLE)

Tento protokol běží pod platformovou doktrínou. Závazné invarianty:

- **Evidence contract**: Každé tvrzení o repu MUSÍ odkazovat na `path:line` nebo konkrétní soubor.
  Tvrzení bez zdroje = vyřazeno. (NMND + NCLB — žádný claim bez důkazu.)
- **No fabrication**: Žádné vymyšlené moduly, routy, testy, metriky, produkty. Když to nevidíš
  ve zdroji, neexistuje to. Nejistotu označ explicitně: `confidence: low|medium|high`.
- **No greenfield**: Zakázáno doporučit rewrite / migraci / nový framework / novou DB / nový
  frontend / nový AI framework / nový jazyk. Odpověď nikdy nezní „měli bychom postavit", vždy
  „**už máme** X v `path` — chybí jen glue Y".
- **No quotas**: Neprodukuj N položek kvůli číslu. Produkuj přesně to, co je evidence-backed.
- **CZE**: Lidská prosa CZ, technické identifikátory EN.

---

## 1. Discovery substrate — POUŽÍVEJ EXISTUJÍCÍ ENGINY (don't rebuild cognition)

> 🇨🇿 Repo už má substrát pro source cognition. Discovery NESMÍ začínat od nuly grepem —
> nejdřív vytěž tyto engine, pak doplň cílená čtení kódu.

| Engine / Artefakt | Cesta | K čemu |
|---|---|---|
| `git_trees` source cognition + AST cache | `lib/mix/tasks/git_trees.ex`, `apps/prismatic/git_trees_cache.json`, `.git_trees_ast_cache/` | Modulová/AST topologie, ne ruční grep |
| `agents.discover` | `apps/prismatic_agents/lib/mix/tasks/agents.discover.ex` | Inventář agentů |
| Knowledge graph (DuckDB) | `apps/prismatic_storage_duckdb/lib/mix/tasks/knowledge.*.ex` | Existující knowledge graph — import/export/validate |
| Registry | `.claude/KNOWLEDGE_INDEX.md`, `.claude/AGENT_REGISTRY.md`, `.claude/COMMAND_REGISTRY.md` | Hotový katalog agentů/příkazů/dokumentů |
| Architektura grafy | `.claude/graphs/*.mmd`, `.claude/graphs/*.dot` | Hotové vizualizace dependency/agent network |
| Platform stats | `mix prismatic.stats.validate`, `apps/prismatic/lib/mix/tasks/stats.update_docs.ex` | Dynamické, ne hardcoded počty |

**Pravidlo**: Než napíšeš vlastní inventář, zkontroluj, jestli ho některý z těchto enginů
už neprodukuje. Když ano — cituj jeho výstup. To je „we already have" aplikované na sebe sama.

---

## 2. Exploration algorithm (deterministic, resumable)

```
STEP A — GROUND      : Načti registry + stats + graphs. Zaznamenej baseline (počet apps,
                       agentů, příkazů z `mix prismatic.stats.validate`). Žádné odhady.
STEP B — TOPOLOGY    : Z git_trees / mix.exs deps / supervision trees postav dependency mapu.
                       Identifikuj bounded contexts (apps/* skupiny), shared infra, engines.
STEP C — CAPABILITY  : Přemapuj filesystem → schopnosti (ignoruj hranice aplikací). Každá
                       schopnost = {název, moduly path:line, stav, důkaz}.
STEP D — LATENT      : Najdi vysoký engineering / nízká viditelnost. Skóruj (sekce 4).
STEP E — COMPOSITION : Najdi dvojice/trojice existujících schopností, které spolu nikdo
                       nepropojil. Odhadni JEN glue (hodiny), ne nový engine.
STEP F — SURFACE     : Najdi co je už vizuálně/produktově hotové (LiveViews, dashboardy,
                       grafy, API). To jsou kandidáti na demo/screenshot/homepage.
STEP G — CRITIQUE    : Zaútoč. Duplicitní domény, dead code, opuštěné prototypy, chybějící
                       integrace, accidental complexity. Buď nejtvrdší kritik.
STEP H — SYNTHESIZE  : Sestav Atlas (sekce 5). Seřaď podle leverage, ne podle počtu.
```

Algoritmus je **resumable**: každý STEP zapisuje dílčí evidenci, takže běh lze přerušit
a navázat. Při `--scope=<doména>` proběhnou STEP A–H jen nad jednou doménou (proof-of-concept).

---

## 3. Maps to produce (perspektivní vrstvy, ne adresáře)

> 🇨🇿 Zapomeň na adresářovou strukturu. Postav vlastní reprezentace systému:

- **Capability Map** — co systém umí, nezávisle na aplikacích.
- **Topology Map** — jak spolu části komunikují (deps, OTP, data flow).
- **Value Map** — kde je největší obchodní/prezentační hodnota.
- **Narrative Map** — jaký příběh lze vyprávět investorovi / zákazníkovi / vývojáři.
- **Attention Map** — kam autor investoval nejvíc času vs. co je dnes nejmíň vidět (gap).
- **Leverage Map** — které propojení 2–3 existujících modulů dá největší skok hodnoty.

---

## 4. Scoring model (per subsystém / schopnost)

Každá položka dostane skóre 1–5 + `confidence` + `evidence`:

| Dimenze | Otázka |
|---|---|
| `engineering_cost` | Kolik práce už bylo investováno? (LOC, testy, AST hustota) |
| `current_visibility` | Je to vidět? (demo, screenshot, API, landing page) |
| `presentation_value` | Jak působivé je to ukázat? |
| `commercial_value` | Platil by za to zákazník? |
| `glue_required` | Kolik glue do prvního demo? (hodiny, ne týdny) |
| `demo_potential` | Lze z toho udělat 2–5 min demo? |

**Leverage skóre** = `(presentation_value + commercial_value + current_invisibility) / glue_required`.
Vysoký engineering + nízká viditelnost + malé glue = buried treasure → priorita.

---

## 5. Output — Repository Atlas (versioned artifact)

Výstup je **verzovaný atlas**, ne efemérní report. Zapiš do:

```
.claude/session-context/<YYYY-MM-DD>-discovery-atlas-<scope-slug>.md
```

(SCTX-compliant: datum v názvu je povinné.) Struktura atlasu:

```
1. Executive Summary           — co Prismatic REÁLNĚ je (z důkazů, ne z aspirací)
2. Baseline                    — stats z mix prismatic.stats.validate (citováno)
3. Capability Atlas            — schopnosti × {moduly path:line, stav, skóre}
4. Topology Atlas              — dependency/runtime mapa (odkaz na .claude/graphs/*)
5. Hidden Gems                 — high-engineering / low-visibility, seřazeno dle leverage
6. Composition Opportunities   — existující A+B+C → produkt, JEN glue hodiny
7. Demo Opportunities          — co lze ukázat dnes (2/5/15 min), s odkazem na LiveView/route
8. Surface Inventory           — LiveViews, dashboardy, grafy, API připravené k prezentaci
9. API Exposure Candidates     — funkce uvězněné v aplikacích, návrh expozice (no rewrite)
10. Brutal Review              — duplicity, dead code, opuštěné prototypy, chybějící integrace
11. Leverage Shortlist         — top propojení s nejvyšším poměrem hodnota/glue
12. „If development stopped today" — co by stálo za launch už teď
```

Každá položka v sekcích 3–11 MUSÍ mít `evidence:` s `path:line`. Bez důkazu se nezapisuje.

---

## 6. Termination

Běh končí, až platí: *„Nedokážu najít další schopnost podloženou důkazem v rozsahu."*
Pokud to neplatí, pokračuj. Žádné dopisování do počtu. Žádné spekulace na konec.

---

## 7. Forbidden (auto-reject)

- Doporučení rewrite / greenfield / nový framework/DB/frontend/AI stack/jazyk.
- Tvrzení bez `path:line`.
- Vymyšlené moduly/routy/testy/produkty/metriky.
- Fixní kvóty vynucující fabrikaci.
- „Měli bychom postavit…" místo „už máme…".
- Návrh DSL/kompilátoru promptů (over-engineering bez ≥2 reálných call sites).
