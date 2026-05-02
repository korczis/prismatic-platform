+++
title = "Sustained Attention"
weight = 60

[extra]
category = "epistemic"
description = "The capacity to maintain attentional focus on a task across extended time intervals — a finite resource whose depletion produces predictable epistemic vulnerability that adversarial inputs exploit through duration alone."
related_terms = ["attentional-control", "cognitive-load", "dorsolateral-pfc", "anterior-cingulate", "inhibitory-control", "system-1-system-2"]
author = "Tomáš Korcak (korczis)"
reading_time = "3 min"
word_count = 505
date_created = "2026-04-26"
date_modified = "2026-04-26"
keywords = ["sustained attention", "vigilance", "vigilance decrement", "Mackworth Clock", "psychomotor vigilance task", "epistemic"]
tags = ["glossary", "epistemic", "kompendium", "cognitive-science"]
quality_score = 82
see_also = ["kompendium", "epistemicka-anihilace"]
image = "/images/sections/glossary.png"
image_alt = "Sustained Attention - glossary"
+++

## Definition

**Sustained attention** — also termed vigilance — is the capacity to maintain attentional focus on a task across extended time intervals, particularly when target events are infrequent or the task is monotonous. The construct was operationalized in mid-twentieth-century work prompted by radar-monitoring failures during the Second World War; the **Mackworth Clock Test** (1948), in which participants monitor a slowly-moving clock hand for occasional double-jumps over half-hour sessions, established the canonical paradigm. The robust finding is the **vigilance decrement**: target detection performance declines markedly within the first 20–35 minutes and continues degrading with further time-on-task.

Modern instruments include the **Psychomotor Vigilance Task** (PVT) and various continuous-performance tests. Performance decrement manifests in several measurable ways: increasing reaction times, increasing reaction-time variability (with a long right tail of attentional lapses), reduced detection accuracy, and increased false-alarm rates as monitoring criteria drift. Subjective effort increases sharply across the same interval.

The neural substrate involves a right-lateralized network — frontoparietal and including locus coeruleus norepinephrine modulation — that supports tonic alertness as distinct from phasic attentional engagement. Sustained attention is **resource-finite**: it depletes with use and recovers with rest, in contrast to processes that operate without measurable depletion. Sleep deprivation, prior cognitive demand, time-of-day (post-lunch dip, circadian trough at ~04:00), and various clinical conditions produce predictable degradation. Individual differences are substantial and partly heritable.

## Context

Within Prismatic's threat model, sustained attention is a **finite epistemic resource** whose depletion produces predictable vulnerability windows that adversarial inputs can exploit through timing alone. A target who has been sustaining attention on demanding material for two hours is in a measurably different epistemic state than the same target was at minute zero — and the difference is not subjectively obvious to the target, who may report similar confidence at both timepoints despite objectively reduced detection capacity.

Many kompendium techniques operate at this level. **Marathon engagement** (kompendium EA-1.3 family) deliberately extends interaction far enough to produce vigilance decrement before introducing the manipulation-critical material. **Critical-decision timing** places consequential decisions at the end of long sessions rather than at the beginning. **Circadian exploitation** schedules manipulative engagements during predictable vigilance troughs. Each technique exploits the same underlying mechanism: sustained-attention resources have been depleted before the moment that requires them.

The Decision Engine treats time-on-task and prior-vigilance-load as **explicit calibration inputs**. Decisions made beyond established vigilance thresholds — or during circadian-trough periods — receive proportionally reduced confidence and may be deferred entirely under high-stakes conditions. The M5M doctrine's break enforcement is grounded in vigilance research: short tasks with mandatory breaks prevent the decrement from accumulating to dangerous levels.

## Interactive: Vigilance Decrement

Hit rate falls measurably within the first 20-35 minutes on task and continues to drop. Low event rates accelerate the decrement (less feedback to maintain engagement); fatigue accelerates it further. False alarms drift up as the criterion erodes. The subject does not feel the change — perceived effort rises while objective detection falls.

<div class="bg-gray-800 rounded-xl border border-gray-700 my-8 p-6" x-data="sustainedAttention()">
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-6">
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Task-Event Rate: <span class="text-indigo-300 font-mono" x-text="eventRate"></span> /min
            </label>
            <input type="range" min="1" max="30" x-model.number="eventRate" class="w-full accent-indigo-500" />
            <p class="text-xs text-gray-400 mt-1">Lower rates accelerate decrement (less feedback)</p>
        </div>
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Operator State: <span class="text-rose-300 font-mono" x-text="stateLabel"></span>
            </label>
            <input type="range" min="0" max="100" x-model.number="fatigue" class="w-full accent-rose-500" />
            <p class="text-xs text-gray-400 mt-1">0 = rested, 100 = sleep-deprived</p>
        </div>
    </div>

    <div class="flex flex-wrap gap-2 mb-6">
        <button @click="eventRate = 20; fatigue = 10" class="px-3 py-1 text-xs bg-emerald-700 text-white rounded-md hover:bg-emerald-600">Rested</button>
        <button @click="eventRate = 12; fatigue = 30" class="px-3 py-1 text-xs bg-emerald-700 text-white rounded-md hover:bg-emerald-600">Vigilance Task</button>
        <button @click="eventRate = 5; fatigue = 50" class="px-3 py-1 text-xs bg-amber-700 text-white rounded-md hover:bg-amber-600">Long Duration</button>
        <button @click="eventRate = 3; fatigue = 90" class="px-3 py-1 text-xs bg-rose-700 text-white rounded-md hover:bg-rose-600">Adversarial Sleep-Deprived</button>
    </div>

    <div class="bg-gray-900 rounded-lg p-4">
        <svg viewBox="0 0 600 240" class="w-full h-60">
            <text x="10" y="20" fill="#9ca3af" font-size="12" font-family="ui-monospace,monospace">Hit rate vs time-on-task (60 min)</text>

            <line x1="40" y1="200" x2="580" y2="200" stroke="#374151" stroke-width="1"/>
            <line x1="40" y1="40" x2="40" y2="200" stroke="#374151" stroke-width="1"/>

            <text x="20" y="44" fill="#6b7280" font-size="10" font-family="ui-monospace,monospace">100%</text>
            <text x="22" y="124" fill="#6b7280" font-size="10" font-family="ui-monospace,monospace">50%</text>
            <text x="30" y="204" fill="#6b7280" font-size="10" font-family="ui-monospace,monospace">0%</text>

            <text x="40" y="220" fill="#6b7280" font-size="10" font-family="ui-monospace,monospace">0 min</text>
            <text x="295" y="220" fill="#6b7280" font-size="10" font-family="ui-monospace,monospace">30 min</text>
            <text x="540" y="220" fill="#6b7280" font-size="10" font-family="ui-monospace,monospace">60 min</text>

            <line x1="40" y1="60" x2="580" y2="60" stroke="#10b981" stroke-width="1" stroke-dasharray="3,4" opacity="0.4"/>
            <text x="540" y="56" fill="#10b981" font-size="9" font-family="ui-monospace,monospace">90% baseline</text>

            <path :d="hitPath" fill="none" stroke="#10b981" stroke-width="2.5"/>
            <path :d="faPath" fill="none" stroke="#f43f5e" stroke-width="2" stroke-dasharray="5,3"/>
        </svg>

        <div class="grid grid-cols-2 gap-4 mt-3 px-2">
            <div>
                <span class="text-xs text-gray-400 font-mono">Current hit rate (60 min)</span>
                <div class="text-base font-mono font-bold" :class="finalHit >= 0.7 ? 'text-emerald-400' : finalHit >= 0.5 ? 'text-amber-400' : 'text-rose-400'" x-text="(finalHit * 100).toFixed(0) + '%'"></div>
            </div>
            <div>
                <span class="text-xs text-gray-400 font-mono">False-alarm rate</span>
                <div class="text-base font-mono font-bold" :class="finalFa < 0.1 ? 'text-emerald-400' : finalFa < 0.25 ? 'text-amber-400' : 'text-rose-400'" x-text="(finalFa * 100).toFixed(0) + '%'"></div>
            </div>
        </div>
    </div>

    <div class="mt-4 text-sm text-gray-300" x-show="finalHit >= 0.7">
        <span class="text-emerald-400 font-semibold">Vigilance preserved.</span> The decrement curve stays well above the danger zone. Critical-decision timing in this window is acceptable.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="finalHit < 0.7 && finalHit >= 0.5">
        <span class="text-amber-400 font-semibold">Decrement active.</span> Detection has degraded measurably. The subject is reporting normal effort while missing roughly a third of targets.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="finalHit < 0.5">
        <span class="text-rose-400 font-semibold">Vigilance collapse.</span> This is the timing window adversarial pacing aims for. Critical-decision material introduced now will be processed by a system that no longer reliably detects what it is processing.
    </div>
</div>

<script>
document.addEventListener('alpine:init', () => {
    Alpine.data('sustainedAttention', () => ({
        eventRate: 12,
        fatigue: 30,
        get stateLabel() {
            if (this.fatigue < 25) return 'Rested';
            if (this.fatigue < 60) return 'Mildly fatigued';
            if (this.fatigue < 85) return 'Fatigued';
            return 'Sleep-deprived';
        },
        hitAt(min) {
            const baseline = 0.95;
            const eventBonus = Math.min(0.05, (this.eventRate - 12) * 0.004);
            const decrementRate = 0.005 + (1 / Math.max(1, this.eventRate)) * 0.012 + (this.fatigue / 100) * 0.012;
            return Math.max(0.1, baseline + eventBonus - decrementRate * min);
        },
        faAt(min) {
            const baseline = 0.04;
            const driftRate = 0.001 + (this.fatigue / 100) * 0.004 + (1 / Math.max(1, this.eventRate)) * 0.003;
            return Math.min(0.6, baseline + driftRate * min);
        },
        get finalHit() { return this.hitAt(60); },
        get finalFa() { return this.faAt(60); },
        pathFor(fn) {
            const pts = [];
            for (let m = 0; m <= 60; m += 2) {
                const x = 40 + (m / 60) * 540;
                const y = 200 - fn(m) * 160;
                pts.push((pts.length === 0 ? 'M' : 'L') + x.toFixed(1) + ',' + y.toFixed(1));
            }
            return pts.join(' ');
        },
        get hitPath() { return this.pathFor((m) => this.hitAt(m)); },
        get faPath() { return this.pathFor((m) => this.faAt(m)); }
    }));
});
</script>

## See Also

- [Attentional Control](@/glossary/attentional-control.md) — Underlying mechanism
- [Cognitive Load](@/glossary/cognitive-load.md) — Accelerates decrement
- [Dorsolateral PFC](@/glossary/dorsolateral-pfc.md) — Substrate
- [Anterior Cingulate](@/glossary/anterior-cingulate.md) — Effort signal
- [Inhibitory Control](@/glossary/inhibitory-control.md) — Co-fatiguing function
- [System 1 / System 2](@/glossary/system-1-system-2.md) — Decrement forces System 1
- [Kompendium](@/kompendium/_index.md) — EA technique taxonomy

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis/prismatic-platform)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](@/developers/_index.md) | [Architecture](@/architecture/_index.md) | [Meet the Creator](@/about/author.md)
