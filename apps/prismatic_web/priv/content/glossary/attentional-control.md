+++
title = "Attentional Control"
weight = 60

[extra]
category = "epistemic"
description = "The capacity to direct attention according to internal priorities rather than stimulus salience — the principal selection mechanism whose failure permits adversarial inputs to capture cognitive bandwidth."
related_terms = ["dorsolateral-pfc", "anterior-cingulate", "cognitive-load", "inhibitory-control", "sustained-attention", "system-1-system-2"]
author = "Tomáš Korcak (korczis)"
reading_time = "3 min"
word_count = 510
date_created = "2026-04-26"
date_modified = "2026-04-26"
keywords = ["attentional control", "top-down attention", "selective attention", "Posner", "frontoparietal", "epistemic"]
tags = ["glossary", "epistemic", "kompendium", "cognitive-science"]
quality_score = 82
see_also = ["kompendium", "epistemicka-anihilace"]
image = "/images/sections/glossary.png"
image_alt = "Attentional Control - glossary"
+++

## Definition

**Attentional control** is the capacity to direct attention according to internal priorities — task goals, current intentions, abstract relevance — rather than passively following stimulus salience. The construct corresponds to what Posner termed the **executive attention network** (anchored in anterior cingulate and lateral prefrontal cortex) and what subsequent literature describes as the dorsal frontoparietal control network operating in opposition to the ventral attention network (which is more reflexively engaged by salient stimuli).

Operationally, attentional control comprises several dissociable components: **attentional engagement** (allocating resources to a target), **attentional disengagement** (releasing from a current target so attention can move), **resistance to distraction** (suppressing competing inputs), and **flexible reallocation** (shifting among targets in response to changing demands). These components dissociate in patients with various lesion profiles and in conditions such as ADHD (where disengagement and resistance to distraction are most affected) and autism spectrum (where reallocation is selectively impaired in some paradigms).

The neural mechanism centers on **biased competition**: posterior sensory cortices represent multiple inputs in parallel with mutual inhibition, and frontoparietal control signals bias the competition in favor of the goal-relevant input. The control signal is sustained as long as the goal is active; when control fails, sensory cortices revert to salience-driven competition in which the most physically distinctive or affectively-charged input wins by default.

## Context

Within Prismatic's threat model, attentional control is the **gating mechanism** through which all higher epistemic processing must be supplied with input. If attention is captured by stimuli that the manipulator has engineered to be salient (high-affect, novel, conflict-evoking, fear-inducing), then whatever evidence would be needed to detect the manipulation is never selected for processing in the first place — the failure occurs before any deliberation could engage with it.

Many kompendium techniques operate at this level. **Distraction techniques** (EA-1.3 family) generate competing salient stimuli that displace task-relevant attention; **affect-loaded inputs** (EA-2.x family) exploit the priority that affectively-charged content has in the salience computation; **information saturation** (EA-1.1 family) overwhelms control capacity until salience-driven selection becomes the only available mode. Each operates upstream of the cognitive functions that would, in their absence, detect the corruption.

The Decision Engine treats attention-state proxies as **explicit calibration inputs**: extended sessions, high-density information environments, multitasking contexts, and time-pressure conditions all signal compromised attentional control and produce confidence downweighting in resulting decisions. Platform UX design follows control-supportive principles: progressive disclosure rather than information dumps, explicit foregrounding of decision-critical elements, removal of decorative salience competitors, and pacing that protects control capacity.

## Interactive: Biased Competition

Posterior sensory cortices represent goal-relevant and salience-driven inputs in parallel with mutual inhibition. Frontoparietal control signals bias the competition. When control is high, the goal wins; when control collapses, the most physically distinctive or affectively-charged input wins by default. Adjust the sliders or click a kompendium attack preset.

<div class="bg-gray-800 rounded-xl border border-gray-700 my-8 p-6" x-data="attentionalControl()">
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-6">
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Frontoparietal Control Signal: <span class="text-indigo-300 font-mono" x-text="control"></span>
            </label>
            <input type="range" min="0" max="100" x-model.number="control" class="w-full accent-indigo-500" />
            <p class="text-xs text-gray-400 mt-1">Top-down bias toward the goal-relevant input</p>
        </div>
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Distractor Salience: <span class="text-rose-300 font-mono" x-text="salience"></span>
            </label>
            <input type="range" min="0" max="100" x-model.number="salience" class="w-full accent-rose-500" />
            <p class="text-xs text-gray-400 mt-1">Physical/affective intensity of the competing input</p>
        </div>
    </div>

    <div class="flex flex-wrap gap-2 mb-6">
        <button @click="control = 80; salience = 20" class="px-3 py-1 text-xs bg-gray-700 text-white rounded-md hover:bg-gray-600">Baseline (rested)</button>
        <button @click="control = 35; salience = 85" class="px-3 py-1 text-xs bg-rose-700 text-white rounded-md hover:bg-rose-600">Distraction (EA-1.3)</button>
        <button @click="control = 30; salience = 90" class="px-3 py-1 text-xs bg-rose-700 text-white rounded-md hover:bg-rose-600">Affect-loaded (EA-2.x)</button>
        <button @click="control = 15; salience = 75" class="px-3 py-1 text-xs bg-rose-700 text-white rounded-md hover:bg-rose-600">Saturation (EA-1.1)</button>
    </div>

    <div class="bg-gray-900 rounded-lg p-4">
        <svg viewBox="0 0 600 220" class="w-full h-48">
            <defs>
                <linearGradient id="goalGrad" x1="0" y1="0" x2="1" y2="0">
                    <stop offset="0%" stop-color="#10b981" stop-opacity="0.85"/>
                    <stop offset="100%" stop-color="#10b981" stop-opacity="0.4"/>
                </linearGradient>
                <linearGradient id="distGrad" x1="0" y1="0" x2="1" y2="0">
                    <stop offset="0%" stop-color="#f43f5e" stop-opacity="0.85"/>
                    <stop offset="100%" stop-color="#f43f5e" stop-opacity="0.4"/>
                </linearGradient>
            </defs>
            <text x="10" y="20" fill="#9ca3af" font-size="12" font-family="ui-monospace,monospace">Goal-relevant input (biased by control)</text>
            <rect x="10" y="35" width="580" height="36" fill="#111827" stroke="#374151"/>
            <rect x="10" y="35" :width="goalActivation * 5.8" height="36" fill="url(#goalGrad)"/>
            <text :x="goalActivation * 5.8 + 18" y="58" fill="#10b981" font-size="14" font-family="ui-monospace,monospace" x-text="goalActivation.toFixed(0)"></text>

            <text x="10" y="105" fill="#9ca3af" font-size="12" font-family="ui-monospace,monospace">Distractor input (raw salience minus mutual inhibition)</text>
            <rect x="10" y="120" width="580" height="36" fill="#111827" stroke="#374151"/>
            <rect x="10" y="120" :width="distractorActivation * 5.8" height="36" fill="url(#distGrad)"/>
            <text :x="distractorActivation * 5.8 + 18" y="143" fill="#f43f5e" font-size="14" font-family="ui-monospace,monospace" x-text="distractorActivation.toFixed(0)"></text>

            <text x="10" y="195" fill="#d1d5db" font-size="14" font-family="ui-monospace,monospace">
                Winner: <tspan :fill="winner === 'goal' ? '#10b981' : '#f43f5e'" font-weight="700" x-text="winnerLabel"></tspan>
            </text>
        </svg>
    </div>

    <div class="mt-4 text-sm text-gray-300" x-show="winner === 'distractor'">
        <span class="text-rose-400 font-semibold">Control failed.</span> The salience-driven input captured attention before the executive network could bias toward the goal. Whatever evidence would have detected the manipulation was never selected for processing.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="winner === 'goal'">
        <span class="text-emerald-400 font-semibold">Control held.</span> Frontoparietal bias dominated the competition. The goal-relevant input was processed despite the distractor.
    </div>
</div>

<script>
document.addEventListener('alpine:init', () => {
    Alpine.data('attentionalControl', () => ({
        control: 70,
        salience: 30,
        get goalActivation() { return Math.max(0, Math.min(100, this.control * 0.9 + 10 - this.salience * 0.25)); },
        get distractorActivation() { return Math.max(0, Math.min(100, this.salience - this.control * 0.4)); },
        get winner() { return this.goalActivation >= this.distractorActivation ? 'goal' : 'distractor'; },
        get winnerLabel() { return this.winner === 'goal' ? 'Goal-relevant input' : 'Distractor (control failure)'; }
    }));
});
</script>

## See Also

- [Dorsolateral PFC](@/glossary/dorsolateral-pfc.md) — Control signal source
- [Anterior Cingulate](@/glossary/anterior-cingulate.md) — Control recruitment
- [Cognitive Load](@/glossary/cognitive-load.md) — Saturates control
- [Inhibitory Control](@/glossary/inhibitory-control.md) — Sister executive function
- [Sustained Attention](@/glossary/sustained-attention.md) — Time-extended control
- [System 1 / System 2](@/glossary/system-1-system-2.md) — System 2 requires controlled attention
- [Kompendium](@/kompendium/_index.md) — EA technique taxonomy

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis/prismatic-platform)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](@/developers/_index.md) | [Architecture](@/architecture/_index.md) | [Meet the Creator](@/about/author.md)
