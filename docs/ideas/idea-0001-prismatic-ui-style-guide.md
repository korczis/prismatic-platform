+++
title = "IDEA-0001: Prismatic UI Style Guide"
description = "Comprehensive design system for Prismatic multi-agent interface with sleek, scientific, and geek-friendly aesthetics"
date = 2025-01-09
weight = 1

[taxonomies]
tags = ["ui", "design-system", "style-guide", "prismatic"]
categories = ["design", "technical"]
audience = ["developers", "designers", "agents"]
difficulty = ["intermediate", "advanced"]
content_type = ["idea", "specification"]
language = ["english"]
status = ["proposed"]

[extra]
idea_type = "design_system"
priority = "high"
effort_estimate = "medium"
implementation_phase = "planning"
toc = true
github_edit = true
+++

# IDEA-0001: Prismatic UI Style Guide

**Status:** Proposed  
**Type:** Design System  
**Priority:** High  
**Effort:** Medium  

## Abstract

A comprehensive design system for Prismatic that blends sleek minimalism with scientific precision and geek appeal. The system creates a cohesive visual language across all interfaces while maintaining clean typography, intelligent use of color, and subtle depth that hints at the recursive cognition happening beneath.

## Core Philosophy

### Visual Identity Principles

- **Sleek Minimalism:** Remove every unnecessary element, but allow subtle depth through shadows and gradients
- **Scientific Clarity:** Charts, tables, and data-first visuals dominate with white space as oxygen
- **Geek Appeal:** Precise typography, monospace integration, subtle nods to code/CLI aesthetics
- **Futuristic Calm:** No flashy chaos, but subtle prism accents hint at depth and recursion

### Design Metaphor

The **prism** serves as our central metaphor - clear structure that refracts complexity into understandable spectrums. Light enters as unified cognition and emerges as organized, measurable components.

## Color Palette

### Base Foundation (Grey Scientific)

```css
/* Clinical Base Colors */
--bg-base: #F9FAFB;        /* Near-white, clinical clean */
--bg-panels: #F1F5F9;      /* Panel backgrounds */
--bg-cards: #FFFFFF;       /* Card surfaces */
--border-default: #E2E8F0; /* Dividers, borders */
--text-secondary: #94A3B8; /* Secondary text, icons */
--text-primary: #1E293B;   /* Dark text, headings */
```

### Prismatic Accent Spectrum (Sparingly Used)

```css
/* Refracted Light Colors - Use for highlights only */
--prism-cyan: #06B6D4;     /* Trust, clarity, science */
--prism-blue: #3B82F6;     /* Focus, stability */
--prism-purple: #8B5CF6;   /* Creativity, introspection */
--prism-pink: #EC4899;     /* Emotional/affective axes */
--prism-amber: #F59E0B;    /* Alerts, ethical dilemmas */
```

### Semantic States

```css
/* Functional Colors */
--success: #22C55E;        /* Success states */
--warning: #FACC15;        /* Warning states */
--error: #EF4444;          /* Error states */
--info: #06B6D4;           /* Information (same as prism-cyan) */
```

### Usage Rules

- **Grey is the canvas** → Prism colors are the highlights
- **Never more than 1-2 accent tones per screen**
- **60-30-10 rule:** 60% grey base, 30% white/light grey, 10% accent
- **Semantic colors only for status/feedback**

## Typography

### Font Stack

```css
/* Primary Font - Inter (Neutral, scientific) */
--font-primary: 'Inter', system-ui, -apple-system, sans-serif;

/* Display Font - Poppins (Headings only, geometric) */
--font-display: 'Poppins', 'Inter', system-ui, sans-serif;

/* Monospace - JetBrains Mono (Code, metrics, mathematical notation) */
--font-mono: 'JetBrains Mono', 'Fira Code', Consolas, monospace;
```

### Typography Hierarchy

```css
/* Heading Styles */
.text-h1 {
  font-family: var(--font-display);
  font-size: 2.25rem;      /* text-4xl */
  font-weight: 700;        /* font-bold */
  color: var(--text-primary);
  letter-spacing: -0.025em; /* tracking-tight */
  line-height: 1.1;
}

.text-h2 {
  font-family: var(--font-display);
  font-size: 1.875rem;     /* text-3xl */
  font-weight: 600;        /* font-semibold */
  color: var(--text-primary);
  line-height: 1.2;
}

.text-h3 {
  font-family: var(--font-primary);
  font-size: 1.5rem;       /* text-2xl */
  font-weight: 600;
  color: var(--text-primary);
  line-height: 1.3;
}

/* Body Text */
.text-body {
  font-family: var(--font-primary);
  font-size: 1rem;         /* text-base */
  color: var(--text-primary);
  line-height: 1.75;       /* leading-7 */
}

.text-body-large {
  font-size: 1.125rem;     /* text-lg */
  line-height: 1.75;
}

.text-small {
  font-size: 0.875rem;     /* text-sm */
  color: var(--text-secondary);
  line-height: 1.5;
}

/* Monospace (Code, Data, Metrics) */
.text-mono {
  font-family: var(--font-mono);
  font-size: 0.875rem;     /* text-sm */
  color: var(--text-primary);
  background: var(--bg-panels);
  padding: 0.125rem 0.25rem; /* px-1 py-0.5 */
  border-radius: 0.25rem;   /* rounded */
}

.text-mono-block {
  font-family: var(--font-mono);
  font-size: 0.875rem;
  background: var(--bg-panels);
  padding: 1rem;
  border-radius: 0.5rem;    /* rounded-lg */
  border: 1px solid var(--border-default);
}
```

### Mathematical Notation Support

JetBrains Mono supports ligatures for mathematical symbols commonly used in Prismatic:
- `∇` (nabla/gradient operator)
- `∞` (infinity)
- `→` (arrow)
- `≥` `≤` (comparison operators)
- `∈` (element of)

## Layout & Grid System

### Grid Foundation

```css
/* 12-column responsive grid (Tailwind default) */
.container {
  max-width: 80rem;        /* max-w-7xl (1280px) */
  margin: 0 auto;
  padding: 0 1rem;         /* Scientific "centered document" feel */
}

.grid-main {
  display: grid;
  grid-template-columns: repeat(12, 1fr);
  gap: 1.5rem;             /* gap-6 */
}

/* Responsive breakpoints */
@media (max-width: 768px) {
  .container { padding: 0 0.75rem; }
  .grid-main { gap: 1rem; }
}
```

### Spacing System

```css
/* Rhythm locked to multiples of 4px */
--space-1: 0.25rem;       /* 4px */
--space-2: 0.5rem;        /* 8px */
--space-3: 0.75rem;       /* 12px */
--space-4: 1rem;          /* 16px */
--space-6: 1.5rem;        /* 24px */
--space-8: 2rem;          /* 32px */
--space-12: 3rem;         /* 48px */
--space-16: 4rem;         /* 64px */
```

## Component Specifications

### Cards & Panels

```css
.card-base {
  background: var(--bg-cards);
  border-radius: 1rem;      /* rounded-2xl */
  box-shadow: 0 10px 15px -3px rgba(0, 0, 0, 0.1),
              0 4px 6px -2px rgba(0, 0, 0, 0.05); /* shadow-lg */
  border: 1px solid var(--border-default);
  padding: 1.5rem;          /* p-6 */
  transition: all 0.2s ease-in-out;
}

.card-base:hover {
  transform: translateY(-2px);
  box-shadow: 0 20px 25px -5px rgba(0, 0, 0, 0.1),
              0 10px 10px -5px rgba(0, 0, 0, 0.04); /* shadow-xl */
}

.card-accent {
  border-left: 4px solid var(--prism-blue);
}
```

### Buttons

```css
.btn-base {
  font-family: var(--font-primary);
  font-weight: 500;         /* font-medium */
  padding: 0.5rem 1rem;     /* px-4 py-2 */
  border-radius: 0.5rem;    /* rounded-lg */
  border: 1px solid var(--border-default);
  background: var(--bg-cards);
  color: var(--text-primary);
  cursor: pointer;
  transition: all 0.2s ease-in-out;
  display: inline-flex;
  align-items: center;
  gap: 0.5rem;
}

.btn-base:hover {
  background: var(--bg-panels);
  border-color: var(--prism-blue);
  box-shadow: 0 0 0 2px rgba(59, 130, 246, 0.2);
}

.btn-primary {
  background: var(--prism-blue);
  border-color: var(--prism-blue);
  color: white;
}

.btn-primary:hover {
  background: #2563eb;      /* Darker shade */
  box-shadow: 0 0 0 2px rgba(59, 130, 246, 0.3);
}
```

### Navigation

```css
.nav-main {
  background: var(--bg-cards);
  border-bottom: 1px solid var(--border-default);
  padding: 1rem 0;
  backdrop-filter: blur(8px);
  position: sticky;
  top: 0;
  z-index: 50;
}

.nav-item {
  padding: 0.5rem 1rem;
  border-radius: 0.5rem;
  color: var(--text-secondary);
  text-decoration: none;
  transition: all 0.2s ease-in-out;
  font-weight: 500;
}

.nav-item:hover {
  background: var(--bg-panels);
  color: var(--text-primary);
}

.nav-item.active {
  background: var(--bg-panels);
  color: var(--prism-blue);
  border-left: 2px solid var(--prism-blue);
}
```

## Micro-Interactions

### Hover Effects

```css
/* Subtle elevation for interactive elements */
.interactive-lift {
  transition: transform 0.2s ease-out, box-shadow 0.2s ease-out;
}

.interactive-lift:hover {
  transform: translateY(-1px);
  box-shadow: 0 4px 8px rgba(0, 0, 0, 0.12);
}

/* Prism glow for primary actions */
.prism-glow:hover {
  box-shadow: 0 0 0 2px rgba(6, 182, 212, 0.2);
  border-color: var(--prism-cyan);
}
```

### Loading States

```css
.loading-pulse {
  animation: pulse 2s cubic-bezier(0.4, 0, 0.6, 1) infinite;
}

@keyframes pulse {
  0%, 100% { opacity: 1; }
  50% { opacity: 0.7; }
}

.loading-shimmer {
  background: linear-gradient(
    90deg,
    var(--bg-panels) 0%,
    var(--border-default) 50%,
    var(--bg-panels) 100%
  );
  background-size: 200% 100%;
  animation: shimmer 1.5s ease-in-out infinite;
}

@keyframes shimmer {
  0% { background-position: -200% 0; }
  100% { background-position: 200% 0; }
}
```

## Data Visualization

### Chart Color Scheme

```css
/* Subtle, scientific chart colors */
.chart-primary { color: var(--prism-blue); }
.chart-secondary { color: var(--prism-cyan); }
.chart-tertiary { color: var(--prism-purple); }
.chart-quaternary { color: var(--prism-pink); }

/* Chart backgrounds */
.chart-bg {
  background: var(--bg-cards);
  border: 1px solid var(--border-default);
  border-radius: 0.5rem;
}

/* Grid lines */
.chart-grid {
  stroke: var(--border-default);
  stroke-width: 0.5;
  opacity: 0.5;
}
```

### Metrics & KPIs

```css
.metric-card {
  background: var(--bg-cards);
  border: 1px solid var(--border-default);
  border-radius: 0.75rem;
  padding: 1.5rem;
  text-align: center;
}

.metric-value {
  font-family: var(--font-mono);
  font-size: 2rem;
  font-weight: 700;
  color: var(--prism-blue);
  line-height: 1;
}

.metric-label {
  font-size: 0.875rem;
  color: var(--text-secondary);
  text-transform: uppercase;
  letter-spacing: 0.05em;
  margin-top: 0.5rem;
}
```

## Responsive Design

### Breakpoints

```css
/* Mobile First Approach */
@media (min-width: 640px) { /* sm */ }
@media (min-width: 768px) { /* md */ }
@media (min-width: 1024px) { /* lg */ }
@media (min-width: 1280px) { /* xl */ }
@media (min-width: 1536px) { /* 2xl */ }
```

### Container Queries (Future-Ready)

```css
@container (min-width: 320px) {
  .card-responsive { padding: 1rem; }
}

@container (min-width: 480px) {
  .card-responsive { padding: 1.5rem; }
}
```

## Accessibility

### Focus States

```css
.focus-visible {
  outline: 2px solid var(--prism-blue);
  outline-offset: 2px;
  border-radius: 0.25rem;
}

/* High contrast mode support */
@media (prefers-contrast: high) {
  :root {
    --bg-base: #FFFFFF;
    --text-primary: #000000;
    --border-default: #000000;
  }
}

/* Reduced motion support */
@media (prefers-reduced-motion: reduce) {
  * {
    animation-duration: 0.01ms !important;
    animation-iteration-count: 1 !important;
    transition-duration: 0.01ms !important;
  }
}
```

### Screen Reader Support

```css
.sr-only {
  position: absolute;
  width: 1px;
  height: 1px;
  padding: 0;
  margin: -1px;
  overflow: hidden;
  clip: rect(0, 0, 0, 0);
  white-space: nowrap;
  border: 0;
}
```

## Implementation Guidelines

### CSS Custom Properties Usage

```css
:root {
  /* Light mode (default) */
  --mode: 'light';
  
  /* All custom properties defined here */
}

[data-theme='dark'] {
  /* Dark mode overrides */
  --bg-base: #0f172a;
  --bg-panels: #1e293b;
  --bg-cards: #334155;
  --text-primary: #f1f5f9;
  --text-secondary: #94a3b8;
  --border-default: #475569;
}
```

### Component Structure

```html
<!-- Standard card component -->
<div class="card-base card-accent">
  <h3 class="text-h3 mb-4">∇∞ Recursion Depth</h3>
  <div class="metric-value">7.2</div>
  <div class="metric-label">Current Level</div>
</div>
```

### CSS-in-JS Integration (Phoenix/Alpine.js)

```javascript
// Alpine.js component with style integration
document.addEventListener('alpine:init', () => {
  Alpine.data('prismaticCard', () => ({
    elevated: false,
    init() {
      // Component initialization
    },
    elevate() {
      this.elevated = true;
    }
  }));
});
```

## Testing & Validation

### Visual Regression Testing

- **Percy/Chromatic:** Automated screenshot comparison
- **Cross-browser:** Chrome, Firefox, Safari, Edge
- **Responsive:** All breakpoints validated
- **Dark mode:** Both light/dark variants tested

### Performance Metrics

- **Cumulative Layout Shift (CLS):** < 0.1
- **First Contentful Paint (FCP):** < 2s
- **Time to Interactive (TTI):** < 3s
- **Accessibility Score:** 100/100

### Code Quality

```bash
# CSS validation
stylelint styles/**/*.css

# Accessibility testing
axe-core automated testing
WAVE manual validation

# Performance monitoring
Lighthouse CI integration
```

## Migration Strategy

### Phase 1: Foundation (Week 1-2)
- Implement CSS custom properties system
- Create base typography and spacing
- Build core component library

### Phase 2: Components (Week 3-4)
- Implement card, button, navigation components
- Add micro-interactions and hover states
- Test responsive behavior

### Phase 3: Data Visualization (Week 5-6)
- Create chart color schemes
- Implement metric display components
- Add loading and error states

### Phase 4: Integration (Week 7-8)
- Integrate with existing Phoenix templates
- Add Alpine.js interactions
- Performance optimization and testing

## Future Considerations

### Design Tokens

```json
{
  "color": {
    "base": {
      "white": { "value": "#FFFFFF" },
      "grey-50": { "value": "#F9FAFB" }
    },
    "prism": {
      "blue": { "value": "#3B82F6" },
      "cyan": { "value": "#06B6D4" }
    }
  }
}
```

### Component Library

- **Storybook Integration:** Component documentation and testing
- **Design System Package:** Reusable across multiple projects
- **Figma Integration:** Design-to-code workflow
- **Documentation Site:** Comprehensive usage guidelines

## Success Metrics

### Quantitative
- **Development Velocity:** 25% faster UI implementation
- **Design Consistency:** 95% component reuse rate
- **Accessibility Score:** 100/100 (WCAG 2.1 AA)
- **Performance:** All Core Web Vitals in green

### Qualitative
- **Developer Experience:** Intuitive component API
- **Visual Coherence:** Consistent prism metaphor application
- **Scientific Aesthetic:** Clean, precise, data-forward design
- **Brand Recognition:** Distinctive Prismatic visual identity

---

This comprehensive style guide establishes Prismatic's visual identity while maintaining the balance between sleek minimalism, scientific precision, and geek appeal that defines the brand.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
