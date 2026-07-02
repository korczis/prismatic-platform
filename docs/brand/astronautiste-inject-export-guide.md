# ASTRONAUTISTÉ BRAND MYTHOLOGY — `/INJECT` EXPORT GUIDE

**Version**: 1.0.0 | **Status**: Ready for Integration | **Date**: 2026-06-15

---

## OVERVIEW

This document describes how to export and integrate the Astronautisté brand mythology framework into the Prismatic Platform via the `/inject` skill, enabling rapid deployment of visual language, motif assets, and narrative structures across all touchpoints.

## EXPORT STRUCTURE

```
docs/brand/
├── README.md (main entry point)
├── ASTRONAUTISTE_MYTHOLOGY_FRAMEWORK.md (complete framework — this is the primary file)
├── astronautiste-design-system.json (design tokens, color specs, typography)
├── astronautiste-motif-library.md (all 10 motifs + visual expressions + combinations)
├── astronautiste-inject-export-guide.md (this file)
├── assets/
│   ├── illustrations/ (SVG motif library — to be produced)
│   │   ├── motif-01-pale-blue-dot-point.svg
│   │   ├── motif-01-pale-blue-dot-rays.svg
│   │   ├── motif-02-hands-cupping.svg
│   │   ├── ... (3-4 expressions per motif × 10 = 30-40 files)
│   │   └── README.md (illustration usage guide)
│   ├── colors/
│   │   ├── palette.css
│   │   ├── palette.json
│   │   └── palette.png (visual swatch reference)
│   ├── typography/
│   │   ├── font-definitions.css
│   │   └── scale-system.css
│   └── templates/
│       ├── hero-section.html
│       ├── card-layout.html
│       └── data-visualization.html
├── implementation/
│   ├── design-system-checklist.md
│   ├── integration-quick-start.md
│   └── audit-framework.md
└── references/
    ├── inspiration-sources.md
    ├── comparative-analysis.md
    └── glossary.md
```

---

## `/INJECT` USAGE PATTERN

### Invocation Syntax

```bash
/inject astronautiste-brand-mythology
```

### Expected Behavior

When invoked, `/inject` will:

1. **Load metadata** from `astronautiste-design-system.json`
   - Parse color palette → generate design tokens
   - Load typography scale → create CSS/SCSS variables
   - Extract component patterns → generate pattern library

2. **Load narrative framework** from `ASTRONAUTISTE_MYTHOLOGY_FRAMEWORK.md`
   - Index 3 meta-narratives (WITNESS, CONTINUITY, SIGNAL)
   - Index 5 design levels (Cosmic, Institutional, Product, Community, Craft)
   - Load brand essence statements (EN + CZ)

3. **Load motif library** from `astronautiste-motif-library.md`
   - Index all 10 archetypal motifs
   - Map motif combinations and meta-narrative associations
   - Prepare for asset mapping

4. **Make available for downstream processing**:
   - Asset file references (point to SVG directory)
   - Design system tokens (for CSS generation)
   - Narrative templates (for content generation)
   - Audit checklist (for quality validation)

### Use Cases

```bash
# Use case 1: Initialize brand design system for a new project
/inject astronautiste-brand-mythology --init-design-system

# Use case 2: Generate HTML template with Astronautisté styling
/inject astronautiste-brand-mythology --template hero-section

# Use case 3: List all available motifs for content team
/inject astronautiste-brand-mythology --list motifs

# Use case 4: Validate existing design against brand spec
/inject astronautiste-brand-mythology --audit current-design

# Use case 5: Export color palette as CSS/SCSS
/inject astronautiste-brand-mythology --export-colors scss
```

---

## DESIGN SYSTEM INITIALIZATION

### For Figma / Design Tools

**Output**: `.figma-tokens.json` + Figma library structure

```json
{
  "colors": {
    "primary": {
      "void-black": {
        "value": "#0a0a0a",
        "description": "Primary background"
      },
      ...
    }
  },
  "typography": {
    "h1": {
      "fontSize": { "value": "56px" },
      "lineHeight": { "value": "1.2" },
      ...
    }
  }
}
```

### For CSS/Web Projects

**Output**: `astronautiste-design-system.css` or `_astronautiste.scss`

```css
/* Colors */
:root {
  --color-void-black: #0a0a0a;
  --color-presence-white: #f8f8f8;
  --color-signal-red: #e63946;
  --color-prague-gold: #d4a574;
  --color-space-blue: #1d3557;
  --color-growth-green: #06a77d;
}

/* Typography */
:root {
  --font-sans: Inter, system-ui, -apple-system, sans-serif;
  --font-serif: Georgia, 'Times New Roman', serif;
  --font-mono: 'JetBrains Mono', monospace;
  
  --text-h1-size: 56px;
  --text-h1-line-height: 1.2;
  --text-h1-weight: 700;
  --text-h1-letter-spacing: -0.02em;
}
```

### For Storybook / Component Library

**Output**: `storybook-astronautiste.config.ts`

- Button component variants (primary, secondary)
- Card component with Astronautisté styling
- Badge component (semantic colors)
- Divider component
- Typography scale demo
- Color palette story

---

## MOTIF ASSET MAPPING

### SVG Illustration Reference System

Each motif becomes a queryable resource:

```json
{
  "motif": "pale-blue-dot",
  "title_en": "Pale Blue Dot",
  "title_cz": "Bledý Modrý Bod",
  "archetype": "The Humbling Perspective",
  "expressions": [
    {
      "id": "point",
      "title": "Single Point of Light",
      "file": "assets/illustrations/motif-01-pale-blue-dot-point.svg",
      "aspect_ratio": "1:1 or 16:9",
      "usage": "avatars, favicon, loading state",
      "color_scheme": ["#0a0a0a", "#f8f8f8"]
    },
    {
      "id": "rays",
      "title": "Speck with Subtle Rays",
      "file": "assets/illustrations/motif-01-pale-blue-dot-rays.svg",
      "aspect_ratio": "16:9",
      "usage": "hero section, poster, print",
      "color_scheme": ["#0a0a0a", "#f8f8f8"]
    }
  ]
}
```

### Motif Usage in Content

When `/inject` is called with `--list motifs`, output includes:

```
ASTRONAUTISTÉ MOTIF LIBRARY
──────────────────────────────

MOTIF 1: PALE BLUE DOT
  Archetype: The Humbling Perspective
  Meta-narrative: WITNESS (primary), SIGNAL (secondary)
  Brand Activation: "The moment you look, you belong."
  
  Expressions Available:
    ✓ motif-01-pale-blue-dot-point.svg
    ✓ motif-01-pale-blue-dot-rays.svg
    ✓ motif-01-pale-blue-dot-sequence.svg
    ✓ motif-01-pale-blue-dot-sphere.svg
    
  Best Used For:
    - Social media avatars
    - Hero sections
    - Emotional anchors
    - Loading state animations

MOTIF 2: FIRST VIEW (CUPOLA HANDS)
  ...
```

---

## CONTENT STRATEGY INTEGRATION

### Markdown Template Generation

`/inject astronautiste-brand-mythology --generate-content-template <section_name>`

Generates pre-structured markdown with:
- Meta-narrative assignment
- Appropriate motif suggestions
- Brand essence statement callout
- Tone/voice guidelines
- Color palette reference

**Example output**:

```markdown
# Product Features Page

## Meta-Narrative
**SIGNAL** — Truth at Scale

## Recommended Motifs
1. Primary: Most Dangerous Influencer (Motif 10)
2. Secondary: Borders (Motif 3)
3. Tertiary: Sagan Vibe (Motif 7)

## Tone
- Intellectual clarity without jargon
- Anti-hype positioning
- Measurable outcomes emphasized
- System-level thinking

## Brand Essence Reference
> Decisions under uncertainty. Without guessing.

## Visual Guidelines
- Topology-based diagrams (not organic shapes)
- Void Black backgrounds with Presence White foreground
- Signal Red only for emphasis/critical elements
- 40%+ negative space on layouts

## Copy Framework
- Start with a clear value statement
- Support with system-level thinking
- End with invitation (not call-to-action pressure)
```

---

## TEMPLATE GENERATION

### Hero Section Template

`/inject astronautiste-brand-mythology --template hero-section`

**Output**: `hero-section.html` with embedded Astronautisté styling

```html
<section class="hero astronautiste-hero">
  <div class="hero__background">
    <!-- Motif SVG embedded or referenced -->
  </div>
  <div class="hero__content">
    <h1 class="hero__headline">Decisions under uncertainty. Without guessing.</h1>
    <p class="hero__subheadline">Prismatic builds traceable, auditable decision systems...</p>
    <div class="hero__actions">
      <button class="button button--primary">Request Assessment</button>
      <button class="button button--secondary">See the System</button>
    </div>
  </div>
</section>

<style>
  .astronautiste-hero {
    background-color: var(--color-void-black);
    color: var(--color-presence-white);
    padding: var(--spacing-4xl);
    max-width: var(--max-width);
  }
  
  .hero__headline {
    font-family: var(--font-sans);
    font-size: var(--text-h1-size);
    font-weight: 700;
    line-height: var(--text-h1-line-height);
  }
</style>
```

### Data Visualization Template

`/inject astronautiste-brand-mythology --template data-visualization`

**Output**: Pattern library for charts/graphs using Astronautisté color scheme

```javascript
// Chart.js configuration
const astronautisteChartConfig = {
  colors: {
    primary: '#e63946',      // Signal Red
    success: '#06a77d',      // Growth Green
    info: '#1d3557',         // Space Blue
    background: '#0a0a0a',   // Void Black
    text: '#f8f8f8'          // Presence White
  },
  fonts: {
    family: 'Inter, system-ui, sans-serif',
    size: 14
  },
  layout: {
    padding: 32,
    negativeSpace: 0.4
  }
};
```

---

## AUDIT & VALIDATION

### Design System Audit

`/inject astronautiste-brand-mythology --audit <filepath>`

Validates a design file against brand specifications:

```
ASTRONAUTISTÉ BRAND AUDIT REPORT
─────────────────────────────────

File: designs/hero-section.figma
Date: 2026-06-15

✅ COLOR COMPLIANCE
  ✓ Primary colors match spec
  ✓ All text has WCAG AA contrast
  ✗ Signal Red used outside of critical/action contexts (3 instances)
    → Recommendation: Change non-critical Signal Red to Prague Gold

✅ TYPOGRAPHY COMPLIANCE
  ✓ All headings match scale
  ✓ Letter-spacing correct
  ✓ Line heights appropriate

⚠️  MOTIF USAGE
  ✓ Primary motif (Most Dangerous Influencer) identified
  ⚠️  Secondary motif not clearly paired
    → Recommendation: Add Sagan Vibe or Borders for layered meaning

✅ NEGATIVE SPACE
  ✓ Composition maintains 40%+ negative space

✅ LAYOUT RULES
  ✓ No gradients detected
  ✓ Border-radius ≤4px
  ✓ Max width appropriate

OVERALL SCORE: 92/100
ISSUES: 1 non-critical, 1 recommendation
STATUS: APPROVED with minor revision
```

---

## CONTINUOUS INTEGRATION

### Pre-commit Hook Integration

Add to `.githooks/pre-commit.d/`:

```bash
#!/bin/bash
# File: .githooks/pre-commit.d/XX-astronautiste-brand-audit.sh

if git diff --cached --name-only | grep -qE '\.(html|jsx|tsx|figma)'; then
  echo "Running Astronautisté brand audit..."
  /inject astronautiste-brand-mythology --audit --staged || exit 1
fi
```

### CI/CD Pipeline Integration

Add to `.gitlab-ci.yml`:

```yaml
design:brand-audit:
  stage: quality
  script:
    - /inject astronautiste-brand-mythology --audit-all ./designs/
    - /inject astronautiste-brand-mythology --validate-colors ./apps/
  allow_failure: false
  only:
    - merge_requests
```

---

## TEAM ONBOARDING

### Quick Start for Designers

**File**: `docs/brand/implementation/design-system-quick-start.md`

```markdown
# Astronautisté Design System — Quick Start (Designers)

## 1. Load the Design System (2 min)
- Open Figma → Assets → Components
- Import from: docs/brand/astronautiste-design-system.json
- All colors + typography scales are now available

## 2. Choose Your Motif (3 min)
- Go to: docs/brand/astronautiste-motif-library.md
- Find context in "By Application Context" table
- Note primary + secondary motifs

## 3. Locate Illustration (1 min)
- Go to: docs/brand/assets/illustrations/
- Search for: motif-0X-<expression>.svg
- Download + import to Figma

## 4. Apply Styling (5 min)
- Use design tokens from imported JSON
- Follow color rules from design system spec
- Validate with audit checklist

## Result: Branded design ready for handoff in <12 minutes
```

### Quick Start for Content Teams

**File**: `docs/brand/implementation/content-team-quick-start.md`

```markdown
# Astronautisté Brand Mythology — Quick Start (Content)

## 1. Identify Your Meta-Narrative (2 min)
- Is this about observation/perspective? → WITNESS
- Is this about generational/continuity? → CONTINUITY
- Is this about signal/clarity/truth? → SIGNAL

## 2. Pick Your Motif (3 min)
- Table on page X matches context to motifs
- Choose primary (required) + secondary (optional)

## 3. Use Brand Activation Phrases (1 min)
- Each motif has 2-3 brand activation quotes
- Use these as copy inspiration or taglines

## 4. Follow Tone Guidelines (2 min)
- Read "Tone" section for your meta-narrative
- Check "Brand Activations" for writing style

## Result: Content aligned with mythology in <10 minutes
```

---

## ASSET PRODUCTION CHECKLIST

### Phase 1: Foundation (Weeks 1-2)

- [ ] Review framework with design team
- [ ] Approve color palette and typography
- [ ] Prioritize 10 motifs for production
- [ ] Create production brief for illustrator

### Phase 2: Illustration Production (Weeks 3-6)

- [ ] Produce SVG illustrations for Motif 1-5
  - [ ] 4 expressions for Pale Blue Dot
  - [ ] 4 expressions for First View
  - [ ] 4 expressions for Borders
  - [ ] 4 expressions for Evolution
  - [ ] 4 expressions for Generation 2100
  
- [ ] Quality assurance: accessibility, scalability, brand consistency
- [ ] Export all variations (SVG + PNG @ 1x, 2x)

### Phase 3: Motif Library Completion (Weeks 7-10)

- [ ] Produce SVG illustrations for Motif 6-10
- [ ] Create animated sequences (for 3-4 key motifs)
- [ ] Generate topology diagram templates
- [ ] Build data visualization color schemes

### Phase 4: Template & Integration (Weeks 11-12)

- [ ] Create HTML/CSS templates for all 5 design levels
- [ ] Generate Figma library components
- [ ] Set up Storybook component stories
- [ ] Deploy `/inject` integration module

### Phase 5: Testing & Audit (Week 13)

- [ ] Test `/inject` skill across all use cases
- [ ] Validate design system compliance
- [ ] Run audit on 5 sample projects
- [ ] Gather team feedback + iterate

---

## SUCCESS METRICS

### Adoption Metrics
- Design system loaded in N projects within 30 days
- Content created using motif library within 60 days
- Team fluency (designers cite correct motif by name)

### Quality Metrics
- 95%+ brand audit score on new materials
- 0 accessibility violations (WCAG AA minimum)
- Color consistency 100% across touchpoints

### Impact Metrics
- Time to create branded design: <15 minutes (vs. 1+ hour currently)
- Time to write brand-aligned copy: <10 minutes (vs. 30+ min currently)
- Reduced design revisions due to clarity

---

## TROUBLESHOOTING

### Issue: Design Audit Fails on Color Compliance

**Cause**: Non-standard colors used in design  
**Resolution**:
1. Check if color is intentional (secondary/tertiary palette acceptable)
2. If primary palette, swap to approved color from `palette.json`
3. Re-run audit to confirm

### Issue: Motif SVG Doesn't Scale Properly

**Cause**: SVG created with fixed pixel dimensions instead of viewBox  
**Resolution**:
1. Open SVG in editor
2. Verify `<svg viewBox="0 0 1920 1080">` format
3. Remove any `width`/`height` attributes
4. Re-export

### Issue: Typography Doesn't Match on Web

**Cause**: Font not loaded or fallback used  
**Resolution**:
1. Verify `@font-face` declarations in CSS
2. Check font file paths (absolute vs. relative)
3. Test in incognito mode (clear cache)
4. Use Font Loading API to verify

---

## GLOSSARY

- **Motif**: A distinct archetypal visual + narrative concept (one of 10)
- **Expression**: A specific visual manifestation of a motif (3-4 per motif)
- **Meta-narrative**: A high-level story structure (3 total: WITNESS, CONTINUITY, SIGNAL)
- **Design Level**: A scale of application (5 levels: Cosmic to Craft)
- **Topology**: Geometric/mathematical visual style (networks, orbits, paths)
- **Brand Activation**: A short phrase expressing motif essence (for marketing use)
- **Audit**: Validation of design/content against brand specifications

---

## NEXT STEPS

1. **Immediate**: Get stakeholder approval for mythology framework
2. **Week 1**: Brief design team + illustrator on asset production
3. **Weeks 2-6**: Produce Phase 1-2 SVG illustration library
4. **Weeks 7-10**: Complete motif library + templates
5. **Weeks 11-13**: Test `/inject` integration + launch

---

**ASTRONAUTISTÉ BRAND MYTHOLOGY — READY FOR EXPORT**

*Built for precision. Architected for scale. Ready for injection.*

