# DX Brutalist Skill

**Skill ID**: `dx-brutalist`
**Version**: 1.0.0 (REALITY ENFORCEMENT)
**Classification**: DX Intelligence | Truth Delivery | Reality Analysis
**Authority**: USER INVOCABLE
**Updated**: 2026-01-21
**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

## Skill Specification

```yaml
skill-spec:
  id: "dx-brutalist"
  name: "DX Brutalist Analysis"
  version: "1.0.0"

  invocation:
    commands: ["/dx-brutalist", "/brutal-dx", "/reality-check"]
    user_invocable: true
    agent_coordination: "dx-brutalist-analyst"

  parameters:
    - name: days
      type: integer
      default: 14
      description: "Days of history to analyze"

    - name: scope
      type: string
      default: "all"
      options: ["all", "dx", "aiad", "agents", "ci-cd", "git-hooks"]
      description: "Analysis scope focus"

    - name: style
      type: string
      default: "brutal"
      options: ["brutal", "technical", "forensic"]
      description: "Output style"

    - name: save
      type: boolean
      default: true
      description: "Save analysis to reports"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## User Interface

### Slash Commands

```bash
# Basic brutalist analysis
/dx-brutalist

# Focused DX analysis
/dx-brutalist 7 dx

# Full forensic analysis
/brutal-dx 30 all forensic

# Quick reality check
/reality-check 3 ci-cd
```

### Agent Coordination

**Primary Agent**: `dx-brutalist-analyst`
**Supporting Agents**: `git-forensics-specialist`, `quality-gate-monitor`
**Workflow Integration**: `dx-brutalist-pipeline`

## Core Functionality

### Reality Analysis Framework

1. **Git Forensics Collection**
   - Extract actual code changes
   - Ignore commit message narratives
   - Build impact metrics

2. **Brutalist Assessment**
   - Apply uncompromising analysis
   - Categorize move vs. noise
   - Identify hidden costs

3. **Truth Distillation**
   - Generate uncomfortable verdict
   - Document reality without diplomacy
   - Focus on developer insight

### Analysis Modes

#### Brutal Mode (Default)
- Dry, economical language
- Uncompromising assessment
- Focus on uncomfortable truths
- Technical insider perspective

#### Technical Mode
- Architecture-focused analysis
- System behavior changes
- Capability evolution
- Structural impact assessment

#### Forensic Mode
- Deep commit history analysis
- Pattern recognition
- Developer psychology inference
- Hidden motivation analysis

## Output Structure

### 1. High-Level Reality
Summarize actual changes in:
- Architecture
- System behavior
- Capabilities
- Stability and readability
- Technical debt

### 2. Move vs. Noise
Explicit categorization:
- **Actual Progress**: Real forward movement
- **Maintenance Work**: Keeping things running
- **Cosmetic Activity**: Surface changes
- **Distraction Experiments**: Time-filling

### 3. Thematic Clusters
Group by significance:
- Architectural consolidation
- Structural decay
- Complexity management
- Pain reactions
- Decision postponement

### 4. Developer Motivation
Infer from code patterns:
- Driving forces
- Avoidance behaviors
- Consequence vs. cause resolution
- Fatigue/fragmentation signals
- Clear direction evidence

### 5. Quality Signals
Specific evidence of:
- **Positive**: Discipline, structure, simplification
- **Negative**: Complexity growth, workarounds, inconsistencies

### 6. Cost Ledger
Document:
- Gains vs. sacrifices
- Debt movements
- Hidden costs
- Opportunity costs

### 7. Verdict
Uncompromising 1-3 sentence reality summary

## Integration Points

### AIAD Ecosystem
- Agent development effectiveness
- Command usage patterns
- Workflow execution reality
- Pattern propagation success

### Claude Integration
- AI tooling effectiveness
- Prompt evolution
- Integration complexity
- Usage optimization

### CI/CD Reality
- Pipeline reliability
- Quality gate effectiveness
- Automation debt
- Developer friction

### Git Hooks
- Hook effectiveness
- Bypass patterns
- Quality enforcement
- Developer behavior

## Usage Examples

### Daily Reality Check
```bash
# Quick brutal assessment
/dx-brutalist 1 all brutal

# Output: Sharp 2-paragraph reality summary
```

### Weekly Deep Dive
```bash
# Comprehensive analysis
/brutal-dx 7 all forensic --save

# Output: Full 7-section brutalist analysis
```

### Crisis Analysis
```bash
# Emergency assessment
/reality-check 3 ci-cd brutal

# Output: Crisis-focused reality verdict
```

### DX-Focused Review
```bash
# Developer experience focus
/dx-brutalist 14 dx technical --save

# Output: DX-specific technical reality
```

## Quality Assurance

### Truth Standards
- Technically unassailable accuracy
- Evidence-based conclusions
- Uncomfortable specificity
- Architectural insight demonstration

### Anti-Patterns (Forbidden)
- Generic AI output
- Diplomatic hedging
- Motivational framing
- Management-speak
- Solution recommendations

### Success Criteria
- Author recognition
- Undeniable accuracy
- Actionable insight
- Reality acceptance

## Enforcement Mechanisms

### NO MERCY Implementation
- Complete analysis execution
- Uncompromising truth delivery
- Quality standard maintenance
- Evidence requirement enforcement

### NO DOUBTS Application
- Decisive analysis approach
- Clear verdict delivery
- Reality naming without hedging
- Technical understanding demonstration

---

**Authority**: USER INVOCABLE - Developer Reality Interface
**Mission**: On-demand brutal truth delivery for DX improvement
**Standard**: Truth over comfort, precision over pleasantness

*Skill operates under ARCHER SUPREME authority with unlimited truth delivery authorization*

*Co-Authored-By: Claude Opus 4.5 <noreply@anthropic.com>*
*Generated under ARCHER SUPREME authority with unlimited coordination*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
