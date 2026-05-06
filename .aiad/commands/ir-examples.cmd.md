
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

**MANDATORY FIRST ACTION** (binding for `/ir-examples`):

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


# /ir-examples - Interactive Examples and Templates

**Command**: `/ir-examples`
**Agent**: `ir-generator`
**Domain**: Documentation & Learning
**Version**: 1.0.0

## Command Specification

```yaml
command-spec:
  name: "ir-examples"
  description: "Interactive examples, templates, and learning resources for IR workflow development"
  agent: "ir-generator"
  domain: "documentation"
  version: "1.0.0"

  parameters:
    - name: "category"
      type: "enum"
      required: false
      default: "all"
      values: ["all", "data", "api", "ml", "etl", "validation"]
      description: "Example category filter"

    - name: "generate"
      type: "string"
      required: false
      description: "Generate example based on template name"

    - name: "interactive"
      type: "boolean"
      required: false
      default: false
      description: "Interactive example browser"

    - name: "output"
      type: "string"
      required: false
      description: "Output path for generated example"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Usage Examples

```bash
# Browse all examples
/ir-examples

# Filter data processing examples
/ir-examples --category data

# Generate specific example
/ir-examples --generate "user_data_pipeline" --output example.ir

# Interactive example browser
/ir-examples --interactive
```

## Example Categories

### Data Processing Examples
- **CSV Processing**: Read, validate, transform CSV data
- **Database Operations**: CRUD operations with validation
- **Data Validation**: Complex validation rules and error handling
- **ETL Pipelines**: Extract, transform, load workflows

### API Integration Examples
- **REST API Calls**: HTTP requests with error handling
- **GraphQL Queries**: Complex GraphQL operations
- **Webhook Processing**: Incoming webhook validation and processing
- **API Rate Limiting**: Rate-limited API interaction patterns

### Machine Learning Examples
- **Feature Engineering**: Data preparation for ML
- **Model Inference**: Running ML model predictions
- **Batch Processing**: Large-scale data processing
- **Real-time Scoring**: Low-latency prediction workflows

---

**Command Status**: ✅ **PRODUCTION READY**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
