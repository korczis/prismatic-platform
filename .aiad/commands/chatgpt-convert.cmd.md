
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

**MANDATORY FIRST ACTION** (binding for `/chatgpt-convert`):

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


# /chatgpt-convert - Claude/ChatGPT Format Conversion Command

**Version**: 1.0.0
**Category**: llm-operations
**Status**: Production Ready
**Doctrine**: NO MERCY, NO DOUBTS

---

## Command Specification

```command-spec
id: chatgpt-convert
name: chatgpt-convert
version: 1.0.0
category: llm-operations
agent: chatgpt-prompt-engineer

parameters:
  action:
    type: enum
    values: [prompt, tools, response, conversation, schema]
    required: true
    description: Type of conversion to perform

  source:
    type: enum
    values: [claude, chatgpt, auto]
    required: false
    default: "auto"
    description: Source format (auto-detect if not specified)

  target:
    type: enum
    values: [claude, chatgpt]
    required: true
    description: Target format

  input:
    type: string
    required: false
    description: Input content to convert (or use --file)

  file:
    type: string
    required: false
    description: Input file path

  output:
    type: string
    required: false
    description: Output file path (defaults to stdout)

  optimize:
    type: boolean
    required: false
    default: true
    description: Apply format-specific optimizations

  preserve_structure:
    type: boolean
    required: false
    default: false
    description: Keep original structure where possible

  verbose:
    type: boolean
    required: false
    default: false
    description: Show conversion details

examples:
  - "/chatgpt-convert prompt --target chatgpt 'Claude prompt with <thinking> tags'"
  - "/chatgpt-convert prompt --target claude --file gpt_prompt.txt"
  - "/chatgpt-convert tools --source claude --target chatgpt --file tools.json"
  - "/chatgpt-convert conversation --target chatgpt --file claude_conv.json"
  - "/chatgpt-convert schema --target chatgpt --file mcp_schema.json"

enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

---

## Description

The `/chatgpt-convert` command provides bidirectional conversion between Claude and ChatGPT/OpenAI formats for prompts, tool schemas, responses, and conversations. It ensures optimal prompt engineering practices are applied during conversion.

---

## Actions

### /chatgpt-convert prompt

Convert prompts between Claude and ChatGPT formats.

**Claude to ChatGPT Conversions**:

| Claude Pattern | ChatGPT Equivalent |
|---------------|-------------------|
| `<thinking>` tags | "Let's think step by step:" prefix |
| `<artifact>` blocks | Markdown code fences |
| XML structure | JSON/Markdown structure |
| Human/Assistant format | User/Assistant roles |
| Claude-specific instructions | GPT-optimized phrasing |

**Usage**:
```bash
# Convert Claude prompt to ChatGPT
/chatgpt-convert prompt --target chatgpt "
<thinking>
Let me analyze this problem step by step.
</thinking>

Please review this Elixir code:
<artifact type='code' language='elixir'>
defmodule MyModule do
  def foo, do: :bar
end
</artifact>
"

# Convert ChatGPT prompt to Claude
/chatgpt-convert prompt --target claude "
Let's think step by step about this code review.

\`\`\`elixir
defmodule MyModule do
  def foo, do: :bar
end
\`\`\`
"

# From file with optimization
/chatgpt-convert prompt --target chatgpt --optimize --file claude_prompt.md

# Preserve structure
/chatgpt-convert prompt --target chatgpt --preserve-structure --file prompt.xml
```

**Output**:
```
Converted Prompt (Claude -> ChatGPT):

I'll think through this step by step:

Please review this Elixir code:

```elixir
defmodule MyModule do
  def foo, do: :bar
end
```

---
Conversion Details:
  Source: Claude format (auto-detected)
  Target: ChatGPT format
  Changes:
    - Converted <thinking> to step-by-step prefix
    - Converted <artifact> to markdown code fence
    - Preserved code content
  Optimization applied: Yes
```

### /chatgpt-convert tools

Convert tool/function schemas between formats.

**Schema Differences**:

| Aspect | Claude (MCP) | ChatGPT (OpenAI) |
|--------|-------------|------------------|
| Container | `tools[]` | `functions[]` or `tools[]` |
| Type field | `inputSchema` | `parameters` |
| Description | In tool object | In function object |
| Required | In inputSchema | In parameters.required |

**Usage**:
```bash
# Convert MCP tools to OpenAI functions
/chatgpt-convert tools --source claude --target chatgpt --file mcp_tools.json

# Convert OpenAI functions to MCP tools
/chatgpt-convert tools --source chatgpt --target claude --file openai_functions.json

# Convert single tool inline
/chatgpt-convert tools --target chatgpt '{
  "name": "search_files",
  "description": "Search for files",
  "inputSchema": {
    "type": "object",
    "properties": {
      "pattern": {"type": "string"}
    },
    "required": ["pattern"]
  }
}'
```

**Output**:
```json
{
  "type": "function",
  "function": {
    "name": "search_files",
    "description": "Search for files",
    "parameters": {
      "type": "object",
      "properties": {
        "pattern": {
          "type": "string"
        }
      },
      "required": ["pattern"]
    }
  }
}

---
Conversion Details:
  Source: MCP tool schema
  Target: OpenAI function schema
  Changes:
    - Wrapped in "type": "function" container
    - Renamed "inputSchema" to "parameters"
    - Moved description into function object
```

### /chatgpt-convert response

Convert LLM responses between formats.

**Response Differences**:

| Aspect | Claude | ChatGPT |
|--------|--------|---------|
| Tool calls | `tool_use` content block | `tool_calls` array |
| Stop reason | `stop_reason` | `finish_reason` |
| Usage | `usage.input_tokens` | `usage.prompt_tokens` |
| Content | Single string or blocks | Single string |

**Usage**:
```bash
# Convert Claude response to ChatGPT format
/chatgpt-convert response --source claude --target chatgpt --file claude_response.json

# Convert ChatGPT response to Claude format
/chatgpt-convert response --source chatgpt --target claude --file gpt_response.json

# Verbose mode to see transformations
/chatgpt-convert response --target chatgpt --verbose --file response.json
```

**Output**:
```json
{
  "id": "chatcmpl-abc123",
  "object": "chat.completion",
  "choices": [{
    "index": 0,
    "message": {
      "role": "assistant",
      "content": "Here is the analysis..."
    },
    "finish_reason": "stop"
  }],
  "usage": {
    "prompt_tokens": 150,
    "completion_tokens": 245,
    "total_tokens": 395
  }
}

---
Conversion Details:
  Source: Claude response format
  Target: OpenAI response format
  Changes:
    - Mapped "stop_reason" to "finish_reason"
    - Mapped "input_tokens" to "prompt_tokens"
    - Mapped "output_tokens" to "completion_tokens"
    - Preserved message content
```

### /chatgpt-convert conversation

Convert entire conversation histories.

**Usage**:
```bash
# Convert Claude conversation to ChatGPT format
/chatgpt-convert conversation --source claude --target chatgpt --file claude_conv.json

# With context window optimization
/chatgpt-convert conversation --target chatgpt --optimize --file long_conv.json

# Output to file
/chatgpt-convert conversation --target chatgpt --file input.json --output output.json
```

**Conversation Format Mapping**:

```elixir
# Claude format
%{
  "messages" => [
    %{"role" => "human", "content" => "Hello"},
    %{"role" => "assistant", "content" => "Hi there!"}
  ]
}

# ChatGPT format
%{
  "messages" => [
    %{"role" => "user", "content" => "Hello"},
    %{"role" => "assistant", "content" => "Hi there!"}
  ]
}
```

**Output**:
```
Converted Conversation (Claude -> ChatGPT):

Messages: 15 total
  Converted roles: human -> user (7 messages)
  Preserved roles: assistant (7 messages), system (1 message)

Token Analysis:
  Original: ~4,500 tokens
  Optimized: ~3,200 tokens (29% reduction)

Output saved to: output.json
```

### /chatgpt-convert schema

Convert JSON schemas between formats.

**Usage**:
```bash
# Convert MCP tool schema to OpenAI function schema
/chatgpt-convert schema --target chatgpt --file mcp_schema.json

# Convert structured output schema
/chatgpt-convert schema --target chatgpt --file output_schema.json

# Inline schema conversion
/chatgpt-convert schema --target claude '{
  "type": "object",
  "properties": {
    "name": {"type": "string"},
    "age": {"type": "integer"}
  }
}'
```

---

## Conversion Rules

### Prompt Conversion Rules

**Claude -> ChatGPT**:
1. Replace `<thinking>` with "Let's think step by step:" prefix
2. Convert XML artifacts to markdown code fences
3. Replace `Human:` with `User:` role markers
4. Convert Claude-specific phrases to GPT equivalents
5. Optimize for GPT tokenization (fewer nested structures)

**ChatGPT -> Claude**:
1. Convert step-by-step markers to `<thinking>` blocks
2. Convert code fences to `<artifact>` blocks (if requested)
3. Replace `User:` with `Human:` role markers
4. Add Claude-specific formatting for better parsing

### Tool Schema Conversion Rules

**MCP -> OpenAI**:
```elixir
defmodule ToolSchemaConverter do
  def mcp_to_openai(mcp_tool) do
    %{
      type: "function",
      function: %{
        name: sanitize_function_name(mcp_tool["name"]),
        description: mcp_tool["description"],
        parameters: mcp_tool["inputSchema"]
      }
    }
  end

  defp sanitize_function_name(name) do
    name
    |> String.replace(~r/[^a-zA-Z0-9_]/, "_")
    |> String.slice(0, 64)
  end
end
```

**OpenAI -> MCP**:
```elixir
defmodule ToolSchemaConverter do
  def openai_to_mcp(openai_function) do
    func = openai_function["function"] || openai_function

    %{
      name: func["name"],
      description: func["description"],
      inputSchema: func["parameters"]
    }
  end
end
```

### Response Conversion Rules

**Field Mappings**:

| Claude Field | OpenAI Field |
|-------------|--------------|
| `stop_reason` | `finish_reason` |
| `end_turn` | `stop` |
| `max_tokens` | `length` |
| `tool_use` | `tool_calls` |
| `input_tokens` | `prompt_tokens` |
| `output_tokens` | `completion_tokens` |

---

## Optimization Options

### Token Optimization

When `--optimize` is enabled:

1. **Prompt Compression**: Remove redundant whitespace and formatting
2. **Structure Simplification**: Flatten nested XML/JSON where possible
3. **Token Efficiency**: Use GPT-native formatting (markdown over XML)
4. **Context Reduction**: Summarize long content sections

### Quality Preservation

When `--preserve-structure` is enabled:

1. **Maintain Hierarchy**: Keep nested structure intact
2. **Preserve Metadata**: Retain all metadata fields
3. **Exact Mapping**: Use 1:1 field mappings without optimization
4. **Lossless Conversion**: Ensure round-trip compatibility

---

## Batch Conversion

For bulk conversions:

```bash
# Convert all prompts in directory
for f in prompts/*.claude.md; do
  /chatgpt-convert prompt --target chatgpt --file "$f" --output "${f%.claude.md}.gpt.md"
done

# Convert all tool schemas
/chatgpt-convert tools --target chatgpt --file tools/*.json --output converted/
```

---

## Integration Examples

### With ChatGPT Bridge

```bash
# Convert and execute
/chatgpt-convert prompt --target chatgpt "Claude prompt" | /chatgpt-bridge chat
```

### With LLM Orchestrator

```bash
# Convert tools for cross-provider use
/chatgpt-convert tools --target chatgpt --file mcp_tools.json > gpt_tools.json
/llm chat --tools gpt_tools.json "Execute a task"
```

### With Claude Code

```bash
# Export Claude conversation for GPT
/chatgpt-convert conversation --target chatgpt --file session.json > gpt_session.json
```

---

## Error Handling

| Error | Message | Solution |
|-------|---------|----------|
| `parse_error` | "Failed to parse input" | Check input format |
| `unknown_format` | "Cannot detect source format" | Specify --source |
| `unsupported_feature` | "Feature not supported in target" | Check compatibility |
| `schema_invalid` | "Invalid schema structure" | Validate JSON schema |
| `conversion_failed` | "Conversion error" | Use --verbose for details |

---

## Related Commands

- `/chatgpt-bridge` - ChatGPT API operations
- `/llm` - Unified LLM operations
- `/chatgpt-pack` - Archive creation
- `/mcp` - MCP tool management

---

## Related Agents

- `chatgpt-prompt-engineer` - Prompt optimization
- `chatgpt-tool-executor` - Tool schema handling
- `llm-unified-orchestrator` - Cross-provider operations

---

## Documentation

- **Prompt Translator**: `apps/prismatic/lib/prismatic/llm/bridges/prompt_translator.ex`
- **Schema Converter**: `apps/prismatic/lib/prismatic/llm/bridges/schema_converter.ex`
- **Agent Specification**: `.aiad/agents/chatgpt-prompt-engineer.agent.md`

---

**Command Version**: 1.0.0
**Last Updated**: 2026-01-30

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
