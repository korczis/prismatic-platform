---
policy-spec: "2.0"
name: "uidl-hero-section-enforcement"
version: "1.1.0"
description: "UIDL (UI Design Language) Hero Section Enforcement - FLLM Superset for unified page heroes"
enforcement: mandatory
scope: "apps/prismatic_web/**/*.html.heex"
created: "2026-03-24"
doctrine: "3NL+NMND+NWB+FLLM+UIDL"
compliance: absolute
authority: "archer-supreme"
clearance: "cosmic"
parent-doctrine: "fllm-universal-enforcement"
---

# UIDL — Vynucování unifikovaných hero sekcí (UIDL Hero Section Enforcement Policy)

**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)

## 🇨🇿 Manažerské shrnutí

Tato politika definuje **UIDL (UI Design Language)** jako **superset doktríny FLLM**, který vynucuje unifikované hero sekce napříč všemi stránkami platformy. Každá stránka, která zobrazuje hero/header sekci na vrcholu, MUSÍ používat sdílenou komponentu `<.hero_section>` z `PrismaticWeb.Components.HeroSection` — žádné vlastní `<section class="bg-gradient-to-br ...">` markup, žádné inline `min-h-[80vh]` styling. Důvod: brand consistency. Když 1 191+ rout používá stejný hero komponent se stejnými prop (title, subtitle, gradient, min_height, badge slot, cta slot), výsledná platforma má jednotný vizuální jazyk — uživatel okamžitě pozná, že je v "Prismatic" prostředí, bez ohledu na konkrétní doménu (OSINT, DD, Academy, EASM).

Politika definuje **5 pravidel (R1-R5)**: R1 mandatorní použití komponenty — BANNED jsou custom hero markup a inline hero styling, REQUIRED je `<.hero_section title=... subtitle=... gradient=... min_height=...>` s `<:badge>` a `<:cta>` slots. R2 konzistentní hero struktura — každý hero MUSÍ mít title (povinné), subtitle (povinné pro presentation pages), gradient (unikátní per-section barevná identita), min_height (`min-h-[60vh]` pro tab pages, `min-h-[80vh]` pro landing pages), badge slot (recommended), cta slot (recommended). R3 CTA button consistency — primary CTA má `class="inline-flex items-center justify-center px-7 py-3.5 text-sm font-semibold text-gray-950 rounded-lg bg-white hover:bg-gray-100 transition-all duration-200"`, secondary CTA má identickou strukturu ale `text-gray-300 border border-white/10 rounded-lg hover:bg-white/5 hover:text-white`. R4 gradient color identity — každá doménová sekce má designovaný gradient (Overview `from-indigo-900 via-blue-900 to-slate-900`, Pipeline `from-cyan-900 via-blue-900 to-slate-900`, Agents `from-emerald-900 via-teal-900 to-slate-900`, NMND `from-orange-900 via-red-900 to-slate-900`, Architecture `from-violet-900 via-purple-900 to-slate-900`, atd. — celkem 15 doménových identit). R5 content below hero — sekce pod heroem MUSÍ následovat: `max-w-screen-xl mx-auto px-4 py-12` container, `bg-gray-900 border border-gray-800 rounded-xl` card pattern s `hover:border-gray-700 transition-colors`, responsive grid `grid-cols-1 md:grid-cols-2 lg:grid-cols-3`.

Vynucování probíhá ve **třech vrstvách**: (1) Pre-commit hook validuje, že všechny nové/modifikované `.heex` soubory používají `hero_section` komponent, (2) Code review — UIDL compliance je mandatorní review criterion, (3) CI/CD gate — automatizovaná UIDL validation v pipeline. Validační příkazy: `just validate-uidl`, `grep -rn "hero_section" apps/prismatic_web/lib/ --include="*.heex"`, `grep -rn "min-h-\[.*vh\].*bg-gradient" apps/prismatic_web/lib/ --include="*.heex" | grep -v "hero_section"` (detekce non-compliant custom heroes). Exemptions (UIDL:EXEMPT): admin pages (`/admin/*`), API documentation (`/api/*`), error pages (400, 404, 500), modal/dialog komponenty, embedded widgets — označení `<%!-- UIDL:EXEMPT - [reason] --%>`. Doctrine hierarchy: FLLM (Flowbite LLM Design System parent) → UIDL (FLLM superset specializovaný na hero sekce, page headers, tab navigation) s povinným použitím `PrismaticWeb.Components.HeroSection` komponenty. Autoritou je ARCHER SUPREME s COSMIC CLEARANCE.

## Original English specification

## Purpose

Establish **UIDL (UI Design Language)** as an **FLLM superset** that enforces unified hero sections across ALL platform pages. Every page with a leading hero section MUST use the shared `HeroSection` component (`PrismaticWeb.Components.HeroSection`) to ensure visual consistency.

## Doctrine Hierarchy

```yaml
doctrine_hierarchy:
  FLLM: "Flowbite LLM Design System (parent)"
  UIDL: "UI Design Language (FLLM superset)"
    scope: "Hero sections, page headers, tab navigation"
    enforcement: "Mandatory shared component usage"
    component: "PrismaticWeb.Components.HeroSection"
```

## UIDL Hero Section Rules

### Rule 1: Mandatory Component Usage

Every page that displays a hero/header section MUST use `<.hero_section>` from `PrismaticWeb.Components.HeroSection`.

**BANNED patterns:**
```heex
<%!-- BANNED: Custom hero markup --%>
<section class="bg-gradient-to-br ...">
  <h1>Custom Hero</h1>
</section>

<%!-- BANNED: Inline hero styling --%>
<div class="min-h-[80vh] bg-gradient-...">
```

**REQUIRED pattern:**
```heex
<%!-- REQUIRED: Use shared component --%>
<.hero_section
  title="Page Title"
  subtitle="Page description"
  gradient="from-indigo-900 via-blue-900 to-slate-900"
  min_height="min-h-[60vh]"
>
  <:badge>
    <span class="text-indigo-400">Label</span> Description
  </:badge>
  <:cta>
    <.link navigate={~p"/target"} class="...">Action</.link>
  </:cta>
</.hero_section>
```

### Rule 2: Consistent Hero Structure

Every hero section MUST include:
1. **title** (required) - Main page heading
2. **subtitle** (required for presentation pages) - Descriptive text
3. **gradient** - Unique per-section color identity
4. **min_height** - `min-h-[60vh]` for tab pages, `min-h-[80vh]` for landing pages
5. **badge slot** (recommended) - Context label above title
6. **cta slot** (recommended) - Primary + secondary action buttons

### Rule 3: CTA Button Consistency

Primary CTA:
```
class="inline-flex items-center justify-center px-7 py-3.5 text-sm font-semibold text-gray-950 rounded-lg bg-white hover:bg-gray-100 transition-all duration-200"
```

Secondary CTA:
```
class="inline-flex items-center justify-center px-7 py-3.5 text-sm font-semibold text-gray-300 border border-white/10 rounded-lg hover:bg-white/5 hover:text-white transition-all duration-200"
```

### Rule 4: Gradient Color Identity

Each domain section has a designated gradient identity:

| Domain | Gradient |
|--------|----------|
| Overview/General | `from-indigo-900 via-blue-900 to-slate-900` |
| Pipeline | `from-cyan-900 via-blue-900 to-slate-900` |
| Agents | `from-emerald-900 via-teal-900 to-slate-900` |
| NMND/Doctrine | `from-orange-900 via-red-900 to-slate-900` |
| Architecture | `from-violet-900 via-purple-900 to-slate-900` |
| Cases/DD | `from-amber-900 via-orange-900 to-slate-900` |
| Knowledge | `from-sky-900 via-blue-900 to-slate-900` |
| Evolution | `from-fuchsia-900 via-purple-900 to-slate-900` |
| Tech Stack | `from-slate-800 via-gray-900 to-slate-900` |
| Integration | `from-teal-900 via-cyan-900 to-slate-900` |
| UI/Design | `from-pink-900 via-rose-900 to-slate-900` |
| Security | `from-red-900 via-rose-900 to-slate-900` |
| Testing | `from-lime-900 via-green-900 to-slate-900` |
| Business | `from-emerald-900 via-green-900 to-slate-900` |
| Roadmap | `from-indigo-900 via-violet-900 to-slate-900` |

### Rule 5: Content Below Hero

Content sections below the hero MUST follow:
- `max-w-screen-xl mx-auto px-4 py-12` container
- `bg-gray-900 border border-gray-800 rounded-xl` card pattern
- `hover:border-gray-700 transition-colors` hover effect
- Responsive grid: `grid-cols-1 md:grid-cols-2 lg:grid-cols-3`

## Validation

```bash
# Validate UIDL compliance
just validate-uidl

# Check hero section usage
grep -rn "hero_section" apps/prismatic_web/lib/ --include="*.heex"

# Detect non-compliant custom heroes (BANNED)
grep -rn "min-h-\[.*vh\].*bg-gradient" apps/prismatic_web/lib/ --include="*.heex" | grep -v "hero_section"
```

## Enforcement

- **Pre-commit hook**: Validates all new/modified .heex files use `hero_section` component
- **Code review**: UIDL compliance is a mandatory review criterion
- **CI/CD gate**: Automated UIDL validation in pipeline

## Exemptions

Pages that do NOT need hero sections (UIDL:EXEMPT):
- Admin pages (`/admin/*`)
- API documentation (`/api/*`)
- Error pages (400, 404, 500)
- Modal/dialog components
- Embedded widgets

Mark exemptions with: `<%!-- UIDL:EXEMPT - [reason] --%>`
