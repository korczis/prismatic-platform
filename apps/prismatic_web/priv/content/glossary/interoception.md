+++
title = "Interoception"
weight = 60

[extra]
category = "neuroscience"
description = "The perception of internal bodily state — visceral, autonomic, and metabolic signals — supporting felt emotion, intuitive judgment, and the embodied dimension of epistemic self-monitoring."
related_terms = ["insula", "polyvagal-theory", "ventromedial-pfc", "proprioception", "trauma-spectrum", "system-1-system-2"]
author = "Tomáš Korcak (korczis)"
reading_time = "3 min"
word_count = 510
date_created = "2026-04-26"
date_modified = "2026-04-26"
keywords = ["interoception", "interoceptive awareness", "visceral perception", "embodied cognition", "felt sense", "neuroscience"]
tags = ["glossary", "epistemic", "kompendium", "neuroscience"]
quality_score = 82
see_also = ["kompendium", "epistemicka-anihilace"]
image = "/images/sections/glossary.png"
image_alt = "Interoception - glossary"
+++

## Definition

**Interoception** is the perception of internal bodily state — the constellation of signals from cardiovascular, respiratory, gastrointestinal, urogenital, immune, thermoregulatory, and metabolic systems that inform the brain about the current condition of the body. The interoceptive pathway begins with specialized receptors throughout visceral organs and arteries, ascends primarily via lamina I of the spinal cord and the vagus and glossopharyngeal nerves to the parabrachial nucleus and nucleus tractus solitarius, projects via the ventral medial posterior thalamic nucleus (VMpo) to the **posterior insula** (primary interoceptive cortex), and then re-represents these signals in mid- and anterior insula in increasingly integrated and subjectivized form.

Garfinkel and Critchley (2013) usefully distinguished three dissociable dimensions: **interoceptive accuracy** (objective performance on detection tasks such as heartbeat counting), **interoceptive sensibility** (self-reported attentiveness to bodily signals), and **interoceptive awareness** (metacognitive correspondence between accuracy and confidence). These dimensions can dissociate clinically: high sensibility paired with low accuracy is characteristic of anxiety disorders; low sensibility (alexithymia) paired with normal accuracy reflects an attentional rather than perceptual deficit.

Interoception is implicated in the constructive theory of emotion (Barrett, Damasio, Critchley): emotional experience is in significant part the brain's interpretation of interoceptive signals in light of contextual prediction. Disturbed interoception is documented in alexithymia, depersonalization, anorexia nervosa, panic disorder, autism spectrum, and post-traumatic conditions.

## Context

Within Prismatic, interoception is the **somatic channel of epistemic information** — the sense of unease that arises before conscious analysis identifies the inconsistency, the felt recognition that something a manipulator is saying does not match what they showed five minutes earlier, the visceral discomfort with a frame that arithmetic eventually confirms is corrupt. Trauma-informed practice takes these signals seriously as data.

But interoception is also a **manipulation surface**. Techniques that induce sustained autonomic dysregulation, that reframe interoceptive signals (telling the target their unease is "your trauma" rather than valid threat detection), or that exploit alexithymic vulnerability degrade the reliability of felt judgment. Trauma exposure produces persistent interoceptive abnormalities — the dissociative numbing pattern (anterior insula hypoactivity) and the hyperarousal flooding pattern (excessive interoceptive amplification) both compromise epistemic function.

The Decision Engine treats interoceptive self-reports as **calibrable input** to confidence: well-validated felt-sense judgments from operators with documented interoceptive accuracy carry substantial weight; reports from operators in dysregulated states are downweighted accordingly. Platform documentation explicitly distinguishes between **valid somatic warning** and **dysregulated false alarm**.

## Interactive: Heartbeat Detection Calibration

Garfinkel & Critchley's heartbeat-counting paradigm operationalizes interoceptive accuracy as the correspondence between the body's actual cardiac rhythm and the subject's perceived count over a fixed window. Set the true heart rate, then set the perceived count. Accuracy is `1 − |true − perceived| / true`. Try the kompendium preset for an adversarial bypass — manipulator-induced dissociation can collapse perception independently of the underlying signal.

<div class="bg-gray-800 rounded-xl border border-gray-700 my-8 p-6" x-data="interoception()">
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-6">
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                True Heart Rate: <span class="text-emerald-300 font-mono" x-text="actual + ' bpm'"></span>
            </label>
            <input type="range" min="60" max="120" x-model.number="actual" class="w-full accent-emerald-500" />
            <p class="text-xs text-gray-400 mt-1">Objective cardiac signal (system value)</p>
        </div>
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Perceived Heart Rate: <span class="text-indigo-300 font-mono" x-text="perceived + ' bpm'"></span>
            </label>
            <input type="range" min="40" max="140" x-model.number="perceived" class="w-full accent-indigo-500" />
            <p class="text-xs text-gray-400 mt-1">Subjective heartbeat count over the same window</p>
        </div>
    </div>

    <div class="flex flex-wrap gap-2 mb-6">
        <button @click="actual = 72; perceived = 70" class="px-3 py-1 text-xs bg-emerald-700 text-white rounded-md hover:bg-emerald-600">High Interoception</button>
        <button @click="actual = 80; perceived = 68" class="px-3 py-1 text-xs bg-amber-700 text-white rounded-md hover:bg-amber-600">Average</button>
        <button @click="actual = 90; perceived = 60" class="px-3 py-1 text-xs bg-rose-700 text-white rounded-md hover:bg-rose-600">Low (Alexithymic)</button>
        <button @click="actual = 110; perceived = 55" class="px-3 py-1 text-xs bg-purple-700 text-white rounded-md hover:bg-purple-600">Adversarial Bypass (EA-3.x)</button>
    </div>

    <div class="grid grid-cols-1 lg:grid-cols-2 gap-4 mb-4">
        <div class="bg-gray-900 rounded-lg p-4">
            <h4 class="text-xs text-gray-400 mb-3 font-mono uppercase tracking-wider">Actual Cardiac Signal</h4>
            <svg viewBox="0 0 240 160" class="w-full h-40">
                <circle cx="120" cy="85" r="60" fill="#064e3b" stroke="#10b981" stroke-width="2"/>
                <text x="120" y="80" fill="#10b981" font-size="28" font-family="ui-monospace,monospace" font-weight="700" text-anchor="middle" x-text="actual"></text>
                <text x="120" y="105" fill="#6ee7b7" font-size="11" font-family="ui-monospace,monospace" text-anchor="middle">bpm (system)</text>
                <text x="120" y="20" fill="#9ca3af" font-size="10" font-family="ui-monospace,monospace" text-anchor="middle">VAGAL AFFERENT</text>
            </svg>
        </div>
        <div class="bg-gray-900 rounded-lg p-4">
            <h4 class="text-xs text-gray-400 mb-3 font-mono uppercase tracking-wider">Perceived Cardiac Signal</h4>
            <svg viewBox="0 0 240 160" class="w-full h-40">
                <circle cx="120" cy="85" r="60" :fill="accuracyZone === 'high' ? '#1e3a8a' : accuracyZone === 'mid' ? '#7c2d12' : '#581c87'" :stroke="accuracyZone === 'high' ? '#6366f1' : accuracyZone === 'mid' ? '#fb923c' : '#a855f7'" stroke-width="2"/>
                <text x="120" y="80" :fill="accuracyZone === 'high' ? '#a5b4fc' : accuracyZone === 'mid' ? '#fdba74' : '#d8b4fe'" font-size="28" font-family="ui-monospace,monospace" font-weight="700" text-anchor="middle" x-text="perceived"></text>
                <text x="120" y="105" fill="#cbd5e1" font-size="11" font-family="ui-monospace,monospace" text-anchor="middle">bpm (felt)</text>
                <text x="120" y="20" fill="#9ca3af" font-size="10" font-family="ui-monospace,monospace" text-anchor="middle">INSULA REPRESENTATION</text>
            </svg>
        </div>
    </div>

    <div class="bg-gray-900 rounded-lg p-4">
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-4 items-center">
            <div>
                <p class="text-xs text-gray-400 font-mono uppercase tracking-wider mb-1">Accuracy</p>
                <p class="text-3xl font-bold font-mono" :class="accuracyZone === 'high' ? 'text-emerald-300' : accuracyZone === 'mid' ? 'text-amber-300' : 'text-rose-300'" x-text="(accuracy * 100).toFixed(1) + '%'"></p>
            </div>
            <div>
                <p class="text-xs text-gray-400 font-mono uppercase tracking-wider mb-1">Classification</p>
                <p class="text-lg font-bold" :class="accuracyZone === 'high' ? 'text-emerald-300' : accuracyZone === 'mid' ? 'text-amber-300' : 'text-rose-300'" x-text="label"></p>
            </div>
            <div>
                <p class="text-xs text-gray-400 font-mono uppercase tracking-wider mb-1">Decision Engine Weight</p>
                <p class="text-lg font-bold font-mono" :class="accuracyZone === 'high' ? 'text-emerald-300' : accuracyZone === 'mid' ? 'text-amber-300' : 'text-rose-300'" x-text="weight"></p>
            </div>
        </div>
    </div>

    <div class="mt-4 text-sm text-gray-300" x-show="accuracyZone === 'high'">
        <span class="text-emerald-400 font-semibold">High interoceptive accuracy.</span> Insular representation tracks the visceral signal. Felt-sense reports from operators in this state carry substantial weight in confidence calibration.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="accuracyZone === 'mid'">
        <span class="text-amber-400 font-semibold">Moderate accuracy.</span> Detection task performance within typical range. Felt-sense reports carry standard weight; corroboration recommended for high-stakes calls.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="accuracyZone === 'low'">
        <span class="text-rose-400 font-semibold">Low accuracy — alexithymic or dissociated profile.</span> The somatic channel is unreliable. Felt-sense reports cannot anchor confidence; analytic verification required. Sustained adversarial pressure (EA-3.x) can drive previously-calibrated operators into this zone.
    </div>
</div>

<script>
document.addEventListener('alpine:init', () => {
    Alpine.data('interoception', () => ({
        actual: 75,
        perceived: 73,
        get accuracy() { return Math.max(0, 1 - Math.abs(this.actual - this.perceived) / this.actual); },
        get accuracyZone() {
            if (this.accuracy >= 0.85) return 'high';
            if (this.accuracy >= 0.65) return 'mid';
            return 'low';
        },
        get label() {
            if (this.accuracyZone === 'high') return 'High Interoception';
            if (this.accuracyZone === 'mid') return 'Moderate Interoception';
            return 'Low / Alexithymic';
        },
        get weight() {
            if (this.accuracyZone === 'high') return '1.00×';
            if (this.accuracyZone === 'mid') return '0.70×';
            return '0.25×';
        }
    }));
});
</script>

## See Also

- [Insula](@/glossary/insula.md) — Principal cortical substrate
- [Polyvagal Theory](@/glossary/polyvagal-theory.md) — Autonomic context
- [Ventromedial PFC](@/glossary/ventromedial-pfc.md) — Integrates interoceptive signal
- [Proprioception](@/glossary/proprioception.md) — Related body-sense
- [Trauma Spectrum](@/glossary/trauma-spectrum.md) — Disrupted interoception
- [System 1 / System 2](@/glossary/system-1-system-2.md) — Interoception feeds System 1
- [Kompendium](@/kompendium/_index.md) — EA technique taxonomy

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis/prismatic-platform)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](@/developers/_index.md) | [Architecture](@/architecture/_index.md) | [Meet the Creator](@/about/author.md)
