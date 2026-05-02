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

## Interactive: Schema Network

A mental model is a network of concepts (nodes) connected by relations (edges). Adjust **schema coherence** to see how internal consistency strengthens or weakens the binding edges. Adjust **model accuracy vs reality** to see which nodes diverge from the world they purport to represent — and the resulting prediction error.

<div class="bg-gray-800 rounded-xl border border-gray-700 my-8 p-6" x-data="mentalModels()">
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-6">
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Schema Coherence: <span class="text-emerald-300 font-mono" x-text="coherence"></span>
            </label>
            <input type="range" min="0" max="100" x-model.number="coherence" class="w-full accent-emerald-500" />
            <p class="text-xs text-gray-400 mt-1">Internal consistency of the network's relations</p>
        </div>
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Model Accuracy vs Reality: <span class="text-indigo-300 font-mono" x-text="accuracy"></span>
            </label>
            <input type="range" min="0" max="100" x-model.number="accuracy" class="w-full accent-indigo-500" />
            <p class="text-xs text-gray-400 mt-1">How well the model corresponds to the external world</p>
        </div>
    </div>

    <div class="flex flex-wrap gap-2 mb-6">
        <button @click="coherence = 90; accuracy = 90" class="px-3 py-1 text-xs bg-emerald-700 text-white rounded-md hover:bg-emerald-600">Coherent &amp; Accurate</button>
        <button @click="coherence = 90; accuracy = 20" class="px-3 py-1 text-xs bg-rose-700 text-white rounded-md hover:bg-rose-600">Coherent but Wrong (delusional)</button>
        <button @click="coherence = 25; accuracy = 60" class="px-3 py-1 text-xs bg-amber-700 text-white rounded-md hover:bg-amber-600">Incoherent</button>
        <button @click="coherence = 85; accuracy = 15" class="px-3 py-1 text-xs bg-rose-700 text-white rounded-md hover:bg-rose-600">Adversarial Schema Substitution (EA-1.4)</button>
    </div>

    <div class="bg-gray-900 rounded-lg p-4">
        <svg viewBox="0 0 600 300" class="w-full h-72">
            <template x-for="edge in edges" :key="edge.id">
                <line :x1="nodes[edge.from].x" :y1="nodes[edge.from].y" :x2="nodes[edge.to].x" :y2="nodes[edge.to].y" :stroke="edgeColor" :stroke-width="edgeWidth" stroke-opacity="0.85"/>
            </template>
            <template x-for="(node, idx) in nodes" :key="idx">
                <g>
                    <circle :cx="node.x" :cy="node.y" r="26" :fill="nodeFill(idx)" stroke="#f3f4f6" stroke-width="2"/>
                    <text :x="node.x" :y="node.y + 4" fill="#f9fafb" font-size="10" font-family="ui-monospace,monospace" text-anchor="middle" x-text="node.label"></text>
                </g>
            </template>
            <text x="10" y="290" fill="#9ca3af" font-size="11" font-family="ui-monospace,monospace">
                Prediction error: <tspan :fill="predictionError > 50 ? '#f43f5e' : predictionError > 25 ? '#f59e0b' : '#10b981'" font-weight="700" x-text="predictionError.toFixed(0) + '%'"></tspan>
            </text>
        </svg>
    </div>

    <div class="mt-4 text-sm text-gray-300" x-show="coherence >= 65 && accuracy >= 65">
        <span class="text-emerald-400 font-semibold">Healthy model.</span> Concepts cohere internally and the structure tracks reality. Predictions succeed; revision is parsimonious when warranted.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="coherence >= 65 && accuracy < 35">
        <span class="text-rose-400 font-semibold">Coherent but wrong.</span> The structure binds tightly to itself, not to the world — the most dangerous failure mode. Counter-evidence is rejected as not-fitting rather than as model-disconfirming. Hallmark of installed adversarial schemas.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="coherence < 35">
        <span class="text-amber-400 font-semibold">Incoherent model.</span> Edges thin and fragmented; the model cannot generate stable predictions. Reasoning is local and ad hoc.
    </div>
</div>

<script>
document.addEventListener('alpine:init', () => {
    Alpine.data('mentalModels', () => ({
        coherence: 75,
        accuracy: 75,
        nodes: [
            { x: 100, y: 70, label: 'Self' },
            { x: 300, y: 50, label: 'Other' },
            { x: 500, y: 80, label: 'World' },
            { x: 150, y: 200, label: 'Goal' },
            { x: 350, y: 220, label: 'Action' },
            { x: 520, y: 200, label: 'Outcome' }
        ],
        edges: [
            { id: 1, from: 0, to: 1 },
            { id: 2, from: 1, to: 2 },
            { id: 3, from: 0, to: 3 },
            { id: 4, from: 3, to: 4 },
            { id: 5, from: 4, to: 5 },
            { id: 6, from: 2, to: 5 },
            { id: 7, from: 1, to: 4 }
        ],
        get edgeWidth() { return 1 + (this.coherence / 100) * 5; },
        get edgeColor() {
            if (this.coherence >= 65) return '#10b981';
            if (this.coherence >= 35) return '#f59e0b';
            return '#f43f5e';
        },
        nodeFill(idx) {
            const corruptIndices = [1, 2, 5];
            if (this.accuracy < 40 && corruptIndices.includes(idx)) return '#9f1239';
            if (this.accuracy < 65 && idx === 1) return '#92400e';
            return '#1e3a8a';
        },
        get predictionError() {
            const incoherencePenalty = (100 - this.coherence) * 0.3;
            const inaccuracyPenalty = (100 - this.accuracy) * 0.7;
            return Math.max(0, Math.min(100, incoherencePenalty + inaccuracyPenalty));
        }
    }));
});
</script>

## See Also

- [Schema Theory](@/glossary/schema-theory.md) — Templates from which models are built
- [Default Mode Network](@/glossary/default-mode-network.md) — Self-model substrate
- [System 1 / System 2](@/glossary/system-1-system-2.md) — System 1 retrieves models
- [Cognitive Flexibility](@/glossary/cognitive-flexibility.md) — Capacity to revise models
- [Neuroplasticity](@/glossary/neuroplasticity.md) — Mechanism of model installation
- [Kompendium](@/kompendium/_index.md) — EA technique taxonomy
- [Epistemická anihilace](@/glossary/epistemicka-anihilace.md) — Threat model

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis/prismatic-platform)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](@/developers/_index.md) | [Architecture](@/architecture/_index.md) | [Meet the Creator](@/about/author.md)
