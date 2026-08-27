# Claude Code tooling — jak je to postavené

Tento dokument je pro údržbáře. Popisuje, co v repozitáři tvoří řídicí rovinu pro Claude Code, proč
je rozdělená právě takhle, a jak do ní přidat další věc, aniž by znovu narostla.

Migrace, která k tomuhle stavu vedla, je zdokumentovaná v
[`.claude/MIGRATION_MAP.md`](../../.claude/MIGRATION_MAP.md).

## Princip

Čtyři vrstvy, každá s jiným časem načtení:

| Vrstva | Kde | Kdy se načte | K čemu |
|---|---|---|---|
| Provozní kontrakt | `CLAUDE.md` | vždy, každá session | to, co platí skoro pro každý úkol |
| Pravidla | `.claude/rules/*.md` | když Claude otevře odpovídající cestu | požadavky vázané na část repa |
| Skills | `.claude/skills/*/SKILL.md` | když je postup relevantní nebo ho vyvoláš `/jméno` | opakovatelné postupy a doménové workflow |
| Specialisté | `.claude/agents/*.md` | když se deleguje práce | oddělený kontext, jiné nástroje, jiný model |

Vždy načtený kontext je vzácný. Co může být načteno líně, načtené líně být má — proto je `CLAUDE.md`
rozcestník, ne encyklopedie.

## `CLAUDE.md`

Rozpočet je **200 řádků** a vynucuje ho `scripts/claude-tooling-lint.sh`.

Patří sem: identita projektu, topologie, příkazy které skutečně fungují, jazyková konvence, worktree
politika, co reálně blokuje commit, pravidlo pro delegaci a paralelismus, důkazní politika,
rozcestník.

Nepatří sem: registry, katalogy agentů, výčty příkazů, statistiky, marketingová próza, procedurální
checklisty (ty patří do skillu) a nic, co si Claude zjistí z repozitáře sám.

**Nikdy tam nepiš počty.** Počet aplikací, agentů, souborů ani skóre zdraví — zastarají během dnů a
`mix prismatic.stats.validate` na nich pak spadne. Odkaž na příkaz, který je spočítá.

## `.claude/rules/`

Krátká, vynutitelná pravidla vázaná na cesty. Scope se deklaruje v YAML frontmatteru klíčem `paths:`
se seznamem globů. Pravidlo bez `paths:` se načítá při startu — tedy je to vždy načtený kontext a
patří spíš do `CLAUDE.md`.

Dnes jich je šest: `elixir-otp`, `phoenix-liveview`, `testing`, `storage-data`, `osint-evidence`,
`ci-hooks`.

Pravidlo popisuje, co má člověk nebo model dodržet. Je-li požadavek deterministický a nesmí být nikdy
porušen, nepatří do prózy — patří do `mix check.doctrines`, do git hooku nebo do testu.

## `.claude/skills/`

Skills jsou zároveň postupy, které si model vybere sám, i slash příkazy (`/jméno`). Rozhodující je
`description` — podle něj se routuje. Popis musí říct **kdy** skill načíst, a musí být odlišitelný od
ostatních; dva skilly se stejným popisem znamenají, že výběr mezi nimi je hod mincí.

Frontmatter drž minimální. Nepřipínej model, pokud pro to nemáš důvod — připnutý datovaný model
zastará a skill pak jede na starším modelu, než jaký má session k dispozici.

Skilly s nevratným vnějším efektem (produkční deploy, release, publikace, destruktivní údržba) dostanou
`disable-model-invocation: true`, aby je vyvolal jen člověk. Běžné analytické a implementační skilly
tohle nedostávají.

Dlouhý referenční materiál patří do vedlejších souborů v adresáři skillu, ne do `SKILL.md` — tělo má
zůstat kompaktní.

**Nestavěj obal kolem vestavěného příkazu.** `/code-review`, `/security-review`, `/verify`, `/debug`,
`/context`, `/batch`, `/tasks` už existují. Linter kolizi se jménem vestavěného příkazu hlásí jako chybu.

## `.claude/agents/`

Specialisté existují proto, aby měli **oddělený kontext, jiné nástroje nebo jiný model** — ne proto,
aby doména měla svého pojmenovaného zástupce. Doménová znalost bez těchto tří důvodů patří do skillu
nebo do pravidla.

Strop je **25 agentů** a vynucuje ho linter. Dnes jich je 14:

| Agent | Model | Nástroje | Izolace |
|---|---|---|---|
| `elixir-otp-engineer` | inherit | R/W + Bash | — |
| `liveview-ui-engineer` | sonnet | R/W + Bash | — |
| `ecto-storage-engineer` | sonnet | R/W + Bash | — |
| `elixir-test-engineer` | sonnet | R/W + Bash | — |
| `perf-engineer` | inherit | R/W + Bash | — |
| `osint-investigator` | inherit | R/W + Bash + WebFetch | — |
| `release-engineer` | sonnet | R/W + Bash | — |
| `dd-analyst` | opus | R/W + Bash + WebFetch | — |
| `docs-maintainer` | haiku | R/W + Bash | — |
| `code-reviewer` | opus | Read/Grep/Glob | — |
| `security-auditor` | opus | Read/Grep/Glob | — |
| `doctrine-auditor` | opus | Read/Grep/Glob/Bash | — |
| `elixir-architect` | opus | Read/Grep/Glob | — |
| `repo-explorer` | haiku | Read/Grep/Glob/Bash | — |

Nejmenší dostatečná oprávnění. Read-only reviewer nedostane `Edit` ani `Write` — reviewer, který umí
zapisovat, není reviewer. Pozor: **`Bash` je zápis.** Agent s `Bash` není read-only, ať si to o sobě
píše cokoli; `sh -c` umí smazat soubor bez `Edit`. `scripts/claude-tooling-lint.sh` to kontroluje —
agent, jehož `description` obsahuje „read-only", nesmí mít `Write`, `Edit` ani `Bash`.

### Frontmatter specialisty

Ověřeno proti Claude Code 2.1.233. Platná pole:

| Pole | K čemu |
|---|---|
| `name` | musí odpovídat názvu souboru bez přípony |
| `description` | podle něj se routuje — musí říct, kdy agenta použít |
| `tools` | výčet nástrojů; nejmenší dostatečná sada |
| `disallowedTools` | explicitní zákaz |
| `model` | alias (`opus`/`sonnet`/`haiku`/`fable`/`inherit`), nikdy datované ID |
| `effort` | `low`/`medium`/`high`/`xhigh`/`max`; nastav jen když se liší od výchozího chování session |
| `isolation` | **nepoužíváme.** Izolaci předává volající při spuštění agenta (`isolation: "worktree"` u `Agent`), takže ji řídí ten, kdo ví, jestli poběží víc agentů naráz. Statické pole ve frontmatteru bychom neuměli ověřit, a nedoložený slib je horší než žádný. |
| `memory` | `user`/`project`/`local` — trvalá paměť specialisty |
| `skills` | předem načtené skilly |
| `permissionMode`, `maxTurns`, `mcpServers`, `hooks`, `background`, `color` | ostatní |

Linter neznámý klíč odmítne, takže překlep selže nahlas místo aby se tiše ignoroval.

## Model routing

Rozhoduje charakter úkolu, ne prestiž:

- **opus** — adversariální review, bezpečnostní audit, architektura, těžká syntéza, ověřování bran
- **sonnet** — běžná implementace, refactoring, testy, UI
- **haiku** — mechanické skenování, inventura, vyhledávání, dokumentace
- **inherit** — když specializace vlastní volbu modelu neospravedlňuje; agent jede na modelu session

Efort (`low`/`medium`/`high`/`xhigh`/`max`) se nastavuje jen tam, kde se liší od výchozího chování
session. Nikdy nepřipínej datované ID modelu — používej alias, aby konfigurace šla s upgrady.

## Jak se rozhoduje o paralelismu

Popsáno v `CLAUDE.md` (sekce Delegace) a rozvedeno ve skillu `/orchestrate`. Podstata: **paralelismus
je optimalizace, ne rituál.** Neexistuje minimální počet agentů. Nezávislé agenty spouštěj jedním
tahem ve stejné zprávě; drž práci sériovou, když ji serializují závislosti, překryv souborů nebo
sdílený zámek. Když dlouhý sériový krok drží zdroj, pusť vedle bezkonfliktní read-only práci — ale
nikdy druhý proces soupeřící o týž zámek.

Předchozí generace tooling vynucovala opak: 44 skillů neslo identický blok, který označil příkaz za
selhaný, když nespustil aspoň 3–6 agentů. To zdražovalo i `/doc` a `/health`.

## Jak přidat věc

**Skill** — `.claude/skills/<jméno>/SKILL.md`, frontmatter `name` (shodné s adresářem) a
`description` říkající kdy ho použít. Ověř, že popis nekoliduje s existujícím skillem a jméno
s vestavěným příkazem.

**Specialistu** — jen když má oddělený kontext, nástroje nebo model. Napiš `description` tak, aby
podle něj šlo routovat: „Reviews OTP supervision trees, process ownership and restart semantics" je
použitelné, „An elite agent for high-quality missions" ne. Dej mu nejmenší dostatečné nástroje.

**Pravidlo** — `.claude/rules/<jméno>.md` s `paths:`. Krátké a konkrétní. Deterministický invariant
patří do hooku nebo CI, ne do pravidla.

## Validace

```bash
scripts/claude-tooling-lint.sh              # celá řídicí rovina
scripts/claude-tooling-lint.sh --only skills
scripts/claude-tooling-lint.sh --list
```

Kontroluje rozpočet `CLAUDE.md`, odkazy mimo repozitář, frontmatter skillů a agentů, duplicitní jména
i duplicitní popisy, strop agentů, symlinkované agenty, datované model piny, neplatná jména nástrojů,
legacy `Task`, dangling odkazy, kolize s vestavěnými příkazy, branding a hygienu settings.

## Co se vědomě nepoužívá

- **`.claude/commands/*.json`** — Claude Code načítá jen `.md`. JSON definice byly neviditelné jak pro
  Claude Code, tak pro vlastní registry modul platformy, který filtruje na `.md`.
- **Symlinky v `.claude/agents/`** — zrcadlení cizího katalogu do routing surface. Linter je hlásí.
- **Statické mega-registry v horké cestě** — objevování je nativní (`/skills`, `/agents`). Registr má
  smysl jen strojově generovaný a mimo rozhodovací povrch Claude.
- **Hooky v `.claude/hooks/`** — sedm skriptů tam bylo, ale žádný settings soubor neměl klíč `hooks`,
  takže je nikdy nic nevolalo. Git hooky v `.githooks/` jsou jiná věc a fungují.
