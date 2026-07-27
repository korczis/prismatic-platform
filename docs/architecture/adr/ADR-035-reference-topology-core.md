# ADR-035: Rekurzivní bidirekcionální referenční topologie — jádrová vrstva (schema + resolver + NLLB rozšíření)

> 🇨🇿 **Shrnutí**: `/orchestrate` mise požadovala platformně-širokou typovanou, bidirekcionální,
> rekurzivně navigovatelnou, provenance-aware, temporálně sledovanou referenční graf napříč
> dokumenty, moduly, routami, příkazy, agenty, workflow, politikami, testy, issues a rozhodnutími
> — s 16 typy vztahů (každý s definovanou inverzí), canonical-ID resolucí přežívající přesuny
> souborů, scope izolací, cycle-safe ohraničeným traversal, `mix refs.*` CLI a enforcement gates.
> Toto ADR pokrývá **pouze první, explicitně odsouhlasenou fázi** ("jádro: schema + resolver +
> rozšířený NLLB validátor") — LiveView UI, platformně-širokou migraci existujících entit,
> telemetrii a plný temporální model záměrně **NEpokrývá**; ty čekají na samostatný checkpoint.

- **Status**: Accepted (scoped to "core" — viz Rozsah níže)
- **Date**: 2026-07-22
- **Depends on**: `Prismatic.Evidence` (Vault/Node/Relation/Graph) — sdílí návrhový jazyk
  (typed struct + changeset validace + provenance pole), ale **nerozšiřuje** existující
  tenant/investigation-scoped OSINT schéma přímo (viz Rozhodnutí 1)
- **Supersedes/relates**: žádný existující ADR pro obecný platformní referenční graf
  neexistoval; toto je první

## Kontext

Mise `/orchestrate` požadovala mandatorní Phase 1 (parallel discovery) → Phase 4 (interactive
validation) checkpoint před implementací. Čtyři paralelní read-only Explore agenti zmapovali:

1. `Prismatic.Evidence.{Node,Relation,Graph,Vault,ChainValidator}` — existující OSINT evidence
   graph, těsně vázaný na `tenant_id`/`investigation_id` a SHA3-512 hash-chained cryptographic
   custody (`Vault`). Uzavřená doména typů (`Node` má fixní OSINT-specifickou union typů).
2. KuzuDB (`prismatic_storage_kuzudb`) je v produkci **vypnuté** kvůli GLIBC 2.38 NIF konfliktu
   — nelze na něj stavět jako primary store.
3. Existuje množina anti-pattern souborů (`apps/prismatic_browser/lib/prismatic_browser/sources/
   {justice_cz,rzp,cuzk,info_soud_cz}.ex`) — fake Playwright stuby, jeden fabrikuje data. Tyto
   NEJSOU použity jako vzor pro nic v této práci.
4. NLLB (`mix check.doctrines --pillar nllb`) dnes validuje pouze markdown-file odkazy, čistě
   staticky (bez DB), používané i v rychlé pre-commit `--changed` cestě.

## Rozhodnutí

### 1. Nový namespace `Prismatic.Evidence.Reference.*`, ne rozšíření `Evidence.Node`/`Graph` in-place

Uživatel potvrdil směr "rozšiř `Prismatic.Evidence`" — ale doslovné vložení generických
platformních referencí (dokument→modul, route→command, atd.) do existujícího OSINT schématu by
buď (a) muselo připojit `tenant_id`/`investigation_id` na entity, které do tenant/investigation
modelu koncepčně nepatří (CLAUDE.md samo není "vyšetřování"), nebo (b) by muselo tato pole udělat
nullable a tím oslabit invarianty, na kterých `ChainValidator`/`Vault` staví pro skutečnou OSINT
evidenci. Zvoleno: sourozenecký namespace `Prismatic.Evidence.Reference.*`, sdílející stejný
návrhový jazyk (Ecto schema + changeset, `{:ok, _} | {:error, _}` návratové typy, `provenance`
mapové pole), ale s vlastními tabulkami a bez závislosti na `Vault`/tenant-scoping.

### 2. Postgres jako primary store; KuzuDB mimo rozsah této fáze

Potvrzeno uživatelem. `reference_nodes`/`reference_aliases`/`reference_edges` jsou standardní
Ecto/Postgres tabulky (migrace
`apps/prismatic/priv/repo/migrations/20260722162809_create_reference_topology.exs`). Otázka
"KuzuDB pro dev/test grafové dotazy" zůstává otevřená pro budoucí fázi — Postgres rekurzivní
traversal (aplikační BFS/DFS s visited-set, ne `WITH RECURSIVE` SQL) je pro rozsah "jádro"
dostatečný a je jediné, co bylo implementováno.

### 3. Typová registrace vztahů jako datová struktura, ne jako Ecto.Enum přímo v migraci

`Prismatic.Evidence.Reference.EdgeType` (`lib/prismatic/evidence/reference/edge_type.ex`) je
čistý, DB-nezávislý modul — 16 typů, každý s `inverse`, `cycle_policy`
(`:forbidden | :detect | :allowed`), `transitive?`, `hierarchical?`. Edge řádky se autorují jen
ve forward směru (`Reference.Edge.create/1`); `inverse_edge_type` se odvozuje z registru při
insertu, nikdy se neautoruje ručně — takže nemůže driftovat mimo synchronizaci. Backlinks
(`Resolver.incoming/2`) se odvozují dotazem na `target_id` při čtení, nejsou to duplikované
uložené řádky.

### 4. Cycle-safe, ohraničený traversal — žádný neomezený rekurzivní vstupní bod

`Resolver.traverse/3` (BFS/DFS s `visited` `MapSet`, `max_depth`, výchozí 5) vrací
`{:ok, %{nodes:, edges:, truncated:}}` — `truncated: true` signalizuje, že limit hloubky byl
dosažen dřív, než fronta došla, takže volající pozná částečný vs. úplný výsledek.
`Edge.would_create_cycle?/4` (výchozí `max_depth: 500`) běží **před** insertem pro typy s
`cycle_policy: :forbidden` a při dosažení limitu hloubky selže uzavřeně (hlásí cyklus), ne že by
smyčkoval donekonečna na patologickém existujícím grafu.

### 5. NLLB rozšíření je opt-in (`--with-graph`), ne default — DB závislost nesmí zpomalit pre-commit

`mix check.doctrines --pillar nllb` běží dnes bez `app.start` (čistě statická analýza) a je
použit v rychlé `--changed` pre-commit cestě. Přidání DB-backed grafové validace jako defaultu by
tuto cestu zpomalilo a porušilo M5M (Max 5 Minutes). Řešení: nový `--with-graph` flag (opt-in,
`mix check.doctrines --pillar nllb --with-graph`), který spustí `Prismatic.Repo` a validuje
(a) že `reference_nodes.source_path` (pokud nastaveno) existuje na disku —
`BROKEN_REFERENCE_NODE_PATH`, (b) že `reference_edges.inverse_edge_type` odpovídá registru —
`EDGE_INVERSE_MISMATCH`. Výchozí (`--changed`/CI bez flagu) chování NLLB je beze změny.

## Rozsah (co JE implementováno v tomto průchodu)

- Migrace: `reference_nodes`, `reference_aliases`, `reference_edges`
  (`unique_index(:reference_nodes, [:canonical_id])`,
  `unique_index(:reference_aliases, [:alias, :scope])`,
  `unique_index(:reference_edges, [:source_id, :target_id, :edge_type])`)
- `Prismatic.Evidence.Reference.EdgeType` — registr 16 typů + inverze
- `Prismatic.Evidence.Reference.{Node,Edge,Resolver,Error}` — public context API
- `Prismatic.Evidence.Reference.Schemas.{NodeSchema,AliasSchema,EdgeSchema}` — Ecto schémata
- `mix refs.{validate,resolve,backlinks,outgoing,orphans}` — CLI surface (human + `--json`)
- NLLB `--with-graph` rozšíření (`Mix.Tasks.Check.Doctrines.Nllb.check_reference_graph/0`)
- Testy: `test/prismatic/evidence/reference/{edge_type,node,edge,resolver}_test.exs`

## Explicitně MIMO rozsah (odloženo na budoucí checkpoint)

- LiveView UI pro prohlížení/editaci grafu
- Platformně-široká migrace existujících entit (dokumenty, moduly, routy, agenti, ...) do
  `reference_nodes` — v tomto průchodu nebyl zapsán žádný `mix refs.scan`/populate skript
- Telemetrie/OTEL integrace pro graf operace
- Plný temporální model nad rámec `valid_from`/`valid_to` polí na edge (verzování uzlů, historie
  změn)
- KuzuDB dev/test grafové dotazy
- Zbývajících ~11 z 16 typů vztahů nemá v tomto průchodu žádného skutečného producenta dat —
  registr je kompletní a otestovaný, ale graf je prázdný, dokud nevznikne populate krok

## Důsledky

Budoucí platformně-širká migrace (mimo rozsah) bude muset navrhnout `canonical_id` konvenci per
doménu (dokument, modul, route, ...) a rozhodnout o vlastnictví populate kroku (per-doménový
scanner vs. centralizovaný `mix refs.scan`) — to není touto ADR rozhodnuto, jen zmíněno jako
otevřená otázka pro navazující fázi.
