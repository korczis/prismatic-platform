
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

**MANDATORY FIRST ACTION** (binding for `/ollama`):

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


# /ollama - Local Model Management Command

**Classification**: Local AI Infrastructure Management
**Authority Level**: Tactical Autonomy
**Domain**: Local Model Operations
**Version**: 1.0.0

---

## Command Specification

```yaml
command-spec:
  name: "ollama"
  version: "1.0.0"
  category: "infrastructure"
  subcategory: "local-models"
  description: "Comprehensive local model management and Claude Code integration"
  authority_level: "tactical"

  subcommands:
    - name: "status"
      description: "Show Ollama service and model status"
      authority: "read-only"

    - name: "models"
      description: "List available models with performance metrics"
      authority: "read-only"

    - name: "install"
      description: "Install and configure recommended models"
      authority: "tactical"

    - name: "config"
      description: "Configure Claude Code environment for local models"
      authority: "tactical"

    - name: "test"
      description: "Test local model performance and compatibility"
      authority: "read-only"

    - name: "optimize"
      description: "Optimize model performance and resource usage"
      authority: "tactical"

    - name: "fallback"
      description: "Configure cloud fallback strategies"
      authority: "tactical"

  integrations:
    - "claude-code"
    - "ollama-service"
    - "aiad-workflows"
    - "quality-gates"

  outputs:
    - "Service status reports"
    - "Model performance metrics"
    - "Configuration files"
    - "Integration validation"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

---

## Usage Patterns

### Core Operations

#### Service Management
```bash
/ollama status                    # Complete service overview
/ollama status --detailed         # Detailed metrics and diagnostics
/ollama status --json             # Machine-readable output
```

#### Model Operations
```bash
/ollama models                    # List all models with status
/ollama models --recommended      # Show recommended models for coding
/ollama models --performance      # Performance metrics per model
/ollama install                   # Install recommended model set
/ollama install qwen3-coder       # Install specific model
/ollama install --all             # Install all recommended models
```

#### Integration Setup
```bash
/ollama config                    # Configure Claude Code integration
/ollama config --env-file         # Generate environment file
/ollama config --validate         # Validate current configuration
```

#### Testing and Optimization
```bash
/ollama test                      # Run comprehensive test suite
/ollama test --model qwen3-coder  # Test specific model
/ollama test --performance        # Performance benchmarking
/ollama optimize                  # Auto-optimize performance
/ollama optimize --memory         # Memory usage optimization
```

### Advanced Operations

#### Fallback Configuration
```bash
/ollama fallback setup            # Configure cloud fallback
/ollama fallback test             # Test fallback mechanisms
/ollama fallback status           # Check fallback readiness
```

#### Integration Validation
```bash
/ollama validate claude-code      # Validate Claude Code integration
/ollama validate anthropic-api    # Test Anthropic API compatibility
/ollama validate aiad             # AIAD workflow integration check
```

---

## Implementation Workflows

### Installation Workflow

```mermaid
graph TD
    A[/ollama install] --> B{Ollama Service Running?}
    B -->|No| C[Start Ollama Service]
    B -->|Yes| D[Check Available Models]
    C --> D
    D --> E[Download Recommended Models]
    E --> F[Configure Claude Code]
    F --> G[Validate Integration]
    G --> H[Performance Testing]
    H --> I[Ready for Use]
```

### Performance Optimization Workflow

```mermaid
graph TD
    A[/ollama optimize] --> B[Monitor Current Performance]
    B --> C{Performance Issues?}
    C -->|No| D[Report Optimal Status]
    C -->|Yes| E[Identify Bottlenecks]
    E --> F[Apply Optimizations]
    F --> G[Validate Improvements]
    G --> H{Acceptable Performance?}
    H -->|No| I[Escalate to Cloud Fallback]
    H -->|Yes| J[Update Configuration]
    I --> K[Configure Automatic Fallback]
    J --> L[Performance Report]
```

---

## Command Implementations

### Status Command
```bash
#!/bin/bash
# /ollama status implementation

echo "🦙 Ollama Local Model Status"
echo "================================"

# Service status
echo "Service Status:"
if pgrep -f "ollama serve" > /dev/null; then
    echo "  ✅ Ollama service running"
    echo "  📡 API: http://localhost:11434"
    curl -s http://localhost:11434/api/version | jq -r '"  📦 Version: " + .version'
else
    echo "  ❌ Ollama service not running"
fi

# Model status
echo -e "\nModel Status:"
ollama list | while read line; do
    if [[ $line == NAME* ]]; then
        echo "  Available Models:"
    elif [[ -n "$line" ]]; then
        model_name=$(echo $line | awk '{print $1}')
        model_size=$(echo $line | awk '{print $3}')
        echo "    📦 $model_name ($model_size)"
    fi
done

# Resource usage
echo -e "\nResource Usage:"
echo "  💾 Memory: $(ps -o rss= -p $(pgrep ollama) | awk '{print $1/1024 " MB"}')"
echo "  🖥️  CPU: $(ps -o %cpu= -p $(pgrep ollama))%"

# Integration status
echo -e "\nIntegration Status:"
if [[ -n "$ANTHROPIC_BASE_URL" ]] && [[ "$ANTHROPIC_BASE_URL" == *"11434"* ]]; then
    echo "  ✅ Claude Code configured for local models"
else
    echo "  ⚠️  Claude Code not configured for local models"
fi
```

### Configuration Command
```bash
#!/bin/bash
# /ollama config implementation

echo "🔧 Configuring Claude Code for Local Models"
echo "============================================"

# Environment configuration
cat > .env.local.ollama << EOF
# Ollama Local Model Configuration
ANTHROPIC_AUTH_TOKEN=ollama
ANTHROPIC_BASE_URL=http://localhost:11434

# Cloud fallback configuration
ANTHROPIC_FALLBACK_URL=https://api.anthropic.com
ANTHROPIC_FALLBACK_TOKEN=\${ANTHROPIC_API_KEY}

# Model preferences
OLLAMA_PRIMARY_MODEL=qwen3-coder
OLLAMA_FALLBACK_MODEL=gpt-oss:20b
OLLAMA_CONTEXT_LENGTH=64000
EOF

echo "✅ Environment configuration created: .env.local.ollama"
echo "📝 To use: source .env.local.ollama"

# Shell profile integration
if [[ -f ~/.zshrc ]]; then
    if ! grep -q "ollama" ~/.zshrc; then
        echo -e "\n# Ollama Local Models" >> ~/.zshrc
        echo "alias claude-local='ANTHROPIC_BASE_URL=http://localhost:11434 ANTHROPIC_AUTH_TOKEN=ollama claude'" >> ~/.zshrc
        echo "✅ Added claude-local alias to ~/.zshrc"
    fi
fi

echo "🔄 Run 'source ~/.zshrc' to activate changes"
```

---

## Integration Points

### AIAD Workflow Integration

```yaml
# .aiad/workflows/ollama-integration.workflow.yaml
workflow:
  name: "ollama-local-model-workflow"
  description: "Local model development workflow"

  steps:
    - name: "model-readiness"
      agent: "ollama-coordinator"
      action: "status-check"

    - name: "task-routing"
      agent: "strategic-command"
      action: "route-to-optimal-model"

    - name: "execution"
      agent: "auto-selected"
      model: "local-or-fallback"

    - name: "quality-validation"
      agent: "quality-enforce"
      action: "validate-output"

  fallback_strategy:
    - condition: "local-model-unavailable"
      action: "route-to-cloud"
    - condition: "performance-degraded"
      action: "optimize-or-fallback"
```

### Quality Gate Integration

```elixir
# Integration with platform quality gates
defmodule PrismaticPlatform.OllamaIntegration do
  def model_selection_strategy(task_complexity, context_size, urgency) do
    cond do
      urgency == :high and local_model_available?() ->
        {:local, "qwen3-coder"}

      context_size > 32000 and local_model_available?("gpt-oss:20b") ->
        {:local, "gpt-oss:20b"}

      task_complexity == :high ->
        {:cloud, "claude-opus-4.5"}

      true ->
        {:local, "qwen3-coder"}
    end
  end

  defp local_model_available?(model \\ nil) do
    # Check ollama service and model availability
  end
end
```

---

## Performance Metrics

### Key Performance Indicators

| Metric | Target | Measurement |
|--------|--------|-------------|
| Response Time | <3s for code generation | Real-time monitoring |
| Memory Usage | <8GB during operation | System monitoring |
| Model Accuracy | >85% for coding tasks | Quality validation |
| Availability | >99% uptime | Service monitoring |
| Cost Reduction | >60% vs cloud-only | Usage analytics |

### Monitoring Integration

```elixir
# Platform telemetry integration
defmodule OllamaTelemetry do
  def setup() do
    :telemetry.attach_many(
      "ollama-metrics",
      [
        [:ollama, :request, :start],
        [:ollama, :request, :stop],
        [:ollama, :model, :load],
        [:ollama, :performance, :measure]
      ],
      &handle_event/4,
      %{}
    )
  end
end
```

---

## Authority and Escalation

| Operation | Authority Level | Auto-Execute | Escalation Trigger |
|-----------|----------------|--------------|-------------------|
| Status checks | Autonomous | Yes | Service failures |
| Model downloads | Tactical | With approval | Disk space limits |
| Performance tuning | Tactical | Yes | Quality degradation |
| Service restarts | Tactical | Yes | Repeated failures |
| Architecture changes | Strategic | No | Always escalate |

---

**Classification**: Production Ready
**Integration Status**: AIAD 1.0.0 Compliant
**Authority Level**: Tactical Autonomy
**Last Updated**: 2026-01-19

*Local intelligence. Global capability. Infinite possibilities.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
