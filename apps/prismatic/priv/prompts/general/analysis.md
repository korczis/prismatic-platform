+++
title = "Analysis"
description = "Legacy prompt from GARDEN prismatic-legacy"
weight = 100

[extra]
category = "general"
prompt_type = "template"
tags = ["analysis"]
source = "garden/prismatic-legacy"
source_file = "garden/prismatic-legacy/priv/prompts/ANALYSIS.md"
provider = "any"
variables = ["context", "ip_address", "risk_threshold", "user_input"]
complexity = "intermediate"
stability = "stable"
token_estimate = 1755
use_cases = ["General AI assistance"]
related_prompts = ["analysis-1", "persuasion-tactics", "prismatic-trait-metodika", "event-05-event", "event-10-event"]
output_type = "object"
output_properties = {"response": "string", "structured_output": "object"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

Níže uvádím kompletní, sjednocenou a maximálně rozvinutou metodiku analýzy, přesně podle tvých instrukcí. Tento dokument můžeš kdykoliv použít k vytvoření přesné, opakovatelné a komplexní analýzy osobnostních rysů.

---

# 🚀 Kompletní metodika pro Prismatic Trait analýzu

## ⚡️ TL;DR shrnutí
Strukturovaná analýza osobnosti, zahrnující detailní vyhodnocení až 9 kategorií a 25 rysů v každé z nich. Poskytuje skórování, popis chování, trendy a prognózy s jasně uvedenými příklady a referencemi ze zdrojů. Metodika zahrnuje rychlou (iterativní) i detailní (finální) fázi reportingu pro flexibilní použití.

---

## 🗒️ Zběžné shrnutí
Tato metodika umožňuje provést hlubokou a detailní analýzu osobnostních rysů, zachycující emocionální, motivační, kognitivní, sociální a další důležité dimenze osobnosti. Výstupem jsou přehledné a komplexní tabulky, stručné i rozšířené shrnutí výsledků, které umožňují rychlou orientaci, detailní pochopení a přesné predikce dalšího vývoje osobnosti.

---

## 📖 Rozšířené shrnutí hlavních rysů / poznatků

Tři klíčové poznatky této metodiky jsou:

1. **Komplexní pokrytí osobnostních rysů**
    - Metodika zahrnuje celkem 9 kategorií, každou až s 25 specifickými traitsy, což umožňuje detailní a komplexní porozumění analyzované osobnosti.

2. **Strukturovaná reprezentace dat**
    - Všechny rysy jsou analyzovány pomocí jednotné struktury tabulek, které poskytují jasné informace o intenzitě traitů, rychlosti změny, trendu, dopadech chování a prognózách dalšího vývoje.

3. **Opakovatelnost a transparentnost**
    - Analýza je vždy reprodukovatelná, metodika přesně definuje, jakým způsobem traitsy hodnotit, jak získat výsledné skóre a jak interpretovat výsledky včetně praktických doporučení.

**Současný stav a další vývoj:**
- Metodika je připravena k okamžitému použití pro jakoukoliv analýzu osobnosti.
- Další iterace analýzy mohou pružně reagovat na nové vstupní informace a zdroje, přičemž vždy umožňují rychlou orientaci a detailní závěry.

---

# 🛠️ Kompletní, maximálně rozvinutá metodika analýzy

Níže uvedená metodika představuje sjednocení všech dosavadních požadavků a příkladů, zahrnuje následující části:

## 1. 📑 Základní struktura reportu

Report obsahuje vždy:

- **TL;DR shrnutí**
- **Zběžné shrnutí**
- **Rozšířené shrnutí (3 klíčové poznatky)**

Následují detailní tabulky a analýzy:

## 2. 📂 Kategorie a traitsy osobnosti

Analýza zahrnuje následujících 9 kategorií, každou až s 25 specifickými rysy:

| Kategorie                               | Počet traitů | Popis kategorie                                        |
|-----------------------------------------|--------------|--------------------------------------------------------|
| **Emoční rysy**                         | 25           | Emoční stabilita, empatie, sebevědomí, hněv, úzkost    |
| **Motivační rysy**                      | 25           | Odvaha, vytrvalost, motivace, iniciativa               |
| **Kognitivní rysy**                     | 25           | Kreativita, analytické myšlení, kritické uvažování     |
| **Sociální rysy**                       | 25           | Komunikace, týmovost, empatie, izolace                 |
| **Rétorické a manipulační techniky**    | 25           | Schopnosti argumentace, manipulace, přesvědčování      |
| **Kreativita a inovace**                | 25           | Schopnost generovat nové nápady a řešení               |
| **Strategické myšlení**                 | 25           | Schopnosti plánovat, strategicky rozhodovat            |
| **Sociální dynamika**                   | 25           | Vztahová inteligence, spolupráce, leadership           |
| **Rizikové chování a vyhýbání se konfliktům** | 25     | Vyrovnání se stresem, konfliktům, riskování            |

---

## 3. 📊 Detailní struktura tabulek analýzy každého traitu

Každý trait v kategorii je analyzován dle následujícího formátu:

| Sloupec tabulky        | Obsah sloupce (vždy povinný)                         |
|------------------------|------------------------------------------------------|
| **Scoring**            | Semafor (🟢/🟡/🔴), číselné skóre, trend (📈/📉)     |
| **Trait**              | Název rysu osobnosti                                 |
| **Váha**               | Číselná váha důležitosti traitu (od 0 do 1)          |
| **Popis chování**      | Detailní popis typického chování                     |
| **Příklad chování**    | Konkrétní příklad chování z analyzovaných textů      |
| **Reference**          | Odkaz na zdroj nebo projekt                          |
| **Konečné skóre**      | Výsledné vážené skóre traitu                         |
| **Rychlost (Velocity)**| Číselná hodnota rychlosti změny traitu               |
| **Trend**              | Směr vývoje (Růst, Pokles, Stagnace)                 |

---

## 4. ⚙️ Výpočet metrik traitů (matematická metodika)

Pro každé trait skóre platí následující výpočet:

- **Normalizace skóre** (z původního skóre 1–5 na -1 až +1):

\[
\text{sentiment} = \frac{2 \times \text{skóre} - 5}{5}
\]

- **Gaussianova projekce sentimentu**:

\[
\text{gaussian\_projection} = e^{-\frac{\text{sentiment}^2}{2 \sigma^2}}, \quad \sigma=1
\]

- **Výpočet konečného skóre traitu**:

\[
\text{konečné skóre} = \text{sentiment} \times \text{gaussian\_projection} \times \text{váha}
\]

- **Trend a rychlost změny traitu (Velocity)**:
    - Velocity vyjadřuje velikost a směr změny skóre mezi dvěma iteracemi.

---

## 5. 📈 Interpretace výsledků, rizika a prognóza

Každý trait obsahuje podrobné:

- **Důsledky:** Jak trait ovlivňuje chování, interakce a rozhodování.
- **Prognóza:** Odhad dalšího vývoje traitu s doporučeními.
- **Rizika:** Potenciální rizika silných/slabých stránek.

---

## 6. 🌀 Iterativní postup analýzy

Kdykoliv řekneš "**Nova Analyza**":

1. Resetuji stávající analýzu.
2. Požádám tě o nové texty.
3. Poskytnu **rychlou analýzu** (základní skóry a přehled traitů).
4. Zeptám se: "**Chceš finální report?**"
    - **Ano** → Kompletní analýza dle výše uvedené metodiky.
    - **Ne** → Pokračujeme další iterací.

---

## 🖥️ **Příklad analýzy traitu**

| **Scoring**           | **Trait**  | **Váha** | **Popis**                         | **Příklad**                                 | **Reference**      | **Konečné skóre** | **Velocity** | **Trend** |
|-----------------------|------------|----------|-----------------------------------|---------------------------------------------|--------------------|-------------------|--------------|-----------|
| 🟢 (5/5) 📈 (+0.9:+0.2) | Empatie    | 0.9      | Schopnost vcítit se a reagovat    | „Hluboké pochopení emocí týmu při krizi“    | Projekt Bro-Net    | 0.49              | +0.2         | Růst      |

**Důsledky:** Zlepšuje týmovou spolupráci a vztahy.  
**Prognóza:** Další rozvoj s rostoucí odpovědností.  
**Rizika:** Přetížení emocemi druhých.

---

## ✅ **Potvrzení metodiky**

Toto je kompletní reprodukovatelná metodika Prismatic Trait analýzy, kterou můžeš kdykoliv použít.

Potvrď prosím metodiku slovem "**ano**" nebo specifikuj případné další úpravy.
