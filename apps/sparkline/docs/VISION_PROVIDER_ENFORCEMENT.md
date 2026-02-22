# Vision Provider Enforcement Documentation

## Executive Summary

As of January 2026, the Sparkline platform enforces **Anthropic Claude Vision as the ONLY vision provider**. All OpenAI vision usage has been completely disabled with zero-tolerance enforcement mechanisms.

## Security Classification

**CRITICAL PLATFORM SECURITY**
- Data Sovereignty: ENFORCED
- API Compliance: ENFORCED
- Provider Lock: ANTHROPIC ONLY

## Enforcement Architecture

### 1. Provider Resolution Layer (`Sparkline.Vision.ProviderResolver`)

**Hardcoded Behavior:**
- `resolve_provider/1` - ALWAYS returns `:anthropic` or error
- Ignores ALL provider options/parameters
- No fallback mechanisms permitted
- No auto-selection allowed
- Mock mode completely disabled

**Key Functions:**
```elixir
# Always returns :anthropic or {:error, :anthropic_api_key_missing}
ProviderResolver.resolve_provider()

# Always returns true (strict mode enforced)
ProviderResolver.strict_mode?()

# Always returns false (no fallback)
ProviderResolver.fallback_enabled?()

# Returns [:anthropic] or []
ProviderResolver.available_providers()
```

### 2. Runtime Enforcement (`Sparkline.Vision.ProviderEnforcement`)

**Security Assertions:**
```elixir
# Runtime assertion - raises on non-Anthropic
ProviderEnforcement.assert_provider!(:anthropic)  # OK
ProviderEnforcement.assert_provider!(:openai)     # RAISES RuntimeError

# Provider sanitization
ProviderEnforcement.sanitize_provider(:anthropic)  # :anthropic
ProviderEnforcement.sanitize_provider(:openai)     # {:error, :invalid_provider}
```

**Violation Logging:**
- All security violations are logged with timestamps
- Audit trail maintained for compliance
- Structured logging with metadata

### 3. Perception Layer Enforcement

**Modified Functions:**
- `run_vision_llm/1` - Hardcoded to use Anthropic only
- `perform_vision_analysis/3` - Only `:anthropic` clause active
- `estimate_cost/2` - Only calculates Anthropic costs

**Removed/Blocked:**
- OpenAI provider calls blocked with security violation logging
- Mock provider completely disabled
- Fallback mechanisms removed

### 4. API Response Enforcement

**Controller Updates:**
- `meta.vision.provider` - Always returns `"anthropic"` when successful
- Telemetry always reports Anthropic as provider
- Vision metadata enforces Anthropic in all responses

## Implementation Details

### Files Modified

1. **Core Enforcement:**
   - `lib/sparkline/vision/provider_resolver.ex` - Provider resolution hardcoded
   - `lib/sparkline/vision/provider_enforcement.ex` - Runtime assertions (NEW)
   - `lib/sparkline/vision/perception.ex` - Provider usage enforced

2. **Provider Modules:**
   - `lib/sparkline/vision/providers/anthropic.ex` - Enhanced with enforcement
   - `lib/sparkline/vision/providers/openai.ex` - Blocked (kept for reference)

3. **API Layer:**
   - `lib/sparkline_web/controllers/sparkline_analyze_controller.ex` - Response enforcement
   - `lib/sparkline/vision/analyzer.ex` - Options sanitized

### Removed Features

- **Provider Selection:** No longer possible to select providers
- **Auto-Selection:** Removed automatic provider detection
- **Fallback Chains:** No fallback from Anthropic to other providers
- **Mock Mode:** Completely disabled in production
- **OpenAI Support:** All OpenAI vision calls blocked

## Configuration Requirements

### Required Environment Variables

```bash
# MANDATORY - Vision will not work without this
ANTHROPIC_API_KEY=sk-ant-api03-xxxxx

# OPTIONAL - Model selection (defaults shown)
ANTHROPIC_VISION_MODEL=claude-3-haiku-20240307
ANTHROPIC_MAX_TOKENS=1024
```

### Removed Configuration

These environment variables are NO LONGER USED:
```bash
# IGNORED - OpenAI completely disabled
OPENAI_API_KEY=xxx           # NOT USED
OPENAI_VISION_MODEL=xxx      # NOT USED

# IGNORED - Provider selection disabled
VISION_PROVIDER=xxx          # NOT USED
VISION_FALLBACK_ENABLED=xxx  # NOT USED
VISION_ALLOW_MOCK=xxx        # NOT USED
```

## Security Violations

### Violation Types

1. **Provider Attempt Violations:**
   - Attempting to use OpenAI provider
   - Attempting to use mock provider
   - Attempting to use unknown providers

2. **Configuration Violations:**
   - Missing ANTHROPIC_API_KEY
   - Invalid provider in configuration
   - Attempted provider switching

3. **Runtime Violations:**
   - Non-Anthropic provider detection
   - Fallback attempt detection
   - Mock mode attempt in production

### Violation Response

All violations trigger:
1. Security event logging with metadata
2. Error response (no fallback)
3. Audit trail entry
4. Monitoring alerts (if configured)

## Testing

### Test Coverage

17 comprehensive tests verify enforcement:
- Provider resolution always returns Anthropic
- Runtime assertions work correctly
- Security violations are logged
- API responses show correct provider
- No fallback mechanisms work

### Running Tests

```bash
# Run enforcement tests
mix test test/sparkline/vision/provider_enforcement_test.exs

# Verify compilation (no warnings expected)
mix compile --force
```

## Migration Guide

### For Existing Code

If your code previously used provider selection:

**Before:**
```elixir
# OLD - Provider selection
Perception.perceive(image_data,
  vision_provider: :openai,  # IGNORED
  budget_limit: 0.30
)
```

**After:**
```elixir
# NEW - Provider enforced
Perception.perceive(image_data,
  # No provider option - always uses Anthropic
  budget_limit: 0.30
)
```

### For API Clients

API responses now ALWAYS show Anthropic:

```json
{
  "meta": {
    "vision": {
      "status": "success",
      "provider": "anthropic",  // ALWAYS "anthropic" when successful
      "confidence": 0.85
    }
  }
}
```

## Compliance & Audit

### Data Sovereignty

- All vision processing through Anthropic infrastructure
- No data sent to OpenAI servers
- Consistent data handling policies

### API Compliance

- Single provider reduces API surface area
- Simplified rate limiting management
- Consistent pricing model

### Audit Trail

All provider-related events logged:
- Timestamp of every vision analysis
- Provider confirmation in logs
- Security violations tracked
- Configuration validation events

## Rollback Procedure

**WARNING: Rollback would remove security enforcement**

If rollback is absolutely necessary:
1. Revert git commits related to enforcement
2. Restore original `provider_resolver.ex`
3. Remove `provider_enforcement.ex`
4. Recompile with `mix compile --force`
5. Update environment variables

## Performance Impact

- **Minimal:** Enforcement adds <1ms overhead
- **Simplified:** Removal of selection logic improves performance
- **Predictable:** Single provider = consistent latency

## Support & Troubleshooting

### Common Issues

1. **"Vision provider required" error**
   - Solution: Set ANTHROPIC_API_KEY environment variable

2. **"Anthropic API key missing" error**
   - Solution: Verify ANTHROPIC_API_KEY is set and valid

3. **Security violation logs**
   - Indicates attempted use of non-Anthropic provider
   - Check for legacy code attempting provider selection

### Contact

For questions about this enforcement:
- Review test suite for examples
- Check security logs for violations
- Consult platform security team

---

**Last Updated:** January 2026
**Version:** 1.0.0
**Status:** ENFORCED IN PRODUCTION

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
