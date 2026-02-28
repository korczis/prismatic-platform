# Image Analysis API Documentation

## Overview

The Sparkline CORE Analysis API now supports comprehensive image analysis alongside text content, enabling visual content understanding for social media optimization. The API automatically detects input types and gracefully handles various image formats and sources.

**Engine Version**: 1.2.0
**Release Date**: January 2026
**Status**: Production Ready

## Features

### Core Capabilities
- **Multi-Modal Analysis**: Text-only, image-only, or combined text+image analysis
- **Vision Intelligence**: Deep visual understanding using OpenAI Vision API
- **Automatic Detection**: API automatically determines input type
- **Security-First**: SSRF protection, size limits, and format validation
- **Graceful Degradation**: Falls back to text-only analysis if vision fails
- **Production Telemetry**: Complete metrics and monitoring

### Supported Image Formats
- ✅ PNG (image/png)
- ✅ JPEG (image/jpeg, image/jpg)
- ✅ WebP (image/webp)
- ❌ GIF (explicitly blocked for security)
- ❌ SVG (blocked for security)

### Image Sources
1. **HTTPS URL**: Public image URLs (must be HTTPS)
2. **Base64 Data URI**: Embedded image data with proper MIME type

## API Endpoint

```
POST /api/sparkline/v1/analyze
Content-Type: application/json
```

## Request Format

### Input Modes

The API supports three input modes, automatically detected based on provided fields:

#### 1. Text-Only Mode (Traditional)
```json
{
  "content": "Your text content here",
  "platform": "x"
}
```

#### 2. Image-Only Mode
```json
{
  "image_url": "https://example.com/image.png",
  "platform": "instagram"
}
```

#### 3. Combined Mode (Text + Image)
```json
{
  "content": "Check out this amazing sunset!",
  "image_url": "https://example.com/sunset.jpg",
  "platform": "instagram"
}
```

### Request Schema

| Field | Type | Required | Description | Constraints |
|-------|------|----------|-------------|-------------|
| `content` | string | Conditional | Text content to analyze | 1-10,000 characters. Required for text-only or combined mode |
| `image_url` | string | Conditional | HTTPS URL to image | Must start with `https://`. Max 10MB. Required if no `content` or `image_data` |
| `image_data` | string | Conditional | Base64-encoded image | Format: `data:image/{type};base64,{data}`. Max 10MB after decoding |
| `platform` | string | No | Target platform | One of: `x`, `linkedin`, `instagram`, `tiktok`, `threads`. Default: `x` |
| `timing` | string | No | Posting time preference | One of: `now`, `morning`, `evening`. Default: `now` |

### Input Type Detection Logic

```
IF content AND (image_url OR image_data) THEN combined
ELSE IF image_url OR image_data THEN image_only
ELSE IF content THEN text_only
ELSE error (no input provided)
```

## Response Format

### Enhanced Response with Vision Metadata

The response includes new fields for image analysis:

```json
{
  "meta": {
    "engine_version": "1.2.0",
    "request_id": "sparkline_abc123",
    "deterministic": true,
    "timestamp": "2026-01-02T12:00:00Z",
    "processing_time_ms": 8234,
    "deterministic_seed": 12345,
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
    "uncertainty": 0.15,
    "decision": "post",
    "decision_label": "Post with confidence",
    "epistemic_status": "high_confidence"
  },
  "analysis_traits": {
    "virality_score": 0.82,
    "personality_traits": {...},
    "communication_traits": {...},
    "cognitive_traits": {...},
    "social_traits": {...},
    "dominant_traits": [...],
    "trait_confidence": 0.85
  },
  "platform_intelligence": {...},
  "counterfactuals": [...],
  "explanations": {...},
  "debug_available": true
}
```

### Vision Metadata Fields

| Field | Type | Description | Possible Values |
|-------|------|-------------|-----------------|
| `meta.input_type` | string | Detected input type | `text_only`, `image_only`, `combined` |
| `meta.vision_analyzed` | boolean | Whether vision analysis was attempted | `true`, `false` |
| `meta.vision.status` | string | Vision analysis status | `success`, `failed`, `not_requested` |
| `meta.vision.provider` | string | Vision provider used | `openai`, `null` |
| `meta.vision.duration_ms` | integer | Vision processing time | Milliseconds or `null` |
| `meta.vision.confidence` | number | Vision confidence score | 0.0-1.0 or `null` |
| `meta.vision.warning_code` | string | Warning if vision failed | `vision_failed` or absent |

### Vision Status Values

- **`not_requested`**: Text-only input, no vision needed
- **`success`**: Vision analysis completed successfully
- **`failed`**: Vision analysis failed but request continued with degraded mode

## Error Responses

### Image-Specific Error Codes

```json
{
  "error": {
    "code": "error_code",
    "message": "Human-readable message",
    "details": "Additional guidance"
  }
}
```

| Error Code | HTTP Status | Description | Solution |
|------------|-------------|-------------|----------|
| `no_image_provided` | 400 | Image-only mode but no image given | Provide `image_url` or `image_data` |
| `gif_not_supported` | 400 | GIF format detected | Use PNG, JPEG, or WebP |
| `invalid_url` | 400 | Invalid or non-HTTPS URL | Provide valid HTTPS URL |
| `security_violation` | 400 | URL points to blocked IP | Use public internet URLs |
| `size_exceeded` | 400 | Image larger than 10MB | Reduce image size |
| `invalid_content` | 400 | Missing or invalid content | Provide text between 1-10,000 chars |
| `invalid_platform` | 400 | Unknown platform specified | Use supported platform |
| `analysis_failed` | 500 | Internal processing error | Retry request |

## curl Examples

### Text-Only Analysis
```bash
curl -X POST https://api.sparkline.com/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -d '{
    "content": "Just launched our new AI platform! After 18 months of development, we are ready to help creators 10x their engagement.",
    "platform": "linkedin"
  }'
```

### Image-Only Analysis
```bash
curl -X POST https://api.sparkline.com/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -d '{
    "image_url": "https://example.com/product-screenshot.png",
    "platform": "x"
  }'
```

### Combined Text + Image Analysis
```bash
curl -X POST https://api.sparkline.com/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -d '{
    "content": "Check out this incredible sunset from my latest adventure! 🌅",
    "image_url": "https://example.com/sunset.jpg",
    "platform": "instagram"
  }'
```

### Base64 Image Data
```bash
# First, encode your image
IMAGE_BASE64=$(base64 -i image.png)

# Then send the request
curl -X POST https://api.sparkline.com/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -d "{
    \"content\": \"Amazing product launch!\",
    \"image_data\": \"data:image/png;base64,${IMAGE_BASE64}\",
    \"platform\": \"linkedin\"
  }"
```

### Error Handling Example
```bash
# This will return a gif_not_supported error
curl -X POST https://api.sparkline.com/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -d '{
    "image_url": "https://example.com/animated.gif",
    "platform": "x"
  }'

# Response:
# {
#   "error": {
#     "code": "gif_not_supported",
#     "message": "GIF images are not supported",
#     "details": "Please provide PNG, JPEG, or WebP images only"
#   }
# }
```

## Security Considerations

### SSRF Protection

The API implements comprehensive SSRF (Server-Side Request Forgery) protection:

1. **Blocked IP Ranges**:
   - `127.0.0.0/8` (localhost)
   - `10.0.0.0/8` (private)
   - `172.16.0.0/12` (private)
   - `192.168.0.0/16` (private)
   - `169.254.169.254/32` (AWS metadata)
   - `fc00::/7` (IPv6 private)
   - `::1/128` (IPv6 localhost)

2. **Blocked Hostnames**:
   - `localhost`
   - `metadata.google.internal`
   - `metadata.goog`
   - Any hostname resolving to blocked IPs

3. **Protocol Restrictions**:
   - Only HTTPS URLs allowed
   - No HTTP, FTP, FILE, or other protocols
   - No URL redirects followed

### Size and Format Limits

```elixir
# Default limits (configurable)
max_image_bytes: 10_000_000      # 10MB
max_image_width: 4096             # pixels
max_image_height: 4096            # pixels
max_image_pixels: 16_000_000      # total pixels
allowed_mime_types: ["image/jpeg", "image/png", "image/webp"]
image_fetch_timeout_ms: 5_000     # 5 seconds
```

### Best Practices

1. **Always use HTTPS URLs** for image sources
2. **Validate image size** before uploading
3. **Use supported formats** (PNG, JPEG, WebP)
4. **Handle errors gracefully** - check for degraded mode
5. **Monitor vision metadata** for quality insights
6. **Implement retry logic** for transient failures

## Integration Examples

### JavaScript/Node.js

```javascript
const axios = require('axios');

async function analyzeContent(content, imageUrl, platform = 'x') {
  try {
    const response = await axios.post(
      'https://api.sparkline.com/api/sparkline/v1/analyze',
      {
        content: content,
        image_url: imageUrl,
        platform: platform
      },
      {
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer YOUR_API_KEY'
        }
      }
    );

    const result = response.data;

    // Check if vision was successful
    if (result.meta.vision.status === 'success') {
      console.log('Vision analysis confidence:', result.meta.vision.confidence);
    } else if (result.meta.vision.status === 'failed') {
      console.warn('Vision failed, using text-only analysis');
    }

    // Make decision based on analysis
    if (result.analysis.decision === 'post') {
      console.log('Ready to post with score:', result.analysis.score);
    } else {
      console.log('Recommendation:', result.analysis.decision_label);
    }

    return result;
  } catch (error) {
    if (error.response && error.response.data.error) {
      console.error('API Error:', error.response.data.error.message);
      console.error('Details:', error.response.data.error.details);
    } else {
      console.error('Request failed:', error.message);
    }
    throw error;
  }
}

// Example usage
analyzeContent(
  'Check out our new product!',
  'https://example.com/product.png',
  'linkedin'
).then(result => {
  console.log('Analysis complete:', result);
});
```

### Python

```python
import requests
import base64
from typing import Optional, Dict, Any

class SparklineAnalyzer:
    def __init__(self, api_key: str):
        self.api_key = api_key
        self.base_url = 'https://api.sparkline.com/api/sparkline/v1/analyze'

    def analyze(
        self,
        content: Optional[str] = None,
        image_url: Optional[str] = None,
        image_path: Optional[str] = None,
        platform: str = 'x'
    ) -> Dict[str, Any]:
        """
        Analyze content with optional image.

        Args:
            content: Text content to analyze
            image_url: URL to image
            image_path: Local path to image (will be base64 encoded)
            platform: Target platform

        Returns:
            Analysis results dictionary
        """
        payload = {'platform': platform}

        # Add content if provided
        if content:
            payload['content'] = content

        # Add image (prefer URL over local file)
        if image_url:
            payload['image_url'] = image_url
        elif image_path:
            # Read and encode local image
            with open(image_path, 'rb') as f:
                image_data = base64.b64encode(f.read()).decode('utf-8')
                # Detect MIME type from extension
                ext = image_path.split('.')[-1].lower()
                mime_type = {
                    'png': 'image/png',
                    'jpg': 'image/jpeg',
                    'jpeg': 'image/jpeg',
                    'webp': 'image/webp'
                }.get(ext, 'image/jpeg')
                payload['image_data'] = f'data:{mime_type};base64,{image_data}'

        # Validate input
        if not content and not image_url and not image_path:
            raise ValueError('Must provide content, image_url, or image_path')

        # Make request
        response = requests.post(
            self.base_url,
            json=payload,
            headers={
                'Content-Type': 'application/json',
                'Authorization': f'Bearer {self.api_key}'
            },
            timeout=30
        )

        # Handle errors
        if response.status_code != 200:
            error_data = response.json().get('error', {})
            raise Exception(f"API Error: {error_data.get('message', 'Unknown error')}")

        return response.json()

    def analyze_with_fallback(self, content: str, image_url: str, platform: str = 'x'):
        """
        Analyze with automatic fallback if vision fails.
        """
        result = self.analyze(content=content, image_url=image_url, platform=platform)

        # Check vision status
        vision_status = result['meta']['vision']['status']

        if vision_status == 'failed':
            print('Warning: Vision analysis failed, using text-only results')
        elif vision_status == 'success':
            print(f"Vision confidence: {result['meta']['vision']['confidence']}")

        return result

# Example usage
analyzer = SparklineAnalyzer('YOUR_API_KEY')

# Text + Image analysis
result = analyzer.analyze(
    content='Launching our new AI product!',
    image_url='https://example.com/screenshot.png',
    platform='linkedin'
)

# Check results
if result['analysis']['decision'] == 'post':
    print(f"Post recommended with {result['analysis']['confidence']*100:.1f}% confidence")
else:
    print(f"Recommendation: {result['analysis']['decision_label']}")

# View dominant traits
for trait in result['analysis_traits']['dominant_traits']:
    print(f"- {trait['trait']}: {trait['score']:.2f} ({trait['category']})")
```

## Monitoring and Observability

### Telemetry Events

The API emits the following telemetry events for monitoring:

| Event | Description | Metadata |
|-------|-------------|----------|
| `[:sparkline, :vision, :start]` | Vision analysis started | `request_id`, `provider`, `platform` |
| `[:sparkline, :vision, :stop]` | Vision analysis completed | `duration_ms`, `confidence` |
| `[:sparkline, :vision, :error]` | Vision analysis failed | `error_code`, `duration_ms` |

### Recommended Metrics

Monitor these key metrics for image analysis:

1. **Vision Success Rate**: `vision.status = success / total requests with images`
2. **Vision Latency**: P50, P95, P99 of `vision.duration_ms`
3. **Input Type Distribution**: Count by `input_type`
4. **Error Rate by Code**: Track specific error codes
5. **Image Size Distribution**: Monitor uploaded image sizes
6. **Format Distribution**: Track image format usage

### Dashboard Example

```sql
-- Vision success rate (last hour)
SELECT
  COUNT(CASE WHEN vision_status = 'success' THEN 1 END)::float /
  COUNT(*)::float AS success_rate
FROM requests
WHERE created_at > NOW() - INTERVAL '1 hour'
  AND input_type IN ('image_only', 'combined');

-- Average vision latency by platform
SELECT
  platform,
  AVG(vision_duration_ms) as avg_latency_ms,
  PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY vision_duration_ms) as p95_latency_ms
FROM requests
WHERE vision_status = 'success'
  AND created_at > NOW() - INTERVAL '1 hour'
GROUP BY platform;
```

## Troubleshooting

### Common Issues and Solutions

| Issue | Symptoms | Solution |
|-------|----------|----------|
| Vision always fails | `vision.status = 'failed'` for all requests | Check API keys, provider configuration |
| Slow image processing | High `vision.duration_ms` | Reduce image size, check network latency |
| SSRF blocks legitimate URLs | `security_violation` errors | Verify URL doesn't resolve to private IP |
| Base64 parsing fails | `invalid_url` error with data URIs | Check proper data URI format and encoding |
| Timeout errors | Request times out | Reduce image size, increase timeout |
| Memory issues | OOM errors in logs | Configure image size limits lower |

### Debug Mode

For development, you can access additional debug information when `debug_available: true`:

```bash
# Request debug endpoint (if available)
curl -X GET https://api.sparkline.com/api/sparkline/v1/analyze/{request_id}/debug \
  -H "Authorization: Bearer YOUR_API_KEY"
```

## Migration Guide

### Upgrading from 1.1.0 to 1.2.0

1. **Response Schema Changes**:
   - Added `meta.input_type` field
   - Added `meta.vision_analyzed` field
   - Added `meta.vision` object with status/provider/duration/confidence

2. **New Error Codes**:
   - `no_image_provided`
   - `gif_not_supported`
   - `security_violation`
   - `size_exceeded`

3. **Backward Compatibility**:
   - Text-only requests work identically
   - All existing fields remain unchanged
   - New fields are additional, not replacements

### Code Update Example

```javascript
// Before (1.1.0)
const result = await analyze({ content: text, platform: 'x' });
console.log('Score:', result.analysis.score);

// After (1.2.0) - still works!
const result = await analyze({ content: text, platform: 'x' });
console.log('Score:', result.analysis.score);

// New capability (1.2.0)
const result = await analyze({
  content: text,
  image_url: imageUrl,
  platform: 'instagram'
});
console.log('Score:', result.analysis.score);
console.log('Vision used:', result.meta.vision_analyzed);
console.log('Vision confidence:', result.meta.vision.confidence);
```

## Appendix

### Image Format Details

| Format | MIME Types | Max Size | Features | Use Case |
|--------|------------|----------|----------|----------|
| PNG | image/png | 10MB | Lossless, transparency | Screenshots, graphics |
| JPEG | image/jpeg, image/jpg | 10MB | Lossy, photos | Photos, real-world images |
| WebP | image/webp | 10MB | Modern, efficient | All-purpose, modern web |
| GIF | image/gif | Blocked | Animation | Not supported (security) |

### Security Headers

Recommended security headers for image uploads:

```
X-Content-Type-Options: nosniff
X-Frame-Options: DENY
Content-Security-Policy: default-src 'none'; img-src https:
```

### Rate Limiting

Image analysis has separate rate limits:

- **Text-only**: 100 requests/minute
- **With images**: 30 requests/minute
- **Large images (>5MB)**: 10 requests/minute

### Support

For API support, please contact:
- Email: api-support@sparkline.com
- Documentation: https://docs.sparkline.com
- Status: https://status.sparkline.com

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
