# ADR-033: Product Positioning & Competitive Landscape

> 🇨🇿 **Shrnutí**: Toto ADR fixuje produktovou pozici platformy Prismatic na základě dvou
> web-ověřených auditů (positioning session 2026-07-20, product refoundation session 2026-07-21)
> a doplňuje jobs-to-be-done analýzu rozšířeného konkurenčního pole (16 alternativ včetně
> nesoftwarových). Interní architektonická osa se jmenuje **Case Intelligence**; externí jazyk
> zůstává v sankcionovaném slovníku doktríny („Decision Infrastructure under Uncertainty |
> Due Diligence | Risk Intelligence"). Klíčový moat NENÍ LLM, grafy, prompty ani dashboardy —
> je jím **continuous investigation memory + transformation lineage + decision provenance**
> v perzistentním Case objektu. Externí claim „full provenance" je pod NCLB embargem, dokud
> neprojde W5 custody-walk akceptační test (ADR-028).

- **Status**: Proposed
- **Date**: 2026-07-21
- **Phase**: Phase 07A (ARCHER SUPREME, agent 5/6 — positioning & competitive landscape)
- **Evidence**:
  - `.claude/session-context/2026-07-20-archer-supreme-case-intelligence-positioning-session.md`
    (7-agentní audit; web-verifikace Aleph/OCCRP, Maltego, North Data, OpenCorporates, Palantir,
    ChatGPT Enterprise, 2026-07)
  - `.claude/session-context/2026-07-21-archer-supreme-product-refoundation-session.md`
    (12-agentní syntéza; invarianty 2032, kanonický objektový model, byznys model)
  - `docs/strategy/PRISMATIC_POSITIONING_AUDIT.md` (v1.1, evidence-based inventura)
  - `docs/strategy/DD_COMPETITOR_MATRIX.md` (2026-05-23)
  - `docs/doctrine/OPERATIONAL_DISCIPLINE.md` (anti-mythology posture, sankcionovaný slovník)
  - Web-verifikace 2026-07-21 (tento dokument): Linkurious, Hebbia, NotebookLM, Harvey — zdroje
    citovány přímo v tabulce §3.
- **Depends on**: ADR-028 (Provenance Spine — bez W5 custody-walk testu platí NCLB embargo §5)
- **Relates to**: Phase 07 charter
  (`.claude/session-context/2026-07-20-phase-07-case-centric-consolidation-charter.md`)

---

## 1. Target product / Cílový produkt

### Jedna věta

> **Prismatic je systém, který otázku (Question) ukotví do persistentního případu (Case), nechá
> transformace (Transformations) proměnit vnější svět v ověřitelné artefakty (Artifacts) navázané
> na rozpoznané entity (Entities), a z tohoto auditovatelného řetězu destiluje obhajitelné
> rozhodnutí (Decision).**

(Kanonická formulace z refoundation session 2026-07-21 — produktový jazyk, bez implementačních
detailů.)

### Jeden odstavec

Prismatic prodává **schopnost obhájit rozhodnutí**, ne přístup k datům. Zákazník položí otázku
s reálnou sázkou („Můžeme koupit tuto firmu?", „Je tento dodavatel bezpečný pro kritickou
infrastrukturu?"), platforma ji ukotví do živého případu, který přežívá session, analytika
i nástroj. Případ postupně akumuluje evidenci z českých a EU registrů, OSINT zdrojů a AI
transformací — každé tvrzení nese svůj původ, každý AI výstup čeká na lidské schválení, každá
zavržená hypotéza zůstává zaznamenaná. Výsledkem není report na jedno použití, ale rostoucí
institucionální paměť: druhý případ na tutéž entitu je levnější a rychlejší než první, a finální
rozhodnutí je podepsané a dohledatelné až k surovým datům. AI dělá práci; člověk nese podpis.

### Jedna strana (pozicování v pěti bodech)

1. **Kategorie (externí, sankcionovaný slovník)**: *Decision Infrastructure under Uncertainty |
   Due Diligence | Risk Intelligence* (živé v `sites/promo/config.toml`; potvrzeno doktrinálním
   auditem 2026-07-20). Interní název architektonické osy: **Case Intelligence**. Externí nálepka
   „Cognitive OS" / „Operating System" je **zakázána** anti-mythology doktrínou
   (`OPERATIONAL_DISCIPLINE.md`, addendum 2026-05-21) i red-team verdiktem refoundation session —
   viz §5.
2. **Primární wedge**: Czech Corporate Due Diligence — 34+ nativních integrací českých registrů
   (ARES, Justice.cz, ČÚZK, ISIR, …), bez přímého konkurenta
   (`PRISMATIC_POSITIONING_AUDIT.md` §1, §6). Nezužujeme wedge, rozšiřujeme, co se v něm prodává:
   ne „rychlejší lookup", ale **obhajitelný rozhodovací řetěz**.
3. **Zúžený obhajitelný claim** (positioning session 2026-07-20, web-ověřeno): *Žádný konkurent
   za SME cenu nekombinuje resolved entity graph + Czech/EU registry-native data + AI
   transformace, jejichž výstupy nesou úplný auditovatelný provenance řetěz uvnitř jednoho
   perzistentního case objektu.* Podmínkou externí komunikace tohoto claimu je dostavěný
   provenance spine (ADR-028 W5) — do té doby platí embargo §5.
4. **Pět invariantů 2032** (refoundation session, vizionář 2032): (1) Case je primární objekt,
   vše ostatní projekce; (2) provenance je vlastnost každého tvrzení, ne feature; (3) AI dělá
   práci, člověk nese podpis; (4) Case je živý, ne snapshot; (5) paměť roste používáním a přežívá
   session/analytika/nástroj.
5. **Co Prismatic NENÍ** (anti-positioning, `OPERATIONAL_DISCIPLINE.md` + positioning audit):
   ne BI nástroj, ne workflow automatizace, ne generický AI wrapper, ne „autonomní systém bez
   lidského dohledu", ne náhrada konzultantů („accelerates consultant velocity", nikoli
   „replaces consultants").

---

## 2. Customer question / Kdo platí a proč

> 🇨🇿 Per-segment odpověď na čtyři otázky: kdo platí, proč, co nahrazuje, jaký rozpočet mizí.
> Tiery a ceny převzaty z byznys agenta refoundation session (2026-07-21) — **všechny částky
> jsou ODHADY**, nevalidované trhem (Messaging Boundaries: claim „pricing validated" je zakázán,
> dokud neexistuje první platící zákazník).

### Segmenty (v pořadí GTM sekvence z refoundation session)

| Segment | Kdo platí | Proč platí | Co nahrazuje | Jaký rozpočet mizí |
|---|---|---|---|---|
| **1. M&A / advisory (PE, poradenské firmy)** | M&A Director / Principal, budget authority 50–200k USD/rok (positioning audit §4) | DD je 15–20 % timeline dealu; 40 h manuální práce → 2 h + audit trail; renegociační páka z nálezů | Manuální ARES/Justice.cz lookupy + Google + oddělené OSINT nástroje + část junior analyst hodin | Per-deal DD rozpočet (PE budgetuje 2–5 % deal size na DD); externí DD reporty od datových brokerů |
| **2. Advokátní kanceláře (transakční + sporná agenda)** | Partner / knowledge officer; vstup **až s podepsanými manifesty** (GTM podmínka byznys agenta — bez court-defensible custody se právníkům neprodává) | Evidence chain obhajitelný před soudem; rešerše protistran; opakované případy na tytéž entity | Rešeršní hodiny koncipientů; ad-hoc OSINT butiky; part of Harvey/obdobných nástrojů pro fakta mimo dokumenty | Billable rešeršní hodiny (klient je přestává akceptovat); rozpočet na externí investigátory |
| **3. Compliance SME (banky, fintech, non-bank lenders)** | Head of Compliance / AML Officer, budget authority 100–500k USD/rok (positioning audit §4) | KYC/AML/onboarding screening s dokumentovaným „proč jsme rozhodli"; AMLR 2027 regulatorní vítr | Spreadsheety + regulatorní konzultanti + point-in-time screening nástroje (LexisNexis styl) | Compliance-consulting retainery; část licencí screening nástrojů; FTE hodiny na manuální assessment |
| **4. Kritická infrastruktura (NIS2/CER povinné subjekty)** | CISO / compliance owner povinného subjektu; regulatorně vynucený rozpočet | Supplier vetting + employee screening podle zák. 266/2025; kontinuální monitoring, ne jednorázový audit | Roční audity externích firem; interní vyšetřovací ad-hoc procesy; Excel evidence | Audit/poradenský rozpočet na CER/NIS2 compliance; část rozpočtu interního security týmu |

### Tiery a jednotka prodeje (ODHADY — byznys agent, refoundation session)

- **Jednotka prodeje = Case** (episodický per-case nákup / kontinuální subskripce). Strukturální
  argument: konkurence nemůže kopírovat jednotku, kterou nemá v datovém modelu.
- **T1** (solo/SME, episodické DD): **3,9–7,9k Kč/měs** *(odhad)*.
- **T2** (týmy; podepsané manifesty, role, kolaborace): **19–29k Kč/měs** *(odhad)*;
  tvrdý prerekvizit: user FK / Actor-Tenant dimenze (dnes neexistuje — positioning session,
  zjištění 1).
- **T3** (kritická infra, NIS2/CER, on-prem): **od ~490k Kč/rok** *(odhad)*.
- **Add-on per-deal DD**: **9,9–49k Kč/deal** *(odhad)*.
- **Metering**: Transformation = jednotka měření (`transformation_runs` = provenance spine
  a cost ledger v jednom řádku; per-case marže = SQL dotaz).
- **Pricing zásady**: provenance řetěz **free**, **podepsaná atestace placená** (nekopírovat
  Maltego chybu — provenance zamčená v top tieru ničí důvěru ve značku „proof"); **Decision se
  neprodává** (liability — prodává se infrastruktura pro rozhodnutí, ne rozhodnutí samo).
  Case Memory pitch: „odnesete si minulost, ne budoucnost". Severní metrika: **memory-reuse
  rate** (podíl case, které znovu použily evidenci z dřívějších case).
- **Continuous Case** je revenue-kriticky podhodnocen (fakticky P1,5) — kontinuální subskripce
  je jediný model, který z episodického DD dělá recurring revenue.

---

## 3. Competitor jobs-to-be-done / Konkurenční tabulka

> 🇨🇿 Pro každou alternativu: na jakou práci si ji zákazník „najímá" (job hired for), silná
> a slabá stránka, cena přechodu (switching cost) a — klíčový sloupec — **co se z ní strukturálně
> NEMŮŽE stát**, tj. limit daný byznys modelem nebo datovým modelem, ne roadmapou.
> Zdroje: řádky označené *(session 2026-07-20)* jsou web-ověřené v positioning session; řádky
> s URL jsou nově web-ověřené 2026-07-21 pro toto ADR; nesoftwarové alternativy jsou analytické
> (bez webu).

### 3a. Software

| Konkurent | Job hired for | Strength | Weakness | Switching cost | Co se z něj fundamentálně NEMŮŽE stát |
|---|---|---|---|---|---|
| **Palantir (Gotham/Foundry/AIP)** *(session 2026-07-20)* | Integrovat všechna data organizace do jedné ontologie a vyšetřovacích workflow | Feature-level protipříklad téměř na vše: ontologie, provenance, case workflow; brand authority | Cena 1–10M+ USD, 12měsíční procurement, nasazení vyžaduje forward-deployed engineery; AIP má 2026 free developer tier, ale enterprise ekonomika zůstává | Extrémně vysoký (oběma směry — proto je „Palantir outcomes without Palantir procurement" validní argument ceny, ne funkce) | SME self-service produktem za SME cenu — celý byznys model stojí na velkých kontraktech a implementačních službách; nemůže zlevnit bez kanibalizace |
| **North Data** *(session 2026-07-20)* | Rychlý lookup německých/EU firemních dat + watchlisty na změny v registrech | Registry-native hloubka (DE), čisté API, watchlist notifikace, dostupná cena | Žádný case objekt, žádné workflow, žádná AI transformace; výstup = data, ne rozhodnutí | Nízký (je to lookup nástroj — odchod nebolí, nic v něm nežije) | Rozhodovacím workspace — **nemá case v datovém modelu**; je to databáze s notifikacemi, veškerá „paměť vyšetřování" žije u zákazníka v Excelu |
| **Maltego** *(session 2026-07-20)* | Link-analysis vyšetřování: entity expansion přes transforms, vizualizace sítí | Transform ekosystém, viditelná transform-level provenance, Maltego Cases/Evidence + multi-user kolaborace existují | Provenance i kolaborace **zamčené v Enterprise tieru**; strmá learning curve; ~30k USD/rok; žádná CZ/EU registry hloubka | Střední–vysoký (graf a metodika žijí v nástroji; analytici jsou vycvičení) | Systémem obhajitelných rozhodnutí pro netechnické kupce — DNA je analytický desktop nástroj pro experty; provenance jako upsell páka je zafixovaná v pricing modelu |
| **Linkurious Enterprise** ([linkurious.com](https://linkurious.com/), [Capterra](https://www.capterra.com/p/145640/Linkurious/), ověřeno 2026-07-21) | Vizualizace a exploraece existujícího grafu (Neo4j/Neptune/Cosmos/Memgraph); Watchtower přidává alert & case management pro fraud/AML | Zralá graph UI, enterprise access controls, sdílené workspacy; case management ve Watchtower | **Visualization-only nad cizím grafem**: žádné vlastní zdroje dat, žádná akvizice, zákazník si musí postavit celou datovou pipeline; recenze: vysoká licenční cena, case management slabě integruje s externími systémy | Střední (nasazení je vázané na graph DB infrastrukturu zákazníka) | End-to-end vyšetřovací platformou — nemá akviziční vrstvu ani evidence store; jeho „case" je pohled na graf, ne kontejner custody řetězu; datový model vlastní zákazníkova DB, ne Linkurious |
| **Aleph / OCCRP (+ Aleph Pro)** *(session 2026-07-20 — klíčová korekce)* | Investigativní workspace nad dokumenty: ingest, NER, entity editor, cross-ref, network diagramy, timelines | Reálné case workspacy (Investigations) — teze „nikdo nemá living case" je vůči Aleph **nepravdivá**; open-source důvěryhodnost; **Aleph Pro komercializuje 2026 tentýž motion do téhož trhu** | Dokumentově-centrický (ne registry-native), bez deterministického risk scoringu, bez podepsané custody, CZ registry pokrytí povrchní | Střední (open-source jádro = nízká bariéra vstupu i odchodu) | Registry-native rozhodovací infrastrukturou s podepsanou atestací — kořeny v žurnalistickém document-dump use-case; provenance = „odkud je dokument", ne „kdo schválil tvrzení do rozhodnutí" |
| **OpenCorporates** *(session 2026-07-20)* | Kanonická open databáze firemních záznamů + API | 200M+ záznamů, otevřenost; **marketuje „fully provenanced data" na úrovni záznamu** (pozor při formulaci vlastního claimu) | Data/API, ne workspace; žádné vyšetřování, žádný case, žádný scoring | Nízký (API komodita) | Vyšetřovacím nástrojem — byznys model je licencování dat; provenance mají per-record (odkud záznam je), nikdy per-decision (proč jsme rozhodli) |
| **Hebbia (Matrix)** ([hebbia.com](https://www.hebbia.com/), [openai.com/index/hebbia](https://openai.com/index/hebbia/), ověřeno 2026-07-21) | Agentní AI rešerše nad dokumentovým korpusem pro finance: M&A provisions, dataroom red flags, investment memos; úspora 20–40 h/deal | Agent-swarm nad miliony dokumentů, „infinite context", silná traction v IB/PE, traceability na úroveň citace v dokumentu | **Dokumenty dovnitř, ne svět venku**: analyzuje, co mu dáte (dataroom), neakvíruje registry/OSINT; provenance = citace zdroje v dokumentu, ne custody chain akvizice; US finance focus, žádná CZ/EU registry vrstva | Střední (enterprise nasazení + workflow zvyk, ale data zůstávají v dokumentech zákazníka) | Systémem záznamu vyšetřování (system of record) — je to transformační vrstva nad cizím korpusem; „případ" je projekt s dokumenty, evidence-to-decision řetěz a institucionální paměť napříč případy nejsou v modelu |
| **NotebookLM (Enterprise)** ([atlasworkspace.ai](https://www.atlasworkspace.ai/blog/notebooklm-limitations), [elephas.app](https://elephas.app/blog/notebooklm-source-limits), ověřeno 2026-07-21) | „Nasypu zdroje, ptám se" — grounded Q&A nad ≤600 zdroji s citacemi; Enterprise ~9 USD/licence/měs s IAM/VPC-SC/audit logy | Extrémně nízké tření a cena; citace do zdrojů; grounded odpovědi (nižší halucinace) | Tvrdé limity: cap zdrojů/velikosti (500k slov / 200 MB per zdroj), **izolované notebooky** (žádná paměť napříč), chudý export, žádná akvizice dat, žádné workflow | Velmi nízký (notebook = jednorázový kontejner; nic nedrží) | Vyšetřovací infrastrukturou — notebook je záměrně izolovaný, bez cross-notebook paměti, bez entity modelu, bez custody; Google jej pozicuje jako komoditní research UX, ne jako system of record |
| **ChatGPT Enterprise** *(session 2026-07-20)* | Univerzální „good-enough ephemeral case": Projects + project memory + Deep Research na jakoukoli otázku | Všudypřítomnost, nulová adopční bariéra, rozpočtově konkuruje všemu („proč platit za DD nástroj, když máme ChatGPT?") — největší narativní hrozba | Paměť je konverzační, ne evidenční; zdroje neverifikovatelné, výstup nereprodukovatelný, žádná custody, žádný registry access | Velmi nízký (žádná struktura, kterou by šlo přenést — což je zároveň jeho slabina) | Systémem s chain-of-custody — **„ChatGPT remembers; Prismatic proves."** Konverzační paměť nemůže být evidencí: není content-addressed, není podepsaná, není auditní; OpenAI nemá důvod stavět soudně obhajitelný evidence store pro CZ registry |
| **Harvey** ([harvey.ai](https://www.harvey.ai/), [harvey.ai/platform](https://www.harvey.ai/platform), ověřeno 2026-07-21) | Legal AI pro law firms: drafting, contract analysis, DD review nad dataroomem (Vault: tisíce souborů, structured review/extraction/Q&A); 2 400+ zákazníků v 70+ zemích, ~700k úloh denně | Dominance v legal vertikále, Vault = reálná portfolio-scale DD review, Agent Builder + LAB benchmark (2026), Box integrace | **Dokumentová DD, ne faktická DD**: pracuje nad tím, co je v dataroomu; neověřuje realitu proti registrům/OSINT (kdo je skutečný vlastník, insolvence, sankce); custody = citace dokumentu; CZ registry nezná | Vysoký uvnitř law firm (workflow lock-in), ale **komplementární** k Prismatic — Harvey čte dataroom, Prismatic prověřuje svět mimo dataroom | Registry-native fact-finding platformou — celá GTM je „AI pro právní dokumenty a drafting"; akvizice externí evidence s custody řetězem je mimo produktovou identitu i mimo to, co si od něj právníci najímají |

### 3b. Nesoftwarové alternativy (analytické, bez web-verifikace)

| Alternativa | Job hired for | Strength | Weakness | Switching cost | Co se z ní fundamentálně NEMŮŽE stát |
|---|---|---|---|---|---|
| **Excel (+ sdílené disky)** | Univerzální evidence případu: seznam entit, nálezů, checklist, „poor man's case file" | Nulová cena, nulová adopce, nekonečná flexibilita; dnes reálný default většiny DD týmů | Žádná provenance, žádná verze pravdy, žádné spojení nález→zdroj; případ umírá s autorem souboru | Nulový technicky, ale vysoký habituálně (je všude a „stačí") | Auditovatelným systémem — buňka nemá původ; Excel strukturálně nerozlišuje tvrzení od evidence, a proto nikdy neodpoví „proč jsme tehdy rozhodli takto" |
| **Consulting firmy (DD/forenzní praxe)** | Outsourcing celé otázky: „řekněte nám, jestli to koupit"; přenos části liability na značku | Úsudek, brand, pojištění odpovědnosti, síla podpisu partnera | Cena (stovky tisíc Kč/report), týdny dodání, výstup = statický PDF snapshot | Vysoký emočně (vztah s partnerem), nízký technicky (žádný systém) | Kumulativní paměťovou infrastrukturou — **anti-reuse ekonomika**: každý engagement se prodává jako nová práce; znovupoužití minulých zjištění snižuje billable hodiny, takže institucionální paměť klienta je v přímém konfliktu s revenue modelem konzultanta |
| **Junior analysté (interní)** | Manuální sběr: registry lookupy, googlení, první syntéza do memo | Levní na jednotku, flexibilní, učí se doménu | 40+ h/případ, nekonzistentní kvalita, nulová reprodukovatelnost, fluktuace = ztráta paměti | Nízký (headcount rozhodnutí) | Škálovatelnou a auditovatelnou kapacitou — paměť odchází s člověkem; „proč jsme to tehdy zavrhli" není nikde zapsáno; nábor neškáluje s deal flow |
| **Interní vyšetřovací týmy (banky, korporace)** | Citlivé případy in-house: fraud, insider, supplier issues; plná kontrola nad daty | Doménový kontext, důvěrnost, kontinuita osob | Nástrojově podvyživené (typicky Excel + sdílený disk + e-mail); metodika v hlavách; case handover katastrofální | Vysoký (politika, důvěrnost) — ale jsou to **kupci** Prismatic, ne konkurenti v pravém smyslu | Produktem — nikdy nebudou prodávat svou metodiku; jejich problém (nástroje) je přesně Prismatic TAM; hrozbou zůstává jen „build it ourselves", které umírá na údržbě |
| **OSINT butiky (malé investigativní agentury)** | Hluboká manuální investigace jedné entity/osoby na zakázku | Řemeslná kvalita, kreativita zdrojů, diskrétnost | Neškálují, drahé, výstup = report bez strojově čitelné evidence; kapacita = počet seniorů | Nízký (zakázková práce) | Platformou — stejná anti-reuse ekonomika jako konzultanti v malém; navíc jejich moat je tacitní know-how, jehož kodifikace do produktu by je kanibalizovala; realistický vztah: **partneři/uživatelé** Prismatic, ne konkurence |
| **Corporate strategy týmy** | Interní market/competitor/target screening pro board | Blízkost rozhodovateli, kontext strategie | Sekundární zdroje, PowerPoint jako výstupní formát, žádná evidence disciplína; „research" = 3 dny googlení | Nulový | Evidence infrastrukturou — jejich deliverable je narativ pro board, ne obhajitelný řetěz; nemají mandát ani motivaci držet custody; jsou spotřebiteli výstupů (potenciální interní uživatelé), ne alternativou systému záznamu |

---

## 4. Moat / Co nelze snadno zkopírovat

> 🇨🇿 Moat **není** LLM (komodita), grafová vizualizace (komodita — 3 Cytoscape UI máme sami),
> prompty (kopírovatelné přes víkend) ani dashboardy (anti-pattern dle doktríny). Moat je
> šest strukturálních vlastností, které rostou používáním a jsou vázané na datový model:

1. **Continuous investigation memory** — případ je živý objekt s watchlist re-run politikou,
   ne snapshot. Druhé vyšetřování téže entity startuje z akumulované evidence včetně
   **zavržených hypotéz a negativních zjištění** (nejdražší informace, kterou žádný report
   nedrží — refoundation session, invariant 5).
2. **Transformation lineage** — každý AI/OSINT výstup je zaznamenaný run s vstupy, výstupy,
   cenou a content-hash; `transformation_runs` je zároveň provenance spine i cost ledger.
3. **Decision provenance** — rozhodnutí odkazuje claims → assertions → artifacts → raw
   acquisition; s podepsanými manifesty (ADR-028 W5) je řetěz kryptograficky ověřitelný.
4. **Persistent cases** — Case jako jednotka prodeje i jednotka paměti; přežívá session,
   analytika i nástroj.
5. **Kalibrace úsudku** — hypothesis ledger s prior/posterior confidence
   (`dd_hypotheses` — nejsilnější model v repu) + calibration loop: platforma měří, jak dobře
   tým odhaduje, a zlepšuje to.
6. **Institucionální paměť rostoucí používáním** — memory-reuse rate jako severní metrika;
   hodnota instalace roste superlineárně s počtem case.

### Proč to konkurent nezkopíruje snadno (strukturální důvody per konkurent)

| Konkurent | Strukturální bariéra kopírování |
|---|---|
| **North Data / OpenCorporates** | **Nemají case v datovém modelu.** Přidat „case" znamená přestat být databází a začít být workspace — jiný produkt, jiný prodej, jiný support; kanibalizuje jejich čistý data-licensing model. |
| **ChatGPT Enterprise / NotebookLM** | **Nemají custody.** Konverzační/notebooková paměť není content-addressed, podepsaná ani auditovatelná; postavit evidence store s CZ/EU registry akvizicí je pro horizontálního hráče nesmyslná specializace. NotebookLM navíc izolaci notebooků má jako design princip. |
| **Maltego** | **Provenance zamčená v Enterprise tieru** — pricing model provenance monetizuje jako upsell; udělat ji defaultní vlastností každého tvrzení by rozbil ceník. Navíc desktop-expert DNA vs. SME self-service. |
| **Linkurious** | **Nevlastní data ani akvizici** — sedí nad zákazníkovou graph DB; custody řetěz by musel začínat mimo jeho hranice, u dat, která nikdy neviděl vznikat. |
| **Aleph/Aleph Pro** | Nejblíž (living case má), ale dokumentově-centrický: registry-native akvizice + deterministický scoring + podepsaná decision custody jsou tři vrstvy mimo jeho jádro. Sledovat jako hlavního softwarového rivala. |
| **Hebbia / Harvey** | **Transformují cizí korpus** — jejich provenance končí citací v dokumentu, který jim dal zákazník. Fact-finding proti vnějšímu světu (registry, OSINT, sankce) s vlastní akviziční custody je mimo produktovou identitu; Harvey je pro Prismatic spíš komplement (dataroom vs. svět mimo dataroom). |
| **Palantir** | Umí to všechno — ale **nemůže to prodat za SME cenu** bez rozbití services-heavy modelu. Argument je procurement a cena, ne funkce. |
| **Konzultanti / OSINT butiky** | **Anti-reuse ekonomika**: paměť klienta snižuje jejich billable hodiny. Prismatic obrací incentivu — reuse je metrika hodnoty, ne ztráta revenue. |
| **Interní týmy / analysté / Excel / strategy týmy** | Nejsou dodavatelé systému — paměť u nich žije v lidech a souborech a odchází s nimi. Jsou to kupci, ne konkurenti. |

**Poctivá poznámka (Truth Over Narrative)**: moat dnes existuje z části — provenance spine je
rozestavěný (W1/W2/W3/W4 hotové ve worktree, W5 chybí), Continuous Case je jediná novostavba
(P1,5), user FK/kolaborace neexistuje. Tabulka výše popisuje **cílový stav kryty ADR-028 +
Phase 07 charterem**, ne dnešní shipped produkt.

---

## 5. NCLB embargo / Zakázané externí claimy

> 🇨🇿 Pilíř NCLB (No Claim Left Behind) blokuje externí komunikaci tvrzení, která nejsou krytá
> kódem a testem. Pro positioning platí dvě tvrdá embarga:

1. **„Full provenance" — EMBARGO do průchodu W5 custody-walk testu.** Positioning session
   2026-07-20 prokázala, že řetěz custody se dnes láme na hranici reportu. Stav k 2026-07-21:
   W1 (artifacts+producers), W2 (assertions), W3 (FK custody chain), W4 (transakční persistence)
   implementovány ve worktree `claude-provenance-spine-20260720-221250`; **W5 (signed manifests
   + E2E custody-walk akceptační test) NENÍ hotový**. Dokud custody-walk test neprojde
   (= NCLB gate dle ADR-028), žádný externí materiál (promo web, pitch deck, sales konverzace)
   nesmí tvrdit „full provenance", „complete chain of custody" ani „court-admissible evidence".
   Povolená formulace do té doby: *„auditovatelný záznam zdrojů a kroků"* (kryto existujícím
   `dd_activity_event` + `osint_tool_runs`).
2. **„Cognitive OS" / „Operating System" — TRVALE ZAKÁZÁNO externě.** Anti-mythology addendum
   (`OPERATIONAL_DISCIPLINE.md`, 2026-05-21): konceptuální síla nesmí snižovat operační důvěru;
   red-team refoundation session label nezávisle zavrhl (doktrína i trh). „Case Intelligence"
   je **interní** název osy; externí slovník je výhradně sankcionovaný: *Decision Infrastructure
   under Uncertainty | Due Diligence | Risk Intelligence* (+ povolené fráze z External Language
   Rules: strategic intelligence, risk intelligence, evidence-backed orientation, …).
3. **Doprovodná embarga** (převzata z `PRISMATIC_POSITIONING_AUDIT.md` §7, zůstávají v platnosti):
   žádné „autonomous decision-making", „replaces investigators/consultants", „552 live agents",
   žádné nepodložené superlativy a čísla (promo-site sanitizace = P0 před jakýmkoli sales
   motion). Ceny v §2 se externě komunikují výhradně jako indikativní, dokud nejsou validované
   prvním platícím zákazníkem.

---

## Decision

1. **Přijímáme** produktovou pozici §1 (jedna věta / odstavec / strana) jako kanonickou pro
   veškerý interní i externí positioning; externí jazyk pouze ze sankcionovaného slovníku.
2. **Přijímáme** GTM sekvenci a tierovou strukturu §2 jako pracovní hypotézu (ceny = odhady;
   validace prvními zákazníky).
3. **Přijímáme** jobs-to-be-done mapu §3 jako referenční konkurenční dokument; nahrazuje
   v roli aktuálního přehledu `DD_COMPETITOR_MATRIX.md` (2026-05-23), který zůstává jako
   historický podklad. Hlavní sledovaní rivalové: **Aleph Pro** (nejbližší softwarový motion),
   **ChatGPT Enterprise** (rozpočtová/narativní hrozba), **Hebbia/Harvey** (dokumentová DD —
   komplement i riziko rámování).
4. **Přijímáme** moat definici §4 — investiční priority se řídí jí (provenance spine P0,
   Case konsolidace P1, Continuous Case P1,5), nikoli feature paritou s konkurencí.
5. **Vynucujeme** NCLB embarga §5 — jsou blokující pro jakýkoli externí materiál.

## Consequences

- **Pozitivní**: jednotný, evidence-backed jazyk pro promo/sales; jasné „co nestavíme"
  (feature parita s vizualizačními a dokumentovými nástroji); obrana rozpočtu proti „máme
  ChatGPT" narativu („ChatGPT remembers; Prismatic proves").
- **Negativní/rizika**: embargo §5.1 zdržuje nejsilnější marketingový claim do dokončení W5;
  ceny jsou nevalidované; Aleph Pro obsazuje trh 2026 — čas hraje proti odkladům P0.
- **Revize**: toto ADR se reviduje po (a) průchodu W5 custody-walk testu, (b) prvních 3
  platících zákaznících, (c) podstatné změně u sledovaných rivalů (zejm. Aleph Pro pricing/GA).
