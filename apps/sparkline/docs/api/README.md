# Sparkline API Documentation

## Overview

The Sparkline API provides advanced content analysis with full support for text, images, and combined multi-modal analysis. This documentation covers all aspects of integrating with the Sparkline platform.

**Current Version**: 1.2.0
**Base URL**: `https://api.sparkline.com`
**Authentication**: Bearer token (API key)

## Quick Start

### 1. Get Your API Key

Sign up at [sparkline.com](https://sparkline.com) to obtain your API key.

### 2. Make Your First Request

```bash
curl -X POST https://api.sparkline.com/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -d '{
    "content": "Just launched our new AI platform!",
    "platform": "linkedin"
  }'
```

### 3. Analyze with Images

```bash
curl -X POST https://api.sparkline.com/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -d '{
    "content": "Check out our product screenshot!",
    "image_url": "https://example.com/screenshot.png",
    "platform": "x"
  }'
```

## Documentation Index

### Core Documentation

| Document | Description |
|----------|-------------|
| [Image Analysis Guide](./image-analysis.md) | Comprehensive guide to image analysis features |
| [API Reference](./api-reference.md) | Complete API endpoint documentation |
| [Error Codes](./error-codes.md) | All error codes and solutions |

### Configuration

| Document | Description |
|----------|-------------|
| [Image Settings](../configuration/image-settings.md) | Configure image processing limits and security |
| [Environment Variables](../configuration/environment.md) | Required and optional environment settings |
| [Security Configuration](../configuration/security.md) | SSRF protection and security settings |

### Integration Examples

| Language | File | Description |
|----------|------|-------------|
| JavaScript/Node.js | [javascript-integration.js](../examples/javascript-integration.js) | Full Node.js client with React hooks |
| Python | [python-integration.py](../examples/python-integration.py) | Python client with Django/Flask integration |
| Ruby | [ruby-integration.rb](../examples/ruby-integration.rb) | Ruby client with Rails integration |
| Go | [go-integration.go](../examples/go-integration.go) | Go client with middleware |
| PHP | [php-integration.php](../examples/php-integration.php) | PHP client with Laravel integration |

## Features

### 🎯 Multi-Modal Analysis

- **Text-Only**: Traditional text content analysis
- **Image-Only**: Pure visual content understanding
- **Combined**: Synergistic text + image analysis

### 🔒 Enterprise Security

- **SSRF Protection**: Comprehensive IP and hostname blocking
- **Size Limits**: Configurable file size and dimension limits
- **Format Validation**: Only safe image formats allowed
- **SSL/TLS**: Required HTTPS with certificate validation

### 📊 Advanced Analytics

- **Trait Analysis**: Personality, communication, cognitive, and social traits
- **Virality Scoring**: Predictive viral potential
- **Platform Optimization**: Platform-specific recommendations
- **Counterfactuals**: What-if scenario analysis

### ⚡ Performance

- **Fast Processing**: Sub-10 second analysis
- **Batch Support**: Analyze multiple items efficiently
- **Caching**: Optional result caching
- **Graceful Degradation**: Continue on vision failure

## API Endpoints

### Primary Endpoint

```
POST /api/sparkline/v1/analyze
```

Analyzes content with optional image support.

**Request Body**:
```json
{
  "content": "Text content (optional)",
  "image_url": "https://example.com/image.png (optional)",
  "image_data": "data:image/png;base64,... (optional)",
  "platform": "x|linkedin|instagram|tiktok|threads",
  "timing": "now|morning|evening"
}
```

**Response**:
```json
{
  "meta": {
    "engine_version": "1.2.0",
    "input_type": "combined",
    "vision_analyzed": true,
    "vision": {
      "status": "success",
      "provider": "openai",
      "duration_ms": 1250,
      "confidence": 0.85
    }
  },
  "analysis": {
    "score": 85.5,
    "confidence": 0.85,
    "decision": "post",
    "decision_label": "Post with confidence"
  },
  "analysis_traits": {...},
  "platform_intelligence": {...},
  "counterfactuals": [...],
  "explanations": {...}
}
```

## Input Modes

### Text-Only Mode

Traditional text analysis without images:

```javascript
{
  "content": "Your text content here",
  "platform": "x"
}
```

**Use Cases**:
- Tweet optimization
- LinkedIn post analysis
- Caption evaluation

### Image-Only Mode

Pure visual content analysis:

```javascript
{
  "image_url": "https://example.com/image.png",
  "platform": "instagram"
}
```

**Use Cases**:
- Instagram photo analysis
- Infographic evaluation
- Meme virality prediction

### Combined Mode

Synergistic text + image analysis:

```javascript
{
  "content": "Check this out!",
  "image_url": "https://example.com/photo.jpg",
  "platform": "instagram"
}
```

**Use Cases**:
- Instagram posts with captions
- LinkedIn articles with images
- Twitter posts with media

## Image Specifications

### Supported Formats

| Format | MIME Types | Max Size | Best For |
|--------|------------|----------|----------|
| PNG | image/png | 10MB | Screenshots, graphics |
| JPEG | image/jpeg, image/jpg | 10MB | Photos |
| WebP | image/webp | 10MB | Modern web images |

### Size Limits

- **Maximum file size**: 10MB
- **Maximum width**: 4096 pixels
- **Maximum height**: 4096 pixels
- **Maximum total pixels**: 16,000,000

### Security Requirements

- **HTTPS only** for image URLs
- **No private IPs** (127.0.0.0/8, 10.0.0.0/8, etc.)
- **No redirects** followed
- **SSL verification** required

## Error Handling

### Common Error Codes

| Code | Description | Solution |
|------|-------------|----------|
| `invalid_content` | Missing or invalid text | Provide 1-10,000 character text |
| `no_image_provided` | Image required but missing | Add image_url or image_data |
| `gif_not_supported` | GIF format detected | Use PNG, JPEG, or WebP |
| `security_violation` | SSRF protection triggered | Use public HTTPS URLs |
| `size_exceeded` | Image too large | Reduce to under 10MB |

### Error Response Format

```json
{
  "error": {
    "code": "gif_not_supported",
    "message": "GIF images are not supported",
    "details": "Please provide PNG, JPEG, or WebP images only"
  }
}
```

## Rate Limits

| Plan | Text-Only | With Images | Batch |
|------|-----------|-------------|-------|
| Free | 10/min | 5/min | N/A |
| Starter | 100/min | 30/min | 10/min |
| Pro | 500/min | 100/min | 50/min |
| Enterprise | Custom | Custom | Custom |

## Best Practices

### 1. Input Optimization

- **Compress images** before uploading (aim for <5MB)
- **Use appropriate formats** (JPEG for photos, PNG for screenshots)
- **Provide context** with combined text+image when relevant
- **Specify platform** for optimal recommendations

### 2. Error Handling

```javascript
try {
  const result = await analyzeContent(content, imageUrl);
  if (result.meta.vision.status === 'failed') {
    console.warn('Vision failed, using text-only analysis');
  }
} catch (error) {
  if (error.code === 'security_violation') {
    // Handle SSRF block
  } else if (error.code === 'size_exceeded') {
    // Compress and retry
  }
}
```

### 3. Performance Optimization

- **Batch requests** when analyzing multiple items
- **Cache results** for repeated content
- **Use webhooks** for async processing (Enterprise)
- **Monitor latency** via vision.duration_ms

### 4. Security

- **Never use local/private URLs** in production
- **Validate image sources** before sending
- **Use environment variables** for API keys
- **Implement retry logic** with backoff

## SDK Support

### Official SDKs

- **JavaScript/TypeScript**: `npm install @sparkline/sdk`
- **Python**: `pip install sparkline-sdk`
- **Ruby**: `gem install sparkline`
- **Go**: `go get github.com/sparkline/go-sdk`

### Community SDKs

- **PHP**: `composer require sparkline/php-sdk`
- **Java**: Maven package available
- **C#/.NET**: NuGet package available
- **Rust**: Cargo crate available

## Migration Guide

### From v1.1.0 to v1.2.0

#### New Features
- Image analysis support
- Multi-modal input modes
- Vision metadata in responses
- Enhanced trait analysis

#### Breaking Changes
- None - fully backward compatible

#### Response Changes
- Added `meta.input_type` field
- Added `meta.vision_analyzed` field
- Added `meta.vision` object
- New error codes for image-specific issues

#### Code Update Example

```javascript
// v1.1.0 (still works)
const result = await analyze({ content: "Hello", platform: "x" });

// v1.2.0 (new capability)
const result = await analyze({
  content: "Hello",
  image_url: "https://example.com/image.png",
  platform: "instagram"
});

// Check vision status
if (result.meta.vision_analyzed) {
  console.log('Vision confidence:', result.meta.vision.confidence);
}
```

## Monitoring

### Key Metrics

Monitor these metrics for optimal performance:

1. **Vision Success Rate**: `vision.status = 'success' / total`
2. **Vision Latency**: P50, P95, P99 of `vision.duration_ms`
3. **Input Type Distribution**: Count by `meta.input_type`
4. **Error Rate by Code**: Track specific error patterns
5. **Decision Distribution**: Count by `analysis.decision`

### Telemetry Events

The API emits telemetry for monitoring:

- `sparkline.vision.start` - Vision analysis started
- `sparkline.vision.stop` - Vision analysis completed
- `sparkline.vision.error` - Vision analysis failed

## Support

### Resources

- **Documentation**: https://docs.sparkline.com
- **API Status**: https://status.sparkline.com
- **Support Email**: api-support@sparkline.com
- **Discord**: https://discord.gg/sparkline
- **GitHub**: https://github.com/sparkline

### Getting Help

1. Check the [documentation](https://docs.sparkline.com)
2. Search [community forums](https://community.sparkline.com)
3. Contact [support](mailto:api-support@sparkline.com)
4. Open a [GitHub issue](https://github.com/sparkline/api-issues)

## Changelog

### Version 1.2.0 (January 2026)

- ✨ Added image analysis support
- ✨ Multi-modal input modes (text, image, combined)
- ✨ Vision metadata in responses
- ✨ Enhanced trait analysis with vision
- 🔒 SSRF protection for image URLs
- 📊 Improved virality scoring
- 🐛 Fixed trait confidence calculation
- 📝 Comprehensive documentation

### Version 1.1.0 (December 2025)

- Initial public release
- Text-only analysis
- Platform optimization
- Trait analysis
- Counterfactuals

## License

Copyright © 2026 Sparkline. All rights reserved.

API usage is subject to the [Sparkline Terms of Service](https://sparkline.com/terms).

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
