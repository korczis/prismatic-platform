# Vision Configuration Guide

## Overview

The Sparkline vision system uses Anthropic Claude Vision as the primary provider, with strict mode enabled by default to prevent mock fallback in production.

## Configuration

### Environment Variables

#### Required for Production

```bash
# Anthropic API Key (REQUIRED for vision features)
export ANTHROPIC_API_KEY="***REMOVED***"

# Optional: Override model (defaults to claude-3-haiku-20240307)
export ANTHROPIC_VISION_MODEL="claude-3-haiku-20240307"

# Optional: Max tokens for vision responses (default 1024)
export ANTHROPIC_MAX_TOKENS="1024"
```

#### Provider Selection

The system follows this priority order:

1. **VISION_PROVIDER** environment variable (explicit override)
2. **ANTHROPIC_API_KEY** present → uses Anthropic (DEFAULT)
3. **OPENAI_API_KEY** present → uses OpenAI (fallback only)
4. No API keys → returns error (strict mode default)

```bash
# Force specific provider (must have corresponding API key)
export VISION_PROVIDER="anthropic"  # or "openai"
```

#### Strict Mode (Default Enabled)

By default, the system operates in **strict mode**, which means:
- ❌ No mock provider fallback
- ❌ No silent degradation
- ✅ Returns 503 Service Unavailable when no API key configured
- ✅ Clear error messages for missing configuration

To disable strict mode (NOT RECOMMENDED for production):

```bash
# Allow mock fallback (development/testing only)
export VISION_ALLOW_MOCK="1"
```

### Error Handling

The system returns appropriate HTTP status codes:

| Scenario | HTTP Status | Error Code | Description |
|----------|------------|------------|-------------|
| No API key configured | 503 | `vision_provider_required` | Vision provider unavailable |
| Anthropic key missing | 503 | `anthropic_api_key_missing` | ANTHROPIC_API_KEY not set |
| OpenAI key missing | 503 | `openai_api_key_missing` | OPENAI_API_KEY not set |
| Provider init failed | 503 | `vision_provider_unavailable` | Provider initialization error |
| Image too large | 400 | `image_too_large_*` | Image exceeds limits |
| Invalid format | 400 | `image_invalid_format` | Unsupported image format |

### API Response Examples

#### Success Response
```json
{
  "success": true,
  "data": {
    "analysis": "...",
    "vision_status": "success",
    "provider": "anthropic"
  }
}
```

#### Missing API Key (503)
```json
{
  "error": {
    "code": "vision_provider_required",
    "message": "No vision provider available",
    "details": "Vision analysis requires a configured provider with API key (strict mode enabled)"
  }
}
```

#### Image Processing Error (400)
```json
{
  "error": {
    "code": "image_too_large_dimensions",
    "message": "Image dimensions exceed maximum allowed",
    "details": "Maximum image dimensions are 4096x4096 pixels"
  }
}
```

## Testing

### Unit Tests
```bash
# Run vision-specific tests
mix test test/sparkline/vision

# Run with Anthropic integration (requires API key)
ANTHROPIC_API_KEY="test-key" mix test --only requires_anthropic_key
```

### Manual Testing
```bash
# Test with real Anthropic API
export ANTHROPIC_API_KEY="your-key"
curl -X POST http://localhost:4000/api/v1/sparkline/analyze \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Test content",
    "image_url": "https://example.com/image.jpg"
  }'

# Test error handling (no API key)
unset ANTHROPIC_API_KEY
curl -X POST http://localhost:4000/api/v1/sparkline/analyze \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Test content",
    "image_url": "https://example.com/image.jpg"
  }'
# Expected: 503 with vision_provider_required error
```

## Deployment Checklist

- [ ] Set `ANTHROPIC_API_KEY` in production environment
- [ ] Verify strict mode is enabled (default)
- [ ] Do NOT set `VISION_ALLOW_MOCK=1` in production
- [ ] Test vision endpoints return 503 (not 500) when misconfigured
- [ ] Monitor vision API usage and costs
- [ ] Set up alerts for vision failures

## Troubleshooting

### Common Issues

1. **500 Internal Server Error on vision requests**
   - Check logs for `Protocol.UndefinedError`
   - Fixed: Hallucination guard now handles tuple inputs correctly

2. **Mock provider being used in production**
   - Ensure `VISION_ALLOW_MOCK` is NOT set
   - Verify `ANTHROPIC_API_KEY` is configured

3. **Vision analysis crashes with guard_failure**
   - Fixed: Error formatting now uses `inspect/1` instead of `to_string/1`

4. **Tuple vs Map errors in logs**
   - Fixed: Perception pipeline properly unwraps `{:ok, result}` tuples

## Architecture Notes

### Key Components

- **ProviderResolver**: Determines which vision provider to use
- **Perception**: Coordinates OCR and Vision LLM analysis
- **HallucinationGuard**: Ensures no false information is generated
- **VisionAnalyzer**: Main orchestrator for the vision pipeline

### Data Flow

```
Image Input
    ↓
Ingestor (security checks)
    ↓
Perception Layer
    ├── OCR (Tesseract)
    └── Vision LLM (Anthropic/OpenAI)
    ↓
Hallucination Guard (normalization + validation)
    ↓
Truth Laundering Detection
    ↓
Confidence Fusion
    ↓
Final Result
```

### Safety Features

1. **Input Normalization**: Handles various input formats safely
2. **Error Isolation**: Each stage handles errors gracefully
3. **No Silent Failures**: Strict mode ensures explicit errors
4. **Cost Controls**: Budget limits enforced ($0.30 per analysis)
5. **Security Limits**: Image size/dimension restrictions

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
