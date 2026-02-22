---
name: ui-enhance
description: UX improvement with Flowbite design system compliance, accessibility standards, and mobile optimization
argument-hint: [COMPONENT]
model: claude-sonnet-4-20250514
allowed-tools: Task, Read, Write, Edit, Grep, Glob, WebFetch
version: 1.0.0
category: developer-experience
classification: UI/UX ENHANCEMENT & DESIGN COMPLIANCE
operational-authority: Multi-Agent Design System + Accessibility Validation
mission-type: UI/UX Improvement with Design System Compliance
auto-routing: INTELLIGENT EXPERT DISCOVERY
output: ENHANCED COMPONENTS + ACCESSIBILITY FIXES + MOBILE OPTIMIZATION
requires-user-input: false
interactive: false
estimated-duration: 5-15 minutes
success-metrics: Flowbite compliance, WCAG 2.1 AA accessibility, mobile responsive
quality-gates: Design system compliance, accessibility validation, responsive testing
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

**Improvements**:
- ✅ Proper label association
- ✅ ARIA error messaging
- ✅ Visual error states
- ✅ Screen reader support
- ✅ Flowbite error styling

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

**Responsive Breakpoints**:
- Mobile (< 640px): 1 column
- Tablet (640px+): 2 columns
- Desktop (1024px+): 3 columns
- Large Desktop (1280px+): 4 columns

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

- ✅ Semantic HTML elements
- ✅ Proper heading hierarchy (h1 → h2 → h3)
- ✅ Alt text for all images
- ✅ ARIA labels for interactive elements
- ✅ Keyboard navigation support (Tab, Enter, Esc)
- ✅ Focus indicators visible
- ✅ Color contrast ≥ 4.5:1 (text), ≥ 3:1 (UI components)
- ✅ Screen reader announcements
- ✅ Form labels and error messages
- ✅ Skip navigation links

## Performance

- **UX Analysis**: 1-2s (component inspection)
- **Agent Discovery**: <500ms (UI/UX experts)
- **Enhancement Planning**: 2-5s (identify improvements)
- **Code Generation**: 3-10s (apply fixes)
- **Validation**: 5-15s (accessibility + responsive checks)
- **Total**: 11-32s for complete enhancement

## Related Commands

- `/ui-enhance` → `/test` (add accessibility tests)
- `/code` → `/ui-enhance` (implement then polish UI)
- `/refactor` → `/ui-enhance` (refactor then enhance UX)
- `/doc` → `/ui-enhance` (document then improve examples)

## Configuration

**Customize via flags**:
```bash
/ui-enhance "component" --flowbite=strict --wcag=AAA --mobile-first
```

**Flags**:
- `--flowbite=[strict|standard|lenient]` - Compliance level
- `--wcag=[A|AA|AAA]` - Accessibility standard
- `--mobile-first` - Prioritize mobile design
- `--dark-mode` - Ensure dark mode support

## Tips for Best Results

1. **Design System First**: Follow Flowbite patterns consistently
2. **Accessibility**: Test with screen readers (VoiceOver, NVDA)
3. **Mobile**: Test on real devices, not just browser DevTools
4. **Keyboard**: Ensure all interactions work without mouse
5. **Contrast**: Use color contrast checkers

**Good Examples**:
```bash
/ui-enhance "dashboard navigation"
/ui-enhance "form validation feedback --wcag=AAA"
/ui-enhance "mobile responsiveness --mobile-first"
```

---

**Command Status**: ✅ Active
**Version**: 1.0.0
**Last Updated**: 2025-10-02

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
