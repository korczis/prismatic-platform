# Cloudinary Gateway Implementation

## Overview

The Cloudinary gateway provides transparent image optimization and transformation by routing image URLs through Cloudinary's fetch API. This implementation maintains complete API compatibility while providing significant performance and cost benefits.

## Architecture

### Components

1. **CloudinaryGateway Module** (`lib/sparkline/image/cloudinary_gateway.ex`)
   - URL transformation logic
   - Configuration management
   - Telemetry instrumentation
   - Error handling

2. **Controller Integration** (`lib/sparkline_web/controllers/sparkline_analyze_controller.ex`)
   - Minimal integration point
   - Transparent URL transformation
   - Error propagation (no fallback)

3. **Configuration** (`config/runtime.exs`)
   - Environment variable based configuration
   - Feature flag support
   - Security settings

## Implementation Details

### URL Transformation

The gateway transforms original image URLs into Cloudinary fetch URLs:

```
Original: https://example.com/image.jpg
Transformed: https://res.cloudinary.com/{cloud_name}/image/fetch/w_2048,f_auto,q_auto/https%3A%2F%2Fexample.com%2Fimage.jpg
```

Key features:
- Proper URL encoding (double encoding for special characters)
- Safe transformation parameters (width limit, auto format/quality)
- HTTPS delivery by default
- Data URI pass-through (no transformation)

### Integration Point

The gateway integrates at a single point in the controller:

```elixir
# In ingest_and_analyze_image/2
transformed_source = case CloudinaryGateway.enabled?() do
  true when is_binary(image_source) ->
    case CloudinaryGateway.transform_url(image_source, request_id: input.request_id) do
      {:ok, cloudinary_url} -> cloudinary_url
      {:error, reason} -> {:cloudinary_error, reason}
    end
  false -> image_source
end
```

### Error Handling

The implementation follows a **no-fallback** policy:
- If Cloudinary transformation fails, the request fails
- No direct fetch fallback to maintain consistent behavior
- Clear error messages for debugging

Error codes:
- `cloudinary_not_configured` (503) - Missing cloud name configuration
- `image_gateway_failed` (502) - Transformation error

## Configuration

### Environment Variables

| Variable | Required | Default | Description |
|----------|----------|---------|-------------|
| `CLOUDINARY_CLOUD_NAME` | Yes* | - | Your Cloudinary cloud name |
| `CLOUDINARY_GATEWAY_ENABLED` | No | false | Enable/disable gateway |
| `CLOUDINARY_SECURE` | No | true | Use HTTPS for delivery |
| `CLOUDINARY_TRANSFORMATIONS` | No | w_2048,f_auto,q_auto | Default transformations |

*Required when gateway is enabled

### Example Configuration

```bash
# Production configuration
export CLOUDINARY_CLOUD_NAME="your-cloud-name"
export CLOUDINARY_GATEWAY_ENABLED="true"
export CLOUDINARY_SECURE="true"
export CLOUDINARY_TRANSFORMATIONS="w_2048,f_auto,q_auto"

# Development/testing
export CLOUDINARY_CLOUD_NAME="demo"
export CLOUDINARY_GATEWAY_ENABLED="true"
```

## Telemetry

The gateway emits comprehensive telemetry events:

### Events

- `[:sparkline, :cloudinary, :gateway, :transform, :start]` - Transformation started
- `[:sparkline, :cloudinary, :gateway, :transform, :stop]` - Transformation successful
- `[:sparkline, :cloudinary, :gateway, :transform, :error]` - Transformation failed
- `[:sparkline, :cloudinary, :gateway, :used]` - Gateway used for request
- `[:sparkline, :cloudinary, :gateway, :failed]` - Gateway error in controller

### Metadata

Events include:
- `request_id` - Correlation ID
- `original_url` - Original image URL
- `transformed_url` - Cloudinary URL
- `duration_ms` - Processing time
- `error` - Error details (if applicable)

## Security Considerations

1. **URL Validation**: All URLs go through existing security checks in `Sparkline.Image.Security`
2. **No Direct IP Access**: Cloudinary fetches on our behalf, adding a security layer
3. **Size Limits**: Cloudinary enforces its own size limits in addition to ours
4. **SSRF Protection**: Existing SSRF protections remain in place

## Performance Benefits

1. **CDN Delivery**: Images served from Cloudinary's global CDN
2. **Format Optimization**: Auto-conversion to optimal format (WebP/AVIF when supported)
3. **Quality Optimization**: Automatic quality adjustment for best size/quality ratio
4. **Bandwidth Savings**: Reduced image sizes mean faster downloads
5. **Caching**: Cloudinary caches transformed images

## Testing

### Unit Tests

Run the gateway tests:

```bash
mix test test/sparkline/image/cloudinary_gateway_test.exs
```

### Integration Testing

Use the provided test script:

```bash
./test_cloudinary_gateway.sh
```

This tests:
- Gateway enabled with various URLs
- Special character handling
- Gateway disabled (pass-through)
- Missing configuration handling

### Manual Testing

```bash
# Test with Cloudinary enabled
export CLOUDINARY_CLOUD_NAME="demo"
export CLOUDINARY_GATEWAY_ENABLED="true"

curl -X POST http://localhost:4002/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -d '{
    "image_url": "https://images.unsplash.com/photo-1506905925346-21bda4d32df4",
    "platform": "instagram"
  }'
```

## Monitoring

### Key Metrics

Monitor these metrics in production:

1. **Gateway Usage Rate**: `sparkline.cloudinary.gateway.used` events
2. **Transformation Errors**: `sparkline.cloudinary.gateway.failed` events
3. **Transformation Latency**: Duration from transform events
4. **Configuration Errors**: `cloudinary_not_configured` errors

### Dashboards

Create dashboards tracking:
- Gateway enabled/disabled ratio
- Error rates by type
- Transformation latency P50/P95/P99
- Top error reasons

## Rollback Plan

To disable the gateway in production:

```bash
# Immediate disable (no restart required with runtime.exs)
export CLOUDINARY_GATEWAY_ENABLED="false"

# Or unset the cloud name
unset CLOUDINARY_CLOUD_NAME
```

The system will immediately revert to direct image fetching.

## Future Enhancements

Potential improvements:
1. **Smart Routing**: Route only public images through Cloudinary
2. **Custom Transformations**: Per-platform transformation rules
3. **Cost Optimization**: Track and optimize Cloudinary usage
4. **Failover**: Multiple CDN providers for redundancy
5. **Preloading**: Warm Cloudinary cache for popular images

## Conclusion

The Cloudinary gateway implementation provides:
- ✅ Transparent integration with zero API changes
- ✅ Production-safe with proper error handling
- ✅ Comprehensive telemetry and monitoring
- ✅ Easy enable/disable via configuration
- ✅ Robust URL encoding and transformation
- ✅ No fallback policy for consistent behavior

The implementation is production-ready and can be deployed with confidence.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
