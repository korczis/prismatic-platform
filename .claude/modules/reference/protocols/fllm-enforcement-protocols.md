# Modul FLLM Enforcement — Vynucování CSS hygieny (FLLM Enforcement Protocols)

**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Doctrine**: 13-PILLAR (3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL)
**Version**: 2.0.0
**Last Updated**: 2026-03-13

## 🇨🇿 Manažerské shrnutí

Tento modul detailně specifikuje **FLLM pilíř** (Flowbite LLM) Prismatic Platform a slouží jako referenční dokument pro CSS hygienu napříč Phoenix LiveView, HEEx šablonami a Elixir komponentami. Načítá se vždy, když agent pracuje na UI úlohách, navrhuje nové komponenty, nebo musí ověřit, že generovaný frontend kód odpovídá designovému systému Tailwind a Flowbite.

FLLM funguje jako **čtvrtý pilíř** univerzální platformové doctríny vedle 3NL, NMND a NWB. Vynucování probíhá ve třech úrovních závažnosti. **L1 (kritické)** porušení vede k okamžitému ukončení relace a blokování commitu — typicky použití ne-Flowbite UI komponent nebo vlastních stylů odchylujících se od Flowbite vzorů. **L2 (závažné)** porušení blokuje commit skrze pre-commit hook a způsobí selhání CI/CD pipeline — typicky nekonzistentní paleta barev nebo špatné responsive breakpointy. **L3 (drobné)** porušení produkuje varování s 48hodinovou eskalační lhůtou pro nápravu.

Validační pipeline má několik vstupních bodů. Pre-commit hook v `.githooks/pre-commit.d/10-fllm-compliance` automaticky kontroluje markdown blockquote alerty, `dark:` prefixy v always-dark sites, hardcoded barvy a responsive breakpointy. Sada `just` příkazů (`validate-fllm`, `validate-fllm-components`, `validate-fllm-colors`, `validate-fllm-typography`, `validate-fllm-responsive`, `validate-fllm-documentation`) poskytuje granulární validaci jednotlivých aspektů. Mix tasky (`mix fllm.validate` se variantami `--strict`, `--json`, `--save-results`) integrují validaci do CI/CD pipeline.

Typické scénáře použití zahrnují: generování nové LiveView komponenty (musí použít Flowbite alert/badge/card vzory), audit existujících šablon pro odchylky od designového systému, a integraci nových agentů, kteří musí dodržovat FLLM compliance při generování UI výstupu. Modul má těsnou vazbu na **primary policy** v `.aiad/policies/fllm-universal-enforcement.policy.md`, **Flowbite reference** v `sites/promo/FLOWBITE-REFERENCE.md` a **comprehensive guide** v `.claude/knowledge/llm-integration/flowbite-llm-comprehensive-guide.md`. ARCHER SUPREME je finální autoritou pro řešení sporných případů a žádné výjimky z FLLM compliance nejsou povoleny.

## Original English content

# FLLM Enforcement Protocols

**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Doctrine**: 13-PILLAR (3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL)
**Version**: 2.0.0
**Last Updated**: 2026-03-13

## Universal FLLM Protocol

### **Core Principle**
**FLLM (Flowbite LLM)** is the **fourth pillar** of universal platform doctrine, alongside **3NL+NMND+NWB**. All UI, UX, documentation, and agent outputs MUST comply with Flowbite design system standards with **ZERO EXCEPTIONS**.

### **Authority Matrix**
```yaml
authority_hierarchy:
  COSMIC_CLEARANCE:
    authority: "ARCHER SUPREME"
    scope: "All FLLM decisions, policy evolution, standards"
    override: "Ultimate authority over all FLLM matters"

  UNIVERSAL_ENFORCEMENT:
    authority: "3NL+NMND+NWB+FLLM Integration System"
    scope: "Automated validation, compliance checking, blocking"
    escalation: "ARCHER SUPREME for policy interpretation"

  AGENT_COMPLIANCE:
    authority: "All Platform Agents"
    scope: "UI generation, documentation, communication styling"
    requirement: "MANDATORY FLLM compliance for all outputs"
```

## Enforcement Levels

### **L1: Critical Violations (SESSION TERMINATION)**
- Using non-Flowbite UI components
- Custom styling deviating from Flowbite patterns
- Documentation not following FLLM standards
- Agent outputs violating FLLM compliance

**Action**: Immediate session termination, commit blocking

### **L2: Major Violations (COMMIT BLOCKED)**
- Inconsistent color palette usage
- Typography not following Flowbite hierarchy
- Responsive design using wrong breakpoints
- Missing FLLM validation in automated tests

**Action**: Pre-commit hook blocking, CI/CD failure

### **L3: Minor Violations (WARNING → BLOCKED AFTER 48H)**
- Suboptimal but compliant Flowbite usage
- Missing accessibility enhancements
- Performance optimizations for Flowbite components

**Action**: Warning notifications, escalation timeline

## Validation Pipeline

### **Pre-Commit Validation**
```bash
# Executed automatically on every commit
.githooks/pre-commit.d/10-fllm-compliance

Validates:
✅ No markdown blockquote alerts (must use Flowbite alert components)
✅ No 'dark:' prefixes in always-dark sites
✅ No hardcoded color values (must use Tailwind classes)
✅ Proper responsive breakpoints (lg: not md: for promo site)
✅ Core documentation includes FLLM doctrine
```

### **Just Command Integration**
```bash
# Primary validation commands
just validate-fllm              # Comprehensive FLLM validation
just validate-fllm-components   # Component pattern validation
just validate-fllm-colors       # Color system validation
just validate-fllm-typography   # Typography standards validation
just validate-fllm-responsive   # Responsive design validation
just validate-fllm-documentation # Documentation standards validation

# Integrated with quality enforcement
just validate-doctrine          # Includes FLLM (3NL+NMND+NWB+FLLM)
just enforce-quality            # Includes FLLM validation
```

### **Mix Task Integration**
```bash
# Elixir/Phoenix integration
mix fllm.validate              # Universal FLLM compliance validation
mix fllm.validate --strict     # Fail on any violations
mix fllm.validate --json       # JSON output for CI/CD
mix fllm.validate --save-results # Save validation results
```

## Component Standards

### **Alert Components (MANDATORY)**
```html
<!-- REQUIRED: Flowbite alert components -->
<div class="flex p-4 mb-4 text-sm text-red-300 rounded-lg bg-red-900/50 border border-red-700" role="alert">
    <svg class="flex-shrink-0 inline w-4 h-4 me-3 mt-[2px]" aria-hidden="true" fill="currentColor" viewBox="0 0 20 20">
        <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
    </svg>
    <div>
        <span class="font-medium text-red-200">Alert Title</span>
        <div class="mt-1 text-red-300">Alert content</div>
    </div>
</div>

<!-- FORBIDDEN: Markdown blockquote alerts (example shown as code block) -->
<!-- Example of violation: > **⚠️ Warning Message** -->
```

### **Badge Components (MANDATORY)**
```html
<!-- REQUIRED: Flowbite badge components -->
<span class="bg-green-600 text-white text-xs font-medium px-2.5 py-0.5 rounded">COMPLIANT</span>
<span class="bg-red-600 text-white text-xs font-medium px-2.5 py-0.5 rounded">VIOLATION</span>
<span class="bg-indigo-600 text-white text-xs font-medium px-2.5 py-0.5 rounded">ARCHER SUPREME</span>
<span class="bg-purple-600 text-white text-xs font-medium px-2.5 py-0.5 rounded">COSMIC CLEARANCE</span>
```

### **Card Components (MANDATORY)**
```html
<!-- REQUIRED: Flowbite card components for metrics/content -->
<div class="p-6 bg-blue-900/30 border border-blue-600 rounded-lg">
    <div class="flex items-center justify-between">
        <div>
            <p class="text-blue-200 text-sm font-medium">Metric Label</p>
            <p class="text-3xl font-bold text-blue-100">Value</p>
            <p class="text-xs text-blue-300">Context</p>
        </div>
        <div class="p-3 bg-blue-600 rounded-lg">
            <span class="text-2xl">🎨</span>
        </div>
    </div>
</div>
```

## Color System Enforcement

### **Approved Color Palette**
```yaml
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
violations:
  - "dark:" prefixed classes when site is always dark
  - Hardcoded color values (#ff0000, rgb(255,0,0))
  - Non-Tailwind color classes
  - Inconsistent color usage across components
```

## Responsive Design Requirements

### **Breakpoint Standards**
```yaml
breakpoints:
  mobile: "Base classes (no prefix)"
  tablet: "md: prefix (768px+)"
  desktop: "lg: prefix (1024px+)" # PRIMARY for sidebar visibility
  large: "xl: prefix (1280px+)"
  extra_large: "2xl: prefix (1536px+)"

promo_site_requirements:
  grid_layouts: "lg:grid-cols-*" # NOT md:grid-cols-*
  sidebar_visibility: "hidden lg:block" # MANDATORY
  content_spanning: "lg:col-span-*"
```

## Agent Compliance Requirements

### **All Agents MUST**
```yaml
ui_generation:
  constraint: "Generate only Flowbite-compliant UI components"
  validation: "All UI outputs validated against FLLM standards"
  fallback: "Reject generation if FLLM compliance unachievable"

documentation:
  constraint: "Use only FLLM-approved documentation patterns"
  validation: "All docs validated for Flowbite component usage"
  components: "Alert, badge, card components mandatory"

communication:
  constraint: "Style all communications with Flowbite components"
  validation: "Messages use proper alert/badge/card styling"
  fallback: "Default to plain text if FLLM styling unavailable"
```

### **Agent-Specific Requirements**
```yaml
ui_flowbite_specialist:
  responsibility: "Primary FLLM enforcement and validation"
  authority: "FLLM compliance decisions"
  integration: "Real-time FLLM guidance for all agents"

code_generation_agents:
  constraint: "Generated code uses Flowbite components exclusively"
  validation: "Component generation validated against FLLM"

documentation_agents:
  constraint: "Documentation follows FLLM patterns"
  validation: "Style compliance mandatory"
```

## Testing Requirements

### **Automated Testing**
```yaml
test_coverage:
  unit_tests: "FLLM validation logic"
  integration_tests: "End-to-end FLLM compliance validation"
  performance_tests: "Validation execution time limits"
  git_hook_tests: "Pre-commit hook functionality"

test_files:
  mix_task: "test/mix/tasks/fllm_validate_test.exs"
  script_integration: "test/scripts/fllm_compliance_test.exs"
  git_hooks: "test/githooks/pre_commit_fllm_test.exs"
```

### **Validation Performance**
```yaml
performance_requirements:
  validation_script: "< 30 seconds for full validation"
  pre_commit_hook: "< 5 seconds for staged files"
  mix_task: "< 15 seconds for component validation"
  just_commands: "< 10 seconds per validation type"
```

## Migration & Maintenance

### **Current Status**
- ✅ **Phase 1**: Core documentation FLLM integration (CLAUDE.md, AGENTS.md)
- ✅ **Phase 2**: Universal doctrine establishment (3NL+NMND+NWB+FLLM)
- ✅ **Phase 3**: Comprehensive validation infrastructure
- ✅ **Phase 4**: Git hooks and automated enforcement
- ✅ **Phase 5**: Testing and quality assurance

### **Ongoing Requirements**
```yaml
maintenance:
  daily: "Automated validation in CI/CD pipeline"
  weekly: "Compliance score reporting and trend analysis"
  monthly: "FLLM standard updates and component library sync"
  quarterly: "Comprehensive FLLM audit and policy review"

evolution:
  component_updates: "Automatic sync with Flowbite releases"
  pattern_enhancement: "Continuous improvement of FLLM patterns"
  performance_optimization: "Validation speed improvements"
  coverage_expansion: "New file types and validation scenarios"
```

## Escalation Protocols

### **Violation Response**
1. **Automated Detection** - Immediate flagging via validation pipeline
2. **Blocking Enforcement** - Pre-commit hooks prevent non-compliant commits
3. **Quality Gate Integration** - CI/CD pipeline validates FLLM compliance
4. **Agent Intervention** - Specialist agents provide compliance guidance
5. **ARCHER SUPREME Resolution** - Final authority on complex cases

### **Exception Handling**
**THERE ARE NO EXCEPTIONS TO FLLM COMPLIANCE.**

Any system requiring deviation from FLLM standards:
1. **MUST NOT** be integrated into the platform
2. **MUST** be redesigned to achieve FLLM compliance
3. **MUST** be removed if compliance cannot be achieved
4. **CANNOT** be deployed until compliance is verified

---

## Resources

### **Documentation**
- **Primary Policy**: `.aiad/policies/fllm-universal-enforcement.policy.md`
- **Flowbite Reference**: `sites/promo/FLOWBITE-REFERENCE.md`
- **Comprehensive Guide**: `.claude/knowledge/llm-integration/flowbite-llm-comprehensive-guide.md`

### **Tools**
- **Validation Script**: `scripts/validate-fllm-compliance.sh`
- **Pre-commit Hook**: `.githooks/pre-commit.d/10-fllm-compliance`
- **Mix Task**: `lib/mix/tasks/fllm.validate.ex`
- **Just Commands**: Integrated in `Justfile`

### **Testing**
- **Mix Task Tests**: `test/mix/tasks/fllm_validate_test.exs`
- **Integration Tests**: `test/scripts/fllm_compliance_test.exs`

---

**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: ULTRA-MANDATORY
**Violations**: SESSION TERMINATION
**Doctrine**: 13-PILLAR (3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL)

*Precision through compliance. Consistency through FLLM. Excellence through enforcement.*
