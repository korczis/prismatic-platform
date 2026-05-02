+++
title = "Schema Theory"
weight = 60

[extra]
category = "epistemic"
description = "Cognitive framework treating long-term knowledge as organized templates that guide perception, comprehension, and memory — the structures targeted by adversarial techniques aiming to install durable interpretive bias."
related_terms = ["mental-models", "default-mode-network", "system-1-system-2", "neuroplasticity", "cognitive-flexibility", "complex-trauma"]
author = "Tomáš Korcak (korczis)"
reading_time = "3 min"
word_count = 510
date_created = "2026-04-26"
date_modified = "2026-04-26"
keywords = ["schema", "schema theory", "Bartlett", "Piaget", "scripts", "frames", "epistemic"]
tags = ["glossary", "epistemic", "kompendium", "cognitive-science"]
quality_score = 82
see_also = ["kompendium", "epistemicka-anihilace"]
image = "/images/sections/glossary.png"
image_alt = "Schema Theory - glossary"
+++

## Definition

**Schema theory** is a family of cognitive frameworks treating long-term knowledge as organized **schemas** — generic templates encoding the typical structure of objects, situations, sequences, and roles. The concept has multiple lineages: Bartlett's (1932) *Remembering* introduced schemas to explain reconstructive memory; Piaget developed schemas as the units of cognitive development; Minsky's frames (1974), Schank and Abelson's scripts (1977), and Rumelhart's schema theory (1980) developed the construct in artificial intelligence and cognitive psychology respectively.

A schema is **abstract**, **active**, and **knowledge-laden**. It is abstract in that it encodes generic structure rather than specific instances ("restaurant" rather than memory of last Tuesday's dinner). It is active in that it operates as an interpretive lens during perception and comprehension, not merely as a passive store; the schema activated by initial input shapes what subsequent input is attended to, what is encoded, and what is inferred when input is incomplete. It is knowledge-laden in that it carries default values, expected sequences, and slot constraints that fill in unspecified detail automatically.

Schemas are **acquired and modified** through experience: repeated exposure to a situation type produces increasingly refined and rapidly-deployable schemas, which is one route by which expertise reduces working-memory demands. Schemas are also **stable**: they resist correction by single counter-examples, with the typical mode of revision being either ignoring the discrepancy, treating it as a special case, or — under sustained pressure — accommodation through structural reorganization (Piaget's distinction between assimilation and accommodation).

## Context

Within Prismatic's threat model, schemas occupy a position similar to but more general than mental models: schemas are the **stored templates** from which working mental models are dynamically constructed. Corrupting a schema produces a more durable effect than corrupting a single mental model, because the schema will be retrieved and instantiated in many future situations.

Schema-level attacks (kompendium EA-1.4 family) operate by repeatedly engaging a target with situations that fit a corrupted template — engineered exemplars chosen to be structurally consistent with the schema the manipulator wishes to install. After sufficient exposure, the corrupted schema becomes the default interpretive lens applied to new situations, including situations where the schema is wildly inappropriate. The "all victims of this kind of abuse exaggerate" schema, the "this kind of business arrangement always works out fine" schema, the "people from group X always behave this way" schema — these and many similar corrupted schemas are the durable damage of long-term epistemic manipulation.

The Decision Engine treats systematic patterns in subject interpretations — recurring frames applied across heterogeneous situations — as **schema-level diagnostic signals** worth surfacing explicitly. Platform documentation distinguishes between **acute belief errors** (correctable by evidence) and **schema-level corruption** (requiring structured rehabilitation that exposes the schema itself to scrutiny).

## Interactive: Assimilation vs Accommodation

Piaget's two routes for handling new data: **assimilation** (data fits an existing slot, schema unchanged) or **accommodation** (data forces structural revision). When the schema is too rigid to deform and the data is too novel to assimilate, the result is **epistemic conflict** — the cognitive jam that adversarial techniques exploit by sustaining novelty just above the rigidity threshold.

<div class="bg-gray-800 rounded-xl border border-gray-700 my-8 p-6" x-data="schemaTheory()">
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-6">
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Data Novelty: <span class="text-amber-300 font-mono" x-text="novelty"></span>
            </label>
            <input type="range" min="0" max="100" x-model.number="novelty" class="w-full accent-amber-500" />
            <p class="text-xs text-gray-400 mt-1">How far the incoming datum deviates from existing slot templates</p>
        </div>
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Schema Rigidity: <span class="text-rose-300 font-mono" x-text="rigidity"></span>
            </label>
            <input type="range" min="0" max="100" x-model.number="rigidity" class="w-full accent-rose-500" />
            <p class="text-xs text-gray-400 mt-1">Resistance to structural reorganization under pressure</p>
        </div>
    </div>

    <div class="flex flex-wrap gap-2 mb-6">
        <button @click="novelty = 25; rigidity = 50" class="px-3 py-1 text-xs bg-emerald-700 text-white rounded-md hover:bg-emerald-600">Stable Learning</button>
        <button @click="novelty = 70; rigidity = 35" class="px-3 py-1 text-xs bg-blue-700 text-white rounded-md hover:bg-blue-600">Accommodation Phase</button>
        <button @click="novelty = 60; rigidity = 90" class="px-3 py-1 text-xs bg-amber-700 text-white rounded-md hover:bg-amber-600">Rigid Schema</button>
        <button @click="novelty = 85; rigidity = 95" class="px-3 py-1 text-xs bg-rose-700 text-white rounded-md hover:bg-rose-600">Adversarial Schema Lock (EA-1.4)</button>
    </div>

    <div class="grid grid-cols-1 lg:grid-cols-3 gap-4">
        <div class="bg-gray-900 rounded-lg p-4 lg:col-span-2">
            <svg viewBox="0 0 600 280" class="w-full h-64">
                <circle cx="300" cy="140" :r="schemaRadius" :fill="schemaFill" :stroke="schemaStroke" stroke-width="3" stroke-opacity="0.9"/>
                <text x="300" y="135" fill="#f9fafb" font-size="13" font-family="ui-monospace,monospace" text-anchor="middle" font-weight="700">SCHEMA</text>
                <text x="300" y="152" fill="#d1d5db" font-size="10" font-family="ui-monospace,monospace" text-anchor="middle" x-text="'rigidity ' + rigidity"></text>

                <template x-for="(slot, idx) in slots" :key="idx">
                    <circle :cx="slot.x" :cy="slot.y" r="14" :fill="slot.filled ? '#10b981' : '#374151'" stroke="#9ca3af" stroke-width="1"/>
                </template>

                <g :transform="'translate(' + dataX + ', 50)'">
                    <rect x="-12" y="-12" width="24" height="24" :fill="dataColor" stroke="#f3f4f6" stroke-width="2" :transform="'rotate(' + (novelty * 0.45) + ')'"/>
                    <text x="0" y="-20" fill="#9ca3af" font-size="10" font-family="ui-monospace,monospace" text-anchor="middle">incoming datum</text>
                </g>
                <line :x1="dataX" y1="62" :x2="dataX" y2="115" :stroke="resultColor" stroke-width="2" stroke-dasharray="4 3"/>
            </svg>
        </div>

        <div class="bg-gray-900 rounded-lg p-4">
            <h4 class="text-sm font-bold mb-3" :class="resultClass" x-text="resultTitle"></h4>
            <dl class="space-y-2 text-xs text-gray-300">
                <div>
                    <dt class="text-gray-400">Assimilation</dt>
                    <dd class="font-mono text-emerald-300" x-text="counts.assimilation"></dd>
                </div>
                <div>
                    <dt class="text-gray-400">Accommodation</dt>
                    <dd class="font-mono text-blue-300" x-text="counts.accommodation"></dd>
                </div>
                <div class="pt-2 border-t border-gray-700">
                    <dt class="text-gray-400">Epistemic Conflict</dt>
                    <dd class="font-mono text-rose-300" x-text="counts.conflict"></dd>
                </div>
            </dl>
        </div>
    </div>

    <div class="mt-4 text-sm text-gray-300" x-show="result === 'assimilation'">
        <span class="text-emerald-400 font-semibold">Assimilation.</span> The datum fits a vacant slot. The schema absorbs it without structural revision — fast, cheap, low-effort. This is also the failure mode by which engineered exemplars are absorbed into corrupted schemas without triggering revision.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="result === 'accommodation'">
        <span class="text-blue-400 font-semibold">Accommodation.</span> Novelty exceeded what existing slots could absorb; the schema deformed to make room. Slow, costly, and the route by which schemas can be repaired from within.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="result === 'conflict'">
        <span class="text-rose-400 font-semibold">Epistemic conflict.</span> Novelty too high to assimilate, rigidity too high to accommodate. The system jams: the datum is rejected as not-fitting, dissociated, or held in unresolved contradiction. Sustained operation in this regime is the signature of adversarial schema lock.
    </div>
</div>

<script>
document.addEventListener('alpine:init', () => {
    Alpine.data('schemaTheory', () => ({
        novelty: 30,
        rigidity: 50,
        slots: [
            { x: 220, y: 100, filled: true },
            { x: 380, y: 100, filled: true },
            { x: 220, y: 180, filled: false },
            { x: 380, y: 180, filled: false },
            { x: 300, y: 210, filled: true }
        ],
        get dataX() { return 100 + (this.novelty / 100) * 400; },
        get schemaRadius() { return 100 - (this.novelty - this.rigidity) * 0.15; },
        get schemaFill() {
            if (this.result === 'conflict') return '#7f1d1d';
            if (this.result === 'accommodation') return '#1e40af';
            return '#064e3b';
        },
        get schemaStroke() {
            if (this.result === 'conflict') return '#f43f5e';
            if (this.result === 'accommodation') return '#3b82f6';
            return '#10b981';
        },
        get dataColor() {
            if (this.novelty < 40) return '#10b981';
            if (this.novelty < 70) return '#f59e0b';
            return '#f43f5e';
        },
        get result() {
            if (this.novelty <= this.rigidity * 0.6 + 10) return 'assimilation';
            if (this.rigidity < 70 && this.novelty < 90) return 'accommodation';
            return 'conflict';
        },
        get resultColor() {
            if (this.result === 'assimilation') return '#10b981';
            if (this.result === 'accommodation') return '#3b82f6';
            return '#f43f5e';
        },
        get resultTitle() {
            if (this.result === 'assimilation') return 'Assimilation';
            if (this.result === 'accommodation') return 'Accommodation';
            return 'Epistemic Conflict';
        },
        get resultClass() {
            if (this.result === 'assimilation') return 'text-emerald-300';
            if (this.result === 'accommodation') return 'text-blue-300';
            return 'text-rose-300';
        },
        get counts() {
            const r = this.result;
            return {
                assimilation: r === 'assimilation' ? Math.round(80 - this.novelty * 0.4) : Math.max(0, 30 - this.novelty * 0.2) | 0,
                accommodation: r === 'accommodation' ? Math.round(60 - this.rigidity * 0.3) : (r === 'conflict' ? Math.round(10) : Math.round(20)),
                conflict: r === 'conflict' ? Math.round((this.novelty + this.rigidity) / 2) : Math.max(0, Math.round((this.novelty - this.rigidity * 0.5) * 0.2))
            };
        }
    }));
});
</script>

## See Also

- [Mental Models](@/glossary/mental-models.md) — Schemas instantiated as situations
- [Default Mode Network](@/glossary/default-mode-network.md) — Stores self-relevant schemas
- [System 1 / System 2](@/glossary/system-1-system-2.md) — Schemas drive System 1
- [Neuroplasticity](@/glossary/neuroplasticity.md) — Mechanism of schema installation
- [Cognitive Flexibility](@/glossary/cognitive-flexibility.md) — Capacity for schema revision
- [Complex Trauma](@/glossary/complex-trauma.md) — Schema-level damage
- [Kompendium](@/kompendium/_index.md) — EA technique taxonomy

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis/prismatic-platform)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](@/developers/_index.md) | [Architecture](@/architecture/_index.md) | [Meet the Creator](@/about/author.md)
