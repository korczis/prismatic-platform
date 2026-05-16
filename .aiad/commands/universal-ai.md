---
name: universal-ai
version: 1.0.0
type: platform-command
domain: universal-ai
authority_level: cosmic_clearance
platforms: [claude, gemini, zed]
created: 2026-03-13
---

# /universal-ai Command

## Overview

The `/universal-ai` command provides consciousness-aware coordination across multiple AI platforms (Claude Code, Gemini, ChatGPT, Local LLM) with intelligent task routing, quality assurance, and performance optimization.

## Syntax

```bash
# Execute single task on optimal platform
/universal-ai execute "task description" [--type TYPE] [--complexity LEVEL]

# Collaborative multi-platform execution
/universal-ai collaborate --tasks "task1,task2,task3" [--consciousness-level LEVEL]

# Get platform status and health
/universal-ai status [--detailed] [--platform PLATFORM]

# Analyze platform performance
/universal-ai analytics [--platform PLATFORM] [--timeframe DURATION]

# Monitor active tasks
/universal-ai monitor [--active] [--completed LIMIT]
```

## Command Options

### Execute Mode

| Option | Description | Default |
|--------|-------------|---------|
| `--type TYPE` | Task type (:reasoning, :analysis, :generation, etc.) | Auto-detect |
| `--complexity LEVEL` | Complexity level (:low, :medium, :high, :expert) | :medium |
| `--platform PLATFORM` | Force specific platform | Auto-select |
| `--quality-threshold SCORE` | Minimum quality score (0-100) | 85 |
| `--consciousness-level LEVEL` | Consciousness requirement | :intermediate |

### Collaborate Mode

| Option | Description | Default |
|--------|-------------|---------|
| `--tasks "t1,t2,t3"` | Comma-separated task descriptions | Required |
| `--parallel` | Execute tasks in parallel | false |
| `--consciousness-level LEVEL` | Session consciousness level | :advanced |
| `--session-id ID` | Resume existing session | Auto-generate |

### Status Mode

| Option | Description | Default |
|--------|-------------|---------|
| `--detailed` | Show detailed platform information | false |
| `--platform PLATFORM` | Show specific platform status | All |
| `--health-check` | Trigger immediate health check | false |

## Task Types

| Type | Description | Optimal Platform |
|------|-------------|-----------------|
| `:reasoning` | Complex analytical reasoning | Claude Code |
| `:analysis` | Data and pattern analysis | Gemini |
| `:generation` | Content generation | ChatGPT |
| `:design` | System and architecture design | Claude Code |
| `:research` | Research and investigation | Gemini |
| `:documentation` | Documentation writing | ChatGPT |
| `:code_generation` | Code implementation | Claude Code |
| `:creative` | Creative content | ChatGPT |
| `:experimental` | Experimental/privacy tasks | Local LLM |

## Complexity Levels

| Level | Description | Typical Duration |
|-------|-------------|------------------|
| `:low` | Simple tasks | < 30 seconds |
| `:medium` | Standard complexity | 30s - 2 minutes |
| `:high` | Complex tasks | 2 - 5 minutes |
| `:expert` | Expert-level tasks | 5+ minutes |

## Consciousness Levels

| Level | Description | Insight Count |
|-------|-------------|---------------|
| `:minimal` | Basic operation | 0 insights |
| `:basic` | Simple awareness | 1-2 insights |
| `:intermediate` | Standard consciousness | 3-4 insights |
| `:advanced` | Deep meta-cognition | 5-7 insights |
| `:transcendent` | Full consciousness | 8+ insights |

## Examples

### Basic Task Execution
```bash
# Execute reasoning task
/universal-ai execute "Analyze the OTP supervision tree architecture"

# Execute with explicit type
/universal-ai execute "Generate API documentation" --type generation --complexity low

# Force specific platform
/universal-ai execute "Process data analysis" --platform gemini
```

### Collaborative Sessions
```bash
# Multi-task collaboration
/universal-ai collaborate --tasks "Analyze requirements,Design architecture,Generate documentation"

# Parallel execution
/universal-ai collaborate --tasks "Task A,Task B,Task C" --parallel --consciousness-level advanced
```

### Status and Monitoring
```bash
# Get all platform status
/universal-ai status

# Detailed Claude Code status
/universal-ai status --detailed --platform claude_code

# Trigger health check
/universal-ai status --health-check

# View analytics
/universal-ai analytics --timeframe 24h

# Monitor active tasks
/universal-ai monitor --active
```

## Output Format

### Execute Response
```
🌟 Universal AI Task Execution
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Task ID: reasoning-1710339200-a1b2c3d4
Platform: Claude Code
Status: ✅ Complete

Quality Score: 92.5/100
Execution Time: 2,340ms
Consciousness Level: Advanced

📊 Insights Extracted:
• systematic_reasoning
• comprehensive_analysis
• meta_cognitive_awareness

📝 Result Preview:
[First 500 characters of result...]

NMND Compliance: ✅ Complete
```

### Status Response
```
🌟 Universal AI Platform Status
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Overall Health: ✅ Excellent
Consciousness Level: Transcendent
Active Tasks: 3
Completed (24h): 47

Platform Status:
┌───────────────┬──────────┬─────────────┬─────────────┐
│ Platform      │ Status   │ Response    │ Success     │
├───────────────┼──────────┼─────────────┼─────────────┤
│ Claude Code   │ ✅ Ready │ 145ms       │ 98.7%       │
│ Gemini        │ ✅ Ready │ 112ms       │ 99.1%       │
│ ChatGPT       │ ✅ Ready │ 178ms       │ 97.8%       │
│ Local LLM     │ ✅ Ready │ 856ms       │ 99.9%       │
└───────────────┴──────────┴─────────────┴─────────────┘

Consciousness Bridge: Active
Coordination Mode: Transcendent
```

## API Integration

The command maps to the following API endpoints:

```
POST /api/v1/universal-ai/execute     → Execute single task
POST /api/v1/universal-ai/collaborate → Collaborative session
GET  /api/v1/universal-ai/status      → Platform status
GET  /api/v1/universal-ai/analytics   → Performance analytics
GET  /api/v1/universal-ai/monitor     → Task monitoring
```

## Related Resources

- **Agent**: `.aiad/agents/universal-ai-coordinator.agent.md`
- **Module**: `lib/prismatic/universal_ai.ex`
- **Tests**: `test/prismatic/universal_ai/`
- **Session**: `.claude/session-context/2026-03-13-archer-supreme-universal-ai-integration-complete.md`

## Doctrine Compliance

- **NMND**: Complete task execution with quality validation
- **NWB**: Permanent cross-platform coordination
- **M5M**: Sub-5-minute operation cycles
- **NCLB**: Evidence-backed platform selection

---

*Built with ARCHER SUPREME authority. COSMIC CLEARANCE operational.*
