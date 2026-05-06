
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

**MANDATORY FIRST ACTION** (binding for `/ramon-mode`):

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


# RAMON-MODE Activation Command

**Version**: 1.0.0
**Classification**: MODE ACTIVATION
**Created**: 2025-11-30

---

## Command Specification

```yaml
command-spec:
  id: ramon-mode
  version: 1.0.0
  name: RAMON-MODE
  description: Activate restricted development mode for guided, safe development
  classification: mode-activation

  usage:
    patterns:
      - "/ramon-mode activate"
      - "/ramon-mode"
      - "Please operate in RAMON-MODE"

  parameters:
    - name: action
      type: enum
      values: [activate, deactivate, status]
      default: activate
      required: false

  agent: ramon-mode-guardian

  behavior:
    on_activate:
      - "Load RAMON-MODE configuration"
      - "Display available commands"
      - "Show pre-flight checklist"
      - "Enter restricted mode"

    on_deactivate:
      - "Require explicit confirmation"
      - "Log deactivation event"
      - "Return to full AIAD mode"

    on_status:
      - "Show current mode"
      - "Show session state"
      - "Show available commands"

  restrictions:
    - "Cannot be activated alongside /archer-supreme"
    - "Cannot be activated with pending system changes"

  outputs:
    activation: |
      RAMON-MODE Activated
      ====================

      Available Commands:
      - /r-help    - Help and guidance
      - /r-task    - Start structured task
      - /r-fix     - Fix bugs
      - /r-test    - Run tests
      - /r-status  - Check status
      - /r-commit  - Commit changes
      - /r-done    - Complete task

      Pre-flight checklist required before starting any task.
      Use /r-help for detailed guidance.

    status: |
      RAMON-MODE Status
      =================
      Mode: {active|inactive}
      Session: {session_id}
      Task: {current_task|none}
      Files: {count} modified
      Quality: {compilation|tests|credo}

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

---

## RAMON-MODE Sub-Commands

### /r-help

```yaml
command-spec:
  id: r-help
  parent: ramon-mode
  description: Display RAMON-MODE help and available commands

  usage:
    patterns:
      - "/r-help"
      - "/r-help <command>"
      - "/r-help examples"
      - "/r-help preflight"
      - "/r-help recovery"

  parameters:
    - name: topic
      type: string
      required: false
      description: "Specific help topic"

  outputs:
    default: "Full command reference"
    command: "Detailed command help"
    examples: "Common usage examples"
    preflight: "Pre-flight checklist"
    recovery: "Session recovery options"
```

### /r-task

```yaml
command-spec:
  id: r-task
  parent: ramon-mode
  description: Start a structured development task

  usage:
    patterns:
      - "/r-task \"description\""
      - "/r-task"

  parameters:
    - name: description
      type: string
      required: true
      description: "One-sentence task description"

  pre_flight:
    required: true
    checklist:
      - environment_verification
      - task_clarity
      - safety_confirmation

  restrictions:
    max_files: 5
    max_apps: 2
    blocked_paths:
      - ".aiad/**/*"
      - "**/CLAUDE.md"

  workflow:
    - "Verify pre-flight checklist"
    - "Confirm task scope"
    - "Register task in session"
    - "Begin guided implementation"
```

### /r-fix

```yaml
command-spec:
  id: r-fix
  parent: ramon-mode
  description: Fix a specific bug or error with guided diagnosis

  usage:
    patterns:
      - "/r-fix \"error description\""
      - "/r-fix"

  parameters:
    - name: error
      type: string
      required: true
      description: "Error message or symptom"

  workflow:
    - "Classify error type"
    - "Gather evidence"
    - "Identify root cause"
    - "Propose solutions"
    - "Await approval"
    - "Apply fix"
    - "Verify resolution"
    - "Suggest regression test"

  safety:
    requires_approval: true
    auto_backup: true
```

### /r-test

```yaml
command-spec:
  id: r-test
  parent: ramon-mode
  description: Run and verify tests

  usage:
    patterns:
      - "/r-test"
      - "/r-test <path>"
      - "/r-test --only failing"

  parameters:
    - name: scope
      type: string
      required: false
      default: "all"
      description: "Test scope (all, app path, file path)"

    - name: only
      type: enum
      values: [all, failing]
      default: all
      required: false

  commands:
    all: "mix test"
    path: "mix test {path}"
    failing: "mix test --failed"
```

### /r-status

```yaml
command-spec:
  id: r-status
  parent: ramon-mode
  description: Check current platform and task status

  usage:
    patterns:
      - "/r-status"
      - "/r-status task"
      - "/r-status git"
      - "/r-status quality"

  parameters:
    - name: scope
      type: enum
      values: [all, task, git, quality]
      default: all
      required: false

  outputs:
    all: "Complete status report"
    task: "Current task progress"
    git: "Git status only"
    quality: "Quality gates status"
```

### /r-commit

```yaml
command-spec:
  id: r-commit
  parent: ramon-mode
  description: Stage and commit changes with quality verification

  usage:
    patterns:
      - "/r-commit \"message\""
      - "/r-commit"

  parameters:
    - name: message
      type: string
      required: false
      description: "Commit message"

  pre_checks:
    - command: "mix compile --warnings-as-errors"
      name: compilation
      required: true

    - command: "mix test"
      name: tests
      required: true

    - command: "mix credo --strict"
      name: credo
      scope: modified_files
      required: true

  restrictions:
    blocked_branches:
      - main
      - master
    max_files: 10

  message_format: |
    {type}: {description}

    Types: feat, fix, test, docs, refactor
```

### /r-done

```yaml
command-spec:
  id: r-done
  parent: ramon-mode
  description: Complete current task with final verification

  usage:
    patterns:
      - "/r-done"
      - "/r-done \"summary\""

  parameters:
    - name: summary
      type: string
      required: false
      description: "Optional task summary"

  requirements:
    - all_tests_pass
    - zero_new_warnings
    - credo_passes
    - all_changes_committed

  workflow:
    - "Verify all requirements"
    - "Generate task summary"
    - "Clean up session"
    - "Display completion report"
```

---

## Mode Transition

```yaml
transitions:
  to_ramon_mode:
    from: [full-aiad, none]
    requires:
      - clean_git_status
      - no_pending_operations
    on_success:
      - display_activation_message
      - show_available_commands

  from_ramon_mode:
    to: [full-aiad]
    requires:
      - explicit_confirmation
      - task_completed_or_saved
    on_success:
      - save_session_state
      - restore_full_capabilities
```

---

## Documentation References

- **Main Documentation**: `.claude/modes/ramon-mode/RAMON-MODE.md`
- **Quick Reference**: `.claude/modes/ramon-mode/QUICK-REFERENCE.md`
- **Safety Configuration**: `.claude/modes/ramon-mode/SAFETY-CONFIG.md`
- **Workflows**: `.claude/modes/ramon-mode/workflows/`

---

**Classification**: MODE ACTIVATION
**Authority**: Platform Security
**Integration**: AIAD v1.1.0+

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
