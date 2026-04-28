---
policy-spec: "2.0"
name: "fllm-universal-enforcement"
version: "2.1.0"
description: "FLLM (Flowbite LLM) Universal Mandatory Enforcement - Cosmic Clearance Authority"
enforcement: ultra-mandatory
scope: "**/*"
created: "2026-03-12"
doctrine: "3NL+NMND+NWB+FLLM"
compliance: absolute
authority: "archer-supreme"
clearance: "cosmic"
integration: "universal-doctrine"
---

# FLLM — Doktrína CSS hygieny pro Tailwind/Flowbite ekosystém (FLLM Universal Enforcement Policy)

**Policy ID**: `fllm-universal-enforcement`
**Verze**: 2.1.0 (CZE bilingual upgrade 2026-04-28)
**Autorita**: COSMIC CLEARANCE

## 🇨🇿 Manažerské shrnutí

**FLLM (Flowbite LLM)** je čtvrtým pilířem univerzální platformové doktríny a slouží jako **absolutní hradba proti CSS-driftu** v Prismatic Platformě. Pilíř kodifikuje pravidlo, že veškeré uživatelské rozhraní v platformě (HEEx šablony, LiveView komponenty, Tera šablony Zola promo webu, Markdown rendrovaný v dokumentačních portálech) **musí používat výhradně Tailwind utility třídy a komponenty Flowbite designového systému**. Žádné inline `style="..."` atributy, žádné custom `<style>` bloky v šablonách, žádné vlastní CSS class definice v `.css` zdrojových souborech.

V praxi tato doktrína existuje proto, že LLM-generovaný UI kód má silnou tendenci k regresivním vzorcům: bez tvrdého ohraničení AI agenti přidávají ad-hoc inline styly, kopírují Bootstrap třídy z tréninkových dat nebo vymýšlejí semantické class names („`.card-special`", „`.error-banner-v2`"), které okamžitě fragmentují vizuální konzistenci platformy. FLLM tomuto bránní třemi prostředky: **statickým skenem v pre-commit hooku** (grep-based detekce zakázaných vzorců v staged `.heex` a `.css` souborech), **strukturální validací v CI** (`mix fllm.validate`) a **prompt-engineering vrstvou** v AI agentech (každý UI-generující agent má v systémovém promptu explicitní FLLM constraint).

Pro AI asistenty pracující na Prismatic Platformě to znamená několik konkrétních pravidel: (1) **Žádné `style="margin-top: 10px"` v HEEx** — místo toho `class="mt-2"`. (2) **Žádné `<style>.banner { color: red }</style>`** — místo toho `class="text-red-600"` přímo na elementu. (3) **Custom CSS pouze přes `@apply` direktivu** v dedikovaných `.css` souborech s explicitním FLLM:CUSTOM_CSS_OK markerem (například `assets/css/swagger_ui.css`). (4) **PDF/export šablony jsou výjimkou** označenou `# FLLM:EXEMPT` markerem v komentáři, protože renderování do PDF má jiné CSS limity než webový prohlížeč.

Pilíř má **COSMIC CLEARANCE** autoritu — to znamená, že violations jsou tvrdě blokovány v pre-commit hooku, nemohou být obejity skrze `--no-verify`, a opravy musí být součástí stejné pull-requesty, ne odložené technické debet. Kombinace s FLLM:EXEMPT/FLLM:CSS_OK markery umožňuje pragmatickou flexibilitu pro legitimní case (PDF, vendored knihovny, animované SVG), aniž by se rozbila celková disciplína. Výsledkem je platforma, kde **přidání 100. komponenty vypadá konzistentně s 1. komponentou** — bez per-developer kosmetického driftu.

## Original English specification

## Purpose

Establish **FLLM (Flowbite LLM)** as the **fourth pillar** of universal platform doctrine alongside **3NL+NMND+NWB**, making Flowbite design system compliance **absolutely mandatory** across every aspect of the Prismatic Platform with **COSMIC CLEARANCE AUTHORITY**.

## Doctrine Integration

### **Universal Doctrine: 3NL+NMND+NWB+FLLM**

```yaml
universal_doctrine:
  3NL: "Three-Nested-Loops Architecture"
  NMND: "No Mercy, No Doubts Execution"
  NWB: "No Way Back Permanence"
  FLLM: "Flowbite LLM Design System Absolute Compliance"

doctrine_authority:
  level: "COSMIC CLEARANCE"
  authority: "ARCHER SUPREME"
  enforcement: "ULTRA-MANDATORY"
  violations: "SESSION_TERMINATION"
```

### **FLLM Integration Matrix**

```yaml
fllm_integration:
  L1_LOGIC_LAYER:
    component_validation: "All UI components MUST be Flowbite-compliant"
    pattern_enforcement: "NO custom patterns outside Flowbite system"
    formal_verification: "Design system compliance formally verified"

  L2_NEURAL_LAYER:
    agent_compliance: "All agents MUST generate Flowbite-only UI"
    llm_integration: "LLM outputs constrained to Flowbite patterns"
    ai_generation: "No AI-generated content violating FLLM standards"

  L3_LINGUISTIC_LAYER:
    documentation_standards: "All docs MUST follow FLLM patterns"
    communication_styling: "All messaging uses Flowbite components"
    cross_reference_consistency: "Universal FLLM pattern usage"
```

## Scope & Authority

### **Universal Application**
```yaml
scope:
  documentation:
    - "**/*.md"
    - "CLAUDE.md"
    - "AGENTS.md"
    - "README.md"
    - ".aiad/**/*.md"
    - ".claude/**/*.md"
    - "docs/**/*.md"
    - "sites/**/*.md"

  user_interfaces:
    - "**/*.html"
    - "**/*.heex"
    - "**/*.eex"
    - "**/*.css"
    - "**/*.js"
    - "apps/*/lib/*/components/**"

  agent_outputs:
    - "All AI-generated UI"
    - "All agent responses with UI elements"
    - "All LLM-generated documentation"
    - "All automated component generation"

authority_level:
  clearance: "COSMIC"
  violations: "ZERO_TOLERANCE"
  exceptions: "NONE_PERMITTED"
  override: "ARCHER_SUPREME_ONLY"
```

### **Enforcement Hierarchy**
1. **ARCHER SUPREME** (COSMIC CLEARANCE) - Ultimate FLLM authority
2. **Universal Doctrine Enforcement** - Automatic validation gates
3. **Agent System Integration** - All agents bound to FLLM compliance
4. **CI/CD Pipeline Gates** - Blocks all non-FLLM content
5. **Pre-Commit Hooks** - Local enforcement and validation

## Mandatory Standards

### **L1: Component Absolute Compliance**
```yaml
component_standards:
  alerts:
    pattern: "Flowbite alert components with proper ARIA"
    forbidden: "Markdown blockquotes for alerts/warnings"
    required_classes: "bg-*-900/50 border border-*-700 text-*-300"

  badges:
    pattern: "Flowbite badge components for all status indicators"
    forbidden: "Custom badge styling or non-Flowbite patterns"
    required_classes: "bg-*-600 text-white text-xs font-medium px-2.5 py-0.5 rounded"

  cards:
    pattern: "Flowbite card components for content grouping"
    forbidden: "Custom card layouts or non-Flowbite styling"
    required_classes: "bg-*-900/30 border border-*-600 rounded-lg p-6"

  navigation:
    pattern: "Flowbite navigation patterns exclusively"
    forbidden: "Custom navigation components"
    required_classes: "Professional navigation with active states"
```

### **L2: Color System Absolute Enforcement**
```yaml
color_system:
  palette_compliance:
    primary_backgrounds: ["bg-gray-900", "bg-gray-800", "bg-gray-700"]
    text_hierarchy: ["text-white", "text-gray-300", "text-gray-400"]
    status_colors: ["green-600", "red-600", "yellow-600", "blue-600", "purple-600"]

  forbidden_patterns:
    dark_prefixes: "NO dark: prefixed classes when site is always dark"
    custom_colors: "NO hardcoded color values"
    inconsistent_usage: "NO mixing of different color systems"
```

### **L3: Typography Absolute Standards**
```yaml
typography_standards:
  heading_hierarchy:
    h1: "text-4xl font-bold text-white mb-4"
    h2: "text-2xl font-semibold text-white mb-3"
    h3: "text-xl font-medium text-white mb-2"
    h4: "text-lg font-semibold text-white mb-2"

  text_patterns:
    body: "text-gray-300 leading-relaxed"
    emphasis: "font-medium text-white"
    secondary: "text-gray-400"
    code: "bg-gray-700 text-gray-200 px-2 py-1 rounded text-sm font-mono"
```

### **L4: Responsive Design Absolute Requirements**
```yaml
responsive_design:
  breakpoint_usage:
    mobile: "Base classes (no prefix)"
    tablet: "md: prefix (768px+)"
    desktop: "lg: prefix (1024px+)" # PRIMARY BREAKPOINT
    large: "xl: prefix (1280px+)"

  grid_patterns:
    main_sidebar: "lg:grid-cols-4" # 3/4 main + 1/4 sidebar
    content_sidebar: "lg:grid-cols-3" # 2/3 main + 1/3 sidebar

  sidebar_requirements:
    mandatory_classes: "hidden lg:block space-y-6"
    rationale: "Prevents overlap on mobile/tablet viewports"
```

## Validation & Enforcement

### **Automated Validation Pipeline**
```yaml
validation_pipeline:
  pre_commit_hooks:
    - command: "scripts/validate-fllm-components.sh"
      blocking: true
      description: "Validate all components use Flowbite patterns"

    - command: "scripts/validate-fllm-colors.sh"
      blocking: true
      description: "Ensure color system compliance"

    - command: "scripts/validate-fllm-typography.sh"
      blocking: true
      description: "Verify typography hierarchy standards"

    - command: "scripts/validate-fllm-responsive.sh"
      blocking: true
      description: "Check responsive design compliance"

  ci_cd_gates:
    component_validation:
      command: "just validate-fllm-components"
      blocking: true
      timeout: "300s"

    design_system_audit:
      command: "just audit-fllm-compliance"
      blocking: true
      timeout: "180s"

    documentation_check:
      command: "just validate-fllm-documentation"
      blocking: true
      timeout: "120s"
```

### **Quality Gates Integration**
```yaml
quality_integration:
  mix_tasks:
    - "mix fllm.validate"           # Comprehensive FLLM validation
    - "mix fllm.audit"             # Design system audit
    - "mix fllm.enforce"           # Auto-enforcement where possible
    - "mix fllm.migrate"           # Convert non-FLLM to FLLM patterns

  aiad_commands:
    - "/fllm-audit"                # Comprehensive FLLM compliance audit
    - "/fllm-fix"                  # Auto-fix FLLM violations
    - "/fllm-upgrade"              # Upgrade components to latest FLLM standards
    - "/fllm-validate"             # Real-time FLLM validation
```

## Violation Categories

### **V1: Critical Violations (SESSION TERMINATION)**
- Using non-Flowbite UI components
- Custom styling that deviates from Flowbite patterns
- Documentation not following FLLM standards
- Agent outputs violating FLLM compliance

### **V2: Major Violations (COMMIT BLOCKED)**
- Inconsistent color palette usage
- Typography not following Flowbite hierarchy
- Responsive design not using proper breakpoints
- Missing FLLM validation in automated tests

### **V3: Minor Violations (WARNING → BLOCKED AFTER 48H)**
- Suboptimal but compliant Flowbite usage
- Missing accessibility enhancements
- Performance optimizations for Flowbite components

## Agent Integration Requirements

### **All Agents MUST:**
```yaml
agent_requirements:
  ui_generation:
    constraint: "Generate only Flowbite-compliant UI"
    validation: "All agent UI outputs validated against FLLM standards"
    fallback: "Reject generation if FLLM compliance cannot be achieved"

  documentation_generation:
    constraint: "Use only FLLM-approved documentation patterns"
    validation: "All docs validated for Flowbite component usage"
    fallback: "Auto-convert to FLLM patterns where possible"

  communication:
    constraint: "Style all communications with Flowbite components"
    validation: "Messages use proper alert/badge/card components"
    fallback: "Default to plain text if FLLM styling unavailable"
```

### **Agent-Specific FLLM Implementations**
```yaml
specialized_agents:
  ui_flowbite_specialist:
    responsibility: "Primary FLLM enforcement and validation"
    authority: "FLLM compliance decisions"
    integration: "Real-time FLLM guidance for all agents"

  code_generation_agents:
    constraint: "All generated code uses Flowbite components exclusively"
    validation: "Component generation validated against FLLM standards"

  documentation_agents:
    constraint: "All documentation follows FLLM patterns"
    validation: "Documentation style compliance mandatory"
```

## LLM Integration Standards

### **Prompt Engineering for FLLM**
```yaml
llm_prompts:
  ui_generation:
    prefix: "Generate UI using Flowbite design system exclusively:"
    requirements:
      - "Use only Tailwind CSS utilities from Flowbite patterns"
      - "Follow Flowbite component specifications exactly"
      - "Include proper dark mode support"
      - "Ensure mobile-first responsive design"
      - "Validate accessibility requirements"

  documentation_generation:
    prefix: "Create documentation following FLLM standards:"
    requirements:
      - "Use Flowbite alert components for warnings/info"
      - "Use Flowbite badge components for status indicators"
      - "Use Flowbite card components for content grouping"
      - "Follow Flowbite typography hierarchy"
      - "Ensure color system compliance"
```

### **LLM Response Validation**
```yaml
response_validation:
  ui_outputs:
    validation: "All LLM-generated UI validated against Flowbite patterns"
    rejection: "Non-compliant outputs rejected and regenerated"
    fallback: "Default to known-good Flowbite patterns"

  documentation_outputs:
    validation: "Documentation validated for FLLM component usage"
    correction: "Auto-correct common FLLM violations where possible"
    review: "Manual review required for complex FLLM compliance issues"
```

## Migration Strategy

### **Phase 1: Core Documentation (COMPLETED)**
- ✅ CLAUDE.md FLLM doctrine integration
- ✅ AGENTS.md FLLM compliance enforcement
- ✅ Universal doctrine establishment (3NL+NMND+NWB+FLLM)

### **Phase 2: Policy Framework (IN PROGRESS)**
- 🔄 Enhanced AIAD policy framework
- 🔄 Comprehensive validation scripts
- 🔄 CI/CD pipeline integration
- 🔄 Quality gates enhancement

### **Phase 3: Agent Ecosystem (PLANNED)**
- 📋 All agents updated for FLLM compliance
- 📋 LLM prompt engineering for FLLM
- 📋 Agent communication styling standardization
- 📋 Cross-agent FLLM consistency validation

### **Phase 4: Infrastructure (PLANNED)**
- 📋 Automated FLLM enforcement tooling
- 📋 Real-time compliance monitoring
- 📋 Performance optimization for FLLM validation
- 📋 Comprehensive reporting and metrics

## Success Metrics

### **Compliance Targets**
```yaml
targets:
  component_compliance: 100%        # All components Flowbite-compliant
  color_system_compliance: 100%     # Perfect color system adherence
  typography_compliance: 100%       # Complete typography standard compliance
  responsive_compliance: 100%       # All responsive design requirements met
  documentation_compliance: 100%    # All docs following FLLM standards
  agent_compliance: 100%           # All agent outputs FLLM-compliant

monitoring:
  frequency: "Real-time + daily reports"
  dashboard: "/admin/fllm-compliance-dashboard"
  alerts: "Immediate notification of violations"
  escalation: "ARCHER SUPREME for any compliance gaps"
```

### **Quality Indicators**
```yaml
quality_metrics:
  violation_rate: "<0.01% per day"
  fix_time: "<1 hour for any violation"
  compliance_score: ">99.99%"
  agent_adherence: "100% FLLM compliance"
  user_experience: "Consistent design system experience"
```

## Authority Matrix

### **Decision Authority**
```yaml
authority_hierarchy:
  COSMIC_CLEARANCE:
    authority: "ARCHER SUPREME"
    scope: "All FLLM decisions, policy evolution, exception handling"
    override: "Ultimate authority over all FLLM matters"

  ENFORCEMENT_AUTHORITY:
    authority: "Universal Doctrine Enforcement System"
    scope: "Automated validation, compliance checking, violation reporting"
    escalation: "ARCHER SUPREME for policy interpretation"

  TECHNICAL_AUTHORITY:
    authority: "FLLM Specialist Agents + Quality Gates"
    scope: "Implementation details, component specifications, validation logic"
    escalation: "Enforcement Authority for policy conflicts"

  OPERATIONAL_AUTHORITY:
    authority: "Development Teams + Agent Systems"
    scope: "Day-to-day implementation, compliance execution"
    escalation: "Technical Authority for guidance"
```

### **Escalation Protocols**
1. **Automated Detection** - Immediate violation flagging
2. **Quality Gate Blocking** - Prevent non-compliant commits/deployments
3. **Agent Intervention** - Specialist agents provide guidance
4. **Technical Review** - Human review for complex cases
5. **ARCHER SUPREME Resolution** - Final authority on all matters

## Exception Process

**THERE ARE ABSOLUTELY NO EXCEPTIONS TO FLLM COMPLIANCE.**

Any component, system, or workflow that cannot achieve FLLM compliance:
1. **MUST NOT** be part of the platform
2. **MUST** be redesigned to achieve compliance
3. **MUST** be removed if compliance cannot be achieved
4. **CANNOT** be committed, deployed, or used until compliance achieved

### **Compliance Achievement Process**
1. **Identify FLLM violation** through automated detection
2. **Engage specialist agents** for compliance guidance
3. **Implement Flowbite-compliant solution** with validation
4. **Verify compliance** through comprehensive testing
5. **Document patterns** for future reference and reuse

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Flowbite Components](https://flowbite.com/docs/components/)

---

**Policy Version**: 2.0.0
**Enforcement**: ULTRA-MANDATORY
**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Doctrine**: 3NL + NMND + NWB + FLLM
**Status**: ACTIVE (Universal FLLM enforcement in progress)

*Precision through compliance. Consistency through enforcement. Excellence through FLLM.*