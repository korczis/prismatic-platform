<!--
  Canonical Fanout Directive Template
  Source: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
  Used by: Mix.Tasks.Aiad.Commands.ValidateOrchestration (auto-patcher)

  Placeholders (substituted at injection time):
    {{COMMAND}}     — slash command name, e.g. "/orchestrate"
    {{MIN_AGENTS}}  — integer min from @command_defaults
    {{MAX_AGENTS}}  — integer max from @command_defaults

  The HTML markers below are NOT decorative — the validator parses them.
  Do NOT remove or rename them.
-->
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: {{MIN_AGENTS}}
  max_agents: {{MAX_AGENTS}}
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `{{COMMAND}}`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` are launched when `Task`/`Agent` is available.

**Selection algorithm** (full text in `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between `min_agents` and `max_agents` top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns** (FORBIDDEN under this contract):
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->
