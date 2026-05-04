+++
title = "Detekční signatura: Cirkulární definice"
description = "EA detekční signatura — cirkulární definice."
weight = 2
[taxonomies]
tags = ["kompendium", "detection-signature", "diagnostika", "linguistic"]
categories = ["academic", "clinical", "security"]
[extra]
related_terms = ["18-network-citation-circularity", "19-network-amplification-asymmetry", "20-network-bot-coordination", "21-network-platform-coordination"]
parent = "kompendium-detection-signatures"
toc = true
modality = "linguistic"
+++

## Definice signatury

Termín je definován pomocí jiných termínů, které jsou definovány pomocí původního termínu — uzavřený sémantický okruh bez kotvení v běžné zkušenosti nebo měřitelné realitě.

## Co indikuje

**Sémantickou pasti** — systém pojmů, který je vnitřně konzistentní, ale externě nepravdivý. Klasický znak ideologického nebo kultovního jazyka.

## Detekční kritéria

1. A → B → C → A definiční řetězec do 4 kroků
2. Žádný termín v okruhu nemá operacionalizovatelnou definici
3. Pokus o externí ukotvení (»dej příklad«) selhává nebo přechází v žargon
4. Mluvčí na výzvu k externímu kotvení reaguje obranným zaměstnáváním pojmu

## False positive analýza

Matematika a formální logika legitimně užívají cirkulární definice (definice axiomatu). Liší se však **explicitní deklarací** a **transparentní strukturou** kruhu.

## Validační test

Nakreslete graf definic. Pokud je orientovaný cyklus délky <5 a žádný uzel není kotven externí měřitelnou veličinou → signál.

## Doporučená akce

Nasaďte **Definiční dekompozici**. Vyžadujte aspoň jednu externí kotvu (operacionální definice).

## Cross-linky

- [Hustota žargonu](../1-linguistic-jargon-density/)
- [Nefalsifikovatelná tvrzení](../3-linguistic-unfalsifiable-claims/)
- [Sémantická eroze](../8-linguistic-semantic-erosion/)
- [Nepřiměřená sebejistota](../9-behavioral-disproportionate-confidence/)
- [Sekce 03 — Základní kategorie EA](../../03-zakladni-kategorie/)
- [Sekce 04 — Terminální protokoly](../../04-terminalni-protokoly/)
- [Sekce 06 — Klinické aplikace](../../06-klinicke-aplikace/)
- [Decision Engine](../../../glossary/decision-engine/)
- [Glossary — Detection Signature](../../glossary-bridges/)
- [Detection Signatures Index](../)

---

*Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [Contact](mailto:korczis@gmail.com) | [Developer Portal](@/developers/_index.md) | [Glossary](@/glossary/_index.md) | [Kompendium](@/kompendium/_index.md)*
