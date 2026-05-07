---
"name": "dd-investigate"
"description": "Bootstrap a complete pre-LOI Czech M&A due-diligence case (ARES + Sbírka listin + 13-wave OSINT + decision memo + distribution bundle) for a corporate target in minutes instead of hours."
"argument-hint": "\"<target name>\" [ico=...] [thesis=...] [investor=...]"
"allowed-tools": "Task, Bash, Grep, Glob, Read, Edit, Write, WebFetch"
"version": "1.0.0"
"category": "intelligence"
---

## Účel

Tato dovednost slouží k zahájení a kompletnímu provedení pre-LOI due-diligence šetření českého M&A cíle ve formátu, který odpovídá kanonickému běhu z `2026-04-29-REDACTED` (32 markdown dokumentů + viewer.html + 9 PDF + 5 ZIP balíčků + iCal + status dashboard). Použij ji, když:

- investor zvažuje vstup do české s.r.o. / a.s. a potřebuje **go / wait / walk** verdikt do 24–48 hodin,
- chceš formálně doložit walk-away cap evolving přes několik wave podle nově nashromážděné evidence,
- potřebuješ produkční balíček pro radu, právního partnera, technického reviewer-a a PE partnera v jednom běhu,
- chceš mít regenerovatelný evidence-trail (Sbírka listin scrape, financials.json, monthly watch cron) pro budoucí re-engagement.

NEpoužívej ji pro pouhý OSINT lookup (na to je `/dd-run` nebo `/investigate`), pro post-signing integration DD, ani pro fyzické osoby (na to je `/person-investigate`).

---

## Vstupy

`$ARGS` musí obsahovat alespoň jméno cíle. Doporučený tvar:

```
"REDACTED s.r.o." ico=REDACTED thesis="klíčová technologie pro RD Rýmařov" investor="Lukáš REDACTED"
```

| Klíč | Povinný | Příklad | Pozn. |
|------|---------|---------|-------|
| target name | ano | `"REDACTED s.r.o."` | použito v slugu adresáře |
| `ico=` | doporučeno | `REDACTED` | 8místné IČO; pokud chybí, Wave 1 ho dohledá v ARES |
| `thesis=` | doporučeno | `"klíčová technologie pro RD Rýmařov"` | původní investiční hypotéza, je předmětem Wave 6 thesis-test |
| `investor=` | volitelný | `"Lukáš REDACTED (REDACTED)"` | pro DECISION-MEMO addressing |
| `audience=` | volitelný | `board,lawyer,tech,partner` | omezí distribuční ZIPy v Wave 13 |

---

## Wave struktura

13 nezávislých wave s typicky 4 paralelními streamy. Každá wave má **gate** — pokud red flag z předchozí wave invaliduje hypotézu, walk-away cap se reviduje a další wave se může přeplánovat. Streamy v rámci wave běží paralelně přes `Task` agent runs; mezi wave je sekvenční sync (synthesis).

### Wave 1 — OSINT recon (streamy A/B/C/D)
- **A**: Web reconnaissance (homepage, /reference, /case-studies, marketing claims, jazykové mutace, internal consistency check)
- **B**: Český business registry (ARES VR + ARES-Justice + DIČ, jednatelé, podíly, datum vzniku, spis. zn.)
- **C**: Tržní kontext (sektor, regulační wind, comparables, ekosystém)
- **D**: Founder OSINT (jméno, DOB, LinkedIn, GitHub, RocketReach, prior firmy, signály reputace)
- **Gate**: hypothesis "still alive?" — pokud Stream A vrátí 404 na `/reference`, jde rovnou do Wave 6.
- **Output**: `WAVE-1-OSINT.md`

### Wave 2 — Financials (streamy E/F/G/H)
- **E**: Sbírka listin extraction přes Playwright (`evidence/scripts/scrape-sbirka.js`) — stáhni všechny dostupné účetní závěrky, OCR přes Tesseract do `evidence/sbirka-listin/text/`, syntéza do `evidence/financials.json`.
- **F**: IP / source-escrow audit (ÚPV, GitHub repos, ochranné známky)
- **G**: Reference call playbook (mapování zákazníků, partnerů, ex-zaměstnanců) — pouze plán, ne execution
- **H**: Valuační modelování (3 scénáře BASE/BULL/BEAR + comparables + multiple range)
- **Gate**: jsou závěrky podány včas? Pozdní podání = governance flag a snížení walk-away capu.
- **Output**: `WAVE-2-DEEP.md`

### Wave 3 — Ownership / control (streamy I/J/K/L)
- **I**: UBO mapping (kdo je za s.r.o. — fyzické osoby s DOB, retention matrix)
- **J**: Founder triangulation (cross-source profil každého jednatele s ≥35 % podílem)
- **K**: Related-party probe (související entity, spojené firmy, dluhopisy financující investora — viz `STREAM-K.md`)
- **L**: Competitive landscape inverze (kdo jsou konkurenti, mají lokální tým, který by mohl kanibalizovat tezi?)
- **Gate**: existuje nezdůvodněný silent shareholder bez online stopy? Pokud ano → flag pro Wave 6 + povinné setkání.
- **Output**: `WAVE-3-DEEP.md` + `STREAM-K.md`

### Wave 4 — Tech stack assessment (streamy M/N/O/Q)
Generalizace REDACTED CAM/BIM/SaaS analýzy: vyhodnocení **technologického jádra produktu**, jeho IP postavení, dependency lock-inů a ne-zveřejněných partnerství.
- **M**: Deep founder #1 (architekt / CTO / lead engineer)
- **N**: **Smoking-gun search** — googluj cíl + každého claimovaného partnera; cross-check, jestli partner cíl skutečně zveřejňuje. Hundegger-style cross-checks.
- **O**: Klíčové OEM partnerství (revenue concentration risk; identifikuj single point of failure)
- **Q**: První draft LOI / Term Sheet / NDA jako pracovní dokument
- **Gate**: ≥1 smoking gun? Walk-away cap revize dolů.
- **Output**: `WAVE-4-DEEP.md` + `DELIVERABLES.md`

### Wave 5 — Customers / partners (streamy R/S/W/X)
- **R**: Hluboký profile každého minoritního shareholdera (LinkedIn role discrepancy check — claimovaný titul vs. real engagement)
- **S**: Související entity v jurisdikci (pokud cíl má sister-firmu se sdíleným emailem / doménou)
- **W**: ONE-PAGER draft (CZ + EN, A4 print-ready)
- **X**: Reference call scripts (CZ, 5 scriptů: customer / partner / ex-employee × 2 typy / kompetitor)
- **Gate**: claimovaný "C-level" je ve skutečnosti senior dev? Velké downside revision.
- **Output**: `WAVE-5-DEEP.md` + `ONE-PAGER.md` + `REFERENCE-CALLS.md`

### Wave 6 — Thesis-test (streamy Y/Z/AA/AB)
Tato wave existuje výhradně pro **falsifikaci původní hypotézy z `$ARGS[thesis=]`**.
- **Y**: Resolution flagů z předchozích wave (false alarms odstranit, real ones formalizovat)
- **Z**: Druhý pass na nejproblematičtějšího shareholdera (per Wave 3/5 finding)
- **AA**: Formální **risk register** (cílově 25–35 risks; kategorie Red/Orange/Yellow/Green per CZ M&A standard)
- **AB**: Project plan (wave-level dependency graph)
- **Gate**: kolik z původní teze přežilo? Pokud <50 %, walk-away cap finální.
- **Output**: `WAVE-6-DEEP.md` + `RISK-REGISTER.md` + `PROJECT-PLAN.md`

### Wave 7 — Deep-dive (streamy AG/AH/AI/AJ)
Closing analytical layer. Žádné nové OSINT — jen syntéza pro decision support.
- **AG**: Decision memo (5 stran A4, headline → finding → action)
- **AH**: Marp presentation deck (14 slidů 16:9)
- **AI**: Backup targets (pokud walk, kam jít)
- **AJ**: Synthesis konsolidace
- **Output**: `WAVE-7-DEEP.md` + `DECISION-MEMO.md` + `PRESENTATION-DECK.md` + `BACKUP-TARGETS.md` + `SYNTHESIS.md`

### Stream K — Legal / regulatory (běží paralelně k Wave 3+)
Standalone stream: NIS2/CER compliance, GDPR, sektorová regulace (BIM zákon, EPBD, ePrivacy), Hlídač státu (Registr smluv), insolvence, exekuce, soudní spory. **Output**: `STREAM-K.md`.

### Stream Z — Zoning / land / infrastructure (volitelný)
Pokud cíl vlastní fyzický asset (factory, warehouse, datacentrum): cadastre check ČÚZK, zoning plan obce, EIA, brownfield rizika. **Output**: `STREAM-Z.md` (`WAVE-6-STREAM-Z.md` v REDACTED case).

### Wave 8 — Red-team / scenario analysis
- Adversarial review: "co kdyby všechny moje zelené flagy byly cherry-picked?"
- Multi-scenario decision tree (4–6 scénářů × 3 outcomes každý)
- Output: `RED-TEAM.md` + `SCENARIO-ANALYSIS.md`. Verdict z Red Team může být `WAIT N měsíců` — zaznamenej jako gate G1.

### Wave 9 — Financial model + risk register
- DCF / NPV worksheet (ne v Excelu — markdown tabulky s explicitními předpoklady, aby se daly diff-ovat v gitu)
- Risk register finalize do CZ M&A standardu (8 Orange / 18 Yellow / 5 Green / 0 Red typicky)
- Output: `FINANCIAL-MODEL.md` + (update) `RISK-REGISTER.md`

### Wave 10 — Production deliverables
- `RUNBOOK.md` — Day 0 → D90 executable steps, každý actionable < 30 min
- `TIMELINE.md` — day-by-day execution, gate-by-gate
- `ANSWER-MAP.md` — pre-empted Q&A matrix
- `PRE-LOI-SCORING.md` — 30 binary YES/NO otázek; threshold 80% = GO, 60-79% = discount LOI, 40-59% = WAIT, <40% = WALK
- `<TARGET>-MEETING-PREP.md` — pokud Wave 3/5 identifikovaly povinný gate s konkrétní osobou
- `EMAIL-TEMPLATES.md` — 15–20 ready-to-paste emailů (CEO probe, anonymized teaser, reference call invite, NDA cover, …)

### Wave 11 — Persistence + monitoring
- Mix task v `apps/prismatic_dd/lib/mix/tasks/` ve tvaru `mix prismatic_dd.persist_<target_slug>_case` (TACH: regression test povinný)
- Sbírka listin watch — bash script + LaunchAgent plist + cron, monthly re-scrape s diff alert
- Git strategy: 7-commit sequence (case skeleton → wave 1 evidence → … → distribution)
- Output: `WATCH-SETUP.md` + `GIT-STRATEGY.md` + `evidence/scripts/watch-<target>.sh` + `evidence/scripts/com.<owner>.<target>-watch.plist`

### Wave 12 — Viewer + static export
- `viewer.html` (~641 KB) — univerzální markdown viewer s `?doc=<file>.md`, file:// safe (inline-bundled `data.js`)
- `data.js` (~600 KB) — bundle všech .md generovaný `build-data.py` (Python 3, žádné dependencies, 4-check validation suite)
- `index.html` — landing hub s kartami pro všechny dokumenty
- `STATIC-CASE.html` — self-contained offline distribution

### Wave 13 — Distribution + closure
- 5 PDF přes `pandoc + xelatex` (DecisionMemo, OnePager, RiskRegister, Deck, plus per-target relevant)
- 1 PPTX přes `marp-cli`
- 1 iCal `.ics` — Day 0 → D90 actions ve formátu Google/Apple Calendar
- 5 ZIP balíčků `exports/distribution/`, jeden per audience: `<Investor>-Internal`, `<Partner>-Partner`, `Board-Investicni-Komise`, `Lawyer-<Firm>`, `Tech-Reviewer`
- `STATUS-DASHBOARD.html` — interaktivní progress board (volitelný; `index.html` ho může zastoupit)
- `MANIFEST.md` — kanonický audit-trail (file inventory, wave timeline, walk-away evolution, ROI, checksums)

---

## Standardní balík dokumentů

| Soubor | Účel (CZ, jeden řádek) |
|--------|-----------------------|
| `DD-PLAN.md` | Pipeline + 12-wave struktura + investiční hypotéza |
| `WAVE-1-OSINT.md` | Streams A/B/C/D — initial OSINT recon |
| `WAVE-2-DEEP.md` | Streams E/F/G/H — financials baseline + IP audit |
| `WAVE-3-DEEP.md` | Streams I/J/K/L — UBO + competitive inverze |
| `WAVE-4-DEEP.md` | Streams M/N/O/Q — smoking-gun cross-checks |
| `WAVE-5-DEEP.md` | Streams R/S/W/X — bombshell discoveries + 1-pager + call scripts |
| `WAVE-6-DEEP.md` | Streams Y/Z/AA/AB — resolution + formal risk register |
| `WAVE-7-DEEP.md` | Streams AG/AH/AI/AJ — closing analytical layer |
| `STREAM-K.md` | Legal / regulatory standalone stream |
| `STREAM-Z.md` | Zoning / land / infrastructure (volitelný) |
| `SYNTHESIS.md` | Konsolidovaná teze + walk-away cap evolution |
| `DECISION-MEMO.md` | 5-strán A4 primary decision aid pro investora + lawyer |
| `RUNBOOK.md` | Day 0 → D90 executable steps |
| `TIMELINE.md` | Day-by-day execution timeline |
| `ANSWER-MAP.md` | Pre-empted Q&A matrix pro 80+ pravděpodobných otázek |
| `RED-TEAM.md` | Adversarial review s explicit verdict (PROCEED/WAIT/WALK) |
| `SCENARIO-ANALYSIS.md` | Multi-scenario decision tree (4–6 scénářů × outcomes) |
| `FINANCIAL-MODEL.md` | DCF/NPV worksheet (markdown tabulky, diff-friendly) |
| `RISK-REGISTER.md` | Formální 25–35 risks per CZ M&A standard (Red/Orange/Yellow/Green) |
| `PROJECT-PLAN.md` | Wave-level dependency graph |
| `PRE-LOI-SCORING.md` | 30 binary YES/NO otázek empirical rubric |
| `<TARGET>-MEETING-PREP.md` | Critical pre-LOI gate G1 prep (per minoritní shareholder) |
| `EMAIL-TEMPLATES.md` | 15–20 ready-to-paste emailů (CZ) |
| `DELIVERABLES.md` | LOI cover letter (CZ+EN) + Term Sheet + Disclosure schedule + NDA |
| `ONE-PAGER.md` | Executive 1-pager CZ + EN (A4 print-ready) |
| `REFERENCE-CALLS.md` | 5 production-ready CZ reference call scriptů + memo template |
| `PRESENTATION-DECK.md` | Marp source pro 14-slide deck (16:9) |
| `BACKUP-TARGETS.md` | If-walk-away alternativy + greenfield path |
| `WATCH-SETUP.md` | Monthly cron + LaunchAgent re-scrape Sbírky listin |
| `GIT-STRATEGY.md` | 7-commit sequence playbook |
| `NEXT-ACTIONS.md` | Outstanding items playbook (pending decisions/calls/probes) |
| `README.md` | Onboarding + decision tree + reading order |
| `MANIFEST.md` | Kanonický audit-trail (Wave 13 closure) |

Plus rendering tooling: `index.html`, `viewer.html`, `data.js`, `build-data.py`, per-doc `.html` redirects.

---

## Doctriny vynucené

- **CZE** (Czech-Language Excellence): nadpisy, manažerská shrnutí a komunikační texty (emaily, deck slidy, runbook kroky) jsou česky; identifikátory v kódu, mix tasky, file paths, JSON klíče, conventional commit prefixy zůstávají anglicky. Bilingvní governance: CZ headline + EN technical body.
- **NMND** (No Mercy, No Doubts): žádné placeholdery, žádné `TODO`/`FIXME` v `apps/prismatic_dd/lib/`. Pokud chybí evidence pro tvrzení, raději vynech celou sekci než tam nech `[hypothetically]`.
- **NWB** (No Way Back): case se rozšiřuje, nepřepisuje. Walk-away cap evolving je dokumentován chronologicky (50 → 32 → 30 → 20 → 17 M Kč v REDACTED case), ne přepsán.
- **NCLB** (No Claim Left Behind): každé tvrzení je trasovatelné na zdroj — URL ARES detail, soudní spis. zn., dataroom dokument ID, agent stream reference (`per Stream M`). Kontrola přes `mix nclb.validate` před distribuční Wave.
- **TACH** (Total Assurance Comprehensive Hardened): Mix task pro persistenci dat (`mix prismatic_dd.persist_<slug>_case`) musí mít odpovídající `_test.exs` s ≥1 regresním testem (closed-loop: case ID v DB → expected JSON output).
- **GDPR**: subjekt je právnická osoba; údaje o fyzických osobách (jednatelé, ex-zaměstnanci) **jen z veřejného rejstříku** (ARES VR, OR). PII (emails, telefony) v PDF distribučních balíčcích buď redact, nebo cleanly separuj do `Lukas-Internal.zip` (NOT do `Board-Investicni-Komise.zip` ani `Lawyer-<Firm>.zip`). Žádné scraping LinkedIn-only údajů (DOB) bez explicit business justification.

---

## Tooling stack

| Vrstva | Nástroj | Použití |
|--------|---------|---------|
| OSINT scrape | **Playwright** (Node.js) | `evidence/scripts/scrape-sbirka.js` — Sbírka listin (or.justice.cz) reproducible monthly download |
| OCR | **Tesseract** (`tesseract <pdf> <out> -l ces`) | Účetní závěrky → strukturovaný text → `financials.json` |
| Markdown rendering | **viewer.html** + `build-data.py` | Univerzální markdown viewer, file:// safe (no CORS) |
| PDF generování | **pandoc + xelatex** | DecisionMemo / OnePager / RiskRegister A4 print-ready |
| Slide deck | **marp-cli** | `PRESENTATION-DECK.md` → PDF + PPTX (14 slidů 16:9) |
| Calendar | inline `.ics` template | Day 0 → D90 actions, importovatelný do Apple/Google Calendar |
| Distribution | `zip -r` | 5 audience-specific bundles |
| Persistence | **Elixir Mix task** | `apps/prismatic_dd/lib/mix/tasks/persist_<slug>_case.ex` — DB write of risk register + financials.json + decision verdict |
| Watch automation | bash + macOS **LaunchAgent** plist | Monthly re-scrape with diff alert (email/Pushover) |
| Bundle validation | `build-data.py` 4-check suite | Markdown count match / line count delta / size sanity / encoding |

Šablony pro Playwright scrape, watch-sbirka.sh, persist mix task a build-data.py jsou v reference implementaci v `evidence/scripts/` resp. v root case directory.

---

## Output skeleton

Při vyvolání skill vytvoř následující strom v `.claude/dd-cases/YYYY-MM-DD-<target-slug>/`:

```
.claude/dd-cases/YYYY-MM-DD-<target-slug>/
├── README.md                       # Onboarding + decision tree
├── DD-PLAN.md                      # Pipeline + hypothesis
├── WAVE-1-OSINT.md
├── WAVE-2-DEEP.md
├── WAVE-3-DEEP.md
├── WAVE-4-DEEP.md
├── WAVE-5-DEEP.md
├── WAVE-6-DEEP.md
├── WAVE-7-DEEP.md
├── STREAM-K.md
├── STREAM-Z.md                     # volitelný (jen pokud cíl má fyzický asset)
├── SYNTHESIS.md
├── DECISION-MEMO.md
├── RUNBOOK.md
├── TIMELINE.md
├── ANSWER-MAP.md
├── RED-TEAM.md
├── SCENARIO-ANALYSIS.md
├── FINANCIAL-MODEL.md
├── RISK-REGISTER.md
├── PROJECT-PLAN.md
├── PRE-LOI-SCORING.md
├── <TARGET>-MEETING-PREP.md        # napr. HLUSI-MEETING-PREP.md
├── EMAIL-TEMPLATES.md
├── DELIVERABLES.md
├── ONE-PAGER.md
├── REFERENCE-CALLS.md
├── PRESENTATION-DECK.md
├── BACKUP-TARGETS.md
├── WATCH-SETUP.md
├── GIT-STRATEGY.md
├── NEXT-ACTIONS.md
├── MANIFEST.md
├── index.html                      # landing hub
├── viewer.html                     # universal markdown viewer (file:// safe)
├── data.js                         # bundle generated by build-data.py
├── build-data.py                   # bundle generator
├── *.html                          # per-doc redirects (~32 thin redirect files)
├── evidence/
│   ├── financials.json
│   ├── sbirka-listin/
│   │   ├── zaverka_YYYY.pdf
│   │   └── text/YYYY_rozvaha.txt
│   └── scripts/
│       ├── scrape-sbirka.js
│       ├── watch-sbirka.sh
│       └── com.<owner>.<slug>-watch.plist
└── exports/
    ├── YYYY-MM-DD_<Slug>_DD_DecisionMemo_v1.pdf
    ├── YYYY-MM-DD_<Slug>_DD_OnePager_v1.pdf
    ├── YYYY-MM-DD_<Slug>_DD_RiskRegister_v1.pdf
    ├── YYYY-MM-DD_<Slug>_DD_Deck_v1.pdf
    ├── YYYY-MM-DD_<Slug>_DD_Deck_v1.pptx
    ├── YYYY-MM-DD_<Slug>_DD_Calendar.ics
    ├── STATIC-CASE.html
    ├── STATUS-DASHBOARD.html       # volitelný
    └── distribution/
        ├── YYYY-MM-DD_<Slug>_DD_<Investor>-Internal.zip
        ├── YYYY-MM-DD_<Slug>_DD_<Partner>-Partner.zip
        ├── YYYY-MM-DD_<Slug>_DD_Board-Investicni-Komise.zip
        ├── YYYY-MM-DD_<Slug>_DD_Lawyer-<Firm>.zip
        └── YYYY-MM-DD_<Slug>_DD_Tech-Reviewer.zip
```

Slug konvence: `<target-slug>` = `kebab-case` z target name bez `s.r.o.`/`a.s.` suffixu (např. `REDACTED`, ne `REDACTED-sro`). Date prefix `YYYY-MM-DD` podle dne zahájení wave 1.

---

## Decision gates

Každý gate má CZ název, entry criteria (co musí být splněno před vstupem) a exit criteria (co prokazatelně padlo nebo prošlo).

| Gate | Český název | Entry | Exit (PASS) | Exit (FAIL) |
|------|-------------|-------|-------------|-------------|
| **G0** | Sanity ARES | target name | IČO platné, 8 znaků, ne v insolvenci, ne nespolehlivý plátce DPH | WALK okamžitě (10 min sunk cost) |
| **G1** | Pre-LOI scoring | Wave 1–7 hotové, `PRE-LOI-SCORING.md` vyplněn | Score ≥18/30 (60%) | <12/30 = WALK; 12–17 = WAIT 6–12 měsíců |
| **G2** | Reference calls | 5 calls per `REFERENCE-CALLS.md` provedeno | ≥3 z 5 confirm produkt používán; 0 strong negatives | ≥1 strong negative (e.g. "vyhodili nás", "ghost") = re-evaluate |
| **G3** | CEO probe | 3-question email odpověď do 7 dní | Odpovědi konzistentní s Sbírka listin + reference; transparentní k red flagům | Vyhýbavé / kontradiktorní = downgrade scénář |
| **G4** | LOI signature | G0–G3 PASS, walk-away cap finalized, lawyer review | Term sheet podepsán s 4–6 podmiňujícími covenants (COC waiver, source escrow, …) | Šel na podpis bez covenants = STOP |
| **G5** | SPA / closing | Formal DD (~435 k Kč) provedena, all CP splněny | SPA podepsána | Jakákoli undisclosed liability ≥10% EV = walk |

Důležité: gate G1 má **hard walk-away triggers**, které overridují aggregate score (např. odmítnutí osobního setkání s minoritním shareholderem ≥35 %, odmítnutí WB COC waiver, undisclosed insolvency historie). Hard trigger = WALK regardless of score.

---

## Walk-away cap evolution

Walk-away cap **se mění během wave** podle nashromážděné evidence. Není to weakness — je to feature. Initial estimate je deliberately optimistic; každá wave ho buď potvrdí, nebo srazí dolů. Reference: REDACTED evolution **50 → 32 → 30 → 20 → 17 M Kč** přes 6 hypothesis revisions.

Pravidla:
1. **Initial cap** se stanoví v Wave 0 (DD-PLAN) na základě thesis, multiple range a comparables.
2. **Smoking gun** (cross-check vyvracející claimovaný partnership / CAM export / customer) = mandatorní revize dolů, typicky 20–40%.
3. **Bombshell** (silent shareholder bez stopy, claimovaný titul je fake, related-party leverage) = mandatorní revize dolů, typicky 30–50%.
4. **Each revision musí být dokumentovaná** v `SYNTHESIS.md` s rationale + source — není povolen "i just feel it" downgrade.
5. **Final cap** se zamrazí v Wave 6 / 9; další wave ho už neupraví (NWB doctrine).
6. **Earnout / contingent uplift** je povolený mechanismus (např. +20% one-time pokud management prokáže growth), ale nikdy ne base cap reversal.

---

## Anti-patterns

NIKDY:

1. **Žádné parallel waves na stejných datech.** Wave N+1 musí mít synthesis z Wave N jako vstup. Paralelizmus je *uvnitř* wave (streamy A/B/C/D), ne mezi nimi.
2. **Žádné přeskakování Sbírka listin.** I když ARES vrací "active, no debt", účetní závěrky jsou jediný hard evidence o cashflow. Pokud cíl je MIKRO jednotka a EBITDA není veřejné, alespoň získej rozvahu (cizí zdroje, vlastní kapitál) — to detekuje distress signaling.
3. **Žádný LOI před reference calls.** ≥3 reference calls per Wave 5 / G2 jsou non-negotiable. CEO může lhát; 5 nezávislých customer/partnerů ne.
4. **Žádné spojení teze a evidence ve stejné větě.** "REDACTED je klíčový pro RD Rýmařov, protože bla bla" — bla bla musí být **traceable claim**, ne re-statement teze.
5. **Žádné distribuční ZIPy bez per-audience filtru.** Lawyer-Havel.zip nesmí obsahovat WAVE-3-J profilování fyzických osob; Board.zip nesmí obsahovat scrape scripts.
6. **Žádné amend MANIFEST.md.** Po Wave 13 closure se nepřepisuje, jen se přidává `MANIFEST-v2.md` pokud se case re-engaguje.
7. **Žádný hard-coded walk-away cap v `DD-PLAN.md`.** Cap evolves; uložen je pouze v `SYNTHESIS.md` s timeline.
8. **Žádný `--no-verify` na commit.** 7-commit sequence projde 8 blocking pillars (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) — pokud failuje, oprav root cause, ne bypass.
9. **Žádné PII fyzických osob** (DOB, telefony, emaily získané z LinkedIn paid lookup) v PDF distribučních balíčcích — pouze v `<Investor>-Internal.zip` s explicit recipient.
10. **Žádný "wave 14"** po `MANIFEST.md`. Skill orchestruje 13 wave; po Wave 13 je *user execution mode*, ne víc orchestrace.

---

## Reference implementation

Kanonický příklad běhu této skill je v:

```
/Users/korczis/dev/prismatic-platform/.claude/dd-cases/2026-04-29-REDACTED/
```

94 souborů / 26 MB / 32 markdown / 35 HTML / 9 PDF / 5 ZIP / 1 PPTX / 1 iCal. Walk-away cap evolution: 50 → 32 → 30 → 20 → **17 M Kč**. ROI vůči externímu Big4 + boutique tech + lawyer ekvivalentu: **~28× cost reduction**, prevented overpay ~13 M Kč.

Klíčové soubory pro studium před vlastním invocation:
- `DD-PLAN.md` — pipeline definition + hypothesis framing
- `MANIFEST.md` — final audit trail + ROI metrics + decision tree
- `RUNBOOK.md` — Day 0 → D90 actionable steps template
- `PRE-LOI-SCORING.md` — 30-question empirical rubric template
- `evidence/scripts/scrape-sbirka.js` — Playwright Sbírka listin scraper (reusable as-is)
- `evidence/scripts/watch-sbirka.sh` + `*.plist` — monthly automation template
- `build-data.py` — 4-check validation suite for markdown bundle

Budoucí cases následují stejnou konvenci adresáře `YYYY-MM-DD-<target-slug>/` v `.claude/dd-cases/`. Tento adresář není v `.gitignore` — celý case je commitnutý jako permanent record (NWB doctrine).

---

*dd-investigate skill v1.0.0 · Prismatic Platform · CZE+NMND+NWB+NCLB+TACH+GDPR doctrine*
