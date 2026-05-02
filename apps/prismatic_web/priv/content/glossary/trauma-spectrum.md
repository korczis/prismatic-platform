+++
title = "Trauma Spectrum"
weight = 60

[extra]
category = "clinical"
description = "The graded continuum of trauma-related conditions from acute stress through PTSD to complex and developmental trauma — the clinical framework by which sustained epistemic annihilation damage is recognized and treated."
related_terms = ["complex-trauma", "hippocampus-trauma", "hpa-axis", "structural-dissociation", "window-of-tolerance", "trauma-bond"]
author = "Tomáš Korcak (korczis)"
reading_time = "3 min"
word_count = 510
date_created = "2026-04-26"
date_modified = "2026-04-26"
keywords = ["trauma", "PTSD", "acute stress", "complex trauma", "DSM", "ICD", "clinical"]
tags = ["glossary", "epistemic", "kompendium", "clinical"]
quality_score = 82
see_also = ["kompendium", "epistemicka-anihilace"]
image = "/images/sections/glossary.png"
image_alt = "Trauma Spectrum - glossary"
+++

## Definition

The **trauma spectrum** is the graded continuum of clinical presentations resulting from exposure to overwhelming stressors that exceed the individual's capacity for adaptive integration. The spectrum encompasses acute stress reaction (immediate post-exposure period), acute stress disorder (symptoms persisting beyond the immediate period), post-traumatic stress disorder (the canonical chronic form), complex post-traumatic stress disorder (added to ICD-11 in 2019; recognizes additional symptom domains beyond the classical triad), and developmental trauma — the still-contested category proposed for trauma occurring during formative developmental windows.

The classical PTSD triad in DSM-5 consists of intrusive re-experiencing (flashbacks, nightmares, intrusive thoughts), avoidance (of trauma-relevant stimuli, internal experiences, or contexts), and persistent alterations in arousal and reactivity (hypervigilance, exaggerated startle, sleep disturbance, irritability). DSM-5 added a fourth cluster — negative alterations in cognition and mood (persistent negative beliefs, distorted blame, persistent negative emotional states, reduced interest, detachment, restricted positive affect). ICD-11 complex-PTSD adds three further domains: persistent affect-regulation difficulty, persistent negative self-concept, and persistent interpersonal relationship difficulty.

The spectrum is **dimensional**: trauma exposure does not categorically produce or fail to produce disorder, but rather shifts the probability distribution of subsequent functioning across multiple domains. Pre-exposure factors (genetic, developmental, prior trauma history), exposure characteristics (intensity, duration, perpetrator-victim relationship, perceived survivability), and post-exposure factors (social support, secondary stressors, access to treatment) all modulate outcome.

## Context

Within Prismatic's threat model, the trauma spectrum is the **clinical-language interface** through which sustained epistemic annihilation damage manifests in subjects under DD or HR-screening investigation. Many kompendium techniques in their cumulative effect produce trauma-spectrum presentations indistinguishable from those caused by physical or sexual violence — the substrate is shared (HPA-axis dysregulation, hippocampal compromise, autonomic dysregulation), and the symptom phenotype is similar.

This matters for platform design in several ways. First, trauma history is **diagnostic** for sustained exposure to coercive epistemic environments — clusters of trauma-spectrum signs in subjects with otherwise unexplained etiologies are evidence that such environments existed. Second, trauma history is **modulatory** for testimony reliability — autobiographical retrieval, sequencing, and contextual binding are degraded in trauma-spectrum subjects, requiring corroboration rather than face-value acceptance. Third, trauma history requires **clinical-referral pathways** beyond what the platform itself provides — the platform's role is to recognize and route, not to treat.

The Decision Engine treats trauma-spectrum indicators as **categorical flags** that adjust both confidence calibration and intervention pathways. The DD/HR-screening surfaces include explicit trauma-history assessment with corresponding adjustments to the weight given to subject-self-report relative to externally-verifiable evidence.

## Interactive: Spectrum Probability Distribution

Move along the exposure-severity axis and adjust modulators. The spectrum is dimensional: the same exposure produces different distributions across acute / PTSD / complex-PTSD / developmental categories depending on pre-exposure vulnerability, perpetrator-relationship factors, and post-exposure support. The Decision Engine treats these distribution shapes as testimony-reliability priors.

<div class="bg-gray-800 rounded-xl border border-gray-700 my-8 p-6" x-data="traumaSpectrum()">
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-6 mb-6">
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Exposure Severity: <span class="text-rose-300 font-mono" x-text="severity"></span>
            </label>
            <input type="range" min="0" max="100" x-model.number="severity" class="w-full accent-rose-500" />
            <p class="text-xs text-gray-400 mt-1">Intensity × duration of stressor exposure</p>
        </div>
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Pre-exposure Vulnerability: <span class="text-amber-300 font-mono" x-text="vulnerability"></span>
            </label>
            <input type="range" min="0" max="100" x-model.number="vulnerability" class="w-full accent-amber-500" />
            <p class="text-xs text-gray-400 mt-1">Genetic, developmental, prior-trauma loading</p>
        </div>
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Post-exposure Support: <span class="text-emerald-300 font-mono" x-text="support"></span>
            </label>
            <input type="range" min="0" max="100" x-model.number="support" class="w-full accent-emerald-500" />
            <p class="text-xs text-gray-400 mt-1">Social, clinical, secondary-stressor absence</p>
        </div>
    </div>

    <div class="flex flex-wrap gap-2 mb-6">
        <button @click="severity = 30; vulnerability = 20; support = 80" class="px-3 py-1 text-xs bg-emerald-700 text-white rounded-md hover:bg-emerald-600">Resilient Recovery</button>
        <button @click="severity = 60; vulnerability = 40; support = 60" class="px-3 py-1 text-xs bg-amber-700 text-white rounded-md hover:bg-amber-600">Acute Stress Reaction</button>
        <button @click="severity = 75; vulnerability = 55; support = 35" class="px-3 py-1 text-xs bg-rose-700 text-white rounded-md hover:bg-rose-600">Classical PTSD</button>
        <button @click="severity = 85; vulnerability = 70; support = 20" class="px-3 py-1 text-xs bg-rose-800 text-white rounded-md hover:bg-rose-700">Complex PTSD (ICD-11)</button>
        <button @click="severity = 90; vulnerability = 90; support = 10" class="px-3 py-1 text-xs bg-purple-800 text-white rounded-md hover:bg-purple-700">Developmental Trauma</button>
    </div>

    <div class="grid grid-cols-1 lg:grid-cols-3 gap-4">
        <div class="bg-gray-900 rounded-lg p-4 lg:col-span-2">
            <svg viewBox="0 0 600 260" class="w-full h-64">
                <text x="10" y="20" fill="#9ca3af" font-size="12" font-family="ui-monospace,monospace">Probability mass over presentation categories</text>

                <rect x="40" y="220" width="80" height="20" fill="#374151"/>
                <rect x="40" :y="240 - pResilient * 1.8" width="80" :height="pResilient * 1.8" fill="#10b981" opacity="0.85"/>
                <text x="80" y="255" fill="#9ca3af" font-size="10" font-family="ui-monospace,monospace" text-anchor="middle">Resilient</text>
                <text x="80" :y="240 - pResilient * 1.8 - 4" fill="#10b981" font-size="11" font-family="ui-monospace,monospace" text-anchor="middle" x-text="pResilient.toFixed(0) + '%'"></text>

                <rect x="140" y="220" width="80" height="20" fill="#374151"/>
                <rect x="140" :y="240 - pAcute * 1.8" width="80" :height="pAcute * 1.8" fill="#fbbf24" opacity="0.85"/>
                <text x="180" y="255" fill="#9ca3af" font-size="10" font-family="ui-monospace,monospace" text-anchor="middle">Acute</text>
                <text x="180" :y="240 - pAcute * 1.8 - 4" fill="#fbbf24" font-size="11" font-family="ui-monospace,monospace" text-anchor="middle" x-text="pAcute.toFixed(0) + '%'"></text>

                <rect x="240" y="220" width="80" height="20" fill="#374151"/>
                <rect x="240" :y="240 - pPtsd * 1.8" width="80" :height="pPtsd * 1.8" fill="#f43f5e" opacity="0.85"/>
                <text x="280" y="255" fill="#9ca3af" font-size="10" font-family="ui-monospace,monospace" text-anchor="middle">PTSD</text>
                <text x="280" :y="240 - pPtsd * 1.8 - 4" fill="#f43f5e" font-size="11" font-family="ui-monospace,monospace" text-anchor="middle" x-text="pPtsd.toFixed(0) + '%'"></text>

                <rect x="340" y="220" width="80" height="20" fill="#374151"/>
                <rect x="340" :y="240 - pCptsd * 1.8" width="80" :height="pCptsd * 1.8" fill="#be123c" opacity="0.85"/>
                <text x="380" y="255" fill="#9ca3af" font-size="10" font-family="ui-monospace,monospace" text-anchor="middle">C-PTSD</text>
                <text x="380" :y="240 - pCptsd * 1.8 - 4" fill="#be123c" font-size="11" font-family="ui-monospace,monospace" text-anchor="middle" x-text="pCptsd.toFixed(0) + '%'"></text>

                <rect x="440" y="220" width="80" height="20" fill="#374151"/>
                <rect x="440" :y="240 - pDev * 1.8" width="80" :height="pDev * 1.8" fill="#a855f7" opacity="0.85"/>
                <text x="480" y="255" fill="#9ca3af" font-size="10" font-family="ui-monospace,monospace" text-anchor="middle">Developmental</text>
                <text x="480" :y="240 - pDev * 1.8 - 4" fill="#a855f7" font-size="11" font-family="ui-monospace,monospace" text-anchor="middle" x-text="pDev.toFixed(0) + '%'"></text>
            </svg>
        </div>

        <div class="bg-gray-900 rounded-lg p-4">
            <h4 class="text-sm font-bold text-white mb-3">Modal Presentation</h4>
            <p class="text-xs text-gray-400 mb-1">Most likely category</p>
            <p class="text-lg font-mono mb-4" :class="modalColor" x-text="modalLabel"></p>

            <dl class="space-y-2 text-xs text-gray-300">
                <div>
                    <dt class="text-gray-400">Testimony reliability prior</dt>
                    <dd class="font-mono" :class="testimonyReliability >= 0.7 ? 'text-emerald-300' : testimonyReliability >= 0.4 ? 'text-amber-300' : 'text-rose-300'" x-text="testimonyReliability.toFixed(2)"></dd>
                </div>
                <div>
                    <dt class="text-gray-400">Corroboration requirement</dt>
                    <dd class="font-mono" :class="modal === 'resilient' ? 'text-emerald-300' : 'text-rose-300'" x-text="corroboration"></dd>
                </div>
                <div class="pt-2 border-t border-gray-700">
                    <dt class="text-gray-400">Decision Engine route</dt>
                    <dd class="font-mono text-indigo-300" x-text="route"></dd>
                </div>
            </dl>
        </div>
    </div>

    <div class="mt-4 text-sm text-gray-300" x-show="modal === 'resilient'">
        <span class="text-emerald-400 font-semibold">Subclinical presentation.</span> No structured trauma intervention indicated. Self-report can be accepted at face value with normal corroboration weighting.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="modal === 'acute'">
        <span class="text-amber-400 font-semibold">Acute stress reaction.</span> Symptoms expected to resolve within weeks; monitoring rather than treatment. Testimony retrieval may be temporarily disorganized — defer high-stakes decisions if possible.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="modal === 'ptsd'">
        <span class="text-rose-400 font-semibold">Classical PTSD likely.</span> Autobiographical retrieval and sequencing degraded. Require external corroboration; route to clinical referral pathway before high-stakes testimony.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="modal === 'cptsd'">
        <span class="text-rose-500 font-semibold">Complex PTSD likely (ICD-11).</span> Affect-regulation, self-concept, and interpersonal-relationship domains all compromised. Multi-source corroboration required; trauma-informed clinical pathway mandatory.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="modal === 'developmental'">
        <span class="text-purple-400 font-semibold">Developmental-trauma profile.</span> Schemas formed under chronic dysregulation. Self-report reflects internal-working-model distortion as much as external reality; treat as clinical-evaluation referral, not as testimony source.
    </div>
</div>

<script>
document.addEventListener('alpine:init', () => {
    Alpine.data('traumaSpectrum', () => ({
        severity: 60,
        vulnerability: 40,
        support: 60,
        get loading() { return Math.max(0, Math.min(100, this.severity * 0.6 + this.vulnerability * 0.5 - this.support * 0.4)); },
        get pResilient() {
            const inv = 100 - this.loading;
            return Math.max(2, inv * 0.6);
        },
        get pAcute() {
            const peak = 35;
            return Math.max(2, 35 - Math.abs(this.loading - peak) * 0.7);
        },
        get pPtsd() {
            const peak = 60;
            return Math.max(2, 40 - Math.abs(this.loading - peak) * 0.6);
        },
        get pCptsd() {
            const peak = 80;
            return Math.max(2, 38 - Math.abs(this.loading - peak) * 0.55);
        },
        get pDev() {
            const peak = 95;
            return Math.max(2, 35 - Math.abs(this.loading - peak) * 0.5);
        },
        get modal() {
            const probs = [
                { k: 'resilient', v: this.pResilient },
                { k: 'acute', v: this.pAcute },
                { k: 'ptsd', v: this.pPtsd },
                { k: 'cptsd', v: this.pCptsd },
                { k: 'developmental', v: this.pDev }
            ];
            return probs.reduce((a, b) => b.v > a.v ? b : a).k;
        },
        get modalLabel() {
            return ({
                resilient: 'Resilient Recovery',
                acute: 'Acute Stress Reaction',
                ptsd: 'Classical PTSD',
                cptsd: 'Complex PTSD',
                developmental: 'Developmental Trauma'
            })[this.modal];
        },
        get modalColor() {
            return ({
                resilient: 'text-emerald-300',
                acute: 'text-amber-300',
                ptsd: 'text-rose-300',
                cptsd: 'text-rose-400',
                developmental: 'text-purple-300'
            })[this.modal];
        },
        get testimonyReliability() {
            return Math.max(0.05, Math.min(0.95, 1.0 - this.loading / 110));
        },
        get corroboration() {
            return ({
                resilient: 'standard',
                acute: 'elevated',
                ptsd: 'required',
                cptsd: 'multi-source',
                developmental: 'clinical only'
            })[this.modal];
        },
        get route() {
            return ({
                resilient: 'self-report accepted',
                acute: 'monitor + defer',
                ptsd: 'clinical referral',
                cptsd: 'trauma-informed pathway',
                developmental: 'clinical evaluation only'
            })[this.modal];
        }
    }));
});
</script>

## See Also

- [Complex Trauma](@/glossary/complex-trauma.md) — Chronic-exposure variant
- [Hippocampus and Trauma](@/glossary/hippocampus-trauma.md) — Neural substrate of memory damage
- [HPA Axis](@/glossary/hpa-axis.md) — Endocrine substrate
- [Structural Dissociation](@/glossary/structural-dissociation.md) — Severe-trauma response
- [Window of Tolerance](@/glossary/window-of-tolerance.md) — Functional concept
- [Trauma Bond](@/glossary/trauma-bond.md) — Specific trauma dynamic
- [Kompendium](@/kompendium/_index.md) — EA technique taxonomy

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis/prismatic-platform)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](@/developers/_index.md) | [Architecture](@/architecture/_index.md) | [Meet the Creator](@/about/author.md)
