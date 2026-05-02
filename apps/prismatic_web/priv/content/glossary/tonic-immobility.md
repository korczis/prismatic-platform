+++
title = "Tonic Immobility"
weight = 60

[extra]
category = "clinical"
description = "Reflexive, involuntary motor paralysis evoked by inescapable extreme threat — the human equivalent of animal death-feigning, frequently misinterpreted in trauma testimony as compliance or consent."
related_terms = ["dissociative-spectrum", "polyvagal-theory", "structural-dissociation", "trauma-spectrum", "hypoarousal", "amygdala"]
author = "Tomáš Korcak (korczis)"
reading_time = "3 min"
word_count = 510
date_created = "2026-04-26"
date_modified = "2026-04-26"
keywords = ["tonic immobility", "death feigning", "freeze response", "rape paralysis", "TI", "Marx", "clinical"]
tags = ["glossary", "epistemic", "kompendium", "clinical"]
quality_score = 82
see_also = ["kompendium", "epistemicka-anihilace"]
image = "/images/sections/glossary.png"
image_alt = "Tonic Immobility - glossary"
+++

## Definition

**Tonic immobility (TI)** is a reflexive, involuntary state of motor paralysis evoked by extreme inescapable threat — a phylogenetically ancient defense response observed across vertebrate species and frequently labeled "death feigning" or "thanatosis" in animal ethology. The state was systematically characterized in human trauma research principally by Brian Marx, Heidi Resnick, and others in the late 1990s and 2000s; key instruments include the Tonic Immobility Scale (TIS).

The human TI phenotype includes profound motor inhibition (inability to move, fight, vocalize, or escape despite intense desire to do so), waxy muscular rigidity or limp paralysis, suppression of vocalization, hypoalgesia (reduced pain perception), depersonalization and derealization, eye-closing or fixed gaze, and characteristic autonomic features: bradycardia, hypotension, and dorsal-vagal-mediated shutdown. Subjects post-event report that they could not move, could not speak, and felt "frozen" or absent from their own body. The state typically lasts seconds to many minutes, occasionally longer.

The neurobiological substrate involves dorsal-vagal-mediated shutdown (polyvagal theory's most ancient defensive layer), opioid-mediated analgesia, glutamate-modulated periaqueductal gray activity, and severe disconnection between cortical regulation and subcortical defensive circuits. TI is **not voluntary** and is **not consent**; it is a reflexive shutdown that occurs when the threat-detection system has determined that fight and flight are unavailable.

TI is documented in approximately 30–50% of sexual assault survivors (with substantial methodological variation in estimates), in motor-vehicle and physical-assault survivors, and in combat exposure. Its presence during traumatic events significantly elevates risk of subsequent PTSD development, partly through encoding asymmetries (intense amygdala consolidation paired with disrupted hippocampal contextualization) and partly through the secondary trauma of self-blame for "failing to fight back."

## Context

Within Prismatic's threat model, TI is **diagnostically and forensically central** for several reasons. First, it explains testimony patterns that naive interpretation misreads as compliance or consent: a subject who reports being unable to move, scream, or fight during an assault is not describing voluntary submission — they are describing a reflexive shutdown that the threat itself triggered. Second, TI underlies many subsequent symptoms — the encoding asymmetries during the immobilized state produce the fragmented traumatic memory characteristic of PTSD, and the self-blame for "not resisting" is a major source of post-event shame that delays disclosure and impedes recovery.

For DD and HR-screening purposes, awareness of TI is essential for correct interpretation of subject testimony about events the subject experienced as overwhelming. Adversaries and adversarial counsel routinely exploit TI's appearance of compliance — "you didn't resist, therefore you consented" — and platform documentation explicitly distinguishes between voluntary cooperation and TI-mediated frozen presence.

The Decision Engine treats TI indicators in subject testimony — reports of frozen presence, motor paralysis, dissociation during traumatic events — as **diagnostic** for the events' overwhelming character rather than as evidence against subject distress. Clinical-referral pathways are surfaced when TI history is detected.

## Interactive: Motor Capacity Timeline

Trace muscle tone and motor capacity through 60 seconds of a traumatic event. The slider controls the perceived inescapability of the threat — high values trigger TI entry (vertical drop into immobility), then plateau, then slow recovery. Low inescapability keeps the system in active defense (fight/flight remain available). Watch the curve invert from active mobilization to dorsal-vagal shutdown.

<div class="bg-gray-800 rounded-xl border border-gray-700 my-8 p-6" x-data="tonicImmobility()">
    <div class="mb-6">
        <label class="block text-sm font-medium text-gray-300 mb-2">
            Perceived Inescapability: <span class="text-rose-300 font-mono" x-text="inescapability"></span>
        </label>
        <input type="range" min="0" max="100" x-model.number="inescapability" class="w-full accent-rose-500" />
        <p class="text-xs text-gray-400 mt-1">Threat-detection system's estimate that fight and flight are unavailable</p>
    </div>

    <div class="flex flex-wrap gap-2 mb-6">
        <button @click="inescapability = 20" class="px-3 py-1 text-xs bg-emerald-700 text-white rounded-md hover:bg-emerald-600">Active Defense Maintained</button>
        <button @click="inescapability = 55" class="px-3 py-1 text-xs bg-amber-700 text-white rounded-md hover:bg-amber-600">Brief TI</button>
        <button @click="inescapability = 80" class="px-3 py-1 text-xs bg-rose-700 text-white rounded-md hover:bg-rose-600">Extended TI</button>
        <button @click="inescapability = 98" class="px-3 py-1 text-xs bg-blue-700 text-white rounded-md hover:bg-blue-600">Collapse</button>
    </div>

    <div class="grid grid-cols-1 lg:grid-cols-3 gap-4">
        <div class="bg-gray-900 rounded-lg p-4 lg:col-span-2">
            <svg viewBox="0 0 600 300" class="w-full h-72">
                <line x1="50" y1="270" x2="580" y2="270" stroke="#4b5563" stroke-width="1"/>
                <line x1="50" y1="20" x2="50" y2="270" stroke="#4b5563" stroke-width="1"/>

                <text x="50" y="290" fill="#9ca3af" font-size="10" font-family="ui-monospace,monospace">0s</text>
                <text x="315" y="290" text-anchor="middle" fill="#9ca3af" font-size="10" font-family="ui-monospace,monospace">30s — time</text>
                <text x="580" y="290" text-anchor="end" fill="#9ca3af" font-size="10" font-family="ui-monospace,monospace">60s</text>

                <text x="42" y="25" text-anchor="end" fill="#9ca3af" font-size="10" font-family="ui-monospace,monospace">100</text>
                <text x="42" y="150" text-anchor="end" fill="#9ca3af" font-size="10" font-family="ui-monospace,monospace">50</text>
                <text x="42" y="272" text-anchor="end" fill="#9ca3af" font-size="10" font-family="ui-monospace,monospace">0</text>

                <line x1="50" y1="145" x2="580" y2="145" stroke="#374151" stroke-width="1" stroke-dasharray="3,3"/>
                <text x="55" y="142" fill="#6b7280" font-size="9" font-family="ui-monospace,monospace">tone baseline</text>

                <path :d="curvePath" fill="none" :stroke="curveColor" stroke-width="3"/>

                <g x-show="willEnterTI">
                    <line :x1="onsetX" y1="20" :x2="onsetX" y2="270" stroke="#f43f5e" stroke-width="1" stroke-dasharray="4,4" opacity="0.6"/>
                    <text :x="onsetX + 5" y="40" fill="#f43f5e" font-size="10" font-family="ui-monospace,monospace">TI onset</text>

                    <line :x1="peakX" y1="20" :x2="peakX" y2="270" stroke="#3b82f6" stroke-width="1" stroke-dasharray="4,4" opacity="0.6"/>
                    <text :x="peakX + 5" y="55" fill="#3b82f6" font-size="10" font-family="ui-monospace,monospace">peak immobility</text>

                    <line :x1="releaseX" y1="20" :x2="releaseX" y2="270" stroke="#10b981" stroke-width="1" stroke-dasharray="4,4" opacity="0.6"/>
                    <text :x="releaseX + 5" y="70" fill="#10b981" font-size="10" font-family="ui-monospace,monospace">release</text>
                </g>

                <text x="60" y="265" fill="#9ca3af" font-size="9" font-family="ui-monospace,monospace" transform="rotate(-90 60 265)">muscle tone / motor capacity</text>
            </svg>
        </div>

        <div class="bg-gray-900 rounded-lg p-4">
            <h4 class="text-sm font-bold mb-3" :class="stateTextClass" x-text="stateLabel"></h4>
            <dl class="space-y-2 text-xs text-gray-300">
                <div>
                    <dt class="text-gray-400">Defensive Layer</dt>
                    <dd class="font-mono" x-text="defenseLayer"></dd>
                </div>
                <div>
                    <dt class="text-gray-400">Heart Rate</dt>
                    <dd class="font-mono" x-text="hrPattern"></dd>
                </div>
                <div>
                    <dt class="text-gray-400">Vocalization</dt>
                    <dd class="font-mono" x-text="vocal"></dd>
                </div>
                <div class="pt-2 border-t border-gray-700">
                    <dt class="text-gray-400">Forensic Reading</dt>
                    <dd class="font-mono text-amber-300" x-text="forensic"></dd>
                </div>
            </dl>
        </div>
    </div>

    <div class="mt-4 text-sm text-gray-300" x-show="!willEnterTI">
        <span class="text-emerald-400 font-semibold">Active defense maintained.</span> Fight or flight remained available throughout. Motor capacity preserved; resistance is recordable.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="willEnterTI && inescapability < 75">
        <span class="text-amber-400 font-semibold">Brief tonic immobility.</span> Motor paralysis evoked; release within seconds as threat re-assessment opens defensive options. Encoding asymmetry mild.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="willEnterTI && inescapability >= 75 && inescapability < 92">
        <span class="text-rose-400 font-semibold">Extended TI.</span> Sustained dorsal-vagal shutdown. Subject cannot move, cannot vocalize, dissociates. Frequently misread post-event as compliance — the absence of resistance is the response, not consent.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="willEnterTI && inescapability >= 92">
        <span class="text-blue-400 font-semibold">Collapse.</span> Maximal dorsal-vagal shutdown without recovery within the event window. Encoding catastrophically fragmented; PTSD risk maximal.
    </div>
</div>

<script>
document.addEventListener('alpine:init', () => {
    Alpine.data('tonicImmobility', () => ({
        inescapability: 50,
        get willEnterTI() { return this.inescapability >= 40; },
        get onsetT() { return Math.max(8, 25 - (this.inescapability - 40) * 0.3); },
        get peakT() { return this.onsetT + 4; },
        get releaseT() {
            const dur = 6 + (this.inescapability - 40) * 0.6;
            return Math.min(58, this.peakT + dur);
        },
        get baseTone() { return 70; },
        get peakImmobility() { return Math.max(2, 25 - (this.inescapability - 40) * 0.3); },
        get onsetX() { return this.tToX(this.onsetT); },
        get peakX() { return this.tToX(this.peakT); },
        get releaseX() { return this.tToX(this.releaseT); },
        tToX(t) { return 50 + (t / 60) * 530; },
        toneToY(tone) { return 270 - (tone / 100) * 250; },
        get curvePath() {
            const points = [];
            for (let t = 0; t <= 60; t += 0.5) {
                let tone;
                if (!this.willEnterTI) {
                    const peakActive = 85 + (this.inescapability * 0.1);
                    if (t < 5) {
                        tone = this.baseTone + (peakActive - this.baseTone) * (t / 5);
                    } else {
                        tone = peakActive - (peakActive - this.baseTone) * ((t - 5) / 55) * 0.4;
                    }
                } else {
                    if (t < 3) {
                        tone = this.baseTone + 15 * (t / 3);
                    } else if (t < this.onsetT) {
                        tone = this.baseTone + 15;
                    } else if (t < this.peakT) {
                        const progress = (t - this.onsetT) / (this.peakT - this.onsetT);
                        tone = (this.baseTone + 15) - ((this.baseTone + 15) - this.peakImmobility) * progress;
                    } else if (t < this.releaseT) {
                        tone = this.peakImmobility;
                    } else {
                        const progress = Math.min(1, (t - this.releaseT) / 12);
                        tone = this.peakImmobility + (this.baseTone - this.peakImmobility) * progress;
                    }
                }
                points.push(`${this.tToX(t).toFixed(1)},${this.toneToY(tone).toFixed(1)}`);
            }
            return 'M ' + points.join(' L ');
        },
        get curveColor() {
            if (!this.willEnterTI) return '#10b981';
            if (this.inescapability >= 92) return '#3b82f6';
            if (this.inescapability >= 75) return '#f43f5e';
            return '#f59e0b';
        },
        get stateLabel() {
            if (!this.willEnterTI) return 'Active Defense';
            if (this.inescapability >= 92) return 'Collapse';
            if (this.inescapability >= 75) return 'Extended TI';
            return 'Brief TI';
        },
        get stateTextClass() {
            if (!this.willEnterTI) return 'text-emerald-300';
            if (this.inescapability >= 92) return 'text-blue-300';
            if (this.inescapability >= 75) return 'text-rose-300';
            return 'text-amber-300';
        },
        get defenseLayer() {
            if (!this.willEnterTI) return 'Sympathetic — fight/flight';
            return 'Dorsal vagal — shutdown';
        },
        get hrPattern() {
            if (!this.willEnterTI) return 'Tachycardia, elevated';
            return 'Bradycardia, dropped';
        },
        get vocal() {
            if (!this.willEnterTI) return 'Available — scream, shout';
            return 'Suppressed — cannot speak';
        },
        get forensic() {
            if (!this.willEnterTI) return 'Resistance is recordable';
            return 'Frozen ≠ consent';
        }
    }));
});
</script>

## See Also

- [Dissociative Spectrum](@/glossary/dissociative-spectrum.md) — TI is severe acute dissociation
- [Polyvagal Theory](@/glossary/polyvagal-theory.md) — Autonomic substrate
- [Structural Dissociation](@/glossary/structural-dissociation.md) — Long-term consequences
- [Trauma Spectrum](@/glossary/trauma-spectrum.md) — Clinical context
- [Hypoarousal](@/glossary/hypoarousal.md) — TI is extreme hypoarousal
- [Amygdala](@/glossary/amygdala.md) — Initiates the response
- [Kompendium](@/kompendium/_index.md) — EA technique taxonomy

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis/prismatic-platform)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](@/developers/_index.md) | [Architecture](@/architecture/_index.md) | [Meet the Creator](@/about/author.md)
