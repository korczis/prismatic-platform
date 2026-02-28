# AIAD-ChatGPT Integration Design

**Version**: 1.0.0
**Date**: 2025-12-08
**Status**: Phase 0 Complete - Architecture Reconnaissance

## Executive Summary

Integration of ChatGPT as a first-class LLM provider in the Prismatic/AIAD platform. The existing architecture is exceptionally well-designed for multi-provider integration with minimal changes required.

## Current Architecture Analysis

### LLM Runtime Architecture

**Three-Layer Architecture**:
1. **Behavior/Protocol Layer**: `PrismaticCore.Behaviour.LLM` - Unified interface
2. **Client Implementation Layer**: Provider-specific implementations (`Claude`, `OpenRouter`, `Local`)
3. **Routing & Coordination Layer**: Intelligent provider selection with hysteresis

### Current Provider Matrix

| Provider | HTTP Client | Auth | Integration Status |
|----------|-------------|------|-------------------|
| Claude | Anthropix | ANTHROPIC_API_KEY | ✅ Full Production |
| OpenRouter | Finch | OPENROUTER_API_KEY | ✅ Full Production |
| Local (Mock) | None | None | ✅ Fallback |
| Ollama | Finch | None | ✅ Via ProviderProfiles |
| LMStudio | Finch | None | ✅ Via ProviderProfiles |
| **ChatGPT** | **TBD** | **OPENAI_API_KEY** | ❌ **MISSING** |

### Key Integration Points

1. **AIAD → LLM Runtime**: Via `Prismatic.LLM.Client.run/3` dispatch
2. **Provider Selection**: `Prismatic.LLM.RouterV2` with hysteresis and genetic optimization
3. **Configuration**: Environment variables + provider profiles
4. **Observability**: Circuit breaker, blackboard audit trail, telemetry

## Integration Strategy

### Phase 1: Core ChatGPT Provider Module

**Location**: `apps/prismatic/lib/prismatic/llm/clients/openai.ex`

**Implementation Requirements**:
- Implement `Prismatic.LLM.Client` behavior
- Use existing Finch HTTP client (following OpenRouter pattern)
- Map internal request format to OpenAI Chat Completions API
- Support streaming and non-streaming modes
- Proper error handling with fallback chain
- Configuration via `OPENAI_API_KEY` environment variable

**Request/Response Mapping**:
```elixir
# Internal Format → OpenAI API Format
%{
  model: "gpt-4o",
  messages: [%{role: "user", content: prompt}],
  temperature: 0.7,
  max_tokens: 1000,
  stream: false
}

# OpenAI Response → Internal Format
%{
  content: response_text,
  model: "gpt-4o",
  usage: %{
    prompt_tokens: usage.prompt_tokens,
    completion_tokens: usage.completion_tokens,
    total_tokens: usage.total_tokens
  },
  metadata: %{provider: :openai}
}
```

### Phase 2: Router Integration

**Add to Client Dispatch**:
```elixir
# In apps/prismatic/lib/prismatic/llm/client.ex
def run(:openai, model, prompt, opts), do: Prismatic.LLM.Clients.OpenAI.run(model, prompt, opts)
```

**Provider Profiles Configuration**:
```elixir
# Add OpenAI to default profiles
openai: %{type: :openai, priority: 4, config: %{}}
```

**RouterV2 Health Checks**:
- Add OpenAI provider health check (verify API key, test endpoint)
- Integration with circuit breaker pattern

### Phase 3: Configuration System

**Environment Variables**:
```bash
OPENAI_API_KEY=sk-...                    # Direct OpenAI access
OPENAI_BASE_URL=https://api.openai.com/v1 # Optional custom endpoint
OPENAI_DEFAULT_MODEL=gpt-4o              # Optional default model override
```

**Model Mappings**:
```elixir
@model_mappings %{
  "gpt-4o" => "gpt-4o",
  "gpt-4o-mini" => "gpt-4o-mini",
  "gpt-4-turbo" => "gpt-4-turbo",
  "gpt-3.5-turbo" => "gpt-3.5-turbo"
}
```

### Phase 4: AIAD Integration

**Provider-Agnostic Interface**: No AIAD code changes required - it uses the unified `Prismatic.LLM.Client` interface.

**Provider Selection**: ChatGPT becomes available through:
- Global default provider configuration
- Per-workflow provider overrides (if supported)
- RouterV2 intelligent selection

## Technical Implementation Plan

### 1. HTTP Client Architecture
**Use Finch** (existing pattern from OpenRouter):
- Connection pooling via `Prismatic.Finch` supervisor
- 60-second timeout for chat completions
- Standard JSON request/response handling with Jason

### 2. Error Handling Pattern
**Follow Existing Conventions**:
```elixir
case api_key_validation() do
  {:ok, api_key} ->
    case make_request(api_key, request) do
      {:ok, response} -> parse_response(response)
      {:error, reason} -> {:error, reason}
    end
  {:error, reason} -> fallback_to_next_provider(reason)
end
```

### 3. Streaming Implementation
**OpenAI SSE Stream**:
- Parse `data: {...}` lines
- Handle `data: [DONE]` termination
- Yield incremental content updates

### 4. Circuit Breaker Integration
**RouterV2 Pattern**:
- Track success/failure rates per provider
- 5 failures → circuit open (30-second reset)
- Automatic fallback to next available provider

## Security & Configuration

### API Key Management
- Environment variable only - no hardcoding
- Validation at startup and runtime
- Redaction in logs and telemetry

### Request/Response Logging
**Follow Existing Blackboard Pattern**:
```elixir
%{
  run_id: "openai_run_...",
  provider: :openai,
  model: "gpt-4o",
  messages_count: 3,
  duration_ms: 1250,
  success: true,
  usage: %{total_tokens: 150},
  cost_estimate: 0.002,
  timestamp: DateTime.utc_now()
}
```

## Testing Strategy

### Unit Tests
1. **Request/Response Mapping**: Internal format ↔ OpenAI API
2. **Error Handling**: HTTP errors, invalid JSON, timeout scenarios
3. **Authentication**: API key validation and error cases
4. **Streaming**: SSE parsing and content extraction

### Integration Tests
1. **Provider Selection**: RouterV2 can select OpenAI provider
2. **Fallback Chain**: Falls back correctly on OpenAI failures
3. **Health Checks**: Provider registry detects OpenAI availability
4. **AIAD Compatibility**: Existing AIAD flows work with OpenAI

### Mock Testing Pattern
**Follow Existing Convention**:
- Mock HTTP responses using project's testing utilities
- No real API calls in unit tests
- Environment variables from test config

## Documentation Requirements

### Configuration Guide
```markdown
## Using ChatGPT/OpenAI as LLM Provider

### Prerequisites
Set your OpenAI API key:
```bash
export OPENAI_API_KEY=sk-...
```

### Enable ChatGPT Provider
```bash
# Global default
export PRISMATIC_LLM_PROVIDER=openai

# Or per-profile configuration
# (add details based on actual provider profile system)
```

### Verify Integration
```bash
# Test ChatGPT provider health
iex> Prismatic.LLM.ProviderRegistry.health_check(:openai)
{:ok, %{status: :healthy, models: ["gpt-4o", "gpt-4o-mini"]}}

# Run simple completion
iex> Prismatic.LLM.Client.run(:openai, "gpt-4o", "Hello, world!", [])
{:ok, "Hello! How can I assist you today?", %{usage: %{total_tokens: 25}}}
```
```

## Implementation Phases

### ✅ Phase 0: Architecture Reconnaissance (COMPLETE)
- Identified LLM runtime architecture
- Mapped existing provider patterns
- Located integration points

### 🎯 Phase 1: Core Provider Module (NEXT)
- Implement `Prismatic.LLM.Clients.OpenAI`
- Basic HTTP client integration
- Request/response mapping

### Phase 2: Router Integration
- Add to client dispatch
- Provider profiles configuration
- Health checks integration

### Phase 3: Testing & Validation
- Unit tests for all functionality
- Integration tests with existing system
- Mock testing infrastructure

### Phase 4: Documentation & DX
- Configuration documentation
- Usage examples
- Developer onboarding

## Risk Assessment

**LOW RISK**: Minimal changes required due to excellent existing architecture

**Potential Issues**:
1. **OpenAI API Rate Limits**: Handled by existing circuit breaker
2. **Model Differences**: Different capabilities vs Claude - handled by model mapping
3. **Cost Implications**: Tracked via existing usage monitoring

**Mitigation**:
- Thorough testing with fallback scenarios
- Gradual rollout via provider profiles
- Cost monitoring integration

## Success Criteria

1. ✅ **ChatGPT available as provider**: `Prismatic.LLM.Client.run(:openai, ...)`
2. ✅ **AIAD compatibility**: Existing workflows work with ChatGPT
3. ✅ **Provider selection**: RouterV2 can intelligently select ChatGPT
4. ✅ **Observability**: Health checks, telemetry, audit trail
5. ✅ **Documentation**: Clear setup and usage instructions

---

**Next Action**: Begin Phase 1 implementation - Core ChatGPT Provider Module

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
