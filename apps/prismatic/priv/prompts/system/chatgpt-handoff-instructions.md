+++
title = "ChatGPT Provider Handoff Instructions"
description = "**AIAD Standard**: v2.0.0"
weight = 100

[extra]
category = "system"
prompt_type = "system"
tags = ["system", "provider", "chatgpt", "chatgpt-handoff-instructions"]
source = "aiad/providers/chatgpt"
source_file = ".aiad/providers/chatgpt/HANDOFF_INSTRUCTIONS.md"
provider = "openai"
variables = []
complexity = "intermediate"
stability = "stable"
token_estimate = 1402
use_cases = ["Chatgpt AI integration", "System prompt configuration"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# ChatGPT Provider Handoff Instructions

**Version**: 1.0.0
**AIAD Standard**: v2.0.0
**UWDS Compatible**: Yes
**Last Updated**: 2025-12-08

---

## Overview

This document provides instructions for cross-provider session handoff involving ChatGPT. Due to ChatGPT's stateless nature, handoffs require special handling compared to other providers like Claude or Gemini.

---

## Session Handoff FROM Claude to ChatGPT

### Prerequisites

Before initiating handoff:
1. Ensure session context is saved in Claude
2. Generate project archive if needed
3. Prepare handoff summary

### Step 1: Export Session State (in Claude)

```bash
# Save current session context
# This creates .claude/session-context/YYYY-MM-DD-chatgpt-handoff-session.md

# The session file should include:
# - Mission description
# - Work completed
# - Files modified
# - Next steps
# - Quality status
```

### Step 2: Generate Project Archive (if needed)

```bash
# Generate ChatGPT-optimized archive
./scripts/pack-sources.sh --target chatgpt --output chatgpt-context.zip

# Or use mix task
mix context.chatgpt --output chatgpt-context.zip
```

### Step 3: Prepare Handoff Package

Create a handoff message to paste into ChatGPT:

```markdown
## Session Handoff from Claude Code

**Session ID**: [from .aiad/sync/current-session.yaml]
**Date**: [current date]
**Previous Provider**: Claude Code

### Mission Context
[Description of what you're working on]

### Work Completed in Claude
1. [accomplishment 1]
2. [accomplishment 2]
3. [accomplishment 3]

### Files Modified
- `path/to/file1.ex` - [description]
- `path/to/file2.ex` - [description]

### Current Status
- Compilation: [OK/WARNINGS/ERRORS]
- Tests: [PASSING/FAILING]
- Quality Gates: [PASSING/FAILING]
- QDP Remaining: [count]

### Immediate Next Steps
1. [HIGH] [next step 1]
2. [MEDIUM] [next step 2]
3. [LOW] [next step 3]

### Key Context
- [Important context item 1]
- [Important context item 2]
```

### Step 4: Start ChatGPT Session

1. Open ChatGPT (or Custom GPT if configured)
2. Upload project archive if available
3. Paste the handoff message
4. Continue work from documented next steps

---

## Session Handoff FROM ChatGPT to Claude

### Step 1: Document Work in ChatGPT

Before ending your ChatGPT session, create a summary:

```markdown
## ChatGPT Session Summary

**Date**: [current date]
**Session Duration**: [approximate time]

### Work Completed
1. [accomplishment 1]
2. [accomplishment 2]

### Code Changes Made
[Include full code for any changes - Claude will need to apply them]

#### File: path/to/modified/file.ex
```elixir
# Complete file content or specific changes
defmodule MyModule do
  # ...
end
```

### Recommendations
- [recommendation 1]
- [recommendation 2]

### Unfinished Items
- [item that needs completion]

### Quality Notes
- QDP eliminated: [count if tracked]
- New tests added: [yes/no]
- Documentation updated: [yes/no]
```

### Step 2: Transfer to Claude

In Claude Code, load the ChatGPT output:

1. Start new Claude session
2. Provide ChatGPT summary
3. Apply any code changes documented
4. Run verification:
   ```bash
   mix compile --warnings-as-errors --force
   mix test
   mix quality.gates
   ```
5. Save session context

---

## Key Differences: ChatGPT vs Other Providers

### Capabilities Comparison

| Feature | Claude | Gemini | ChatGPT |
|---------|--------|--------|---------|
| Direct file access | Yes | Limited | No (upload required) |
| Persistent sessions | Yes | Yes | No |
| Shell commands | Yes | Via Python | Via Code Interpreter |
| Parallel operations | Yes | No | Yes (with limitations) |
| MCP integration | Yes | No | No |
| Real-time file sync | Yes | No | No |
| Git operations | Yes | Limited | No |

### ChatGPT Limitations

1. **No Persistent State**
   - Each session starts fresh
   - Context must be re-uploaded or described

2. **No Direct File System Access**
   - Cannot read/write project files directly
   - Code Interpreter has session-scoped virtual filesystem

3. **No Real-time Sync**
   - Changes made in Code Interpreter don't persist
   - Must export code for local application

4. **No MCP Blackboard**
   - Cannot coordinate with other sessions
   - No real-time state sharing

### ChatGPT Strengths

1. **Large Context Window** (128K tokens)
2. **Web Browsing** for research
3. **Code Interpreter** for Python-based analysis
4. **No Rate Limiting** on conversation turns
5. **Image Understanding** for diagrams

---

## Best Practices for ChatGPT Sessions

### DO

1. **Upload comprehensive context** at session start
2. **Document all code changes** explicitly
3. **Request complete file contents** when making changes
4. **Verify suggestions** before applying locally
5. **Create handoff summaries** before ending session

### DON'T

1. **Assume persistence** between sessions
2. **Rely on ChatGPT** for git operations
3. **Skip quality verification** after applying changes
4. **Forget to export** important findings

---

## Code Interpreter Usage

For complex analysis in ChatGPT:

```python
# Read uploaded archive
import zipfile
import os

# Extract archive
with zipfile.ZipFile('chatgpt-context.zip', 'r') as zip_ref:
    zip_ref.extractall('project')

# List Elixir files
for root, dirs, files in os.walk('project'):
    for f in files:
        if f.endswith('.ex') or f.endswith('.exs'):
            print(os.path.join(root, f))
```

```python
# Search for patterns
import re

def search_pattern(pattern, directory):
    matches = []
    for root, dirs, files in os.walk(directory):
        for f in files:
            if f.endswith('.ex'):
                filepath = os.path.join(root, f)
                with open(filepath, 'r') as file:
                    for i, line in enumerate(file, 1):
                        if re.search(pattern, line):
                            matches.append((filepath, i, line.strip()))
    return matches

# Find TODO comments
todos = search_pattern(r'# TODO', 'project')
for path, line, content in todos[:20]:
    print(f"{path}:{line}: {content}")
```

---

## Quality Requirements

When working on Prismatic Platform via ChatGPT:

### Before Ending Session

1. **Document all changes** with complete code
2. **Note any quality implications**
3. **List verification steps** for the receiving provider

### After Applying Changes (in Claude/locally)

```bash
# Full quality verification
mix clean && \
  mix deps.get && \
  mix compile --warnings-as-errors --force && \
  mix credo --strict && \
  mix test && \
  mix quality.gates
```

---

## Troubleshooting

### "Context too large for ChatGPT"

Use condensed archive:
```bash
./scripts/pack-sources.sh --target chatgpt --minimal
```

### "Code Interpreter can't find files"

1. Ensure archive was uploaded to current session
2. Extract archive first: `zipfile.ZipFile(...).extractall()`
3. Use correct paths after extraction

### "Changes not persisting"

ChatGPT sessions are stateless. Always:
1. Copy code changes from ChatGPT output
2. Apply locally via Claude or direct file editing
3. Commit to version control

---

## Support

For issues with AIAD ChatGPT integration:

1. Check `.aiad/providers/chatgpt/adapter.yaml` for configuration
2. Review generated exports in `.aiad/providers/chatgpt/export/generated/`
3. Regenerate exports: `./.aiad/providers/chatgpt/export/aiad-to-chatgpt.sh`
4. Consult AIAD documentation: `.aiad/README.md`

---

**Classification**: AIAD v2.0.0 Provider Integration
**Authority**: Cross-Provider Handoff Protocol

*This document enables seamless session handoff between ChatGPT and other AIAD-compatible providers while maintaining platform quality standards.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
