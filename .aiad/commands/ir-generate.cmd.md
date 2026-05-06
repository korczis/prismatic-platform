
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

**MANDATORY FIRST ACTION** (binding for `/ir-generate`):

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


# /ir-generate - Generate IR from Natural Language

**Command**: `/ir-generate`
**Agent**: `ir-generator`
**Domain**: Execution
**Version**: 1.0.0
**Created**: 2025-11-19

## Command Specification

```yaml
command-spec:
  name: "ir-generate"
  description: "Generate Information Retrieval (IR) workflows from natural language descriptions using LLM providers"
  agent: "ir-generator"
  domain: "execution"
  version: "1.0.0"

  # Command Parameters
  parameters:
    - name: "description"
      type: "string"
      required: true
      description: "Natural language description of the workflow to generate"
      example: "Create a data processing pipeline that reads CSV, validates data, and stores results"

    - name: "provider"
      type: "enum"
      required: false
      default: "claude"
      values: ["claude", "gpt4", "ollama"]
      description: "LLM provider to use for IR generation"

    - name: "optimization"
      type: "enum"
      required: false
      default: "aggressive"
      values: ["none", "basic", "aggressive"]
      description: "Optimization level for generated IR"

    - name: "output"
      type: "string"
      required: false
      description: "Output file path for generated IR (default: stdout)"

    - name: "validate"
      type: "boolean"
      required: false
      default: true
      description: "Validate generated IR before output"

  # Performance Characteristics
  performance:
    typical_duration: "2-5 seconds"
    max_duration: "30 seconds"
    memory_usage: "<100MB"
    success_rate: ">95%"

  # Quality Gates
  quality_gates:
    - "ir_syntax_validation"
    - "dag_acyclic_property"
    - "type_safety_check"
    - "performance_analysis"

  # Integration Points
  integrations:
    - "ir-validator"                  # Automatic validation
    - "ir-linter"                     # Code quality analysis
    - "pvm-compiler"                  # Optional compilation

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Usage Examples

### Basic IR Generation
```bash
/ir-generate "Create a user data enrichment workflow"
```

### Advanced IR Generation with Options
```bash
/ir-generate "Complex data processing pipeline" --provider gpt4 --optimization aggressive --output workflow.ir
```

### Interactive IR Generation
```bash
/ir-generate --interactive
# Prompts for: description, provider, optimization level, validation preferences
```

## Command Arguments

### Required Arguments
- **`<description>`**: Natural language workflow description

### Optional Flags
- **`--provider <name>`**: LLM provider (claude, gpt4, ollama)
- **`--optimization <level>`**: Optimization level (none, basic, aggressive)
- **`--output <path>`**: Output file path
- **`--no-validate`**: Skip validation
- **`--interactive`**: Interactive mode with prompts
- **`--explain`**: Include explanation of generated IR

## Execution Flow

1. **Input Processing**: Parse description and validate parameters
2. **LLM Generation**: Generate IR using specified provider
3. **Optimization**: Apply optimization passes based on level
4. **Validation**: Validate generated IR (unless disabled)
5. **Output**: Write IR to file or stdout

## Success Criteria

- ✅ **Generation Success**: Valid IR generated from description
- ✅ **Validation Pass**: Generated IR passes all quality gates
- ✅ **Performance**: Generation completes within time limits
- ✅ **Quality**: Generated IR meets optimization targets

## Error Handling

### Generation Failures
- **LLM Provider Error**: Automatic fallback to secondary provider
- **Timeout Error**: Extend timeout for complex workflows
- **Validation Error**: Retry generation with refined prompts

### User Guidance
- **Invalid Description**: Suggest improvements to description
- **Optimization Conflicts**: Recommend compatible settings
- **Output Errors**: Check file permissions and path validity

## Integration Examples

### Basic Usage
```elixir
# Command execution
IRGenerator.execute_command(%{
  description: "Create a data validation workflow",
  provider: :claude,
  optimization: :aggressive,
  validate: true
})
```

### Pipeline Integration
```bash
# Generate and immediately validate
/ir-generate "workflow description" | /ir-validate --strict

# Generate, validate, and compile
/ir-generate "workflow description" --output temp.ir && /pvm-compile temp.ir
```

---

**Command Status**: ✅ **PRODUCTION READY**
**Integration**: ✅ **AIAD COMPATIBLE**
**Performance**: 🚀 **STEROIDS ENABLED**

*Generate high-quality IR workflows from natural language with LLM providers and aggressive optimization.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
