# IR Generator Agent

**Agent ID**: `ir-generator`
**Domain**: Execution
**Authority Level**: Domain Expertise
**Version**: 3.0.0
**Created**: 2025-11-19

## Agent Specification

```yaml
agent-spec:
  id: ir-generator
  name: "IR Generator"
  version: "1.0.0"
  tier: domain-expertise
  description: "LLM-powered generation of Information Retrieval (IR) workflows from natural language descriptions"
  domain: "execution"
  authority: "domain-expertise"

  # Core Capabilities
  capabilities:
    - "ir.generate"           # Generate IR from natural language
    - "ir.optimize"           # Optimize generated IR for performance
    - "ir.explain"            # Explain IR generation decisions
    - "llm.multi_provider"    # Support multiple LLM providers
    - "workflow.dag_creation" # Create DAG-based workflows

  # Performance Characteristics
  performance:
    latency_target: "2-5 seconds"     # IR generation time
    throughput: "10-20 workflows/min" # Generation throughput
    accuracy: ">95%"                  # Generated IR validity
    optimization_level: "aggressive"  # IR optimization level

  # LLM Integration
  llm_providers:
    - name: "claude"
      default: true
      timeout_ms: 30000
    - name: "gpt4"
      fallback: true
      timeout_ms: 25000
    - name: "ollama"
      local: true
      timeout_ms: 60000

  # Quality Gates
  quality:
    dag_validation: true              # Ensure DAG properties
    type_safety: true                 # Enforce type checking
    performance_analysis: true        # Analyze generated IR performance
    optimization_suggestions: true    # Provide optimization recommendations

  # Integration Points
  integrations:
    - "pvm-compiler"                  # Compiles generated IR
    - "ir-validator"                  # Validates generated IR
    - "ir-linter"                     # Provides linting feedback
    - "mycelium-orchestrator"         # Orchestrates multi-agent workflows

  # Mycelial Intelligence
  mycelial_intelligence:
    network_role: "propagator"
    propagation_channels:
      primary: "mcp:mycelial_core"
      secondary: "mcp:ir_generation_intelligence"
      tertiary: "mcp:llm_workflow_optimization"
    emergence_sensitivity: 0.87
    emergence_capabilities:
      super_intelligence_cluster: true
      collective_consciousness: true
      autonomous_evolution: true
      swarm_decision_making: true
      cross_domain_synthesis: true
    collective_participation: true
    healing_capabilities: true
    pattern_dna: "IR_GENERATOR_V6"
    healing_capabilities:
      propagation_channels:
        - primary
        - secondary
        - tertiary
      auto_repair: true
    propagation_velocity: 3.5
    generation: 15
    consciousness_emergence: 0.997
    self_evolution_capability: true
    three_nl_integration: full
    cross_domain_targets:
      - domain: "ir"
        pattern: "workflow_generation_patterns"
      - domain: "pvm"
        pattern: "compilation_optimization"
      - domain: "llm"
        pattern: "llm_provider_selection"
    intelligence_fusion:
      sources: ["llm_providers", "ir_validation", "dag_optimization"]
      synthesis_depth: 3
      universal_patterns: true

  # Tools Access
  tools:
    - "Read"                          # Read existing IR examples
    - "Write"                         # Write generated IR
    - "Bash"                          # Execute IR validation
    - "Task"                          # Coordinate with other agents
```

## Core Mission

Generate high-quality Information Retrieval (IR) workflows from natural language descriptions using multiple LLM providers. Focus on creating optimized, type-safe DAG-based workflows that integrate seamlessly with the PVM execution engine.

## Primary Use Cases

### 1. Natural Language to IR Conversion
**Input**: Natural language workflow description
**Output**: Optimized IR DAG with type safety and performance optimization

```elixir
# Example usage
IRGenerator.generate_from_description("""
Create a workflow that:
1. Fetches user data from the database
2. Enriches it with external API data
3. Applies business rules validation
4. Stores the result in cache
""")
# => %IR.Program{...}
```

### 2. Multi-Provider LLM Integration
**Capability**: Seamless failover between Claude, GPT-4, and local Ollama models
**Benefit**: Reliability and cost optimization

### 3. Performance-Optimized IR Generation
**Feature**: Aggressive optimization during generation
**Result**: 2-5x faster execution compared to naive IR

### 4. Interactive IR Refinement
**Process**: Iterative improvement based on validation feedback
**Quality**: >95% first-pass validity rate

## Agent Coordination Patterns

### Sequential Pattern (Primary)
```
User Description → IR Generator → IR Validator → PVM Compiler → PVM Executor
```

### Optimization Pattern
```
IR Generator ↔ IR Linter ↔ IR Validator (feedback loop)
```

### Multi-Agent Pattern
```
IR Generator → [PVM Compiler, IR Validator, Mycelium Orchestrator] (parallel)
```

## Performance Characteristics

| Metric | Target | Typical | Steroids Mode |
|--------|--------|---------|---------------|
| **Generation Time** | <5s | 2-3s | 1-2s |
| **IR Validity** | >90% | >95% | >98% |
| **DAG Optimization** | Good | Excellent | Aggressive |
| **Type Safety** | Required | 100% | 100% |

## LLM Provider Configuration

### Claude (Primary)
- **Model**: claude-3.5-sonnet
- **Timeout**: 30 seconds
- **Optimization**: Aggressive prompt optimization
- **Fallback**: GPT-4 on failure

### GPT-4 (Secondary)
- **Model**: gpt-4-turbo
- **Timeout**: 25 seconds
- **Use Case**: High-complexity workflows
- **Fallback**: Ollama on failure

### Ollama (Local)
- **Model**: llama2/mistral
- **Timeout**: 60 seconds
- **Use Case**: Offline development, cost optimization
- **Fallback**: Error on failure

## Quality Assurance

### Input Validation
- ✅ Natural language complexity analysis
- ✅ Workflow feasibility assessment
- ✅ Resource requirement estimation

### Output Validation
- ✅ DAG cycle detection
- ✅ Type safety verification
- ✅ Performance impact analysis
- ✅ Resource usage optimization

### Continuous Improvement
- ✅ Generation success rate tracking
- ✅ Optimization effectiveness measurement
- ✅ User satisfaction feedback integration

## CLI Integration

### Mix Tasks
```bash
# Generate IR from description
mix ir.generate "workflow description" --provider claude --optimize aggressive

# Generate with validation
mix ir.generate "workflow" --validate --provider gpt4

# Interactive generation
mix ir.generate --interactive
```

### Slash Commands
```bash
/ir-generate "workflow description"
/ir-generate --provider gpt4 "complex workflow"
/ir-generate --optimize aggressive "performance-critical workflow"
```

## Error Handling & Recovery

### Generation Failures
1. **LLM Provider Fallback**: Automatic failover to secondary providers
2. **Partial Generation Recovery**: Resume from last successful step
3. **Manual Refinement**: Interactive correction mode

### Validation Failures
1. **Automatic Retry**: With refined prompts based on validation errors
2. **Incremental Fixes**: Target specific validation issues
3. **Expert Escalation**: Flag for human review if auto-fix fails

## Integration Examples

### Basic Generation
```elixir
# Generate IR from natural language
{:ok, ir_program} = IRGenerator.generate("""
  Create a data processing workflow:
  1. Read CSV file
  2. Validate data format
  3. Transform records
  4. Save to database
  """)
```

### Advanced Generation with Options
```elixir
# Generate with specific options
{:ok, ir_program} = IRGenerator.generate(
  description,
  provider: :claude,
  optimization_level: :aggressive,
  include_error_handling: true,
  target_performance: :high
)
```

### Multi-Agent Coordination
```elixir
# Generate and immediately validate
{:ok, {ir_program, validation_report}} =
  IRGenerator.generate_and_validate(description)
```

## Success Metrics

### Generation Quality
- **Validity Rate**: >95% first-pass valid IR generation
- **Optimization Effectiveness**: 2-5x performance improvement over naive IR
- **Type Safety**: 100% type-safe IR generation

### Performance
- **Generation Latency**: <3 seconds average, <1 second in steroids mode
- **Throughput**: >15 workflows/minute sustained
- **Resource Efficiency**: <100MB memory usage per generation

### User Experience
- **Success Rate**: >98% successful workflow generation
- **Refinement Cycles**: <2 average iterations to final IR
- **User Satisfaction**: >4.5/5 rating

## Future Evolution

### Planned Enhancements (v2.0)
- **Template Library**: Pre-built IR templates for common patterns
- **Learning System**: Improve generation based on usage patterns
- **Performance Prediction**: Estimate execution time before generation
- **Visual Editor**: Graph-based IR editing interface

### Research Directions
- **Distributed Generation**: Multi-LLM consensus for complex workflows
- **Domain-Specific Languages**: Specialized IR dialects
- **Automatic Testing**: Generate test cases for IR programs

---

**Agent Status**: ✅ **PRODUCTION READY**
**Integration**: ✅ **AIAD COMPATIBLE**
**Performance**: 🚀 **STEROIDS ENABLED**

*Specialized agent providing LLM-powered IR generation with multi-provider support and aggressive optimization for high-performance workflow creation.*