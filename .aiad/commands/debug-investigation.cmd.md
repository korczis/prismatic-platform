# /debug-investigation - Debug Investigation Command

**Command**: `/debug-investigation` **Agent**: `debug-investigation-specialist` **Category**:
debugging **Priority**: high

## Description

Comprehensive debugging investigation command for systematic analysis, root cause identification,
and resolution of complex bugs and issues.

## Command Specification

`command-spec yaml command-spec: id: "debug-investigation" name: "/debug-investigation" version: "1.0.0" agent: "debug-investigation-specialist" invocation: prefix: "/" argument_hint: "[ISSUE-DESCRIPTION or ERROR-MESSAGE]" model: "claude-opus-4-5-20251101" tools: [Task, Bash, Grep, Glob, Read, Edit, Write] parameters: - name: "issue" position: 1 required: true type: "string" description: "Issue description or error message to investigate" options: - name: "--scope" type: "string" description: "Scope of investigation (module, app, platform)" - name: "--depth" type: "string" values: ["quick", "standard", "deep"] default: "standard" description: "Investigation depth" - name: "--fix" type: "boolean" default: false description: "Auto-fix if solution is found" metadata: category: "debugging" priority: "high" source: ".claude/commands/debug-investigation.md" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **debug-investigation-specialist** agent, which provides: - Systematic bug
reproduction - Root cause analysis - Hypothesis formation and testing - Solution identification -
Regression test generation

## Parameters

- **$1** (issue): Issue description or error message to investigate

## Options

- `--scope=SCOPE`: Scope of investigation - `--depth=DEPTH`: Investigation depth (quick, standard,
deep) - `--fix`: Auto-fix if solution is found

## Usage Examples

```bash
# Investigate error
/debug-investigation "GenServer timeout in orchestrator module"

# Quick investigation
/debug-investigation "test failure in storage adapter" --depth quick

# Deep investigation with auto-fix
/debug-investigation "memory leak in LiveView process" --depth deep --fix

# Scoped investigation
/debug-investigation "compilation warning" --scope apps/prismatic_web

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Investigation Workflow

```
/debug-investigation [issue]
    |
    v
PHASE 1: REPRODUCTION
    - Identify reproduction steps
    - Create minimal test case
    - Verify consistent failure
    |
    v
PHASE 2: ISOLATION
    - Binary search for fault location
    - Identify affected modules
    - Trace execution path
    |
    v
PHASE 3: HYPOTHESIS FORMATION
    - Form hypothesis about cause
    - Identify likely root causes
    - Prioritize by probability
    |
    v
PHASE 4: TESTING
    - Test each hypothesis
    - Gather evidence
    - Confirm or eliminate causes
    |
    v
PHASE 5: RESOLUTION
    - Identify fix
    - Implement solution (if --fix)
    - Generate regression test
    - Verify fix
```

## Output Format

```markdown
## Debug Investigation Report

### Issue
[Original issue description]

### Reproduction
[Steps to reproduce]

### Root Cause
[Identified root cause]

### Solution
[Recommended solution]

### Affected Files
- file1.ex (line 42)
- file2.ex (line 156)

### Regression Test
[Test code to prevent recurrence]

### Prevention
[Recommendations to prevent similar issues]
```

---

**Migration Information**: - **Source**: .claude/commands/debug-investigation.md - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
