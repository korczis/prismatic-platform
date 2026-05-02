+++
title = "Structural Dissociation"
weight = 60

[extra]
category = "clinical"
description = "Van der Hart, Nijenhuis, and Steele's theoretical framework for trauma-induced compartmentalization of personality into apparently-normal and emotional parts — the structural substrate of complex dissociative phenomena."
related_terms = ["dissociative-spectrum", "complex-trauma", "trauma-spectrum", "tonic-immobility", "trauma-bond", "fawn-response"]
author = "Tomáš Korcak (korczis)"
reading_time = "3 min"
word_count = 510
date_created = "2026-04-26"
date_modified = "2026-04-26"
keywords = ["structural dissociation", "Van der Hart", "Nijenhuis", "Steele", "ANP", "EP", "Janet", "clinical"]
tags = ["glossary", "epistemic", "kompendium", "clinical"]
quality_score = 82
see_also = ["kompendium", "epistemicka-anihilace"]
image = "/images/sections/glossary.png"
image_alt = "Structural Dissociation - glossary"
+++

## Definition

**Structural dissociation of the personality** is a theoretical framework — developed by Onno van der Hart, Ellert Nijenhuis, and Kathy Steele in *The Haunted Self* (2006) extending earlier work by Pierre Janet — that models trauma-induced dissociation as compartmentalization of the personality into structurally distinct parts with different functional orientations. The framework's central distinction is between **Apparently Normal Parts (ANPs)**, which are oriented toward daily life functioning and avoid traumatic material, and **Emotional Parts (EPs)**, which carry the trauma-related affect, memory, and defensive responses.

The theory distinguishes three levels of structural dissociation by the number and configuration of parts:

- **Primary structural dissociation**: one ANP and one EP — corresponds clinically to PTSD, in which the everyday self is largely intact but trauma-related material erupts as flashbacks, intrusive memories, and emotional dysregulation
- **Secondary structural dissociation**: one ANP and multiple EPs — corresponds to complex PTSD, dissociative disorder not otherwise specified, and severe trauma-related conditions where multiple defensive subsystems (fight, flight, freeze, attach, submit) have differentiated
- **Tertiary structural dissociation**: multiple ANPs and multiple EPs — corresponds to dissociative identity disorder, in which the daily-life functioning capacity itself has been compartmentalized

The theoretical move is to treat dissociation not as a singular state but as a **structural property of the personality** that is the long-term consequence of repeated traumatic experience exceeding integrative capacity, particularly during developmental windows when integration is still under construction.

## Context

For Prismatic, the structural-dissociation framework is the **theoretical lens** through which complex testimonies from severely traumatized subjects can be understood without dismissal. A subject who narrates events with apparent flatness, inconsistency between sessions, or sudden affect-shifts is not necessarily lying or confabulating — these are predictable manifestations of structural dissociation, in which different parts of the personality have different access to memory and different relationships to affect.

Many of the most severe kompendium techniques (EA-3.x family) operate by exploiting or inducing structural dissociation. Coercive-control environments produce the conditions for ANP/EP differentiation: a part of the self that complies with the perpetrator while another carries the rage and terror that compliance requires suppressing. The cumulative effect over years is increasingly entrenched compartmentalization that survives long after the precipitating environment.

The Decision Engine treats indicators consistent with structural dissociation — discontinuous self-reference, large affect-content disparities within single sessions, evidence of compartmentalized memory access — as **flagged conditions** requiring expert clinical review rather than direct platform analysis. The DD/HR-screening surfaces include explicit dissociation-screening protocols and clinical-referral pathways. Platform documentation distinguishes between contradictions arising from intentional deception and contradictions arising from structural dissociation; the two require fundamentally different responses.

## Interactive: ANP / EP Compartmentalization

Trauma severity drives the differentiation of personality into Apparently Normal Parts (ANPs, blue — daily-life functioning) and Emotional Parts (EPs, red — trauma-related affect, memory, defense). Integration strength determines how much information crosses the dissociative barriers (dashed lines). At low trauma + high integration there is one continuous self; at high trauma + low integration the structure fragments into the tertiary configuration of DID.

<div class="bg-gray-800 rounded-xl border border-gray-700 my-8 p-6" x-data="structuralDissociation()">
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-6">
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Trauma Severity: <span class="text-rose-300 font-mono" x-text="trauma"></span>
            </label>
            <input type="range" min="0" max="100" x-model.number="trauma" class="w-full accent-rose-500" />
            <p class="text-xs text-gray-400 mt-1">Cumulative exceedance of integrative capacity — drives part differentiation</p>
        </div>
        <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
                Integration Strength: <span class="text-emerald-300 font-mono" x-text="integration"></span>
            </label>
            <input type="range" min="0" max="100" x-model.number="integration" class="w-full accent-emerald-500" />
            <p class="text-xs text-gray-400 mt-1">Capacity to bridge parts — therapeutic project of trauma treatment</p>
        </div>
    </div>

    <div class="flex flex-wrap gap-2 mb-6">
        <button @click="trauma = 5; integration = 90" class="px-3 py-1 text-xs bg-emerald-700 text-white rounded-md hover:bg-emerald-600">Integrated</button>
        <button @click="trauma = 35; integration = 60" class="px-3 py-1 text-xs bg-amber-700 text-white rounded-md hover:bg-amber-600">Primary (PTSD)</button>
        <button @click="trauma = 65; integration = 40" class="px-3 py-1 text-xs bg-orange-700 text-white rounded-md hover:bg-orange-600">Secondary (CPTSD)</button>
        <button @click="trauma = 95; integration = 15" class="px-3 py-1 text-xs bg-purple-700 text-white rounded-md hover:bg-purple-600">Tertiary (DID)</button>
    </div>

    <div class="grid grid-cols-1 lg:grid-cols-3 gap-4">
        <div class="bg-gray-900 rounded-lg p-4 lg:col-span-2">
            <svg viewBox="0 0 600 320" class="w-full h-80">
                <text x="20" y="20" fill="#9ca3af" font-size="11" font-family="ui-monospace,monospace">PERSONALITY STRUCTURE</text>

                <template x-for="(anp, i) in anpBoxes" :key="'anp-' + i">
                    <g>
                        <rect :x="anp.x" :y="anp.y" width="110" height="60" fill="#1e3a8a" stroke="#3b82f6" stroke-width="2" rx="6"/>
                        <text :x="anp.x + 55" :y="anp.y + 28" fill="#93c5fd" font-size="13" font-family="ui-monospace,monospace" text-anchor="middle" font-weight="700">ANP</text>
                        <text :x="anp.x + 55" :y="anp.y + 46" fill="#bfdbfe" font-size="9" font-family="ui-monospace,monospace" text-anchor="middle" x-text="anp.label"></text>
                    </g>
                </template>

                <template x-for="(ep, i) in epBoxes" :key="'ep-' + i">
                    <g>
                        <rect :x="ep.x" :y="ep.y" width="100" height="55" fill="#7f1d1d" stroke="#f43f5e" stroke-width="2" rx="6"/>
                        <text :x="ep.x + 50" :y="ep.y + 26" fill="#fca5a5" font-size="12" font-family="ui-monospace,monospace" text-anchor="middle" font-weight="700">EP</text>
                        <text :x="ep.x + 50" :y="ep.y + 44" fill="#fecaca" font-size="9" font-family="ui-monospace,monospace" text-anchor="middle" x-text="ep.label"></text>
                    </g>
                </template>

                <template x-for="(link, i) in barrierLinks" :key="'link-' + i">
                    <line :x1="link.x1" :y1="link.y1" :x2="link.x2" :y2="link.y2" :stroke="link.color" :stroke-width="link.width" :stroke-dasharray="link.dash"/>
                </template>

                <text x="20" y="305" :fill="configColor" font-size="13" font-family="ui-monospace,monospace" font-weight="700" x-text="configLabel"></text>
            </svg>
        </div>
        <div class="bg-gray-900 rounded-lg p-4">
            <h4 class="text-sm font-bold mb-3" :class="configTextClass" x-text="configLabel"></h4>
            <dl class="space-y-2 text-xs text-gray-300">
                <div>
                    <dt class="text-gray-400">ANP Count</dt>
                    <dd class="font-mono text-base text-blue-300" x-text="anpCount"></dd>
                </div>
                <div>
                    <dt class="text-gray-400">EP Count</dt>
                    <dd class="font-mono text-base text-rose-300" x-text="epCount"></dd>
                </div>
                <div>
                    <dt class="text-gray-400">Barrier Permeability</dt>
                    <dd class="font-mono" :class="configTextClass" x-text="permeability + '%'"></dd>
                </div>
                <div class="pt-2 border-t border-gray-700">
                    <dt class="text-gray-400">Clinical Picture</dt>
                    <dd class="font-mono" :class="configTextClass" x-text="clinical"></dd>
                </div>
            </dl>
        </div>
    </div>

    <div class="mt-4 text-sm text-gray-300" x-show="config === 'integrated'">
        <span class="text-emerald-400 font-semibold">Integrated.</span> No structural dissociation. Affect, memory, and defensive responses operate within a single coherent personality. Testimony is evaluable on standard coherence criteria.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="config === 'primary'">
        <span class="text-amber-400 font-semibold">Primary structural dissociation (PTSD pattern).</span> One ANP carrying daily life, one EP carrying the trauma. Flashbacks and intrusions erupt from the EP. The everyday self remains largely intact between intrusions.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="config === 'secondary'">
        <span class="text-orange-400 font-semibold">Secondary structural dissociation (CPTSD pattern).</span> One ANP, multiple EPs (fight, flight, freeze, attach, submit have differentiated). Common in chronic developmental trauma; coercive-control survivors. Treatment requires phase-oriented stabilization before processing.
    </div>
    <div class="mt-4 text-sm text-gray-300" x-show="config === 'tertiary'">
        <span class="text-purple-400 font-semibold">Tertiary structural dissociation (DID pattern).</span> Multiple ANPs (daily-life functioning itself compartmentalized) and multiple EPs. Different parts have different memory access. Testimony cannot be evaluated without explicit clinical framing.
    </div>
</div>

<script>
document.addEventListener('alpine:init', () => {
    Alpine.data('structuralDissociation', () => ({
        trauma: 10,
        integration: 80,
        get config() {
            if (this.trauma < 20) return 'integrated';
            if (this.trauma < 50) return 'primary';
            if (this.trauma < 80) return 'secondary';
            return 'tertiary';
        },
        get configColor() {
            if (this.config === 'integrated') return '#10b981';
            if (this.config === 'primary') return '#fbbf24';
            if (this.config === 'secondary') return '#fb923c';
            return '#a855f7';
        },
        get configTextClass() {
            if (this.config === 'integrated') return 'text-emerald-300';
            if (this.config === 'primary') return 'text-amber-300';
            if (this.config === 'secondary') return 'text-orange-300';
            return 'text-purple-300';
        },
        get configLabel() {
            if (this.config === 'integrated') return 'Integrated Personality';
            if (this.config === 'primary') return 'Primary (1 ANP / 1 EP)';
            if (this.config === 'secondary') return 'Secondary (1 ANP / multi EP)';
            return 'Tertiary (multi ANP / multi EP)';
        },
        get clinical() {
            if (this.config === 'integrated') return 'No diagnosis';
            if (this.config === 'primary') return 'PTSD';
            if (this.config === 'secondary') return 'CPTSD / OSDD';
            return 'DID';
        },
        get anpCount() {
            if (this.config === 'tertiary') return 3;
            return 1;
        },
        get epCount() {
            if (this.config === 'integrated') return 0;
            if (this.config === 'primary') return 1;
            if (this.config === 'secondary') return 3;
            return 4;
        },
        get permeability() { return Math.round(this.integration * 0.9 + 5); },
        get anpBoxes() {
            if (this.config === 'tertiary') {
                return [
                    { x: 30, y: 50, label: 'work-self' },
                    { x: 160, y: 50, label: 'home-self' },
                    { x: 290, y: 50, label: 'social-self' }
                ];
            }
            return [{ x: 160, y: 50, label: 'daily-life' }];
        },
        get epBoxes() {
            if (this.config === 'integrated') return [];
            if (this.config === 'primary') return [{ x: 245, y: 180, label: 'trauma' }];
            if (this.config === 'secondary') return [
                { x: 80, y: 180, label: 'fight' },
                { x: 245, y: 180, label: 'flight' },
                { x: 410, y: 180, label: 'freeze' }
            ];
            return [
                { x: 30, y: 180, label: 'fight' },
                { x: 170, y: 180, label: 'flight' },
                { x: 310, y: 180, label: 'freeze' },
                { x: 450, y: 180, label: 'submit' }
            ];
        },
        get barrierLinks() {
            const links = [];
            const perm = this.permeability;
            const dash = perm > 70 ? '0' : perm > 40 ? '4 4' : '2 8';
            const width = Math.max(1, perm / 30);
            const color = perm > 70 ? '#10b981' : perm > 40 ? '#fbbf24' : '#a855f7';
            this.anpBoxes.forEach(anp => {
                this.epBoxes.forEach(ep => {
                    links.push({
                        x1: anp.x + 55, y1: anp.y + 60,
                        x2: ep.x + 50, y2: ep.y,
                        color, width, dash
                    });
                });
            });
            return links;
        }
    }));
});
</script>

## See Also

- [Dissociative Spectrum](@/glossary/dissociative-spectrum.md) — Phenomenological range
- [Complex Trauma](@/glossary/complex-trauma.md) — Etiological context
- [Trauma Spectrum](@/glossary/trauma-spectrum.md) — Parent category
- [Tonic Immobility](@/glossary/tonic-immobility.md) — EP-mediated response
- [Trauma Bond](@/glossary/trauma-bond.md) — EP-mediated attachment
- [Fawn Response](@/glossary/fawn-response.md) — ANP-mediated survival
- [Kompendium](@/kompendium/_index.md) — EA technique taxonomy

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis/prismatic-platform)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](@/developers/_index.md) | [Architecture](@/architecture/_index.md) | [Meet the Creator](@/about/author.md)
