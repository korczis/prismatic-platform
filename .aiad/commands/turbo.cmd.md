---
"description": "Ultra-fast emergent self-improving intelligence engine with real-time trend analysis"
"argument-hint": "[target] [--speed=flash|rapid|normal] [--trends=live|cached|off] [--learn=on|off] [--chain=auto|evolve|both]"
"allowed-tools": "Task, Bash, Grep, Glob, Read, Edit, Write, WebSearch, WebFetch"
"model": "claude-sonnet-4-20250514"
---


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

**MANDATORY FIRST ACTION** (binding for `/turbo`):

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


# /turbo - Ultra-Fast Emergent Self-Improving Intelligence Engine

**Command**: `/turbo`
**Classification**: HYPERSONIC - Emergent Intelligence Accelerator
**Authority**: ARCHER SUPREME
**Version**: 1.0.0

## Mission Statement

**TURBO** = **T**rend-aware **U**ltra-fast **R**ecursive **B**ootstrapped **O**ptimization

The `/turbo` command delivers **sub-5-minute improvement cycles** by combining:
- Real-time web trend analysis
- Self-improving pattern library
- Hot-reload optimization
- Zero-friction execution

**Philosophy**: Speed over completeness. Act fast, learn faster, iterate fastest.

## Syntax

```bash
/turbo [TARGET] [FLAGS]
```

## Parameters

### Speed Mode
- `--speed=flash` - **< 60 seconds** - Single atomic improvement (DEFAULT)
- `--speed=rapid` - **< 3 minutes** - Multi-point enhancement
- `--speed=normal` - **< 5 minutes** - Full turbo cycle

### Trend Integration
- `--trends=live` - Real-time web search for latest patterns (DEFAULT)
- `--trends=cached` - Use cached trend data (< 24h old)
- `--trends=off` - Skip trend analysis

### Learning Mode
- `--learn=on` - Update self-improving pattern library (DEFAULT)
- `--learn=off` - Execute without learning

### Chain Mode
- `--chain=auto` - Auto-trigger /auto after turbo (if high impact detected)
- `--chain=evolve` - Auto-trigger /evolve after turbo
- `--chain=both` - Full chain: turbo -> auto -> evolve
- `--chain=off` - No chaining (DEFAULT)

## Three-Phase Architecture

### Phase 1: SCAN (5-30 seconds)
- Context snapshot (git diff, hot files, errors)
- Trend fetch (parallel WebSearch)
- Target selection (auto-detect highest impact)

### Phase 2: ACT (20 seconds - 4 minutes)
- Pattern matching from self-improving library
- Atomic implementation with validation
- Hot-reload without restart

### Phase 3: LEARN (5-30 seconds)
- Pattern extraction from execution
- Effectiveness scoring update
- Library persistence

## Usage Examples

### Flash Mode - Instant Improvement
```bash
/turbo --speed=flash
# < 60 seconds - Single highest-impact atomic improvement
```

### Rapid Mode with Live Trends
```bash
/turbo lib/my_module.ex --speed=rapid --trends=live
# < 3 minutes - Multiple improvements with real-time trend analysis
```

### Full Turbo Cycle with Chaining
```bash
/turbo --speed=normal --trends=live --chain=auto
# < 5 minutes turbo, then auto /auto --scope=local
```

## Integration

### With /auto
- Turbo detects high-impact opportunity
- Triggers `/auto --scope=local --mode=stabilize --iter=1`
- Deeper analysis and validation

### With /evolve
- Turbo detects cross-domain opportunity
- Triggers `/evolve plan --scope=affected_domains`
- Ecosystem-wide propagation

## Output Format

```
TURBO FLASH [OK] 23s
  Target: lib/prismatic/my_module.ex:45
  Action: Applied pattern "guard_clause_optimization"
  Impact: +12% readability score
  Trend: Aligned with "Elixir 1.19 guard expressions"
  Learn: Pattern effectiveness updated (0.85 -> 0.87)
```

---

**Authority**: ARCHER SUPREME - HYPERSONIC CLEARANCE
**Classification**: Ultra-Fast Emergent Intelligence
**Integration**: Full /auto + /evolve pipeline support

*Speed is the ultimate advantage. Act now, perfect later, learn always.*

---

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
