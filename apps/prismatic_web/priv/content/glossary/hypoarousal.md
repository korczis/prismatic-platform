+++
title = "Hypoarousal"
weight = 60

[extra]
category = "clinical"
description = "Dorsal-vagal-dominant dysregulated state characterized by emotional numbing, dissociation, depressed cognition, and behavioral immobilization — the below-window response that adversarial techniques exploit when hyperarousal-recruitment is insufficient."
related_terms = ["window-of-tolerance", "hyperarousal", "tonic-immobility", "dissociative-spectrum", "polyvagal-theory", "trauma-spectrum"]
author = "Tomáš Korcak (korczis)"
reading_time = "3 min"
word_count = 505
date_created = "2026-04-26"
date_modified = "2026-04-26"
keywords = ["hypoarousal", "freeze response", "shutdown", "emotional numbing", "dissociation", "dorsal vagal", "clinical"]
tags = ["glossary", "epistemic", "kompendium", "clinical"]
quality_score = 82
see_also = ["kompendium", "epistemicka-anihilace"]
image = "/images/sections/glossary.png"
image_alt = "Hypoarousal - glossary"
+++

## Definition

**Hypoarousal** is a dorsal-vagal-dominant dysregulated state characterized by autonomic and behavioral underactivation — the opposite zone from hyperarousal in the window-of-tolerance framework. The hypoarousal phenotype includes emotional numbing, depersonalization and derealization, slowed cognition, attenuated affect, social withdrawal, motor inhibition (up to and including tonic immobility), and characteristic autonomic signatures: bradycardia, hypotension, reduced muscle tone, pupillary changes, and the freeze-shutdown profile that polyvagal theory attributes to the phylogenetically ancient unmyelinated vagal pathway.

Hypoarousal is more difficult to recognize than hyperarousal. The hyperaroused subject is visibly distressed and behaviorally activated; the hypoaroused subject may appear calm or even composed while internally shut down. Clinically, the phenotype overlaps with depression (with which it is frequently comorbid), with dissociative disorders (depersonalization, derealization, dissociative numbing), and with the **dissociative subtype of PTSD** identified by Lanius and colleagues — a recognized DSM-5 specifier characterized by depersonalization or derealization symptoms predominating over the more typical hyperarousal-and-intrusion phenotype.

Neurobiologically, the dissociative subtype shows characteristic patterns: anterior insula hypoactivity (reduced interoceptive engagement), prefrontal hyperactivity (over-regulation of limbic responses to the point of suppression), and altered default-mode-network connectivity. The autonomic signature involves dorsal-vagal dominance — heart rate decrease in response to stressors that would produce increase in regulated subjects, characteristic respiratory patterns, and cold extremities reflecting peripheral vasoconstriction with reduced cardiovascular drive.

## Context

Within Prismatic's threat model, hypoarousal is the **below-window dysregulated state** that adversarial techniques exploit when sustained hyperarousal is metabolically unsustainable. The transition from hyperarousal to hypoarousal in trauma exposure — sometimes within a single episode, more commonly across the chronic course — is well-documented: the initial sympathetic response gives way to dorsal-vagal shutdown when escape is impossible and survival requires energy conservation rather than mobilization.

For epistemic-annihilation campaigns, hypoarousal in the target is in some ways the **more dangerous** state. The hyperaroused target is visibly resisting; the hypoaroused target has stopped resisting because resistance has been physiologically taken offline. Compliance under hypoarousal can be mistaken — by the target themselves, by external observers, and by any subsequent forensic reconstruction — as voluntary agreement or genuine endorsement, when in fact it reflects collapsed autonomic regulation.

The Decision Engine treats indicators of hypoarousal — flat affect inconsistent with content, reported numbing, dissociative features, autobiographical inaccessibility — as **flagged conditions** that require explicit clinical assessment rather than face-value testimony interpretation. Documents and decisions produced from subjects in plausibly hypoaroused states should not be assumed to represent the subject's integrated judgment.

## Interactive: Dorsal Vagal Shutdown

When perceived inescapability rises beyond a threshold, the system disengages the sympathetic mobilization response and falls into dorsal-vagal shutdown — metabolic rate, muscle tone, and engagement collapse together below the window-of-tolerance floor. Adjust inescapability to drive the curve, or click a preset to land at a clinically recognizable state.

<div class="bg-gray-800 rounded-xl border border-gray-700 my-8 p-6" x-data="hypoarousalCurve()">
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-6">
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Perceived Inescapability: <span class="text-blue-300 font-mono" x-text="inescape"></span>
            </label>
            <input type="range" min="0" max="100" x-model.number="inescape" class="w-full accent-blue-500" />
            <p class="text-xs text-gray-400 mt-1">Threat appraisal weighted by lack of available escape routes</p>
        </div>
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Sympathetic Reserve: <span class="text-amber-300 font-mono" x-text="reserve"></span>
            </label>
            <input type="range" min="0" max="100" x-model.number="reserve" class="w-full accent-amber-500" />
            <p class="text-xs text-gray-400 mt-1">Available metabolic capacity for fight-or-flight mobilization</p>
        </div>
    </div>

    <div class="flex flex-wrap gap-2 mb-6">
        <button @click="inescape = 15; reserve = 80" class="px-3 py-1 text-xs bg-gray-700 text-white rounded-md hover:bg-gray-600">Baseline</button>
        <button @click="inescape = 45; reserve = 55" class="px-3 py-1 text-xs bg-blue-700 text-white rounded-md hover:bg-blue-600">Mild Withdrawal</button>
        <button @click="inescape = 75; reserve = 30" class="px-3 py-1 text-xs bg-blue-700 text-white rounded-md hover:bg-blue-600">Dissociative</button>
        <button @click="inescape = 95; reserve = 10" class="px-3 py-1 text-xs bg-blue-700 text-white rounded-md hover:bg-blue-600">Tonic Immobility</button>
    </div>

    <div class="bg-gray-900 rounded-lg p-4">
        <svg viewBox="0 0 600 260" class="w-full h-64">
            <text x="10" y="18" fill="#9ca3af" font-size="11" font-family="ui-monospace,monospace">Window-of-tolerance floor</text>
            <line x1="10" y1="60" x2="590" y2="60" stroke="#3b82f6" stroke-width="1" stroke-dasharray="6 4" opacity="0.6"/>

            <text x="10" y="80" fill="#9ca3af" font-size="11" font-family="ui-monospace,monospace">Metabolic Rate</text>
            <rect x="10" y="88" width="580" height="22" fill="#111827" stroke="#374151"/>
            <rect x="10" y="88" :width="capacity * 5.8" height="22" :fill="collapse ? '#3b82f6' : '#10b981'"/>
            <text :x="capacity * 5.8 + 14" y="105" fill="#f3f4f6" font-size="12" font-family="ui-monospace,monospace" x-text="capacity.toFixed(0)"></text>

            <text x="10" y="130" fill="#9ca3af" font-size="11" font-family="ui-monospace,monospace">Muscle Tone</text>
            <rect x="10" y="138" width="580" height="22" fill="#111827" stroke="#374151"/>
            <rect x="10" y="138" :width="capacity * 5.8" height="22" :fill="collapse ? '#3b82f6' : '#10b981'"/>
            <text :x="capacity * 5.8 + 14" y="155" fill="#f3f4f6" font-size="12" font-family="ui-monospace,monospace" x-text="capacity.toFixed(0)"></text>

            <text x="10" y="180" fill="#9ca3af" font-size="11" font-family="ui-monospace,monospace">Social Engagement</text>
            <rect x="10" y="188" width="580" height="22" fill="#111827" stroke="#374151"/>
            <rect x="10" y="188" :width="capacity * 5.8" height="22" :fill="collapse ? '#3b82f6' : '#10b981'"/>
            <text :x="capacity * 5.8 + 14" y="205" fill="#f3f4f6" font-size="12" font-family="ui-monospace,monospace" x-text="capacity.toFixed(0)"></text>

            <text x="10" y="240" fill="#d1d5db" font-size="14" font-family="ui-monospace,monospace">
                State: <tspan :fill="collapse ? '#3b82f6' : '#10b981'" font-weight="700" x-text="stateLabel"></tspan>
            </text>
        </svg>
    </div>

    <div class="mt-4 text-sm text-gray-300" x-show="collapse">
        <span class="text-blue-400 font-semibold">Below-window shutdown.</span> Dorsal-vagal dominance has taken active defense offline. Compliance under this state can be misread — by the subject and by external observers — as voluntary agreement when it reflects collapsed regulation.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="!collapse">
        <span class="text-emerald-400 font-semibold">Mobilized regulation.</span> Sympathetic reserve remains available. Integrated cognition and active defense are still on the table.
    </div>
</div>

<script>
document.addEventListener('alpine:init', () => {
    Alpine.data('hypoarousalCurve', () => ({
        inescape: 30,
        reserve: 70,
        get capacity() { return Math.max(5, Math.min(100, 100 - this.inescape * 1.0 + this.reserve * 0.3)); },
        get collapse() { return this.capacity < 40; },
        get stateLabel() { return this.collapse ? 'Hypoarousal (below floor)' : 'Within window of tolerance'; }
    }));
});
</script>

## See Also

- [Window of Tolerance](@/glossary/window-of-tolerance.md) — Hypoarousal is below-window
- [Hyperarousal](@/glossary/hyperarousal.md) — Above-window dysregulation
- [Tonic Immobility](@/glossary/tonic-immobility.md) — Severe hypoarousal
- [Dissociative Spectrum](@/glossary/dissociative-spectrum.md) — Phenomenology
- [Polyvagal Theory](@/glossary/polyvagal-theory.md) — Autonomic framework
- [Trauma Spectrum](@/glossary/trauma-spectrum.md) — Clinical context
- [Kompendium](@/kompendium/_index.md) — EA technique taxonomy

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis/prismatic-platform)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](@/developers/_index.md) | [Architecture](@/architecture/_index.md) | [Meet the Creator](@/about/author.md)
