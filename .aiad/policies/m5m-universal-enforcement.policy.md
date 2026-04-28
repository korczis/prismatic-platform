---
policy-spec: "2.0"
name: "m5m-universal-enforcement"
version: "1.1.0"
description: "M5M (Max 5 Minutes) Universal Enforcement - Granular Execution Discipline"
enforcement: ultra-mandatory
scope: "**/*"
created: "2026-03-13"
doctrine: "3NL+NMND+NWB+FLLM+M5M"
compliance: absolute
authority: "archer-supreme"
clearance: "cosmic"
integration: "universal-doctrine"
---

# M5M — Doktrína granulární exekuční discipliny (M5M Universal Enforcement Policy)

**Policy ID**: `m5m-universal-enforcement`
**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Autorita**: COSMIC CLEARANCE

## 🇨🇿 Manažerské shrnutí

**M5M (Max 5 Minutes)** je pátým pilířem univerzální platformové doktríny vedle 3NL, NMND, NWB a FLLM. Pilíř kodifikuje pravidlo, že **každý úkol musí být dělitelný na exekuční kroky o délce nejvýše pěti minut**, mezi nimiž následuje jednominutová pauza. Cílem není kosmetické rozdrobení práce — jde o tvrdě vynucovanou disciplínu, která chrání jak lidské vývojáře, tak AI agenty před erozí pozornosti, halucinacemi a monolitickými dodávkami, jejichž výsledek nelze dohledat ani auditovat.

V kontextu Prismatic Platformy slouží M5M jako **kognitivní brzda proti driftu při dlouhodobé práci**. Když AI agent (například ARCHER SUPREME nebo libovolný development agent) naplánuje krok delší než pět minut, validační vrstva ho automaticky odmítne a vyžádá si dekompozici. Po každém dokončeném pětiminutovém kroku je povinná jednominutová pauza, během níž systém validuje výstup, aktualizuje plán a teprve potom pokračuje. Tato struktura zajišťuje, že chyby jsou odhaleny brzy, ne až po hodinách spálené práce.

Pilíř má tři klíčové komponenty: **granulární dekompozici** (žádné monolitické operace nad pět minut), **povinné pauzy** (žádné přeskakování — pauza je součástí exekučního kontraktu, ne volitelný luxus) a **real-time tracking** (každý krok je logován s milisekundovou přesností, čímž vzniká auditní stopa pro post-mortem analýzu i continuous improvement). Validační mix tasky (`mix m5m.validate`, `mix m5m.monitor`) běží v pre-commit hooku a v CI pipeline; pre-commit hook 9 vynucuje M5M skrze advisory výstup, zatímco CI pipeline blokuje PR při kritickém porušení.

V praxi se M5M projevuje tak, že **každá uživatelská instrukce typu „udělej X v Y aplikacích" je rozsekána na N atomických kroků** (jeden soubor, jeden test, jeden commit), z nichž každý lze nezávisle ověřit. Tím se eliminuje kategorie chyb „agent slíbil hotovo, ale dodal jen 60 % a zbytek zfalšoval" — protože každý dílčí krok je sám o sobě testovatelný a auditovatelný. Pro orchestrační příkazy jako `/mycelialize` a `/archer-supreme` je M5M **non-negotiable invariant**, který zajišťuje, že multi-hodinové mise zůstávají sledovatelné a obnovitelné v případě výpadku.

## Original English specification

## Purpose

Establish **M5M (Max 5 Minutes)** as the **fifth pillar** of universal platform doctrine alongside **3NL+NMND+NWB+FLLM**, enforcing granular execution discipline where all tasks MUST be decomposed into steps of 5 minutes or less with mandatory break compliance.

## Doctrine Integration

### **Universal Doctrine: 3NL+NMND+NWB+FLLM+M5M**

```yaml
universal_doctrine:
  3NL: "Three-Nested-Loops Architecture"
  NMND: "No Mercy, No Doubts Execution"
  NWB: "No Way Back Permanence"
  FLLM: "Flowbite LLM Design System Compliance"
  M5M: "Max 5 Minutes Granular Execution Discipline"

doctrine_authority:
  level: "COSMIC CLEARANCE"
  authority: "ARCHER SUPREME"
  enforcement: "ULTRA-MANDATORY"
  violations: "SESSION_TERMINATION"
```

### **M5M Integration Matrix**

```yaml
m5m_integration:
  L1_LOGIC_LAYER:
    step_decomposition: "All logical operations ≤5 minutes"
    break_enforcement: "Mandatory 1-minute breaks between steps"
    progress_tracking: "Real-time step duration monitoring"

  L2_NEURAL_LAYER:
    agent_execution: "All agent operations ≤5 minutes per step"
    coordination_timing: "Multi-agent coordination within time limits"
    autonomous_breaks: "Automatic break initiation at 5-minute mark"

  L3_LINGUISTIC_LAYER:
    communication_phases: "All communication ≤5 minutes per phase"
    documentation_steps: "Documentation generation in granular steps"
    response_structuring: "Structured responses with step boundaries"
```

## Core M5M Principles

### **1. Granular Decomposition (MANDATORY)**
- **Every task** MUST be broken into steps of ≤5 minutes
- **No exceptions** for any operation, analysis, or execution
- **Real-time validation** of step duration compliance
- **Automatic rejection** of monolithic operations >5 minutes

### **2. Mandatory Break Protocol (ENFORCED)**
- **1-minute break** REQUIRED after every 5-minute execution step
- **Break validation** automatically enforced by all systems
- **Cognitive optimization** through disciplined rest periods
- **No skip permissions** - breaks are non-negotiable

### **3. Progress Tracking (AUTOMATIC)**
- **Real-time monitoring** of step execution duration
- **Step completion logging** with timestamp precision
- **Performance metrics** for optimization and compliance
- **Violation detection** with immediate alerting

### **4. Plan Refinement (CONTINUOUS)**
- **Dynamic plan adjustment** after each completed step
- **Strategy optimization** based on step completion data
- **Resource allocation** optimized for 5-minute cycles
- **Feedback loops** for continuous improvement

## Enforcement Levels

### **L1: Critical Violations (SESSION TERMINATION)**
- Step execution exceeding 5-minute limit
- Skipping mandatory breaks between steps
- Operating without step duration tracking
- Submitting monolithic work without decomposition

**Action**: Immediate session termination, commit blocking

### **L2: Major Violations (COMMIT BLOCKED)**
- Inconsistent step timing discipline
- Missing progress tracking implementation
- Inadequate granular decomposition
- Poor break compliance tracking

**Action**: Pre-commit hook blocking, CI/CD failure

### **L3: Minor Violations (WARNING → BLOCKED AFTER 24H)**
- Suboptimal step decomposition strategies
- Break timing variations within tolerance
- Progress tracking performance issues

**Action**: Warning notifications, optimization guidance

## Validation Pipeline

### **Real-Time Monitoring**
```yaml
monitoring_requirements:
  step_timing:
    max_duration: 300_seconds  # 5 minutes hard limit
    warning_threshold: 240_seconds  # 4 minutes warning
    tracking_precision: 1_second

  break_enforcement:
    min_break_duration: 60_seconds  # 1 minute minimum
    break_validation: automatic
    skip_detection: immediate_violation

  progress_tracking:
    step_logging: mandatory
    timestamp_precision: millisecond
    performance_metrics: continuous
```

### **Automated Validation Commands**
```bash
# M5M compliance validation
just validate-m5m              # Comprehensive M5M validation
just validate-m5m-timing       # Step timing validation
just validate-m5m-breaks       # Break compliance validation
just validate-m5m-tracking     # Progress tracking validation

# Integrated validation
just validate-doctrine         # Includes M5M (3NL+NMND+NWB+FLLM+M5M)
just enforce-quality           # Includes M5M discipline validation
```

### **Mix Task Integration**
```bash
# Elixir/Phoenix M5M integration
mix m5m.validate               # Universal M5M compliance validation
mix m5m.monitor               # Real-time M5M monitoring
mix m5m.analyze               # Step performance analysis
mix m5m.optimize              # Step decomposition optimization
```

## Agent Compliance Requirements

### **All Agents MUST**
```yaml
execution_discipline:
  constraint: "All agent operations ≤5 minutes per step"
  validation: "Real-time step duration monitoring mandatory"
  breaks: "1-minute break enforcement between steps"
  tracking: "Automatic progress logging and reporting"

task_decomposition:
  constraint: "Break all tasks into ≤5-minute granular steps"
  planning: "Dynamic plan refinement after each step"
  optimization: "Continuous improvement of decomposition strategies"

coordination:
  constraint: "Multi-agent coordination within M5M time limits"
  synchronization: "Coordinated break schedules across agents"
  communication: "M5M-compliant communication protocols"
```

### **Agent-Specific M5M Implementations**
```yaml
archer_supreme:
  responsibility: "M5M enforcement and compliance validation"
  authority: "M5M discipline decisions and optimization"
  monitoring: "Real-time M5M compliance across all agents"

development_agents:
  constraint: "All code generation ≤5 minutes per logical unit"
  validation: "Code complexity validation for time compliance"
  decomposition: "Feature breakdown into M5M-compliant steps"

documentation_agents:
  constraint: "Documentation generation in 5-minute increments"
  validation: "Content complexity aligned with time limits"
  structuring: "Progressive documentation building"
```

## Time Management Standards

### **Step Duration Limits**
```yaml
time_limits:
  maximum_step_duration: 300_seconds  # 5 minutes absolute limit
  recommended_step_duration: 240_seconds  # 4 minutes optimal
  warning_threshold: 270_seconds  # 4.5 minutes warning
  critical_threshold: 290_seconds  # 4.83 minutes critical

break_requirements:
  minimum_break_duration: 60_seconds  # 1 minute minimum
  recommended_break_duration: 90_seconds  # 1.5 minutes optimal
  extended_break_trigger: 6_consecutive_steps  # 5 minutes extended break

tracking_precision:
  timing_accuracy: 1_second
  logging_interval: 10_seconds
  progress_reporting: real_time
```

### **Performance Optimization**
```yaml
optimization_targets:
  step_completion_rate: ">95% within time limits"
  break_compliance_rate: "100% mandatory"
  task_decomposition_efficiency: ">90% optimal granularity"
  cognitive_performance: "Maintained through break discipline"

monitoring_metrics:
  average_step_duration: "Target: 3-4 minutes"
  break_frequency: "100% compliance rate"
  productivity_index: "Steps completed per hour"
  quality_maintenance: "No degradation with time discipline"
```

## Testing Requirements

### **M5M Compliance Testing**
```yaml
test_coverage:
  timing_validation: "Step duration limit enforcement"
  break_compliance: "Mandatory break validation"
  progress_tracking: "Real-time monitoring functionality"
  integration_tests: "M5M compliance across all systems"

automated_testing:
  unit_tests: "M5M validation logic"
  integration_tests: "End-to-end M5M compliance"
  performance_tests: "Time tracking accuracy and precision"
  stress_tests: "M5M compliance under high load"
```

### **Validation Performance**
```yaml
performance_requirements:
  timing_overhead: "<1% of execution time"
  monitoring_latency: "<100ms for tracking updates"
  break_detection: "<1s for violation identification"
  compliance_reporting: "<5s for status generation"
```

## Migration Strategy

### **Implementation Phases**
- ✅ **Phase 1**: Core documentation M5M integration (CLAUDE.md, AGENTS.md)
- ✅ **Phase 2**: Universal doctrine establishment (3NL+NMND+NWB+FLLM+M5M)
- 🔄 **Phase 3**: Validation infrastructure and timing systems
- 📋 **Phase 4**: Agent ecosystem M5M compliance implementation
- 📋 **Phase 5**: Real-time monitoring and optimization

### **Rollout Strategy**
```yaml
rollout_phases:
  week_1: "Core documentation and policy establishment"
  week_2: "Validation scripts and timing infrastructure"
  week_3: "Agent compliance implementation"
  week_4: "Real-time monitoring and optimization"

success_metrics:
  compliance_rate: ">99% M5M adherence"
  productivity_maintenance: "No degradation from time discipline"
  cognitive_optimization: "Improved performance through breaks"
  system_reliability: "Stable operation with M5M constraints"
```

## Exception Handling

**THERE ARE NO EXCEPTIONS TO M5M COMPLIANCE.**

Any task, operation, or workflow exceeding 5-minute steps:
1. **MUST** be decomposed into compliant granular steps
2. **MUST** include mandatory break compliance
3. **MUST** implement real-time progress tracking
4. **CANNOT** be executed without M5M validation

### **Emergency Protocols**
```yaml
emergency_procedures:
  time_limit_exceeded:
    action: "Immediate step termination and break initiation"
    recovery: "Task decomposition and restart with compliance"
    escalation: "ARCHER SUPREME for complex decomposition"

  break_violation:
    action: "Automatic session pause and break enforcement"
    recovery: "Mandatory break completion before continuation"
    tracking: "Violation logging and compliance monitoring"
```

## Resources & Integration

### **Documentation**
- **Primary Policy**: `.aiad/policies/m5m-universal-enforcement.policy.md`
- **Timing Infrastructure**: `lib/prismatic/m5m/` (to be created)
- **Validation Scripts**: `scripts/validate-m5m-*.sh` (to be created)

### **Tools**
- **Real-time Monitoring**: M5M timing system integration
- **Break Enforcement**: Automatic break validation
- **Progress Tracking**: Granular step completion logging
- **Compliance Validation**: Automated M5M verification

---

**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: ULTRA-MANDATORY
**Violations**: SESSION TERMINATION
**Doctrine**: 3NL+NMND+NWB+FLLM+M5M

*Precision through discipline. Productivity through granularity. Excellence through M5M.*