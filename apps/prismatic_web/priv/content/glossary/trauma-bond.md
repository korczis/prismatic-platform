+++
title = "Trauma Bond"
weight = 60

[extra]
category = "clinical"
description = "Paradoxical attachment to a perpetrator of harm formed through cycles of intermittent reinforcement and inescapable threat — the dynamic that makes targets defend the source of their damage."
related_terms = ["complex-trauma", "fawn-response", "structural-dissociation", "amygdala", "mirror-neurons", "addiction-recovery"]
author = "Tomáš Korcak (korczis)"
reading_time = "3 min"
word_count = 510
date_created = "2026-04-26"
date_modified = "2026-04-26"
keywords = ["trauma bond", "Stockholm syndrome", "Dutton", "Painter", "betrayal trauma", "intermittent reinforcement", "clinical"]
tags = ["glossary", "epistemic", "kompendium", "clinical"]
quality_score = 82
see_also = ["kompendium", "epistemicka-anihilace"]
image = "/images/sections/glossary.png"
image_alt = "Trauma Bond - glossary"
+++

## Definition

A **trauma bond** is a paradoxical attachment formed between a target of harm and the source of that harm, characterized by the target's experience of strong positive feelings toward the perpetrator that persist alongside (or even because of) the ongoing harm. The construct was formally introduced by Dutton and Painter (1981) to describe attachment dynamics in battered women, drawing on Bowlby's attachment theory and the disorganized-attachment literature. The colloquial "Stockholm syndrome" is a popular but imprecise version of the same phenomenon, originating from the 1973 Norrmalmstorg robbery hostage situation.

Trauma bonds form preferentially under specific conditions: an inescapable or apparently-inescapable situation in which the target's survival or wellbeing depends on the perpetrator; **intermittent reinforcement** in which the perpetrator alternates harm with reward (kindness, attention, relief, gifts), with the unpredictability of reward producing especially strong attachment learning; substantial **power asymmetry**; isolation from alternative attachment figures and external reality-testing; and **engulfment** of the target's identity by the relationship.

The neurobiological substrate is increasingly well-characterized. Intermittent reinforcement schedules engage dopaminergic reward learning more powerfully than predictable reinforcement; the autonomic dysregulation of repeated threat-relief cycles produces opioid-mediated relief responses that the target learns to associate with the perpetrator's attention; the inescapability condition activates dorsal-vagal-mediated submission responses; and the isolation prevents the construction of alternative attachment patterns that would otherwise compete.

Trauma bonds are characteristic of intimate partner violence, cult dynamics, captive situations, parent-child abuse relationships (where they have been called "betrayal trauma" by Freyd), and exploitation situations including human trafficking.

## Context

Within Prismatic's threat model, the trauma bond is one of the **most consequential mechanisms** by which kompendium techniques produce durable target capture. A trauma-bonded target will defend the perpetrator against external concern, minimize harm experienced, attribute responsibility to themselves rather than to the perpetrator, and resist intervention even when intervention is offered. The bond is not weakness or stupidity; it is a predictable physiological and attachment response to specific environmental conditions that the perpetrator has engineered.

For DD and HR-screening purposes, trauma-bond signatures are **diagnostically important** in two directions. In subjects who appear to be perpetrators or beneficiaries of coercive arrangements, the presence of trauma-bonded subordinates is evidence that the relevant arrangements include coercive features. In subjects who present as voluntary participants in arrangements that external evidence suggests are exploitative, trauma-bond indicators in the subject's own self-narrative — defending the perpetrator, minimizing harm, attribution of responsibility to self — should be recognized rather than treated as warrant for the surface narrative.

The Decision Engine treats trauma-bond indicators as **flags requiring elevated investigation** rather than dismissal: the subject's surface narrative is data, but data shaped by the bond, and corroborating external evidence is required for high-confidence conclusions about the underlying relationship.

## Interactive: Intermittent Reinforcement Cycle

The trauma bond is the counterintuitive output of variable-ratio reinforcement: predictable abuse weakens attachment, but abuse cycled with reconciliation strengthens it. The peaks (green) are reconciliation phases — kindness, attention, relief — and the troughs (red) are abuse phases. Adjust cycle frequency, abuse depth, and reconciliation height to see the bond strength curve invert clinical expectation.

<div class="bg-gray-800 rounded-xl border border-gray-700 my-8 p-6" x-data="traumaBond()">
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-4 mb-6">
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Cycle Frequency: <span class="text-indigo-300 font-mono" x-text="frequency"></span>
            </label>
            <input type="range" min="1" max="10" x-model.number="frequency" class="w-full accent-indigo-500" />
            <p class="text-xs text-gray-400 mt-1">Cycles per observed period — variability strengthens the bond</p>
        </div>
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Abuse Depth: <span class="text-rose-300 font-mono" x-text="abuseDepth"></span>
            </label>
            <input type="range" min="0" max="100" x-model.number="abuseDepth" class="w-full accent-rose-500" />
            <p class="text-xs text-gray-400 mt-1">Severity of harm in trough phases</p>
        </div>
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Reconciliation Height: <span class="text-emerald-300 font-mono" x-text="reconHeight"></span>
            </label>
            <input type="range" min="0" max="100" x-model.number="reconHeight" class="w-full accent-emerald-500" />
            <p class="text-xs text-gray-400 mt-1">Intensity of relief/kindness in peak phases</p>
        </div>
    </div>

    <div class="flex flex-wrap gap-2 mb-6">
        <button @click="frequency = 1; abuseDepth = 5; reconHeight = 60" class="px-3 py-1 text-xs bg-emerald-700 text-white rounded-md hover:bg-emerald-600">Healthy Relationship</button>
        <button @click="frequency = 3; abuseDepth = 40; reconHeight = 70" class="px-3 py-1 text-xs bg-amber-700 text-white rounded-md hover:bg-amber-600">Early Trauma Bond</button>
        <button @click="frequency = 6; abuseDepth = 70; reconHeight = 85" class="px-3 py-1 text-xs bg-orange-700 text-white rounded-md hover:bg-orange-600">Established Cycle</button>
        <button @click="frequency = 9; abuseDepth = 95; reconHeight = 95" class="px-3 py-1 text-xs bg-rose-700 text-white rounded-md hover:bg-rose-600">Severe</button>
    </div>

    <div class="grid grid-cols-1 lg:grid-cols-3 gap-4">
        <div class="bg-gray-900 rounded-lg p-4 lg:col-span-2">
            <svg viewBox="0 0 600 280" class="w-full h-64">
                <defs>
                    <clipPath id="reconClip">
                        <rect x="40" y="20" width="540" height="120"/>
                    </clipPath>
                    <clipPath id="abuseClip">
                        <rect x="40" y="140" width="540" height="120"/>
                    </clipPath>
                </defs>
                <line x1="40" y1="140" x2="580" y2="140" stroke="#4b5563" stroke-width="1"/>
                <line x1="40" y1="20" x2="40" y2="260" stroke="#4b5563" stroke-width="1"/>

                <text x="32" y="25" text-anchor="end" fill="#10b981" font-size="9" font-family="ui-monospace,monospace">+100</text>
                <text x="32" y="144" text-anchor="end" fill="#9ca3af" font-size="9" font-family="ui-monospace,monospace">0</text>
                <text x="32" y="262" text-anchor="end" fill="#f43f5e" font-size="9" font-family="ui-monospace,monospace">-100</text>

                <text x="50" y="35" fill="#10b981" font-size="10" font-family="ui-monospace,monospace">RECONCILIATION</text>
                <text x="50" y="258" fill="#f43f5e" font-size="10" font-family="ui-monospace,monospace">ABUSE</text>
                <text x="580" y="155" text-anchor="end" fill="#6b7280" font-size="9" font-family="ui-monospace,monospace">time</text>

                <path :d="reconFill" fill="#10b981" fill-opacity="0.32" clip-path="url(#reconClip)"/>
                <path :d="abuseFill" fill="#f43f5e" fill-opacity="0.32" clip-path="url(#abuseClip)"/>
                <path :d="cyclePath" fill="none" stroke="#a78bfa" stroke-width="2.5"/>
            </svg>
        </div>

        <div class="bg-gray-900 rounded-lg p-4">
            <h4 class="text-sm font-bold mb-3" :class="bondTextClass" x-text="'Bond Strength: ' + bondLabel"></h4>
            <div class="text-3xl font-mono font-bold mb-3" :class="bondTextClass" x-text="bondStrength.toFixed(0)"></div>
            <dl class="space-y-2 text-xs text-gray-300">
                <div>
                    <dt class="text-gray-400">Variability factor</dt>
                    <dd class="font-mono" x-text="variabilityFactor.toFixed(2) + '×'"></dd>
                </div>
                <div>
                    <dt class="text-gray-400">Differential</dt>
                    <dd class="font-mono" x-text="differential.toFixed(0)"></dd>
                </div>
                <div>
                    <dt class="text-gray-400">Reinforcement</dt>
                    <dd class="font-mono text-amber-300" x-text="reinforcementType"></dd>
                </div>
            </dl>
        </div>
    </div>

    <div class="mt-4 text-sm text-gray-300" x-show="bondStrength < 30">
        <span class="text-emerald-400 font-semibold">Stable attachment.</span> Predictable kindness without inescapability — no bond pathology. Subject can leave without paradoxical resistance.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="bondStrength >= 30 && bondStrength < 60">
        <span class="text-amber-400 font-semibold">Trauma bond forming.</span> Intermittent reinforcement engaging dopaminergic learning. Subject begins to defend perpetrator, attribute responsibility to self.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="bondStrength >= 60 && bondStrength < 85">
        <span class="text-orange-400 font-semibold">Established trauma bond.</span> Counterintuitive: deeper abuse with high reconciliation produces stronger attachment than mild predictable harm. The asymmetry IS the mechanism.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="bondStrength >= 85">
        <span class="text-rose-400 font-semibold">Severe trauma bond.</span> Maximal variable-ratio reinforcement. Subject will resist intervention, defend perpetrator under questioning, and minimize harm — surface narrative is data shaped by the bond.
    </div>
</div>

<script>
document.addEventListener('alpine:init', () => {
    Alpine.data('traumaBond', () => ({
        frequency: 3,
        abuseDepth: 40,
        reconHeight: 70,
        get cyclePath() {
            const points = [];
            const step = 2;
            for (let x = 40; x <= 580; x += step) {
                const t = (x - 40) / 540;
                const phase = Math.sin(t * Math.PI * 2 * this.frequency);
                const y = phase >= 0
                    ? 140 - phase * (this.reconHeight * 1.18)
                    : 140 - phase * (this.abuseDepth * 1.18);
                points.push(`${x},${y.toFixed(1)}`);
            }
            return 'M ' + points.join(' L ');
        },
        get abuseFill() {
            return this.cyclePath + ` L 580,140 L 40,140 Z`;
        },
        get reconFill() {
            return this.cyclePath + ` L 580,140 L 40,140 Z`;
        },
        get variabilityFactor() {
            return 1 + (this.frequency / 10) * 1.4;
        },
        get differential() {
            return this.abuseDepth + this.reconHeight;
        },
        get bondStrength() {
            const base = (this.abuseDepth * this.reconHeight) / 100;
            return Math.max(0, Math.min(100, base * this.variabilityFactor * 0.55));
        },
        get bondLabel() {
            if (this.bondStrength < 30) return 'Stable';
            if (this.bondStrength < 60) return 'Forming';
            if (this.bondStrength < 85) return 'Established';
            return 'Severe';
        },
        get bondTextClass() {
            if (this.bondStrength < 30) return 'text-emerald-300';
            if (this.bondStrength < 60) return 'text-amber-300';
            if (this.bondStrength < 85) return 'text-orange-300';
            return 'text-rose-300';
        },
        get reinforcementType() {
            if (this.frequency <= 2) return 'Predictable';
            if (this.frequency <= 5) return 'Variable-ratio';
            return 'High-variance VR';
        }
    }));
});
</script>

## See Also

- [Complex Trauma](@/glossary/complex-trauma.md) — Etiological context
- [Fawn Response](@/glossary/fawn-response.md) — Closely related survival adaptation
- [Structural Dissociation](@/glossary/structural-dissociation.md) — Often co-occurring
- [Amygdala](@/glossary/amygdala.md) — Threat-relief learning
- [Mirror Neurons](@/glossary/mirror-neurons.md) — Mimetic synchrony in bonding
- [Addiction Recovery](@/glossary/addiction-recovery.md) — Shared variable-ratio reinforcement substrate
- [Kompendium](@/kompendium/_index.md) — EA technique taxonomy

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis/prismatic-platform)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](@/developers/_index.md) | [Architecture](@/architecture/_index.md) | [Meet the Creator](@/about/author.md)
