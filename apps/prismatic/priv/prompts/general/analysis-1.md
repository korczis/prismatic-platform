+++
title = "Analysis 1"
description = "Legacy prompt from GARDEN prismatic-legacy"
weight = 100

[extra]
category = "general"
prompt_type = "template"
tags = ["analysis_1"]
source = "garden/prismatic-legacy"
source_file = "garden/prismatic-legacy/priv/prompts/ANALYSIS_1.md"
provider = "any"
variables = ["context", "ip_address", "person_name", "user_input"]
complexity = "intermediate"
stability = "stable"
token_estimate = 1609
use_cases = ["General AI assistance"]
related_prompts = ["analysis", "persuasion-tactics", "prismatic-trait-metodika", "event-05-event", "event-10-event"]
output_type = "object"
output_properties = {"response": "string", "structured_output": "object"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

Rozumím, pojďme tedy provést komplexní profilaci osobnosti (**personality traits profiling**) podle metodiky Prismatic Trait Analysis s cílem vytvořit detailní profil osobnosti, nikoliv analýzu stylu psaní.

Níže uvedená metodika slouží jako přesně definovaný rámec pro komplexní a opakovatelný **personality traits profiling**:

---

# 🚀 **Kompletní metodika Prismatic Personality Traits Profiling**

## ⚡️ **TL;DR shrnutí metodiky**
Detailní profilace osobnosti dle 9 kategorií zahrnujících až 25 specifických osobnostních rysů v každé kategorii, poskytující jasnou strukturu hodnocení osobnosti, včetně bodového skórování, popisu rysů, důsledků chování a budoucí prognózy rozvoje osobnosti.

---

## 📖 **Komplexní struktura Prismatic Personality Profilu**

**Každý trait je zařazen do jedné z 9 kategorií:**

1. **Emoční profil**
2. **Motivační profil**
3. **Kognitivní profil**
4. **Sociální interakce a komunikační profil**
5. **Rétorické a manipulační schopnosti**
6. **Kreativní a inovativní profil**
7. **Strategický a analytický profil**
8. **Dynamika a týmová spolupráce**
9. **Rizikový profil a řešení konfliktů**

---

## 🧮 **Detailní struktura záznamu každého traitu**

Každý rys (**trait**) je strukturován následovně:

| Atribut              | Popis atributu                                    |
|----------------------|---------------------------------------------------|
| **Trait**            | Přesný název osobnostního rysu                    |
| **Kategorie**        | Která z 9 kategorií rys patří                     |
| **Váha (0–1)**       | Relativní význam rysu                             |
| **Intenzita (0–5)**  | Síla přítomnosti rysu (0 – vůbec, 5 – velmi silně)|
| **Popis chování**    | Podrobný psychologický popis traitu               |
| **Behaviorální vzor**| Typický vzorec chování osoby                      |
| **Důsledky**         | Jak trait ovlivňuje osobu a její okolí            |
| **Příklady**         | Konkrétní příklady chování nebo situací           |
| **Prognóza vývoje**  | Předpokládaný budoucí vývoj traitu                |
| **Rizika**           | Rizikové aspekty traitu                           |
| **Doporučení**       | Jak trait efektivně rozvíjet nebo kontrolovat     |

---

## 🎯 **Proces personality profilingu**

Celý proces se skládá ze dvou fází:

### 🟢 **Iterativní rychlá fáze**

- Provádí se stručný průzkum hlavních kategorií traitů.
- Identifikují se klíčové oblasti traitů a stručně se vyhodnotí jejich intenzita.

### 🔵 **Detailní finální fáze**

- Kompletní analýza každého traitu.
- Zpracování komplexního profilu s podrobnou charakteristikou každého traitu podle struktury výše.

---

## 📊 **Příklad detailní analýzy jednoho traitu**

**Ukázka detailního zpracování jednoho traitu pro jasnou představu metodiky:**

| Atribut              | Hodnota                                           |
|----------------------|---------------------------------------------------|
| **Trait**            | Perfekcionismus                                   |
| **Kategorie**        | Kognitivní profil                                 |
| **Váha (0–1)**       | 0.85                                              |
| **Intenzita (0–5)**  | 5 (Velmi silná přítomnost)                        |
| **Popis chování**    | Osoba klade velký důraz na detaily a dokonalost provedení úkolů.|
| **Behaviorální vzor**| Vysoká sebekontrola, nízká tolerance chyb, důraz na přesnost.|
| **Důsledky**         | Vysoká kvalita výsledků, ale riziko prodlev a stresu při plnění úkolů.|
| **Příklady**         | Dlouhé revize a opakovaná kontrola vlastních prací.|
| **Prognóza vývoje**  | Stabilní trait, dlouhodobě může vést k únavě, pokud není kontrolován.|
| **Rizika**           | Zvýšená míra stresu, riziko syndromu vyhoření.    |
| **Doporučení**       | Stanovit limity na revize, cvičení mindfulness.   |

---

## 📋 **Ukázková kategorizace 9 profilových kategorií traitů (se stručnými příklady traitů):**

| Kategorie (profil)                 | Ukázkové osobnostní traitsy           |
|------------------------------------|---------------------------------------|
| Emoční profil                      | Empatie, Emoční stabilita, Citlivost  |
| Motivační profil                   | Vnitřní motivace, Ambice, Vytrvalost  |
| Kognitivní profil                  | Analytické myšlení, Perfekcionismus, Kreativita |
| Sociální interakce a komunikace    | Extravertnost, Sociální inteligence, Schopnost naslouchat |
| Rétorické a manipulační schopnosti | Přesvědčivost, Schopnost manipulace, Retorická flexibilita |
| Kreativní a inovativní profil      | Originalita, Inovativnost, Flexibilita|
| Strategický a analytický profil    | Strategické plánování, Systémové myšlení, Predikce |
| Dynamika a týmová spolupráce       | Týmový hráč, Leadership, Konfliktní management |
| Rizikový profil a řešení konfliktů | Odolnost vůči stresu, Konfliktní tendence, Vyhýbání konfliktům |

---

## 📈 **Metodika skórování**

Skórování a normalizace traitů se provádí pomocí vzorce:

1. **Normalizace skóre**:
   \[
   sentiment = \frac{2 \times intensity - 5}{5}
   \]

2. **Gaussianova projekce pro přesnost**:
   \[
   gaussian\_projection = e^{-\frac{sentiment^2}{2\sigma^2}}, \quad \sigma=1
   \]

3. **Výpočet konečného skóre traitu**:
   \[
   final\_score = sentiment \times gaussian\_projection \times weight
   \]

---

## 🚩 **Rizika a doporučení práce s touto metodikou:**

- **Rizika**:
    - Zatížení subjektivní interpretací.
    - Emoční vyčerpání v důsledku příliš detailního sebehodnocení.

- **Doporučení**:
    - Provádět analýzu iterativně a v intervalech.
    - Konzultace a ověření traitů externími odborníky.

---

## 🗒️ **Příklad finálního strukturovaného výstupu (reportu)**

- Úvodní shrnutí
- Rozšířený přehled traitů (9 kategorií × až 25 traitů)
- Podrobná tabulková analýza každého traitu (viz výše uvedený vzor)
- Interpretace výsledků s důsledky, prognózou a riziky
- Doporučení dalšího osobnostního rozvoje

---

## 💡 **Shrnutí a další postup:**

Pokud souhlasíš s touto detailní metodikou **personality traits profilingu**, prosím potvrď explicitně příkazem:

```
✔️ Potvrzuji metodiku, začněme s analýzou osobnosti dle Prismatic Traits Profiling.
```

Po tvém potvrzení zahájíme analýzu. Budu čekat na tvůj vstup a instrukce, zda mám pokračovat v rychlé iterativní fázi (základní orientace), nebo rovnou přistoupit k finální detailní analýze.

Těším se na tvou odpověď.
