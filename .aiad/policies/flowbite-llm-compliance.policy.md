---
policy-spec: "1.0"
name: "flowbite-llm-compliance"
version: "1.1.0"
description: "Enforces Flowbite LLM design system compliance across all documentation and user interfaces"
enforcement: mandatory
scope: "**/*.md, **/*.html, **/*.heex, **/*.eex"
created: "2026-03-12"
doctrine: "no-mercy-no-doubts"
compliance: mandatory
authority: "archer-supreme"
clearance: "cosmic"
---

# FLLM — Vynucování souladu s Flowbite LLM (Flowbite LLM Compliance Policy)

**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)

## 🇨🇿 Manažerské shrnutí

Tato politika vynucuje **přísnou CSS hygienu pro veškerý LLM-generovaný HTML/HEEx kód** napříč platformou Prismatic. Hlavní cíl: zajistit, aby AI asistent (Claude Code) **nikdy negeneroval inline `style="..."` atributy, vlastní `<style>` bloky, ani vlastní CSS class definice**. Místo toho musí výhradně používat utility třídy z Tailwind CSS frameworku a hotové komponenty z knihovny Flowbite. Důvod této striktnosti je čistě praktický — když každý vygenerovaný kus UI sleduje stejný design systém, výsledek je vizuálně konzistentní napříč 92 umbrella aplikacemi a 1 191+ routami, bez ručního "vyžehlování" stylů post-hoc.

Politika definuje **5 povinných kategorií komponent**: alerty/callouty (musí používat Flowbite alert pattern s `role="alert"` a SVG ikonou), badges (status pilíře jako `NMND`, `NWB`, `ARCHER SUPREME` mají přidělené barvy z palety), karty (metric cards pro statistiky, content cards pro sekce dokumentace), navigace (tabulky s Flowbite stylováním, nikoliv markdown tabulky), a typografická hierarchie (H1-H4 s konkrétní velikostí + váhou). Dále vynucuje dark theme barevný systém — pozadí `bg-gray-900`/`bg-gray-800`, text `text-white`/`text-gray-300`, status barvy zelená/žlutá/červená/modrá/fialová pro success/warning/error/info/cosmic.

Mobile-first responsive design je **mandatorní** — `lg:` breakpoint je primární (desktop 1024px+), sidebary musí mít `hidden lg:block` (jinak překrývají hlavní obsah na tabletu), grid layouty `lg:grid-cols-4` (3/4 main + 1/4 sidebar) nebo `lg:grid-cols-3` (2/3 main + 1/3 sidebar). Zakázáno je používat `dark:` prefix třídy — celá platforma je vždy dark, takže prefix je redundantní a způsobuje inkonzistenci.

Vynucování probíhá **dvoufázově**: pre-commit hook (pomocí `scripts/validate-flowbite-components.sh`, `validate-flowbite-colors.sh`, `validate-flowbite-typography.sh`, `validate-flowbite-responsive.sh`) blokuje commit při porušení L1-L4 (komponenty, barvy, typografie, responsive design), CI/CD gate pak validuje L5 (accessibility — ARIA labels, sémantický HTML, klávesová navigace). Politika nemá výjimky — každá komponenta, která neprojde Flowbite LLM compliance, musí být buď redesignována, nebo úplně odstraněna z platformy. Autoritu nad standardem má **ARCHER SUPREME (COSMIC CLEARANCE)**, eskalační cesta vede přes automatickou validaci → pre-commit → CI/CD → manuální review.

## Original English specification

## Purpose

Enforce consistent Flowbite LLM design system patterns across all platform documentation, user interfaces, and component libraries to ensure:
- Consistent visual hierarchy and information architecture
- Accessible and responsive design patterns
- Professional UI/UX standards aligned with modern design systems
- Cross-platform design consistency and maintainability

## Reference Standards

- **Primary**: [Flowbite LLM Documentation](https://flowbite.com/docs/getting-started/llm/)
- **Local Reference**: `sites/promo/FLOWBITE-REFERENCE.md`
- **Component Library**: [Flowbite Components](https://flowbite.com/docs/components/)
- **Integration Guide**: [Flowbite MCP Server](https://github.com/themesberg/flowbite-mcp)

## Scope & Enforcement

### **Affected Files**
```yaml
scope:
  documentation:
    - "**/*.md" # All markdown documentation
    - "CLAUDE.md" # Primary platform navigation
    - "AGENTS.md" # Agent ecosystem navigation
    - ".aiad/**/*.md" # AIAD ecosystem documentation

  ui_templates:
    - "**/*.html" # Zola templates (promo site)
    - "**/*.heex" # Phoenix LiveView templates
    - "**/*.eex" # Phoenix view templates

  component_libraries:
    - "apps/prismatic_web/lib/prismatic_web/components/**"
    - "apps/*/lib/*/components/**"
```

### **Enforcement Level**
- **Authority**: ARCHER SUPREME with COSMIC CLEARANCE
- **Doctrine**: NO MERCY, NO DOUBTS + NO WAY BACK
- **Compliance**: MANDATORY (no exceptions permitted)
- **Validation**: Pre-commit hooks + CI/CD gates

## Component Standards

### **1. Alert/Callout Components**

**Policy**: All warning/info/error callouts MUST use Flowbite alert components instead of markdown blockquotes.

**Correct Pattern**:
```html
<div class="flex p-4 mb-4 text-sm text-red-300 rounded-lg bg-red-900/50 border border-red-700" role="alert">
    <svg class="flex-shrink-0 inline w-4 h-4 me-3 mt-[2px]" aria-hidden="true" fill="currentColor" viewBox="0 0 20 20">
        <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
    </svg>
    <div>
        <span class="font-medium text-red-200">Alert Title</span>
        <div class="mt-1 text-red-300">Alert content with proper styling...</div>
    </div>
</div>
```

**Forbidden Pattern**:
```markdown
> **⚠️ Warning Message**
> This is a blockquote-style alert
```

### **2. Badge Components**

**Policy**: Status indicators, labels, and categories MUST use Flowbite badge components.

**Standard Patterns**:
```html
<!-- Status Badges -->
<span class="bg-green-100 text-green-800 text-xs font-medium px-2.5 py-0.5 rounded">ACTIVE</span>
<span class="bg-red-100 text-red-800 text-xs font-medium px-2.5 py-0.5 rounded">CRITICAL</span>
<span class="bg-yellow-100 text-yellow-800 text-xs font-medium px-2.5 py-0.5 rounded">WARNING</span>
<span class="bg-blue-100 text-blue-800 text-xs font-medium px-2.5 py-0.5 rounded">INFO</span>
<span class="bg-purple-100 text-purple-800 text-xs font-medium px-2.5 py-0.5 rounded">COSMIC CLEARANCE</span>

<!-- Dark Theme Badges (for documentation) -->
<span class="bg-green-600 text-white text-xs font-medium px-2.5 py-0.5 rounded">NMND</span>
<span class="bg-purple-600 text-white text-xs font-medium px-2.5 py-0.5 rounded">NWB</span>
<span class="bg-indigo-600 text-white text-xs font-medium px-2.5 py-0.5 rounded">ARCHER SUPREME</span>
```

### **3. Card Components**

**Policy**: Content grouping and metric displays MUST use Flowbite card components.

**Metric Card Pattern**:
```html
<div class="p-6 bg-blue-900/30 border border-blue-600 rounded-lg">
    <div class="flex items-center justify-between">
        <div>
            <p class="text-blue-200 text-sm font-medium">Metric Label</p>
            <p class="text-3xl font-bold text-blue-100">123</p>
            <p class="text-xs text-blue-300">Additional context</p>
        </div>
        <div class="p-3 bg-blue-600 rounded-lg">
            <span class="text-2xl">🏆</span>
        </div>
    </div>
</div>
```

**Content Card Pattern**:
```html
<div class="p-6 bg-gray-800 border border-gray-700 rounded-lg">
    <div class="flex items-center mb-3">
        <span class="bg-indigo-600 text-white text-xs font-medium me-2 px-2.5 py-0.5 rounded">CATEGORY</span>
        <h4 class="text-lg font-semibold text-indigo-200">Card Title</h4>
    </div>
    <div class="text-gray-300">
        Card content with proper styling...
    </div>
</div>
```

### **4. Navigation Components**

**Policy**: Navigation elements MUST follow Flowbite navigation patterns for consistency.

**Table-Based Navigation** (for documentation):
```html
<div class="overflow-x-auto">
    <table class="w-full text-sm text-left text-gray-400">
        <thead class="text-xs text-gray-400 uppercase bg-gray-700">
            <tr>
                <th scope="col" class="px-6 py-3">Task Type</th>
                <th scope="col" class="px-6 py-3">Command</th>
                <th scope="col" class="px-6 py-3">Purpose</th>
            </tr>
        </thead>
        <tbody>
            <tr class="bg-gray-800 border-b border-gray-700">
                <td class="px-6 py-4 font-medium text-white">Platform Understanding</td>
                <td class="px-6 py-4">/orchestrate "task"</td>
                <td class="px-6 py-4">AI-powered routing</td>
            </tr>
        </tbody>
    </table>
</div>
```

### **5. Typography Hierarchy**

**Policy**: Text styling MUST follow Flowbite typography standards.

**Heading Standards**:
```html
<!-- H1 - Page Title -->
<h1 class="text-4xl font-bold text-white mb-4">Page Title</h1>

<!-- H2 - Section Header -->
<h2 class="text-2xl font-semibold text-white mb-3">Section Header</h2>

<!-- H3 - Subsection -->
<h3 class="text-xl font-medium text-white mb-2">Subsection</h3>

<!-- H4 - Component Title -->
<h4 class="text-lg font-semibold text-white mb-2">Component Title</h4>
```

**Text Standards**:
```html
<!-- Body Text -->
<p class="text-gray-300 leading-relaxed">Body text content</p>

<!-- Emphasis -->
<span class="font-medium text-white">Important text</span>
<span class="text-gray-400">Secondary text</span>

<!-- Code -->
<code class="bg-gray-700 text-gray-200 px-2 py-1 rounded text-sm font-mono">inline code</code>
```

## Color System Compliance

### **Dark Theme Standards**
```yaml
color_palette:
  backgrounds:
    primary: "bg-gray-900"     # Main background
    secondary: "bg-gray-800"   # Card/component background
    accent: "bg-gray-700"      # Interactive elements

  text:
    primary: "text-white"      # Main headings
    secondary: "text-gray-300" # Body text
    tertiary: "text-gray-400"  # Labels/metadata

  borders:
    default: "border-gray-700"
    accent: "border-gray-600"

  status_colors:
    success: "green-600"
    warning: "yellow-600"
    error: "red-600"
    info: "blue-600"
    cosmic: "purple-600"
    archer: "indigo-600"
```

### **Forbidden Patterns**
```yaml
forbidden:
  - "dark:" prefixed classes when site is always dark
  - Inconsistent color usage across components
  - Non-Flowbite color palette usage
  - Hardcoded color values instead of Tailwind classes
```

## Responsive Design Requirements

### **Breakpoint Standards**
```yaml
responsive_design:
  mobile: "Base classes (no prefix)"
  tablet: "md: prefix (768px+)"
  desktop: "lg: prefix (1024px+)" # Primary breakpoint
  large: "xl: prefix (1280px+)"
  extra_large: "2xl: prefix (1536px+)"

breakpoint_usage:
  sidebar_visibility: "lg:" # Show sidebars on desktop+
  grid_layouts: "lg:grid-cols-*" # NOT md:grid-cols-*
  navigation: "lg:block" # Navigation visibility
```

### **Grid System Standards**
```yaml
grid_patterns:
  main_content_sidebar: "lg:grid-cols-4" # 3/4 main + 1/4 sidebar
  content_narrow_sidebar: "lg:grid-cols-3" # 2/3 main + 1/3 sidebar
  equal_columns: "lg:grid-cols-2" # 1/2 + 1/2

sidebar_requirements:
  classes: "hidden lg:block space-y-6" # MANDATORY
  rationale: "Prevents overlap on mobile/tablet"
  validation: "scripts/validate-flowbite-sidebar.sh"
```

## Documentation Standards

### **CLAUDE.md Requirements**
- Task routing tables MUST use Flowbite table styling
- Doctrine enforcement sections MUST use alert components
- Platform statistics MUST use metric card components
- Emergency protocols MUST use proper alert styling
- Cross-references MUST follow consistent link patterns

### **AGENTS.md Requirements**
- Agent statistics MUST use metric card grids
- Emergency protocols MUST use alert components
- Authority hierarchies MUST use card layouts
- Color-team sections MUST use warning alerts
- Command patterns MUST use consistent badge styling

### **AIAD Policy Requirements**
- All policies MUST use consistent Flowbite component patterns
- Status badges MUST follow Flowbite badge standards
- Warning/info callouts MUST use alert components
- Code examples MUST use proper syntax highlighting
- Typography hierarchy MUST follow Flowbite standards

## Validation & Enforcement

### **Pre-Commit Validation**
```bash
# Component pattern validation
scripts/validate-flowbite-components.sh

# Color system compliance
scripts/validate-flowbite-colors.sh

# Typography hierarchy check
scripts/validate-flowbite-typography.sh

# Responsive design validation
scripts/validate-flowbite-responsive.sh
```

### **CI/CD Gates**
```yaml
ci_validation:
  flowbite_components:
    command: "scripts/validate-flowbite-components.sh"
    blocking: true

  color_compliance:
    command: "scripts/validate-flowbite-colors.sh"
    blocking: true

  typography_check:
    command: "scripts/validate-flowbite-typography.sh"
    blocking: false # warning only

  responsive_design:
    command: "scripts/validate-flowbite-responsive.sh"
    blocking: true
```

### **Quality Gates Integration**
```yaml
quality_integration:
  mix_tasks:
    - "mix flowbite.validate"      # Component validation
    - "mix flowbite.lint"          # Style linting
    - "mix flowbite.accessibility" # A11y validation

  aiad_commands:
    - "/flowbite-audit"           # Comprehensive audit
    - "/flowbite-fix"             # Auto-fix common issues
    - "/flowbite-upgrade"         # Component upgrades
```

## Compliance Levels

### **L1: Component Usage (MANDATORY)**
- All alerts/callouts use Flowbite alert components
- All status indicators use Flowbite badges
- All content groups use Flowbite cards
- All metrics use Flowbite metric cards
- **Violation**: BLOCKS COMMIT

### **L2: Color System (MANDATORY)**
- Consistent color palette usage
- Proper dark theme implementation
- No forbidden color patterns
- Proper contrast ratios
- **Violation**: BLOCKS COMMIT

### **L3: Typography (MANDATORY)**
- Consistent heading hierarchy
- Proper text color usage
- Flowbite typography standards
- Accessible text sizing
- **Violation**: BLOCKS COMMIT

### **L4: Responsive Design (MANDATORY)**
- Proper breakpoint usage
- Sidebar visibility patterns
- Grid system compliance
- Mobile-first approach
- **Violation**: BLOCKS COMMIT

### **L5: Accessibility (MANDATORY)**
- Proper ARIA labels
- Semantic HTML structure
- Keyboard navigation support
- Screen reader compatibility
- **Violation**: WARNING → BLOCKS AFTER 48H

## Migration Strategy

### **Phase 1: Critical Documentation (COMPLETED)**
- ✅ CLAUDE.md Flowbite compliance enforcement
- ✅ AGENTS.md Flowbite compliance enforcement
- ✅ Critical doctrine sections converted
- ✅ Metric displays standardized

### **Phase 2: AIAD Ecosystem (IN PROGRESS)**
- 🔄 Policy documentation standardization
- 🔄 Agent specification templates
- 🔄 Command documentation patterns
- 🔄 Workflow documentation standards

### **Phase 3: UI Components (PLANNED)**
- 📋 LiveView component library
- 📋 Promo site template updates
- 📋 Admin interface standardization
- 📋 Mobile app UI consistency

### **Phase 4: Automation (PLANNED)**
- 📋 Auto-migration tooling
- 📋 Component generation automation
- 📋 Style guide enforcement
- 📋 Design system maintenance

## Exception Process

**THERE ARE NO EXCEPTIONS TO THIS POLICY.**

Any component that cannot meet Flowbite LLM compliance requirements:
1. Must not be part of the platform
2. Must be redesigned to comply
3. Must be removed if redesign fails
4. Cannot be committed until compliance achieved

## Monitoring & Metrics

### **Compliance Tracking**
```yaml
metrics:
  component_compliance: "% of components using Flowbite patterns"
  color_compliance: "% of files using proper color system"
  typography_compliance: "% of text following hierarchy"
  responsive_compliance: "% of layouts properly responsive"
  accessibility_compliance: "% of components meeting A11y standards"

targets:
  component_compliance: 100%
  color_compliance: 100%
  typography_compliance: 100%
  responsive_compliance: 100%
  accessibility_compliance: 95% # (transitional target)

reporting:
  frequency: daily
  dashboard: "/admin/flowbite-compliance"
  alerts: teams_channel_flowbite_violations
```

## Authority & Escalation

**Authority Hierarchy**:
1. **ARCHER SUPREME** (COSMIC CLEARANCE) - Final authority on all standards
2. **Design System Coordinators** - Day-to-day compliance enforcement
3. **Component Maintainers** - Specific component compliance
4. **Quality Gates** - Automated enforcement and validation

**Escalation Path**:
1. **Automated validation** catches common violations
2. **Pre-commit hooks** block non-compliant commits
3. **CI/CD gates** prevent deployment of violations
4. **Manual review** for complex compliance issues
5. **ARCHER SUPREME** for standards evolution and exceptions (none permitted)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Flowbite Components](https://flowbite.com/docs/components/)

---

**Policy Version**: 1.0.0
**Enforcement**: MANDATORY
**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Doctrine**: NO MERCY, NO DOUBTS + NO WAY BACK
**Status**: ACTIVE (Component compliance enforcement in progress)

*Execute with precision. Design with consistency. Deliver with perfection.*