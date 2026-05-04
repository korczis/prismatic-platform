+++
title = "Bridge: Základní kategorie → Ultramarinní techniky"
description = "Bridge článek propojující 03 — Základní kategorie s 05 — Ultramarinní techniky."
weight = 16

[taxonomies]
tags = ["kompendium", "section-bridge", "navigace"]
categories = ["academic", "reference"]

[extra]
related_terms = ["bridge-02-to-07-uvod-teoreticke", "bridge-03-to-04-zakladni-terminalni", "bridge-03-to-06-techniky-klinika", "bridge-03-to-07-techniky-teorie"]
parent = "kompendium-section-bridges"
toc = false
+++

# Bridge: Základní kategorie → Ultramarinní techniky

> **Z:** 03 — Základní kategorie → **Do:** 05 — Ultramarinní techniky
> **Typ:** Inter-section bridge (sekce-na-sekci)
> **Reciprocita:** Bidirektionální navigace mezi sekcemi.

## 1. Účel bridge

Základní kategorie říkají **co je v poli**; Ultramarinní techniky říkají **které kategorie lze ošetřit nejintenzivnějšími nástroji**. Bridge je matice **kategorie × technika** — určuje, která ultramari technika je vhodná pro kterou kategorii a kde je explicitně kontraindikována.

## 2. Klíčová témata propojení

- **Kategoriální vhodnost** — ne každá kategorie unese ultramari intervenci.
- **Hraniční kategorie → ultramari opatrnost** — okrajové případy vyžadují zvýšenou kontrolu.
- **Subkategorie → mikro-volba techniky** — jemnější třídění → přesnější výběr.
- **Typologie subjektů → ultramari personalizace** — technika se vybírá podle profilu.
- **Kategoriální readiness → ultramari readiness gate** — vyšší práh.
- **Glossary anchors → ultramari terminologická hygiena** — bezprostřední přesnost.
- **Hranice kategorií → ultramari kontraindikace** — když nejde určit kategorii, ultramari NE.

## 3. Doporučená čtenářská trajektorie

Pořadí: **03 → 04 → 05**. Sekce 04 (Terminální) musí jít před sekcí 05 (Ultramari), protože ultramari spoléhá na terminální safety net. Bez sekce 03 jako základu jsou ultramari techniky aplikované naslepo. Doporučuji projít sekci 03 dvakrát — jednou před 04, jednou před 05.

## 4. Společné cross-linky

| Z 03 — Základní kategorie | Do 05 — Ultramarinní techniky |
|---|---|
| 03.1 — Hlavní kategorie | 05.1 — Ultramari readiness |
| 03.2 — Subkategorie | 05.4 — Mikro-volba techniky |
| 03.3 — Typologie | 05.6 — Ultramari personalizace |
| 03.5 — Hranice kategorií | 05.7 — Ultramari kontraindikace |

## 5. Specifické techniky / koncepty

Klíčové koncepty: **kategoriální vhodnost**, **mikro-volba techniky**, **ultramari personalizace**, **ultramari readiness gate**, **kategoriální kontraindikace**. Mapují se na platformové BehavioralModel, DecisionEngine a SafetyGuard.

## 6. Související

- [03 — Základní kategorie](@/kompendium/03-zakladni-kategorie/_index.md)
- [05 — Ultramarinní techniky](@/kompendium/05-ultramari-techniky/_index.md)
- [Glossary bridges](@/kompendium/glossary-bridges/_index.md)
- [Quick Reference: Ultramari](@/kompendium/quick-reference/_index.md)
- [Klinika](@/kompendium/06-klinicke-aplikace/_index.md)
- [Visualizations: Matice](@/kompendium/visualizations/_index.md)
- [Case studies: ultramari](@/kompendium/case-studies/_index.md)
- [Techniques](@/kompendium/techniques/_index.md)

## 8. Riziková tabulka: kategorie × ultramari technika

Bridge dodává **rizikovou matici**: pro každou kombinaci kategorie × ultramari technika existuje **risk score** (low/medium/high/contraindicated). Kombinace označené jako `contraindicated` jsou explicitně zakázány a Pre-commit hook NCLB toto vynucuje. Kombinace `high` vyžadují dodatečné readiness gate a companion presence. Tato tabulka je živý dokument v sekci 08 (Přílohy) a je synchronizována s platform SafetyGuard policies.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](@/developers/_index.md) | [Architecture](@/architecture/_index.md) | [Glossary](@/glossary/_index.md) | [Kompendium](@/kompendium/_index.md)
