# ANALYZE - Code Analysis Specialist

**ChatGPT Conversation ID**: ANALYZE
**Version**: 1.0.0
**Created**: 2025-12-21
**AIAD Compliance**: v2.0.0

## Overview

ANALYZE is a specialized ChatGPT conversation designed for comprehensive code analysis within the Prismatic Platform ecosystem. It provides deep code review, architecture assessment, pattern detection, and quality metrics analysis for Elixir/Phoenix/OTP codebases.

## Quick Start

### Option 1: Create Custom GPT

1. Go to [ChatGPT GPT Editor](https://chat.openai.com/gpts/editor)
2. Create new GPT
3. Set name: "ANALYZE - Code Analysis Specialist"
4. Copy contents of `system-prompt.md` to Instructions
5. Enable: Code Interpreter, Web Browsing
6. Disable: DALL-E
7. Add conversation starters from `custom-gpt-template.json`
8. Publish (Only people with link recommended)

### Option 2: Direct Chat

Use the system prompt from `system-prompt.md` at the start of a new ChatGPT conversation.

## Features

### Analysis Types

| Type | Duration | Use Case |
|------|----------|----------|
| Quick | 5-10 min | Rapid issue detection, pre-commit checks |
| Standard | 15-30 min | Full module analysis, code review |
| Deep | 45-60 min | Comprehensive audit, architecture review |

### Capabilities

- **Deep Code Review**: Line-by-line examination, logic flow analysis
- **Architecture Assessment**: Module structure, coupling, cohesion
- **Pattern Detection**: OTP/Phoenix patterns and anti-patterns
- **Quality Metrics**: Complexity, coverage, maintainability
- **Security Audit**: Vulnerability detection, best practices
- **Refactoring Guidance**: Prioritized improvement recommendations

## Usage Examples

### Analyze a Module

```
Analyze this GenServer implementation:

defmodule MyApp.Worker do
  use GenServer

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(opts), do: {:ok, opts}

  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end
end
```

### Quick Check

```
Quick check this function:

def process_data(data) when is_map(data) do
  data
  |> Map.get(:items)
  |> Enum.map(&transform/1)
  |> Enum.filter(&valid?/1)
end
```

### Architecture Review

```
Review the architecture of this Phoenix context for design issues:

[Paste context module code]
```

### Get Quality Metrics

```
Calculate quality metrics and technical debt for this code:

[Paste module code]
```

## Output Format

ANALYZE produces structured reports:

```markdown
## Analysis Report: ModuleName

### Summary
- Quality Score: 85/100
- Critical Issues: 0
- Warnings: 3
- Suggestions: 5

### Patterns Detected
- [+] GenServer state encapsulation
- [-] Missing @impl annotations

### Quality Metrics
- Cyclomatic Complexity: 6 (GOOD)
- Function Lines: 25 avg (GOOD)
- Module Lines: 180 (GOOD)

### Recommendations
1. Add @impl true to callbacks
2. Add @spec to public functions
3. Consider extracting helper module
```

## Integration

### Cross-Provider Handoff

ANALYZE can prepare implementation packages for Claude Code:

```
Prepare a Claude handoff package for fixing these issues
```

Output:
```markdown
## Claude Implementation Package

### Issues to Implement
1. Add @impl true to GenServer callbacks
2. Add @spec annotations to public functions

### Files to Modify
- lib/my_app/worker.ex

### Validation Steps
- mix compile --warnings-as-errors
- mix credo --strict
```

### With Prismatic Platform

- Aligned with Quality Gates (`mix quality.gates`)
- Follows CASCADE methodology
- Supports QDP calculation

## Files

| File | Purpose |
|------|---------|
| `system-prompt.md` | ChatGPT instructions |
| `custom-gpt-template.json` | Custom GPT configuration |
| `functions.json` | API function definitions |
| `README.md` | This documentation |

## Quality Standards

ANALYZE enforces Prismatic Platform standards:

- Zero compilation warnings
- Credo strict compliance
- @impl for all callbacks
- @spec for public functions
- No Process.sleep in library code
- Safe map access patterns
- Comprehensive error handling

## Metrics Thresholds

| Metric | Good | Warning | Critical |
|--------|------|---------|----------|
| Cyclomatic Complexity | <5 | 5-10 | >10 |
| Cognitive Complexity | <8 | 8-15 | >15 |
| Function Lines | <15 | 15-30 | >30 |
| Module Lines | <200 | 200-500 | >500 |
| Nesting Depth | <2 | 2-3 | >3 |

## Related Resources

- **AIAD Agent**: `.aiad/agents/chatgpt-analyze.agent.md`
- **Provider Adapter**: `.aiad/providers/chatgpt/adapter.yaml`
- **ChatGPT Integration Guide**: `.aiad/providers/chatgpt/README.md`
- **Handoff Instructions**: `.aiad/providers/chatgpt/HANDOFF_INSTRUCTIONS.md`

## Changelog

### 1.0.0 (2025-12-21)
- Initial release
- Deep code review capabilities
- Architecture assessment
- Pattern detection (OTP, Phoenix)
- Quality metrics calculation
- Claude Code handoff support

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
