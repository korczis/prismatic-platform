+++
title = "Proprioception"
weight = 60

[extra]
category = "neuroscience"
description = "The perception of body position, movement, and force — distinct from interoception, supporting motor control, embodied self-localization, and the felt sense of agency exploited by certain dissociative-induction techniques."
related_terms = ["interoception", "insula", "default-mode-network", "structural-dissociation", "trauma-spectrum", "tonic-immobility"]
author = "Tomáš Korcak (korczis)"
reading_time = "3 min"
word_count = 505
date_created = "2026-04-26"
date_modified = "2026-04-26"
keywords = ["proprioception", "kinesthesis", "body schema", "joint position sense", "embodiment", "neuroscience"]
tags = ["glossary", "epistemic", "kompendium", "neuroscience"]
quality_score = 82
see_also = ["kompendium", "epistemicka-anihilace"]
image = "/images/sections/glossary.png"
image_alt = "Proprioception - glossary"
+++

## Definition

**Proprioception** — sometimes termed kinesthesis when the dynamic component is emphasized — is the perception of the position, orientation, and movement of body segments in space, and the forces being applied to and by them. The peripheral substrate comprises specialized mechanoreceptors: **muscle spindles** (signaling muscle length and rate of change), **Golgi tendon organs** (signaling muscular force), **joint receptors** (signaling joint angle near end-range), and contributions from cutaneous mechanoreceptors. These signals ascend the dorsal column–medial lemniscus pathway to the ventral posterior nucleus of the thalamus, then to **primary somatosensory cortex** (S1, BA 3a in particular) and the **posterior parietal cortex**.

Proprioception underwrites the **body schema** — the implicit, dynamic, action-relevant representation of body configuration that allows skilled movement without continuous attentional monitoring. The body schema is dissociable from the **body image** — the explicit perceptual and conceptual representation of one's body. The two dissociate clinically: deafferentation patients (peripheral proprioceptive loss, e.g., Ian Waterman) preserve body image but lose body schema, with corresponding catastrophic motor impairment partially compensated by visual control.

Proprioception is also implicated in the felt **sense of agency** and **sense of body ownership** — the experiences that this hand is mine and that I am the source of its movement. The rubber hand illusion and full-body illusions demonstrate the malleability of these constructs: when proprioceptive and visual signals are placed in controlled conflict, body ownership migrates to artificial limbs or virtual avatars.

## Context

Within Prismatic, proprioception is relevant to threat-modeling in a narrower but specific way. Severe dissociative states — including those induced by sustained trauma exposure or extreme manipulative pressure (kompendium EA-3.x existential family) — frequently produce disturbances of proprioceptive integration: depersonalization (felt detachment from the body), out-of-body experiences, somatosensory amnesia, and the tonic-immobility-related collapse of integrated body schema.

These disturbances matter epistemically because the body schema is one anchor of integrated self-experience: when proprioceptive integration fails, the substrate for coherent autobiographical reasoning is partially compromised. Operators or subjects reporting current proprioceptive disturbance — derealization, dissociative symptoms, body-schema disruption — are in states where epistemic warrant is reduced.

The Decision Engine treats reported proprioceptive disturbance as a **categorical confidence-suspending signal** in operator self-evaluation: decisions made during such episodes should be deferred or independently reviewed. Clinical-referral pathways are surfaced when subject behavioral histories suggest sustained proprioceptive disturbance consistent with severe dissociative spectrum involvement.

## Interactive: Body Schema Drift

The body schema is the implicit, action-relevant map of where the limbs are. Proprioceptive accuracy keeps the schema aligned with the true pose; degraded accuracy lets it drift. Move the accuracy slider, then nudge individual limbs. The figure visualizes the felt pose against the target pose. Severe dissociative or adversarial-induced disruption can collapse the schema entirely.

<div class="bg-gray-800 rounded-xl border border-gray-700 my-8 p-6" x-data="proprioception()">
    <div class="mb-6">
        <label class="block text-sm font-medium text-gray-300 mb-2">
            Proprioceptive Accuracy: <span class="text-emerald-300 font-mono" x-text="accuracy + '%'"></span>
        </label>
        <input type="range" min="0" max="100" x-model.number="accuracy" class="w-full accent-emerald-500" />
        <p class="text-xs text-gray-400 mt-1">Strength of dorsal-column-medial-lemniscus signal — gates how much per-limb drift propagates to the schema</p>
    </div>

    <div class="grid grid-cols-2 lg:grid-cols-4 gap-4 mb-6">
        <div>
            <label class="block text-xs text-gray-400 mb-1">Left Arm Drift: <span class="text-rose-300 font-mono" x-text="leftArm + '°'"></span></label>
            <input type="range" min="-45" max="45" x-model.number="leftArm" class="w-full accent-rose-500" />
        </div>
        <div>
            <label class="block text-xs text-gray-400 mb-1">Right Arm Drift: <span class="text-rose-300 font-mono" x-text="rightArm + '°'"></span></label>
            <input type="range" min="-45" max="45" x-model.number="rightArm" class="w-full accent-rose-500" />
        </div>
        <div>
            <label class="block text-xs text-gray-400 mb-1">Left Leg Drift: <span class="text-rose-300 font-mono" x-text="leftLeg + '°'"></span></label>
            <input type="range" min="-30" max="30" x-model.number="leftLeg" class="w-full accent-rose-500" />
        </div>
        <div>
            <label class="block text-xs text-gray-400 mb-1">Right Leg Drift: <span class="text-rose-300 font-mono" x-text="rightLeg + '°'"></span></label>
            <input type="range" min="-30" max="30" x-model.number="rightLeg" class="w-full accent-rose-500" />
        </div>
    </div>

    <div class="flex flex-wrap gap-2 mb-6">
        <button @click="accuracy = 95; leftArm = 0; rightArm = 0; leftLeg = 0; rightLeg = 0" class="px-3 py-1 text-xs bg-emerald-700 text-white rounded-md hover:bg-emerald-600">Calibrated</button>
        <button @click="accuracy = 70; leftArm = 8; rightArm = -5; leftLeg = 4; rightLeg = -3" class="px-3 py-1 text-xs bg-amber-700 text-white rounded-md hover:bg-amber-600">Mild Drift</button>
        <button @click="accuracy = 40; leftArm = 25; rightArm = -20; leftLeg = 15; rightLeg = -12" class="px-3 py-1 text-xs bg-orange-700 text-white rounded-md hover:bg-orange-600">Disrupted (After-effect)</button>
        <button @click="accuracy = 15; leftArm = 38; rightArm = -32; leftLeg = 22; rightLeg = -25" class="px-3 py-1 text-xs bg-purple-700 text-white rounded-md hover:bg-purple-600">Adversarial Disruption (EA-3.x)</button>
    </div>

    <div class="grid grid-cols-1 lg:grid-cols-3 gap-4">
        <div class="bg-gray-900 rounded-lg p-4 lg:col-span-2">
            <svg viewBox="0 0 400 320" class="w-full h-72">
                <text x="100" y="20" fill="#10b981" font-size="11" font-family="ui-monospace,monospace" text-anchor="middle">TARGET POSE</text>
                <circle cx="100" cy="50" r="14" fill="none" stroke="#10b981" stroke-width="2" stroke-dasharray="4 3"/>
                <line x1="100" y1="64" x2="100" y2="160" stroke="#10b981" stroke-width="2" stroke-dasharray="4 3"/>
                <line x1="100" y1="90" x2="60" y2="140" stroke="#10b981" stroke-width="2" stroke-dasharray="4 3"/>
                <line x1="100" y1="90" x2="140" y2="140" stroke="#10b981" stroke-width="2" stroke-dasharray="4 3"/>
                <line x1="100" y1="160" x2="80" y2="240" stroke="#10b981" stroke-width="2" stroke-dasharray="4 3"/>
                <line x1="100" y1="160" x2="120" y2="240" stroke="#10b981" stroke-width="2" stroke-dasharray="4 3"/>

                <text x="290" y="20" :fill="errorZone === 'low' ? '#10b981' : errorZone === 'mid' ? '#fb923c' : '#a855f7'" font-size="11" font-family="ui-monospace,monospace" text-anchor="middle">FELT POSE (drifted)</text>
                <circle cx="290" cy="50" r="14" fill="none" :stroke="errorZone === 'low' ? '#10b981' : errorZone === 'mid' ? '#fb923c' : '#a855f7'" stroke-width="2"/>
                <line x1="290" y1="64" x2="290" y2="160" :stroke="errorZone === 'low' ? '#10b981' : errorZone === 'mid' ? '#fb923c' : '#a855f7'" stroke-width="2"/>
                <line x1="290" y1="90" :x2="leftArmEndX" :y2="leftArmEndY" :stroke="errorZone === 'low' ? '#10b981' : errorZone === 'mid' ? '#fb923c' : '#a855f7'" stroke-width="2"/>
                <line x1="290" y1="90" :x2="rightArmEndX" :y2="rightArmEndY" :stroke="errorZone === 'low' ? '#10b981' : errorZone === 'mid' ? '#fb923c' : '#a855f7'" stroke-width="2"/>
                <line x1="290" y1="160" :x2="leftLegEndX" :y2="leftLegEndY" :stroke="errorZone === 'low' ? '#10b981' : errorZone === 'mid' ? '#fb923c' : '#a855f7'" stroke-width="2"/>
                <line x1="290" y1="160" :x2="rightLegEndX" :y2="rightLegEndY" :stroke="errorZone === 'low' ? '#10b981' : errorZone === 'mid' ? '#fb923c' : '#a855f7'" stroke-width="2"/>

                <text x="200" y="305" fill="#9ca3af" font-size="10" font-family="ui-monospace,monospace" text-anchor="middle">Per-limb drift attenuated by accuracy gain (S1/posterior parietal)</text>
            </svg>
        </div>
        <div class="bg-gray-900 rounded-lg p-4">
            <h4 class="text-xs text-gray-400 mb-3 font-mono uppercase tracking-wider">Schema State</h4>
            <dl class="space-y-3 text-xs text-gray-300">
                <div>
                    <dt class="text-gray-400">Position Error</dt>
                    <dd class="font-mono text-base" :class="errorZone === 'low' ? 'text-emerald-300' : errorZone === 'mid' ? 'text-orange-300' : 'text-purple-300'" x-text="positionError.toFixed(1) + '°'"></dd>
                </div>
                <div>
                    <dt class="text-gray-400">Body Schema</dt>
                    <dd class="font-mono" :class="errorZone === 'low' ? 'text-emerald-300' : errorZone === 'mid' ? 'text-orange-300' : 'text-purple-300'" x-text="schemaLabel"></dd>
                </div>
                <div>
                    <dt class="text-gray-400">Sense of Agency</dt>
                    <dd class="font-mono" x-text="agencyLabel"></dd>
                </div>
                <div class="pt-2 border-t border-gray-700">
                    <dt class="text-gray-400">Epistemic Warrant</dt>
                    <dd class="font-mono" :class="errorZone === 'low' ? 'text-emerald-300' : errorZone === 'mid' ? 'text-orange-300' : 'text-purple-300'" x-text="warrantLabel"></dd>
                </div>
            </dl>
        </div>
    </div>

    <div class="mt-4 text-sm text-gray-300" x-show="errorZone === 'low'">
        <span class="text-emerald-400 font-semibold">Schema integrated.</span> Felt pose tracks the target. The body schema can support skilled action without continuous attentional monitoring; integrated self-experience is intact.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="errorZone === 'mid'">
        <span class="text-orange-400 font-semibold">Mild schema drift.</span> Compatible with after-effects (post-vibration, post-immersion) or fatigue. Vision-mediated correction is still possible; epistemic operations should be paced.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="errorZone === 'high'">
        <span class="text-purple-400 font-semibold">Schema disrupted.</span> Depersonalization, derealization, or out-of-body presentation. The substrate of integrated autobiographical reasoning is partially offline; decisions made in this state require independent review.
    </div>
</div>

<script>
document.addEventListener('alpine:init', () => {
    Alpine.data('proprioception', () => ({
        accuracy: 90,
        leftArm: 0,
        rightArm: 0,
        leftLeg: 0,
        rightLeg: 0,
        get gain() { return 1 - this.accuracy / 100; },
        get effLeftArm() { return this.leftArm * this.gain; },
        get effRightArm() { return this.rightArm * this.gain; },
        get effLeftLeg() { return this.leftLeg * this.gain; },
        get effRightLeg() { return this.rightLeg * this.gain; },
        get leftArmEndX() { return 290 + Math.cos((180 + 50 + this.effLeftArm) * Math.PI / 180) * 60; },
        get leftArmEndY() { return 90 - Math.sin((180 + 50 + this.effLeftArm) * Math.PI / 180) * 60; },
        get rightArmEndX() { return 290 + Math.cos((-50 + this.effRightArm) * Math.PI / 180) * 60; },
        get rightArmEndY() { return 90 - Math.sin((-50 + this.effRightArm) * Math.PI / 180) * 60; },
        get leftLegEndX() { return 290 + Math.cos((180 + 75 + this.effLeftLeg) * Math.PI / 180) * 80; },
        get leftLegEndY() { return 160 - Math.sin((180 + 75 + this.effLeftLeg) * Math.PI / 180) * 80; },
        get rightLegEndX() { return 290 + Math.cos((-75 + this.effRightLeg) * Math.PI / 180) * 80; },
        get rightLegEndY() { return 160 - Math.sin((-75 + this.effRightLeg) * Math.PI / 180) * 80; },
        get positionError() { return (Math.abs(this.effLeftArm) + Math.abs(this.effRightArm) + Math.abs(this.effLeftLeg) + Math.abs(this.effRightLeg)) / 4; },
        get errorZone() {
            if (this.positionError < 5) return 'low';
            if (this.positionError < 15) return 'mid';
            return 'high';
        },
        get schemaLabel() {
            if (this.errorZone === 'low') return 'Integrated';
            if (this.errorZone === 'mid') return 'Drifting';
            return 'Disrupted';
        },
        get agencyLabel() {
            if (this.errorZone === 'low') return 'Full ownership';
            if (this.errorZone === 'mid') return 'Partial ownership';
            return 'Detached / OBE';
        },
        get warrantLabel() {
            if (this.errorZone === 'low') return 'Full';
            if (this.errorZone === 'mid') return 'Reduced';
            return 'Suspended';
        }
    }));
});
</script>

## See Also

- [Interoception](@/glossary/interoception.md) — Complementary body-sense
- [Insula](@/glossary/insula.md) — Body-state integration partner
- [Default Mode Network](@/glossary/default-mode-network.md) — Embodied self
- [Structural Dissociation](@/glossary/structural-dissociation.md) — Body-schema disruption
- [Trauma Spectrum](@/glossary/trauma-spectrum.md) — Clinical context
- [Tonic Immobility](@/glossary/tonic-immobility.md) — Severe disruption state
- [Kompendium](@/kompendium/_index.md) — EA technique taxonomy

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis/prismatic-platform)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](@/developers/_index.md) | [Architecture](@/architecture/_index.md) | [Meet the Creator](@/about/author.md)
