+++
title = "ChatGPT Provider for AIAD"
description = "**AIAD Standard**: v2.0.0"
weight = 100

[extra]
category = "system"
prompt_type = "system"
tags = ["system", "provider", "chatgpt", "chatgpt-readme"]
source = "aiad/providers/chatgpt"
source_file = ".aiad/providers/chatgpt/README.md"
provider = "openai"
variables = []
complexity = "intermediate"
stability = "stable"
token_estimate = 1458
use_cases = ["Chatgpt AI integration", "System prompt configuration"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# ChatGPT Provider for AIAD

**Version**: 1.0.0
**AIAD Standard**: v2.0.0
**UWDS Compatible**: Yes
**Last Updated**: 2025-12-08

---

## Overview

This provider enables integration between the Prismatic Platform's AIAD ecosystem and OpenAI's ChatGPT, supporting both Custom GPT deployments and API-based function calling.

### Key Features

- **Custom GPT Configuration** - Complete template for deploying a Prismatic Platform assistant
- **API Function Definitions** - 18 functions for ChatGPT API integration
- **Cross-Provider Handoff** - Seamless session transfer with Claude, Gemini, and Zed
- **Export Automation** - Scripts to generate ChatGPT-compatible configurations
- **System Prompt** - Comprehensive instructions optimized for ChatGPT

---

## Quick Start

### For Custom GPT

1. **Generate export files:**
   ```bash
   ./.aiad/providers/chatgpt/export/aiad-to-chatgpt.sh
   ```

2. **Generate project archive (optional but recommended):**
   ```bash
   ./scripts/pack-sources.sh --target chatgpt
   ```

3. **Create Custom GPT:**
   - Go to https://chat.openai.com/gpts/editor
   - Use `custom-gpt-template.json` as reference
   - Copy instructions from `export/generated/system-prompt-combined.md`
   - Enable Code Interpreter and Web Browsing
   - Upload knowledge files

4. **Test and publish**

### For API Integration

1. **Load function definitions:**
   ```javascript
   const functions = require('./.aiad/providers/chatgpt/functions/aiad-functions.json');

   // Use with OpenAI API
   const response = await openai.chat.completions.create({
     model: "gpt-4-turbo-preview",
     messages: [...],
     functions: functions.functions,
     function_call: "auto"
   });
   ```

2. **Implement function handlers** - Map function calls to your local implementation

---

## Directory Structure

```
.aiad/providers/chatgpt/
├── README.md                    # This file
├── adapter.yaml                 # AIAD adapter configuration
├── HANDOFF_INSTRUCTIONS.md      # Cross-provider handoff guide
├── custom-gpt-template.json     # Custom GPT configuration template
├── instructions/
│   └── system-prompt.md         # System instructions for ChatGPT
├── functions/
│   └── aiad-functions.json      # OpenAI function definitions
└── export/
    ├── aiad-to-chatgpt.sh       # Export generation script
    └── generated/               # Generated export files
        ├── system-prompt-combined.md
        ├── openai-functions.json
        ├── custom-gpt-config.json
        ├── agent-summary.md
        ├── command-summary.md
        ├── archive-manifest.json
        └── README.md
```

---

## Capabilities

### Custom GPT Mode

| Capability | Status | Notes |
|------------|--------|-------|
| Code Interpreter | Enabled | Python execution for analysis |
| Web Browsing | Enabled | Research and documentation |
| DALL-E | Disabled | Not needed for development |
| Actions | Optional | Can enable for API integration |
| Knowledge Files | Required | Upload project context |

### API Mode

| Function | Description |
|----------|-------------|
| `read_file` | Read file contents |
| `read_files` | Read multiple files |
| `search_files` | Glob pattern search |
| `search_content` | Regex content search |
| `write_file` | Write file contents |
| `edit_file` | Make targeted edits |
| `execute_command` | Run shell commands |
| `run_quality_check` | Run quality gates |
| `get_platform_status` | Get platform metrics |
| `list_agents` | List AIAD agents |
| `list_commands` | List AIAD commands |
| `execute_workflow` | Run AIAD workflows |
| `analyze_code` | Code analysis |
| `calculate_qdp` | QDP calculation |
| `get_session_context` | Load session state |
| `save_session_context` | Save session state |
| `git_operation` | Git commands |
| `generate_code` | Code generation |

---

## Session Management

### Stateless Nature

ChatGPT sessions are stateless. Each conversation starts fresh without memory of previous sessions. To maintain continuity:

1. **Upload project archive** at session start
2. **Provide handoff context** when continuing from another provider
3. **Document all changes** during the session
4. **Export summary** before ending session

### Cross-Provider Handoff

#### Receiving from Claude/Gemini/Zed

1. Obtain handoff summary from previous provider
2. Paste summary into ChatGPT conversation
3. Upload project archive if needed
4. Continue from documented next steps

#### Handing off to Claude/Gemini/Zed

1. Request session summary from ChatGPT
2. Copy any code changes documented
3. Start session in target provider with context
4. Apply changes and verify

See `HANDOFF_INSTRUCTIONS.md` for detailed procedures.

---

## Configuration

### adapter.yaml Key Settings

```yaml
provider:
  id: "chatgpt"
  name: "ChatGPT / Custom GPT"
  type: "conversational-assistant"

capabilities:
  features:
    parallel_tool_calls: true
    file_operations: true
    command_execution: true
    web_access: true
    knowledge_retrieval: true

  limitations:
    - "No native CLI/terminal access"
    - "Session-scoped filesystem"
    - "No direct git integration"
    - "Stateless sessions"
```

### Custom GPT Settings

See `custom-gpt-template.json` for complete configuration including:
- Name and description
- Conversation starters
- Capabilities toggle
- Knowledge file requirements
- Deployment checklist

---

## Quality Enforcement

ChatGPT cannot run mix commands directly. Quality enforcement is handled through:

1. **Code Review** - ChatGPT analyzes code for quality issues
2. **Suggestions** - Provides improvement recommendations
3. **Local Verification** - User runs commands locally:
   ```bash
   mix compile --warnings-as-errors --force
   mix credo --strict
   mix test
   mix quality.gates
   ```

### QDP Tracking

ChatGPT can help calculate and track QDP:
- Identify TODO comments
- Analyze Credo violations
- Suggest eliminations
- Track progress across sessions (manually)

---

## Best Practices

### Starting a Session

```
1. Upload project archive (if available)
2. Provide session context or mission description
3. Specify current quality state if known
4. State specific goals for the session
```

### During Session

```
1. Request complete file contents when making changes
2. Verify code compiles before applying
3. Document all changes made
4. Track QDP eliminations
```

### Ending Session

```
1. Request comprehensive session summary
2. Copy all code changes
3. Note unfinished items
4. Document quality impact
5. Prepare handoff if continuing elsewhere
```

---

## Troubleshooting

### "Context window exceeded"

- Use condensed project archive
- Focus on specific files rather than full project
- Request summary of relevant sections

### "Code Interpreter can't find files"

- Upload archive to current session
- Extract with Python: `zipfile.ZipFile(...).extractall()`
- Use correct paths after extraction

### "Changes not persisting"

- ChatGPT sessions don't persist changes
- Copy all code changes from conversation
- Apply locally via Claude or direct editing
- Commit to version control

### "Function calls failing" (API mode)

- Verify function definitions match schema
- Check parameter types match expected
- Implement proper error handling

---

## Updating the Integration

When platform changes occur:

1. **Regenerate exports:**
   ```bash
   ./.aiad/providers/chatgpt/export/aiad-to-chatgpt.sh
   ```

2. **Update project archive:**
   ```bash
   ./scripts/pack-sources.sh --target chatgpt
   ```

3. **Update Custom GPT:**
   - Edit existing GPT
   - Upload updated knowledge files
   - Review and update instructions if needed

---

## Related Documentation

- **AIAD Standard**: `.aiad/README.md`
- **AIAD Specification**: `.aiad/SPEC.md`
- **Session Sync Protocol**: `.aiad/sync/session-sync-protocol.yaml`
- **Claude Adapter**: `.aiad/providers/claude/adapter.yaml`
- **Gemini Adapter**: `.aiad/providers/gemini/adapter.yaml`
- **Platform Documentation**: `CLAUDE.md`

---

## Support

For issues with the ChatGPT integration:

1. Check adapter configuration in `adapter.yaml`
2. Verify export files are up-to-date
3. Review AIAD documentation
4. Check session sync protocol compatibility

---

**Classification**: AIAD v2.0.0 Provider Integration
**Authority**: Prismatic Platform ChatGPT Provider

*This integration enables ChatGPT to serve as an effective development assistant for the Prismatic Platform while maintaining quality standards and coordination with the broader AIAD ecosystem.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
