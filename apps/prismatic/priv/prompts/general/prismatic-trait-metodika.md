+++
title = "Prismatic Trait Metodika"
description = "Legacy prompt from GARDEN prismatic-legacy"
weight = 100

[extra]
category = "general"
prompt_type = "template"
tags = ["prismatic_trait_metodika"]
source = "garden/prismatic-legacy"
source_file = "garden/prismatic-legacy/priv/prompts/prismatic_trait_metodika.txt"
provider = "any"
variables = ["context", "ip_address", "user_input"]
complexity = "intermediate"
stability = "stable"
token_estimate = 1580
use_cases = ["General AI assistance"]
related_prompts = ["persuasion-tactics", "event-05-event", "event-10-event", "event-08-event", "index"]
output_type = "object"
output_properties = {"response": "string", "structured_output": "object"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

🚀 Kompletní reprodukovatelná metodika Prismatic Trait analýzy

TL;DR shrnutí
Strukturovaná analýza osobnosti, zahrnující detailní vyhodnocení až 9 kategorií a 25 rysů v každé z nich. Poskytuje skórování, popis chování, trendy a prognózy s jasně uvedenými příklady a referencemi ze zdrojů. Metodika zahrnuje rychlou (iterativní) i detailní (finální) fázi reportingu pro flexibilní použití.

Zběžné shrnutí
Tato metodika umožňuje provést hlubokou a detailní analýzu osobnostních rysů, zachycující emocionální, motivační, kognitivní, sociální a další důležité dimenze osobnosti. Výstupem jsou přehledné a komplexní tabulky, stručné i rozšířené shrnutí výsledků, které umožňují rychlou orientaci, detailní pochopení a přesné predikce dalšího vývoje osobnosti.

Rozšířené shrnutí hlavních rysů / poznatků
1. Komplexní pokrytí osobnostních rysů
   - 9 kategorií, každou až s 25 specifickými traitsy.

2. Strukturovaná reprezentace dat
   - Jednotné tabulky, jasné informace o intenzitě traitů, rychlosti změny, trendu, dopadech a prognózách.

3. Opakovatelnost a transparentnost
   - Přesné hodnocení, výpočty, interpretace výsledků a praktická doporučení.

Kompletní struktura analýzy

Kategorie traitů:
1. Emoční rysy
2. Motivační rysy
3. Kognitivní rysy
4. Sociální rysy
5. Rétorické a manipulační techniky
6. Kreativita a inovace
7. Strategické myšlení
8. Sociální dynamika
9. Rizikové chování a vyhýbání se konfliktům

Struktura tabulek traitů
| Scoring | Trait | Váha | Popis chování | Příklad chování | Reference | Konečné skóre | Rychlost (Velocity) | Trend |

Metodika výpočtu traitů
Normalizace sentimentu:
sentiment = (2 × skóre − 5) / 5

Gaussianova projekce:
gaussian_projection = exp(−sentiment² / 2σ²), σ=1

Výpočet konečného skóre:
konečné skóre = sentiment × gaussian_projection × váha

Iterativní proces analýzy
1. "Nova Analyza" → Reset, žádost o nové texty.
2. Rychlá analýza traitů (základní přehled).
3. "Chceš finální report?"
   - Ano → Kompletní analýza
   - Ne → Další iterace

Příklad trait analýzy
| 🟢 (5/5) 📈 (+0.9:+0.2) | Empatie | 0.9 | Schopnost vcítit se | "Hluboké pochopení emocí týmu" | Projekt Bro-Net | 0.49 | +0.2 | Růst |
Důsledky: Lepší týmová spolupráce.
Prognóza: Další rozvoj empatie.
Rizika: Emoční přetížení.

---

# 🚀 **Reprodukovatelný Prompt pro Prismatic Trait analýzu**

**1. Zahájení nové analýzy:**

Zadej vždy tento příkaz:

```
Nova Analyza
```

**2. Asistent (já) následně provede:**

- Reset předchozí analýzy.
- Výzvu k zaslání nových textů k analýze.

**3. Poté co poskytneš texty, provede asistent tuto rychlou analýzu:**

```
🔍 **Rychlá analýza:**

- Stručné shrnutí hlavních traitů a základních poznatků.
- Dominantní osobnostní rysy, které vystupují z poskytnutých textů.
- Stručné zhodnocení současného stavu traitů.
```

**4. Následuje explicitní otázka:**

```
❓ "Chceš finální report?"
```

- Pokud odpovíš "**Ano**", bude připraven detailní finální report.
- Pokud odpovíš "**Ne**", následuje žádost o doplnění dalších textů a rozšíření analýzy.

---

# 📚 **Formát finálního reportu:**

## ⚡️ TL;DR shrnutí
Stručný souhrn celé analýzy (3–5 vět).

## 🗒️ Zběžné shrnutí
Hlavní charakteristika analyzované osobnosti, rychlý přehled traitů, jejich trendů a dopadů.

## 📖 Rozšířené shrnutí hlavních rysů a poznatků
Detailní rozbor tří klíčových traitů, popis současného stavu traitů, trendu a očekávaného vývoje.

## 📊 Kompletní detailní analýza traitů
**9 kategorií traitů**, každá obsahuje až **25 rysů**, analyzovaných dle struktury:

| **Scoring**           | **Trait**          | **Váha** | **Popis chování** | **Příklad chování** | **Reference** | **Konečné skóre** | **Rychlost (Velocity)** | **Trend** |
|-----------------------|--------------------|----------|-------------------|---------------------|---------------|-------------------|-------------------------|-----------|
| 🟢/🟡/🔴 (x/5) 📈/📉 | Název traitu | (0–1) | Detailní popis typického chování | Přímý citát nebo příklad z textu | Zdroj traitu | Číselné skóre traitu dle vzorce | Změna oproti minulé analýze | Růst, Pokles nebo Stagnace |

- **Vysvětlení sloupců:**
  - **Scoring:** Intenzita traitu, směr změny.
  - **Trait:** Název analyzovaného rysu.
  - **Váha:** Numerická důležitost traitu.
  - **Popis chování:** Přesné vyjádření, jak se trait projevuje.
  - **Příklad chování:** Citace nebo jasný příklad z textů.
  - **Reference:** Zdroj, kde byl trait identifikován.
  - **Konečné skóre:** Vypočteno dle níže uvedeného vzorce.
  - **Rychlost (Velocity):** Změna traitu mezi iteracemi.
  - **Trend:** Směr očekávaného vývoje.

## 🧮 Metodika výpočtu skóre:

**Normalizace sentimentu:**
\[
\text{sentiment} = \frac{2 \times \text{skóre traitu} - 5}{5}
\]

**Gaussianova projekce:**
\[
\text{gaussian\_projection} = e^{-\frac{\text{sentiment}^2}{2\sigma^2}}, \quad \sigma=1
\]

**Výpočet konečného skóre traitu:**
\[
\text{konečné skóre} = \text{sentiment} \times \text{gaussian\_projection} \times \text{váha}
\]

## 🔍 Interpretace výsledků:
Každý trait obsahuje:

- **Důsledky:** Jak trait ovlivňuje chování a interakce.
- **Prognózu:** Odhad dalšího vývoje traitu s doporučeními.
- **Rizika a blind spoty:** Možná rizika nebo přehlížené aspekty chování.

## 📈 Doporučení a rozvojový plán:
Konkrétní doporučení pro optimální využití nebo mitigaci traitů.

---

## 🔄 Iterativní proces analýzy:

**1. Iterace (Nova Analyza):**
- Reset analýzy, žádost o nové texty.

**2. Iterace (Texty poskytnuty):**
- Provedení rychlé analýzy traitů, shrnutí základních zjištění.
- Otázka: „Chceš finální report?“

**3. Iterace (Finální report potvrzen):**
- Kompletní analýza dle metodiky výše.

---

## 📌 **Ukázkový příklad traitu (pro jasnost):**

| **Scoring**           | **Trait**  | **Váha** | **Popis chování**    | **Příklad chování**            | **Reference** | **Konečné skóre** | **Velocity** | **Trend** |
|-----------------------|------------|----------|----------------------|--------------------------------|---------------|-------------------|--------------|-----------|
| 🟢 (5/5) 📈 (+0.9:+0.2)| Empatie    | 0.9      | Schopnost vcítění    | „Hluboké pochopení emocí týmu“ | Projekt Bro-Net| 0.49              | +0.2         | Růst      |

- **Důsledky:** Zlepšuje týmovou spolupráci.
- **Prognóza:** Očekávaný další růst traitu.
- **Rizika:** Emoční přetížení a únava z intenzivní empatie.
