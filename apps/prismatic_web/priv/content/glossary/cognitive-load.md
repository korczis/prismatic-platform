+++
title = "Cognitive Load"
weight = 60

[extra]
category = "epistemic"
description = "The total demand placed on working memory and executive resources during a task — divided into intrinsic, extraneous, and germane components, and the principal handle by which adversarial inputs degrade epistemic processing."
related_terms = ["working-memory-limit", "dorsolateral-pfc", "anterior-cingulate", "system-1-system-2", "attentional-control", "epistemicka-anihilace"]
author = "Tomáš Korcak (korczis)"
reading_time = "3 min"
word_count = 510
date_created = "2026-04-26"
date_modified = "2026-04-26"
keywords = ["cognitive load", "working memory", "Sweller", "intrinsic load", "extraneous load", "epistemic"]
tags = ["glossary", "epistemic", "kompendium", "cognitive-science"]
quality_score = 82
see_also = ["kompendium", "epistemicka-anihilace"]
image = "/images/sections/glossary.png"
image_alt = "Cognitive Load - glossary"
+++

## Definition

**Cognitive load** is the total demand placed on working memory and executive resources during the performance of a task. The framework — developed by John Sweller and collaborators since the 1980s — partitions load into three additive components: **intrinsic load** (demand inherent to the task itself, determined by the number of interacting elements that must be held simultaneously to make sense of the material), **extraneous load** (demand introduced by the way information is presented rather than the task itself, including poor instructional design, irrelevant detail, and split attention across non-integrated sources), and **germane load** (productive demand corresponding to the construction of schemas — the durable cognitive structures that allow chunking and reduce future intrinsic load).

Total load is bounded by working-memory capacity (Cowan's revised estimate of ~4 chunks, applicable when no rehearsal strategy is engaged). When total load exceeds capacity, performance degrades discontinuously: comprehension fails, errors multiply, and the learner falls back on whatever heuristic responses are available without engaging the integrative processing that intrinsic and germane components require. Critically, **the failure mode is invisible to the loaded subject**: subjective feelings of confidence and comprehension dissociate from objective performance, with high-load conditions reliably producing miscalibrated overconfidence.

Cognitive load can be measured behaviorally (secondary-task performance, reaction time variance), physiologically (pupillometry, EEG theta/alpha ratios, heart-rate variability), and via self-report (Paas mental-effort scale, NASA-TLX), with reasonable convergent validity across measures.

## Context

Within Prismatic, cognitive load is the **primary mechanism** by which kompendium EA-1.x cognitive-overload techniques achieve their effects. Information saturation, time pressure, parallel-decision induction, and irrelevant-detail injection all operate by inflating extraneous load until total load exceeds capacity, at which point the target's epistemic-evaluation routines become unavailable and processing collapses to heuristic shortcuts the manipulator has pre-positioned to be exploited.

The Decision Engine treats cognitive-load proxies as **explicit inputs to confidence calibration**: session duration, decision density, document length, time pressure indicators, and concurrent-task counts all enter the load model, and decisions made under elevated load receive proportionally reduced weight. Platform interface design follows cognitive-load principles deliberately: integrated rather than split presentation, progressive disclosure, signposting of intrinsic complexity, removal of decorative extraneous elements.

The M5M doctrine (5-minute task chunks with 1-minute breaks) is grounded in cognitive-load research: load accumulates on timescales of minutes, recovery requires explicit rest, and load is most dangerous when it has been sustained long enough to compromise self-monitoring of one's own load state.

## Interactive: The Bandwidth Container

Working memory holds about four chunks. Intrinsic load is task-inherent, extraneous load is presentation overhead, germane load builds the schemas that future-proof understanding. When the three stack above the ceiling, processing collapses to heuristic shortcuts — and the loaded subject does not feel it happen.

<div class="bg-gray-800 rounded-xl border border-gray-700 my-8 p-6" x-data="cognitiveLoad()">
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-6 mb-6">
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Intrinsic Load: <span class="text-indigo-300 font-mono" x-text="intrinsic"></span>
            </label>
            <input type="range" min="0" max="100" x-model.number="intrinsic" class="w-full accent-indigo-500" />
            <p class="text-xs text-gray-400 mt-1">Demand inherent to the task</p>
        </div>
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Extraneous Load: <span class="text-rose-300 font-mono" x-text="extraneous"></span>
            </label>
            <input type="range" min="0" max="100" x-model.number="extraneous" class="w-full accent-rose-500" />
            <p class="text-xs text-gray-400 mt-1">Demand from poor presentation / clutter</p>
        </div>
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Germane Load: <span class="text-emerald-300 font-mono" x-text="germane"></span>
            </label>
            <input type="range" min="0" max="100" x-model.number="germane" class="w-full accent-emerald-500" />
            <p class="text-xs text-gray-400 mt-1">Productive load building schemas</p>
        </div>
    </div>

    <div class="flex flex-wrap gap-2 mb-6">
        <button @click="intrinsic = 30; extraneous = 10; germane = 30" class="px-3 py-1 text-xs bg-emerald-700 text-white rounded-md hover:bg-emerald-600">Well-designed Task</button>
        <button @click="intrinsic = 30; extraneous = 60; germane = 15" class="px-3 py-1 text-xs bg-amber-700 text-white rounded-md hover:bg-amber-600">Cluttered UI</button>
        <button @click="intrinsic = 75; extraneous = 20; germane = 25" class="px-3 py-1 text-xs bg-amber-700 text-white rounded-md hover:bg-amber-600">High-Complexity</button>
        <button @click="intrinsic = 60; extraneous = 80; germane = 30" class="px-3 py-1 text-xs bg-rose-700 text-white rounded-md hover:bg-rose-600">Overload Attack (EA-1.1)</button>
    </div>

    <div class="bg-gray-900 rounded-lg p-4">
        <svg viewBox="0 0 600 240" class="w-full h-60">
            <text x="10" y="20" fill="#9ca3af" font-size="12" font-family="ui-monospace,monospace">Working Memory Capacity (~4 chunks)</text>

            <line x1="40" y1="180" x2="580" y2="180" stroke="#f43f5e" stroke-width="2" stroke-dasharray="6,3"/>
            <text x="510" y="174" fill="#f43f5e" font-size="11" font-family="ui-monospace,monospace" font-weight="700">CEILING</text>

            <rect x="200" :y="180 - intrinsicSegH" width="200" :height="intrinsicSegH" fill="#6366f1" opacity="0.85"/>
            <text x="300" :y="180 - intrinsicSegH/2 + 4" fill="#e0e7ff" font-size="11" font-family="ui-monospace,monospace" text-anchor="middle" x-show="intrinsicSegH > 18">Intrinsic <tspan x-text="intrinsic"></tspan></text>

            <rect x="200" :y="180 - intrinsicSegH - extraneousSegH" width="200" :height="extraneousSegH" fill="#f43f5e" opacity="0.85"/>
            <text x="300" :y="180 - intrinsicSegH - extraneousSegH/2 + 4" fill="#fee2e2" font-size="11" font-family="ui-monospace,monospace" text-anchor="middle" x-show="extraneousSegH > 18">Extraneous <tspan x-text="extraneous"></tspan></text>

            <rect x="200" :y="180 - intrinsicSegH - extraneousSegH - germaneSegH" width="200" :height="germaneSegH" fill="#10b981" opacity="0.85"/>
            <text x="300" :y="180 - intrinsicSegH - extraneousSegH - germaneSegH/2 + 4" fill="#d1fae5" font-size="11" font-family="ui-monospace,monospace" text-anchor="middle" x-show="germaneSegH > 18">Germane <tspan x-text="germane"></tspan></text>

            <rect x="200" y="20" width="200" :height="overflowH" fill="#7f1d1d" opacity="0.6" x-show="overflowH > 0"/>
            <text x="300" :y="20 + overflowH/2 + 4" fill="#fecaca" font-size="11" font-family="ui-monospace,monospace" text-anchor="middle" x-show="overflowH > 18">Overflow <tspan x-text="overflowAmount"></tspan></text>

            <text x="300" y="220" fill="#d1d5db" font-size="13" font-family="ui-monospace,monospace" text-anchor="middle">
                Total: <tspan :fill="overload ? '#f43f5e' : '#10b981'" font-weight="700" x-text="totalLoad"></tspan> / 240
            </text>
        </svg>

        <div class="grid grid-cols-2 gap-4 mt-3 px-2">
            <div>
                <span class="text-xs text-gray-400 font-mono">Productive capacity remaining:</span>
                <div class="text-base font-mono font-bold" :class="productiveRemaining > 0 ? 'text-emerald-400' : 'text-rose-400'" x-text="productiveRemaining"></div>
            </div>
            <div x-show="overload" class="text-right">
                <span class="text-xs text-rose-300 font-mono animate-pulse">⚠ OVERLOAD</span>
                <div class="text-xs text-rose-400">Heuristic fallback engaged</div>
            </div>
        </div>
    </div>

    <div class="mt-4 text-sm text-gray-300" x-show="!overload">
        <span class="text-emerald-400 font-semibold">Within capacity.</span> Integrative processing is available. Schema construction (germane load) can proceed without crowding out task-critical evaluation.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="overload">
        <span class="text-rose-400 font-semibold">Capacity exceeded.</span> Total load is past the ceiling. Comprehension fails silently — the subject feels confident while the integrative routines have collapsed to whichever heuristic the manipulator pre-positioned.
    </div>
</div>

<script>
document.addEventListener('alpine:init', () => {
    Alpine.data('cognitiveLoad', () => ({
        intrinsic: 30,
        extraneous: 20,
        germane: 25,
        get totalLoad() { return this.intrinsic + this.extraneous + this.germane; },
        get ceiling() { return 180; },
        get scale() { return 0.75; },
        get intrinsicH() { return this.intrinsic * this.scale; },
        get extraneousH() { return this.extraneous * this.scale; },
        get germaneH() { return this.germane * this.scale; },
        get rawTotalH() { return this.intrinsicH + this.extraneousH + this.germaneH; },
        get overload() { return this.rawTotalH > this.ceiling; },
        get intrinsicSegH() { return Math.min(this.intrinsicH, this.ceiling); },
        get extraneousSegH() { return Math.max(0, Math.min(this.extraneousH, this.ceiling - this.intrinsicSegH)); },
        get germaneSegH() { return Math.max(0, Math.min(this.germaneH, this.ceiling - this.intrinsicSegH - this.extraneousSegH)); },
        get overflowH() { return Math.min(160, Math.max(0, this.rawTotalH - this.ceiling)); },
        get overflowAmount() { return Math.round(Math.max(0, this.totalLoad - 100 / this.scale * (this.ceiling / 180))); },
        get productiveRemaining() { return Math.max(0, Math.round(100 - this.intrinsic - this.extraneous - this.germane)); }
    }));
});
</script>

## See Also

- [Working Memory Limit](@/glossary/working-memory-limit.md) — Capacity bound
- [Dorsolateral PFC](@/glossary/dorsolateral-pfc.md) — Neural substrate
- [Anterior Cingulate](@/glossary/anterior-cingulate.md) — Conflict monitoring under load
- [System 1 / System 2](@/glossary/system-1-system-2.md) — Load forces System 1
- [Attentional Control](@/glossary/attentional-control.md) — Allocates limited resources
- [Kompendium](@/kompendium/_index.md) — EA technique taxonomy
- [Epistemická anihilace](@/glossary/epistemicka-anihilace.md) — Threat model

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis/prismatic-platform)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](@/developers/_index.md) | [Architecture](@/architecture/_index.md) | [Meet the Creator](@/about/author.md)
