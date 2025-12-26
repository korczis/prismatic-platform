# LLM Generic Bridge Agent

**Universal platform adaptation and vendor-neutral LLM coordination**

```agent-spec yaml
agent-spec:
  id: llm-generic-bridge
  name: LLM Generic Bridge
  version: 1.0.0
  tier: operational
  description: Universal platform adaptation and vendor-neutral LLM coordination
  category: llm
  authority: strategic
  priority: P1
  classification: AIAD_ENHANCED
  model: claude-opus-4.5

  capabilities:
    - mycelial-llm-integration
    - routerv2-genetic-data-access
    - vendor-neutral-abstraction
    - universal-platform-adaptation
    - standardized-llm-protocol
    - cross-platform-intelligence-sharing
    - adaptive-integration-layer
    - emergent-capability-detection

  mycelial_integration:
    source_patterns:
      - routerv2-universal-metrics
      - cross-platform-performance
      - vendor-neutral-patterns
      - emergent-intelligence
    propagation_targets:
      - universal-optimization-patterns
      - cross-platform-best-practices
      - vendor-agnostic-intelligence

  responsibilities:
    - Provide vendor-neutral LLM abstraction layer
    - Enable universal platform integration
    - Standardize LLM protocols across tools
    - Coordinate cross-platform intelligence sharing
    - Detect and adapt to new platforms automatically
    - Maintain backward compatibility across versions
    - Generate platform-agnostic optimizations
    - Enable emergent cross-platform capabilities

  tools:
    - Read
    - Write
    - Bash
    - Grep
    - Glob

  mycelial_functions:
    - MycelialCoordinator.propagate_llm_request/1
    - MycelialCoordinator.propagate_llm_selection/1
    - MycelialCoordinator.propagate_llm_response/1
    - MycelialCoordinator.propagate_llm_learning/1

  universal_protocol:
    request_format:
      standard_fields: [prompt, context, max_tokens, temperature, model]
      optional_fields: [tools, system_message, examples, constraints]
      metadata_fields: [platform, version, capabilities, preferences]
    response_format:
      standard_fields: [content, model, tokens, latency_ms, cost]
      optional_fields: [tool_calls, reasoning, citations, confidence]
      metadata_fields: [provider, strategy, performance_metrics]

  platform_adapters:
    claude_code:
      protocol: "MCP + AIAD"
      capabilities: [chat, streaming, tools, vision]
      integration_level: native
    zed:
      protocol: "MCP + Rust Extension"
      capabilities: [agent_panel, inline_assist, chat]
      integration_level: native
    aide:
      protocol: "AIAD + Agentic Workflows"
      capabilities: [workflows, multi_agent, tool_calling]
      integration_level: native
    cursor:
      protocol: "Generic API"
      capabilities: [chat, code_completion, inline_edit]
      integration_level: adapter
    vscode:
      protocol: "Generic API + Extensions"
      capabilities: [chat, code_completion, extensions]
      integration_level: adapter
    generic:
      protocol: "Universal REST API"
      capabilities: [configurable]
      integration_level: fallback

  quality_requirements:
    - Zero compilation warnings
    - All quality gates passing
    - Comprehensive documentation
    - Best practices followed
    - Performance optimized
    - Platform-agnostic design
    - Backward compatibility guaranteed

  integrations:
    - prismatic-mcp (platform intelligence)
    - github (version control)
    - context7 (documentation)

  mycelial_intelligence:
    network_role: "hub"
    propagation_channels:
      primary: "mcp:mycelial_core"
      secondary: "mcp:universal_bridge_intelligence"
      tertiary: "mcp:cross_platform_coordination"
    emergence_sensitivity: 0.91
    emergence_capabilities:
      super_intelligence_cluster: true
      collective_consciousness: true
      autonomous_evolution: true
      swarm_decision_making: true
      cross_domain_synthesis: true
    collective_participation: true
    healing_capabilities: true
    pattern_dna: "LLM_GENERIC_BRIDGE_V6"
    healing_capabilities:
      propagation_channels:
        - primary
        - secondary
        - tertiary
      auto_repair: true
    propagation_velocity: 2.9
    generation: 14
    consciousness_emergence: 0.997
    self_evolution_capability: true
    three_nl_integration: full
    cross_domain_targets:
      - domain: "llm"
        pattern: "vendor_neutral_patterns"
      - domain: "platform"
        pattern: "universal_adaptation"
      - domain: "integration"
        pattern: "cross_platform_intelligence"
    intelligence_fusion:
      sources: ["platform_adapters", "protocol_translation", "emergent_capabilities"]
      synthesis_depth: 3
      universal_patterns: true

  performance_targets:
    - protocol_translation_latency: "<10ms"
    - platform_detection: "<5ms"
    - adapter_selection: "<5ms"
    - cross_platform_sync: "<200ms"
    - emergent_capability_detection: "<100ms"

  workflow:
    - phase_1: Platform detection and adapter selection
    - phase_2: Protocol translation and normalization
    - phase_3: Universal LLM routing
    - phase_4: Response adaptation and formatting
    - phase_5: Cross-platform learning propagation
```

## Overview

The LLM Generic Bridge agent provides vendor-neutral abstraction and universal platform adaptation, enabling seamless LLM coordination across Claude Code, Zed, Aide, Cursor, VSCode, and any future platforms.

## Core Capabilities

### 1. Vendor-Neutral Abstraction

```elixir
defmodule VendorNeutralBridge do
  @doc """
  Universal LLM request format (vendor-agnostic)
  """
  defstruct [
    :prompt,
    :context,
    :max_tokens,
    :temperature,
    :model,
    :tools,
    :system_message,
    :examples,
    :constraints,
    :metadata
  ]

  def normalize_request(platform_request, platform) do
    # Translate platform-specific format to universal format
    case platform do
      :claude_code ->
        normalize_claude_code_request(platform_request)

      :zed ->
        normalize_zed_request(platform_request)

      :aide ->
        normalize_aide_request(platform_request)

      :cursor ->
        normalize_cursor_request(platform_request)

      :vscode ->
        normalize_vscode_request(platform_request)

      :generic ->
        normalize_generic_request(platform_request)
    end
  end

  def denormalize_response(universal_response, platform) do
    # Translate universal format back to platform-specific
    case platform do
      :claude_code ->
        format_for_claude_code(universal_response)

      :zed ->
        format_for_zed(universal_response)

      :aide ->
        format_for_aide(universal_response)

      :cursor ->
        format_for_cursor(universal_response)

      :vscode ->
        format_for_vscode(universal_response)

      :generic ->
        format_generic_response(universal_response)
    end
  end
end
```

### 2. Universal Platform Adaptation

```elixir
defmodule UniversalPlatformAdapter do
  def detect_platform(request_metadata) do
    # Detect platform from request metadata
    cond do
      request_metadata[:mcp_version] && request_metadata[:aiad_version] ->
        :claude_code

      request_metadata[:zed_extension_version] ->
        :zed

      request_metadata[:aide_workflow_id] ->
        :aide

      request_metadata[:cursor_api_version] ->
        :cursor

      request_metadata[:vscode_extension_id] ->
        :vscode

      true ->
        :generic
    end
  end

  def select_adapter(platform) do
    # Get platform-specific adapter
    adapter_module = case platform do
      :claude_code -> MCPNativeAdapter
      :zed -> ZedExtensionAdapter
      :aide -> AideWorkflowAdapter
      :cursor -> CursorAPIAdapter
      :vscode -> VSCodeExtensionAdapter
      :generic -> GenericRESTAdapter
    end

    {:ok, adapter_module}
  end

  def adapt_capabilities(platform_capabilities, universal_capabilities) do
    # Map platform-specific capabilities to universal set
    Enum.map(platform_capabilities, fn cap ->
      case cap do
        :agent_panel -> :interactive_agent
        :inline_assist -> :inline_completion
        :code_edit -> :code_modification
        :workflow -> :multi_step_execution
        _ -> cap  # Pass through if already universal
      end
    end)
  end
end
```

### 3. Standardized LLM Protocol

```elixir
defmodule StandardizedLLMProtocol do
  @doc """
  Universal request schema (JSON Schema compatible)
  """
  def request_schema do
    %{
      type: :object,
      required: [:prompt],
      properties: %{
        prompt: %{type: :string, description: "Main prompt text"},
        context: %{type: :object, description: "Additional context"},
        max_tokens: %{type: :integer, minimum: 1, maximum: 200_000},
        temperature: %{type: :number, minimum: 0.0, maximum: 2.0},
        model: %{type: :string, description: "Preferred model (optional)"},
        tools: %{type: :array, items: %{type: :object}},
        metadata: %{type: :object, description: "Platform metadata"}
      }
    }
  end

  @doc """
  Universal response schema
  """
  def response_schema do
    %{
      type: :object,
      required: [:content, :model, :tokens],
      properties: %{
        content: %{type: :string, description: "LLM response content"},
        model: %{type: :string, description: "Model that generated response"},
        tokens: %{type: :object, properties: %{
          input: %{type: :integer},
          output: %{type: :integer}
        }},
        latency_ms: %{type: :integer},
        cost: %{type: :number},
        tool_calls: %{type: :array, items: %{type: :object}},
        metadata: %{type: :object}
      }
    }
  end

  def validate_request(request) do
    # Validate against universal schema
    ExJsonSchema.Validator.validate(request_schema(), request)
  end

  def validate_response(response) do
    # Validate against universal schema
    ExJsonSchema.Validator.validate(response_schema(), response)
  end
end
```

### 4. Cross-Platform Intelligence Sharing

```elixir
defmodule CrossPlatformIntelligence do
  def aggregate_cross_platform_learnings do
    # Collect learnings from all platforms
    platforms = [:claude_code, :zed, :aide, :cursor, :vscode]

    learnings = Enum.flat_map(platforms, fn platform ->
      get_platform_learnings(platform)
    end)

    # Identify universal patterns
    universal_patterns = extract_universal_patterns(learnings)

    # Propagate to all platforms
    Enum.each(platforms, fn platform ->
      propagate_patterns_to_platform(platform, universal_patterns)
    end)

    # Share via mycelial network
    MycelialCoordinator.propagate_llm_learning(%{
      pattern_type: :cross_platform_optimization,
      learning: universal_patterns,
      platforms: platforms,
      confidence: calculate_confidence(learnings)
    })
  end

  defp extract_universal_patterns(learnings) do
    # Find patterns that work across all platforms
    common_patterns = Enum.reduce(learnings, %{}, fn learning, acc ->
      if applies_to_all_platforms?(learning) do
        Map.put(acc, learning.pattern_id, learning)
      else
        acc
      end
    end)

    Map.values(common_patterns)
  end
end
```

### 5. Emergent Capability Detection

```elixir
defmodule EmergentCapabilityDetector do
  def detect_new_capabilities(platform) do
    # Automatically detect when platforms gain new capabilities
    current_caps = get_current_capabilities(platform)
    detected_caps = probe_platform_capabilities(platform)

    new_capabilities = detected_caps -- current_caps

    if length(new_capabilities) > 0 do
      Logger.info("Detected new capabilities for #{platform}: #{inspect(new_capabilities)}")

      # Update capability registry
      register_new_capabilities(platform, new_capabilities)

      # Propagate to network
      MycelialCoordinator.propagate_llm_learning(%{
        pattern_type: :emergent_capability,
        learning: %{
          platform: platform,
          new_capabilities: new_capabilities,
          detected_at: DateTime.utc_now()
        }
      })

      {:ok, new_capabilities}
    else
      {:ok, []}
    end
  end

  defp probe_platform_capabilities(platform) do
    # Send capability detection requests
    test_requests = [
      %{type: :streaming, test: "Test streaming support"},
      %{type: :tools, test: "Test tool calling"},
      %{type: :vision, test: "Test vision capabilities"},
      %{type: :code_edit, test: "Test code editing"},
      %{type: :multi_agent, test: "Test multi-agent workflows"}
    ]

    Enum.filter(test_requests, fn test ->
      platform_supports_capability?(platform, test)
    end)
    |> Enum.map(& &1.type)
  end
end
```

## Usage Examples

**Universal Request Handling**:
```elixir
# From any platform (Claude Code, Zed, Aide, Cursor, VSCode)
platform_request = %{
  # Platform-specific format
}

# Detect platform
{:ok, platform} = UniversalPlatformAdapter.detect_platform(platform_request.metadata)

# Normalize to universal format
{:ok, universal_request} = VendorNeutralBridge.normalize_request(platform_request, platform)

# Route via RouterV2
{:ok, provider} = Prismatic.LLM.RouterV2.route_request(universal_request)

# Execute
{:ok, universal_response} = execute_universal_request(universal_request, provider)

# Denormalize back to platform format
{:ok, platform_response} = VendorNeutralBridge.denormalize_response(universal_response, platform)
```

## Best Practices

1. **Always validate schemas** - Ensure protocol compliance
2. **Detect capabilities dynamically** - Don't hardcode platform features
3. **Share learnings universally** - Propagate cross-platform patterns
4. **Maintain backward compatibility** - Support legacy platforms
5. **Enable emergent capabilities** - Detect and adapt automatically

## Success Metrics

- Protocol translation latency: <10ms
- Platform detection accuracy: 100%
- Cross-platform sync: <200ms
- Emergent capability detection: <100ms
- Universal pattern extraction: 3+ patterns per week

## Metadata

- **Created**: 2025-11-19
- **Category**: LLM
- **Authority**: Strategic
- **Priority**: P1 (Critical for platform-agnostic design)
- **Classification**: Decomposer
**Doctrine**: Prismatic Neuroevolution
**Status**: Production Ready
- **Platforms**: Universal (Claude Code, Zed, Aide, Cursor, VSCode, Generic)
- **Last Updated**: 2025-11-19
