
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

**MANDATORY FIRST ACTION** (binding for `/chatgpt-analyze`):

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


# /chatgpt-analyze - Code Analysis with ChatGPT ANALYZE

**Command**: `/chatgpt-analyze`
**Category**: Analysis
**AIAD Compliance**: v2.0.0

## Command Specification

```yaml
command-spec:
  id: chatgpt-analyze
  name: ChatGPT ANALYZE
  version: "1.0.0"
  category: analysis

  description: "Launch ChatGPT ANALYZE conversation for deep code analysis"

  usage:
    - "/chatgpt-analyze"
    - "/chatgpt-analyze [file_path]"
    - "/chatgpt-analyze --mode quick|standard|deep"

  parameters:
    file_path:
      type: string
      required: false
      description: "Optional file or directory to analyze"
    mode:
      type: string
      enum: ["quick", "standard", "deep"]
      default: "standard"
      description: "Analysis depth"
    focus:
      type: array
      items: ["patterns", "metrics", "architecture", "security"]
      description: "Focus areas for analysis"
    output:
      type: string
      enum: ["markdown", "json", "summary", "claude_handoff"]
      default: "markdown"
      description: "Output format"

  agent: chatgpt-analyze
  conversation: ANALYZE

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Description

Launches the ChatGPT ANALYZE conversation for comprehensive code analysis. ANALYZE specializes in Elixir/Phoenix/OTP code review with pattern detection, quality metrics, and refactoring recommendations.

## Usage Examples

### Basic Analysis
```
/chatgpt-analyze
```
Opens ANALYZE conversation for interactive code analysis.

### Analyze Specific File
```
/chatgpt-analyze apps/prismatic/lib/prismatic/llm/client.ex
```
Prepares context for analyzing the specified file.

### Quick Check
```
/chatgpt-analyze --mode quick lib/my_module.ex
```
Rapid issue detection for pre-commit checks.

### Deep Analysis
```
/chatgpt-analyze --mode deep apps/prismatic_web/
```
Comprehensive audit of the specified directory.

### Focused Analysis
```
/chatgpt-analyze --focus patterns,security lib/auth/
```
Analyze with focus on specific areas.

### Claude Handoff Output
```
/chatgpt-analyze --output claude_handoff lib/my_module.ex
```
Generates implementation package for Claude Code.

## Workflow

1. **Prepare Context**
   - Gather specified files or current context
   - Generate context package for ChatGPT

2. **Open ANALYZE**
   - Direct to ChatGPT with ANALYZE conversation
   - Pre-load context if available

3. **Analysis Session**
   - Interactive code analysis
   - Pattern detection and metrics

4. **Output**
   - Structured analysis report
   - Optional Claude handoff package

## Analysis Modes

| Mode | Duration | Focus |
|------|----------|-------|
| Quick | 5-10 min | Critical issues, anti-patterns |
| Standard | 15-30 min | Full structure, metrics, recommendations |
| Deep | 45-60 min | Line-by-line, architecture, refactoring roadmap |

## Integration

### With Claude Code
```
# After ANALYZE session
/chatgpt-analyze --output claude_handoff > handoff.md
# Then in Claude Code:
# "Implement the fixes from handoff.md"
```

### With Quality Gates
```
# Pre-commit analysis
/chatgpt-analyze --mode quick --focus patterns,security
```

## Output Formats

### Markdown (default)
Structured report with sections for issues, patterns, metrics, recommendations.

### JSON
Machine-readable analysis results for automation.

### Summary
Condensed overview for quick review.

### Claude Handoff
Implementation package formatted for Claude Code.

## Related

- **Agent**: `chatgpt-analyze`
- **Conversation**: `.aiad/providers/chatgpt/conversations/analyze/`
- **Provider**: `.aiad/providers/chatgpt/adapter.yaml`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
