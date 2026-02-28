# Migration Guide: Sparkline API v1.1.0 to v1.2.0

## Overview

Version 1.2.0 introduces image analysis capabilities to the Sparkline API. This is a **backward-compatible** release - all existing v1.1.0 integrations will continue to work without modification.

**Release Date**: January 2026
**Migration Deadline**: None (backward compatible)
**Breaking Changes**: None

## What's New

### 1. Image Analysis Support

The API now accepts images for analysis alongside or instead of text content:

- **Image URLs**: HTTPS URLs to publicly accessible images
- **Base64 Data**: Embedded image data using data URIs
- **Multi-modal**: Combined text + image analysis

### 2. Automatic Input Type Detection

The API automatically determines the input type:
- `text_only` - Only content provided
- `image_only` - Only image provided
- `combined` - Both text and image provided

### 3. Enhanced Response Metadata

New fields in the response:

```json
{
  "meta": {
    "engine_version": "1.2.0",  // Updated from 1.1.0
    "input_type": "combined",    // NEW
    "vision_analyzed": true,     // NEW
    "vision": {                  // NEW
      "status": "success",
      "provider": "openai",
      "duration_ms": 1250,
      "confidence": 0.85
    }
  }
}
```

### 4. New Error Codes

Additional error codes for image-specific issues:

- `no_image_provided` - Image required but not provided
- `gif_not_supported` - GIF format not allowed
- `invalid_url` - Invalid or non-HTTPS URL
- `security_violation` - SSRF protection triggered
- `size_exceeded` - Image larger than 10MB
- `content_too_long` - Text exceeds 10,000 characters

## Migration Steps

### Step 1: Update Your Code (Optional)

Your existing code will continue to work. To use new features:

#### Before (v1.1.0)
```javascript
const result = await api.analyze({
  content: "Your text content",
  platform: "x"
});

console.log(`Score: ${result.analysis.score}`);
```

#### After (v1.2.0) - Text Only (Same as before)
```javascript
const result = await api.analyze({
  content: "Your text content",
  platform: "x"
});

console.log(`Score: ${result.analysis.score}`);
console.log(`Input type: ${result.meta.input_type}`); // "text_only"
```

#### After (v1.2.0) - With Image
```javascript
const result = await api.analyze({
  content: "Check out this image!",
  image_url: "https://example.com/image.png",
  platform: "instagram"
});

console.log(`Score: ${result.analysis.score}`);
console.log(`Input type: ${result.meta.input_type}`); // "combined"
console.log(`Vision status: ${result.meta.vision.status}`); // "success"
```

### Step 2: Handle Vision Metadata (Optional)

Check if vision analysis was performed:

```javascript
if (result.meta.vision_analyzed) {
  const vision = result.meta.vision;

  if (vision.status === 'success') {
    console.log(`Vision confidence: ${vision.confidence}`);
    console.log(`Vision took: ${vision.duration_ms}ms`);
  } else if (vision.status === 'failed') {
    console.log('Vision failed, using text-only analysis');
    // Result still valid, just without vision insights
  }
}
```

### Step 3: Update Error Handling (Recommended)

Add handling for new error codes:

```javascript
try {
  const result = await api.analyze(params);
} catch (error) {
  switch (error.code) {
    // Existing error codes
    case 'invalid_content':
    case 'invalid_platform':
    case 'analysis_failed':
      // Your existing error handling
      break;

    // New image-related errors
    case 'gif_not_supported':
      console.error('Please use PNG, JPEG, or WebP images');
      break;
    case 'security_violation':
      console.error('Image URL points to private/local address');
      break;
    case 'size_exceeded':
      console.error('Image must be under 10MB');
      break;
    case 'no_image_provided':
      console.error('Image required for image-only analysis');
      break;
  }
}
```

### Step 4: Update Configuration (Optional)

If self-hosting or using enterprise deployment:

```yaml
# config/runtime.exs
config :sparkline,
  # New image-related settings
  max_image_bytes: 10_000_000,
  allowed_image_mime_types: ["image/jpeg", "image/png", "image/webp"],
  vision_provider: :openai,
  openai_api_key: System.get_env("OPENAI_API_KEY")
```

## Testing Your Integration

### 1. Verify Backward Compatibility

Your existing text-only requests should work identically:

```bash
# This should work exactly as before
curl -X POST https://api.sparkline.com/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -d '{
    "content": "Test content",
    "platform": "x"
  }'
```

### 2. Test Image Analysis

Try the new image capabilities:

```bash
# Image-only analysis
curl -X POST https://api.sparkline.com/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -d '{
    "image_url": "https://example.com/test.png",
    "platform": "instagram"
  }'

# Combined analysis
curl -X POST https://api.sparkline.com/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -d '{
    "content": "Amazing photo!",
    "image_url": "https://example.com/test.jpg",
    "platform": "instagram"
  }'
```

### 3. Verify Response Structure

Check that new fields are present:

```javascript
const result = await api.analyze({
  content: "Test",
  image_url: "https://example.com/test.png"
});

// New fields to verify
assert(result.meta.input_type); // Should be "combined"
assert(result.meta.vision_analyzed !== undefined); // Should be true
assert(result.meta.vision); // Should have status, provider, etc.
```

## Common Migration Scenarios

### Scenario 1: Adding Image Support to Existing Text Analysis

```javascript
// Old code
async function analyzePost(text, platform) {
  return await api.analyze({ content: text, platform });
}

// New code with optional image
async function analyzePost(text, platform, imageUrl = null) {
  const params = { content: text, platform };

  if (imageUrl) {
    params.image_url = imageUrl;
  }

  return await api.analyze(params);
}
```

### Scenario 2: Gradual Rollout

```javascript
// Feature flag for gradual rollout
const ENABLE_IMAGE_ANALYSIS = process.env.ENABLE_IMAGE_ANALYSIS === 'true';

async function analyzeContent(text, imageUrl, platform) {
  const params = { content: text, platform };

  if (ENABLE_IMAGE_ANALYSIS && imageUrl) {
    params.image_url = imageUrl;
  }

  return await api.analyze(params);
}
```

### Scenario 3: Fallback on Vision Failure

```javascript
async function analyzeWithFallback(text, imageUrl, platform) {
  // Try with image first
  if (imageUrl) {
    try {
      return await api.analyze({
        content: text,
        image_url: imageUrl,
        platform
      });
    } catch (error) {
      if (error.code === 'security_violation' ||
          error.code === 'invalid_url') {
        // Fall back to text-only
        console.warn('Image analysis failed, using text-only');
        return await api.analyze({ content: text, platform });
      }
      throw error;
    }
  }

  // Text-only if no image
  return await api.analyze({ content: text, platform });
}
```

## Performance Considerations

### Response Time Changes

- **Text-only**: No change (same as v1.1.0)
- **Image-only**: +1-2 seconds for vision processing
- **Combined**: +1-2 seconds for vision processing

### Optimization Tips

1. **Pre-validate images** before sending to API
2. **Compress large images** to reduce transfer time
3. **Use CDN URLs** for faster image fetching
4. **Cache results** for repeated content
5. **Batch requests** when analyzing multiple items

## FAQ

### Q: Will my existing integration break?

**A**: No, v1.2.0 is fully backward compatible. All v1.1.0 requests will work without modification.

### Q: Do I need to update my API key?

**A**: No, existing API keys continue to work with full access to new features.

### Q: What happens if vision analysis fails?

**A**: The API gracefully degrades. You'll still get text analysis results with `vision.status = "failed"`.

### Q: Are there additional costs for image analysis?

**A**: Check your pricing plan. Image analysis may have different rate limits or costs.

### Q: Can I disable image analysis?

**A**: Simply don't include `image_url` or `image_data` in your requests.

### Q: What image formats are supported?

**A**: PNG, JPEG, and WebP. GIF is explicitly blocked for security reasons.

### Q: What's the maximum image size?

**A**: 10MB by default, with maximum dimensions of 4096x4096 pixels.

## Support

If you encounter any issues during migration:

1. **Documentation**: https://docs.sparkline.com/migration/1.2.0
2. **Support Email**: api-support@sparkline.com
3. **Discord**: https://discord.gg/sparkline
4. **GitHub Issues**: https://github.com/sparkline/api-issues

## Rollback Plan

If you need to rollback (unlikely since it's backward compatible):

1. No code changes needed
2. Simply don't use image fields
3. Response will be identical to v1.1.0 format for text-only requests

## Timeline

- **January 2, 2026**: v1.2.0 released
- **January 9, 2026**: Documentation and SDKs updated
- **February 1, 2026**: Recommended migration completion
- **No deprecation**: v1.1.0 behavior continues indefinitely

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
