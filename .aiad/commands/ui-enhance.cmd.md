
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/ui-enhance`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /ui-enhance - Command Specification

**Command**: `/ui-enhance` **Agent**: `ui-flowbite-specialist` **Category**: general **Priority**:
normal

## Description

UX improvement with Flowbite design system compliance, accessibility standards, and mobile
optimization

## Command Specification

`command-spec yaml command-spec: id: "ui-enhance" name: "/ui-enhance" version: "1.0.0" agent: "ui-flowbite-specialist" invocation: prefix: "/" argument_hint: "[COMPONENT]" model: "claude-opus-4.5" tools: [Task, Read, Write, Edit, Grep, Glob, WebFetch] parameters: - name: "arg1" position: 1 required: true type: "string" metadata: category: "general" priority: "normal" source: ".claude/commands/ui-enhance.md" migrated_at: "2025-11-13T20:33:09.984575Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **ui-flowbite-specialist** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required)

## Usage Examples

```bash
/ui-enhance "dashboard navigation"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Original Documentation

# 🎨 /ui-enhance - UX Improvement Command

| Attribute | Value | |-----------|-------| | **Classification** | UI/UX ENHANCEMENT & DESIGN
COMPLIANCE | | **Operational Authority** | Multi-Agent Design System Validation | | **Mission Type**
| UI/UX Improvement | | **Auto-Routing** | INTELLIGENT EXPERT DISCOVERY | | **Output** | ENHANCED
COMPONENTS + ACCESSIBILITY + MOBILE |

Design system expert improves UI/UX with Flowbite compliance, accessibility standards, and mobile
optimization.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Component** | $1 (component, page, or system to
enhance) | | **Agent Discovery** | AUTOMATIC (UI/UX + design system experts) | | **Enhancement
Scope** | COMPREHENSIVE (design + accessibility + mobile) | | **Standards** | Flowbite + WCAG 2.1 AA
+ Mobile-first |

## Command Workflow

```
USER INPUT: /ui-enhance "dashboard navigation"
    ↓
PHASE 1: UX ANALYSIS & EXPERT DISCOVERY
    ├── Identify component scope
    ├── Analyze current UI/UX
    ├── Identify design system violations
    ├── Check accessibility issues
    ├── Assess mobile responsiveness
    └── Discover UI/UX experts
    ↓
PHASE 2: DESIGN SYSTEM COMPLIANCE
    ├── Validate Flowbite component usage
    ├── Check TailwindCSS class compliance
    ├── Verify color palette adherence
    ├── Validate typography standards
    └── Check spacing/layout consistency
    ↓
PHASE 3: ACCESSIBILITY VALIDATION
    ├── ARIA attributes validation
    ├── Keyboard navigation testing
    ├── Screen reader compatibility
    ├── Color contrast checking
    └── Focus management validation
    ↓
PHASE 4: MOBILE OPTIMIZATION
    ├── Responsive breakpoint testing
    ├── Touch target sizing
    ├── Mobile navigation patterns
    ├── Performance optimization
    └── Viewport configuration
    ↓
PHASE 5: ENHANCEMENT IMPLEMENTATION
    ├── Apply Flowbite fixes
    ├── Add accessibility improvements
    ├── Optimize for mobile
    ├── Update component code
    └── Generate before/after comparison
    ↓
PHASE 6: VALIDATION & DELIVERABLE
    ├── Visual regression testing
    ├── Accessibility audit (automated)
    ├── Mobile responsiveness check
    ├── Browser compatibility testing
    └── Deliverable: Enhanced components package
```

## Agent Discovery Algorithm

**UI/UX Team Selection**:

1. **Design System Expertise** (45%): - Always include: ui-flowbite-specialist (Flowbite patterns) -
Always include: ui-consistency-coordinator (consistency validation) - Typography:
typography-ux-specialist

2. **Component Type Matching** (35%): - "navigation" → navigation specialists, responsive design
experts - "dashboard" → frontend-dashboard-specialist, chart visualization experts - "forms" → form
design specialists, validation UX experts

3. **Platform Expertise** (20%): - LiveView: phoenix-liveview-specialist - Accessibility:
accessibility compliance experts - Mobile: mobile-first design specialists

## Enhancement Types

### 1. Flowbite Design System Compliance

**Before** (Non-compliant):

```heex
<button class="bg-blue-500 text-white px-4 py-2 rounded">
  Click me
</button>
```

**After** (Flowbite compliant):

```heex
<button type="button"
        class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 me-2 mb-2 dark:bg-blue-600 dark:hover:bg-blue-700 focus:outline-none dark:focus:ring-blue-800">
  Click me
</button>
```

**Improvements**: - ✅ Flowbite color classes - ✅ Focus ring states - ✅ Dark mode support - ✅ Proper
spacing - ✅ Hover states

### 2. Accessibility Enhancements

**Before** (Accessibility issues):

```heex
<div onclick="handleClick()">
  <img src="/icon.png">
  <span>Menu</span>
</div>
```

**After** (WCAG 2.1 AA compliant):

```heex
<button type="button"
        aria-label="Open navigation menu"
        aria-expanded="false"
        aria-controls="nav-menu">
  <img src="/icon.png" alt="Navigation menu icon" role="presentation">
  <span class="sr-only">Menu</span>
</button>
```

**Improvements**: - ✅ Semantic button element - ✅ ARIA labels and attributes - ✅ Screen reader text
- ✅ Alt text for images - ✅ Keyboard accessibility

### 3. Mobile Optimization

**Before** (Desktop-only):

```heex
<nav class="flex space-x-4">
  <a href="/">Home</a>
  <a href="/dashboard">Dashboard</a>
  <a href="/analytics">Analytics</a>
  <a href="/settings">Settings</a>
</nav>
```

**After** (Mobile-responsive):

```heex
<nav class="relative">
  <!-- Mobile hamburger menu -->
  <button type="button"
          class="md:hidden inline-flex items-center p-2 text-sm"
          aria-controls="mobile-menu"
          aria-expanded="false">
    <span class="sr-only">Open main menu</span>
    <svg class="w-6 h-6" fill="currentColor" viewBox="0 0 20 20">
      <!-- Hamburger icon -->
    </svg>
  </button>

  <!-- Desktop navigation -->
  <div class="hidden md:flex space-x-4">
    <a href="/">Home</a>
    <a href="/dashboard">Dashboard</a>
    <a href="/analytics">Analytics</a>
    <a href="/settings">Settings</a>
  </div>

  <!-- Mobile menu -->
  <div id="mobile-menu" class="hidden md:hidden">
    <a href="/" class="block px-3 py-2">Home</a>
    <a href="/dashboard" class="block px-3 py-2">Dashboard</a>
    <a href="/analytics" class="block px-3 py-2">Analytics</a>
    <a href="/settings" class="block px-3 py-2">Settings</a>
  </div>
</nav>
```

**Improvements**: - ✅ Hamburger menu for mobile - ✅ Responsive breakpoints (md:) - ✅ Touch-friendly
targets - ✅ Proper spacing for mobile - ✅ Accessibility maintained

## Usage Examples

### Example 1: Dashboard Navigation Enhancement

```bash
/ui-enhance "dashboard navigation"
```

**Analysis Results**: - ❌ Non-Flowbite button classes - ❌ Missing ARIA attributes - ❌ Not mobile
responsive - ❌ Insufficient color contrast - ❌ Missing dark mode support

**Enhancements Applied**:

1. **Flowbite Compliance**:

```heex
<!-- Before -->
<button class="bg-blue-500 text-white rounded px-4 py-2">
  Dashboard
</button>

<!-- After -->
<button type="button"
        class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-blue-600 dark:hover:bg-blue-700 focus:outline-none dark:focus:ring-blue-800">
  Dashboard
</button>
```

2. **Accessibility**:

```heex
<!-- Dropdown with proper ARIA -->
<button type="button"
        id="dashboard-dropdown-button"
        data-dropdown-toggle="dashboard-dropdown"
        aria-expanded="false"
        aria-haspopup="true">
  Dashboard
  <svg aria-hidden="true" class="w-4 h-4 ml-1" fill="currentColor" viewBox="0 0 20 20">
    <!-- Dropdown icon -->
  </svg>
</button>
```

3. **Mobile Responsive**:

```heex
<!-- Hidden on mobile, visible on tablet+ -->
<div class="hidden md:flex md:items-center md:space-x-4">
  <!-- Desktop nav items -->
</div>

<!-- Mobile menu -->
<div class="md:hidden">
  <!-- Mobile nav items -->
</div>
```

**Improvements**: - ✅ 100% Flowbite compliant - ✅ WCAG 2.1 AA accessibility - ✅ Mobile responsive
(320px+) - ✅ Color contrast ratio 4.5:1 - ✅ Dark mode support

---

### Example 2: Form Validation Feedback

```bash
/ui-enhance "form validation feedback"
```

**Before**:

```heex
<input type="email" name="email">
<span class="text-red-500">Invalid email</span>
```

**After**:

```heex
<div>
  <label for="email" class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
    Your email
  </label>
  <input type="email"
         id="email"
         name="email"
         aria-describedby="email-error"
         aria-invalid="true"
         class="bg-red-50 border border-red-500 text-red-900 placeholder-red-700 text-sm rounded-lg focus:ring-red-500 focus:border-red-500 block w-full p-2.5 dark:bg-red-100 dark:border-red-400"
         placeholder="name@example.com">
  <p id="email-error" class="mt-2 text-sm text-red-600 dark:text-red-500">
    <span class="font-medium">Oops!</span> Please enter a valid email address.
  </p>
</div>
```

**Improvements**: - ✅ Proper label association - ✅ ARIA error messaging - ✅ Visual error states - ✅
Screen reader support - ✅ Flowbite error styling

---

### Example 3: Mobile Responsiveness

```bash
/ui-enhance "mobile responsiveness"
```

**Responsive Grid Enhancement**:

**Before**:

```heex
<div class="grid grid-cols-4 gap-4">
  <div>Card 1</div>
  <div>Card 2</div>
  <div>Card 3</div>
  <div>Card 4</div>
</div>
```

**After**:

```heex
<div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-4">
  <div>Card 1</div>
  <div>Card 2</div>
  <div>Card 3</div>
  <div>Card 4</div>
</div>
```

**Responsive Breakpoints**: - Mobile (< 640px): 1 column - Tablet (640px+): 2 columns - Desktop
(1024px+): 3 columns - Large Desktop (1280px+): 4 columns

---

## Quality Gates

Every enhancement must pass:

```
GATE 1: FLOWBITE COMPLIANCE
├── All components use Flowbite patterns
├── TailwindCSS classes compliant
├── Color palette adherence
├── Dark mode support included
└── PASS/FAIL

GATE 2: ACCESSIBILITY (WCAG 2.1 AA)
├── Color contrast ≥ 4.5:1
├── All interactive elements keyboard accessible
├── Proper ARIA attributes
├── Screen reader compatible
└── PASS/FAIL

GATE 3: MOBILE RESPONSIVENESS
├── Mobile breakpoint (320px+) works
├── Touch targets ≥ 44x44px
├── Viewport meta configured
├── No horizontal scrolling
└── PASS/FAIL

GATE 4: BROWSER COMPATIBILITY
├── Chrome/Edge (latest)
├── Firefox (latest)
├── Safari (latest)
├── Mobile browsers tested
└── PASS/FAIL
```

## Deliverable Structure

```
ui-enhancement-deliverable-[component]-[timestamp]/
├── before/
│   ├── screenshots/
│   │   ├── desktop.png
│   │   ├── tablet.png
│   │   └── mobile.png
│   └── code/
│       └── original-component.heex
├── after/
│   ├── screenshots/
│   │   ├── desktop.png
│   │   ├── tablet.png
│   │   └── mobile.png
│   └── code/
│       └── enhanced-component.heex
├── enhancements/
│   ├── flowbite-fixes.md
│   ├── accessibility-improvements.md
│   └── mobile-optimizations.md
├── validation/
│   ├── accessibility-audit.txt
│   ├── contrast-check.txt
│   ├── mobile-test-results.txt
│   └── browser-compatibility.txt
└── ENHANCEMENT-SUMMARY.md
```

## Accessibility Checklist

- ✅ Semantic HTML elements - ✅ Proper heading hierarchy (h1 → h2 → h3) - ✅ Alt text for all images -
✅ ARIA labels for interactive elements - ✅ Keyboard navigation support (Tab, Enter, Esc) - ✅ Focus
indicators visible - ✅ Color contrast ≥ 4.5:1 (text), ≥ 3:1 (UI components) - ✅ Screen reader
announcements - ✅ Form labels and error messages - ✅ Skip navigation links

## Performance

- **UX Analysis**: 1-2s (component inspection) - **Agent Discovery**: <500ms (UI/UX experts) -
**Enhancement Planning**: 2-5s (identify improvements) - **Code Generation**: 3-10s (apply fixes) -
**Validation**: 5-15s (accessibility + responsive checks) - **Total**: 11-32s for complete
enhancement

## Related Commands

- `/ui-enhance` → `/test` (add accessibility tests) - `/code` → `/ui-enhance` (implement then polish
UI) - `/refactor` → `/ui-enhance` (refactor then enhance UX) - `/doc` → `/ui-enhance` (document then
improve examples)

## Configuration

**Customize via flags**:

```bash
/ui-enhance "component" --flowbite=strict --wcag=AAA --mobile-first
```

**Flags**: - `--flowbite=[strict|standard|lenient]` - Compliance level - `--wcag=[A|AA|AAA]` -
Accessibility standard - `--mobile-first` - Prioritize mobile design - `--dark-mode` - Ensure dark
mode support

## Tips for Best Results

1. **Design System First**: Follow Flowbite patterns consistently 2. **Accessibility**: Test with
screen readers (VoiceOver, NVDA) 3. **Mobile**: Test on real devices, not just browser DevTools 4.
**Keyboard**: Ensure all interactions work without mouse 5. **Contrast**: Use color contrast
checkers

**Good Examples**:

```bash
/ui-enhance "dashboard navigation"
/ui-enhance "form validation feedback --wcag=AAA"
/ui-enhance "mobile responsiveness --mobile-first"
```

---

**Command Status**: ✅ Active **Version**: 1.0.0 **Last Updated**: 2025-10-02

---

**Migration Information**: - **Source**: .claude/commands/ui-enhance.md - **Migrated**:
2025-11-13T20:33:09.986368Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
