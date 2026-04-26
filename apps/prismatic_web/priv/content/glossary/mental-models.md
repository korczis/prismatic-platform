+++
title = "Mental Models"
weight = 60

[extra]
category = "epistemic"
description = "Internal representations of how the world works that support reasoning, prediction, and counterfactual simulation — and the structures that adversarial inputs corrupt to install durable false beliefs."
related_terms = ["schema-theory", "default-mode-network", "system-1-system-2", "cognitive-flexibility", "neuroplasticity", "epistemicka-anihilace"]
author = "Tomáš Korcak (korczis)"
reading_time = "3 min"
word_count = 510
date_created = "2026-04-26"
date_modified = "2026-04-26"
keywords = ["mental models", "Johnson-Laird", "internal representation", "simulation", "Craik", "epistemic"]
tags = ["glossary", "epistemic", "kompendium", "cognitive-science"]
quality_score = 82
see_also = ["kompendium", "epistemicka-anihilace"]
image = "/images/sections/glossary.png"
image_alt = "Mental Models - glossary"
+++

## Definition

**Mental models** are internal representations of how some aspect of the external world works, used by the cognitive system to support reasoning, prediction, planning, explanation, and counterfactual simulation. The concept traces to Kenneth Craik's 1943 *The Nature of Explanation*, which proposed that thought operates by constructing "small-scale models" of external reality and running them under hypothetical inputs to anticipate outcomes. Philip Johnson-Laird's mental-model theory (1983 onward) formalized the framework for reasoning research, distinguishing it from rule-based logical accounts.

A mental model is **structural rather than propositional**: it represents a system's components and their relations directly, allowing inference by manipulation of the model itself rather than by application of formal rules over verbal descriptions. This makes mental-model reasoning fast and concrete but also limits it — models are typically partial (omitting details deemed irrelevant), iconic (preserving structural relations rather than literal appearance), and biased (the constructed model tends to reflect the most readily available exemplar of the situation type).

Mental models are constructed dynamically from long-term schemas (templates) plus current perceptual input plus task-relevant goals. The construction process is **resource-intensive** and **vulnerable to information environment**: what schemas the constructor has available, what features of the situation are emphasized in input, and what counter-considerations are made salient all shape which model gets built. Once constructed, a model tends to be retained and refined rather than reconstructed from scratch — making **first impressions disproportionately influential**.

## Context

Within Prismatic's threat model, mental models are the **durable substrate** at which sustained epistemic annihilation campaigns ultimately operate. An attacker who succeeds in shaping which mental model the target constructs of some domain — the trustworthiness of a perpetrator, the structure of a financial situation, the topology of a social conflict — has installed a structure that will subsequently be retrieved automatically and applied as default interpretation in countless downstream situations.

The kompendium distinguishes between **belief-level attacks** (changing what the target thinks is true) and **model-level attacks** (changing how the target construes the situation). Belief-level attacks are reversible by counter-evidence; model-level attacks are not, because the model determines what counts as relevant evidence in the first place. EA techniques in the structural-corruption family (EA-1.4) target mental models specifically.

The Decision Engine's design treats subject testimony as **embedded in implicit models** that may themselves require investigation. When systematic patterns appear across many of a subject's statements suggesting a corrupted underlying model — for example, all interpretations of a perpetrator's behavior cohering with an idealized rather than evidence-warranted picture — the platform surfaces the model-level pattern explicitly rather than evaluating individual statements in isolation.

## See Also

- [Schema Theory](/glossary/schema-theory/) — Templates from which models are built
- [Default Mode Network](/glossary/default-mode-network/) — Self-model substrate
- [System 1 / System 2](/glossary/system-1-system-2/) — System 1 retrieves models
- [Cognitive Flexibility](/glossary/cognitive-flexibility/) — Capacity to revise models
- [Neuroplasticity](/glossary/neuroplasticity/) — Mechanism of model installation
- [Kompendium](/kompendium/) — EA technique taxonomy
- [Epistemická anihilace](/glossary/epistemicka-anihilace/) — Threat model

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis/prismatic-platform)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
