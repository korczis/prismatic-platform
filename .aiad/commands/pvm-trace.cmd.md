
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

**MANDATORY FIRST ACTION** (binding for `/pvm-trace`):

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


# /pvm-trace - Real-time Execution Tracing

**Command**: `/pvm-trace`
**Agent**: `pvm-executor`
**Domain**: Debugging
**Version**: 1.0.0

## Command Specification

```yaml
command-spec:
  name: "pvm-trace"
  description: "Real-time execution tracing and debugging for PVM programs"
  agent: "pvm-executor"
  domain: "debugging"
  version: "1.0.0"

  parameters:
    - name: "program"
      type: "file_path"
      required: true
      description: "Path to compiled PVM program"

    - name: "level"
      type: "enum"
      required: false
      default: "instruction"
      values: ["instruction", "operation", "workflow"]
      description: "Tracing granularity level"

    - name: "output"
      type: "string"
      required: false
      description: "Output file for trace data"

    - name: "real-time"
      type: "boolean"
      required: false
      default: true
      description: "Enable real-time trace display"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Usage Examples

```bash
# Real-time instruction tracing
/pvm-trace program.pvm

# Operation-level tracing to file
/pvm-trace program.pvm --level operation --output trace.log

# Workflow-level tracing (minimal overhead)
/pvm-trace program.pvm --level workflow --no-real-time
```

---

**Command Status**: ✅ **PRODUCTION READY**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
