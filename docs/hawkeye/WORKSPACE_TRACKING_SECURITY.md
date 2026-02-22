# Workspace Tracking Key Security Model

## Overview

The Hawkeye visitor intelligence system implements workspace-specific tracking key authentication to secure the public beacon endpoints while maintaining isolation between different workspaces.

## Security Architecture

### Authentication Flow

```
Client Request → X-Hawkeye-Key Header → TrackingKeyAuth Plug → Database Validation → Workspace Assignment
```

### Key Components

1. **Database Schema**: `workspace_tracking_keys` table stores encrypted tracking keys
2. **TrackingKeyAuth Plug**: Validates keys and assigns workspace context
3. **Rate Limiting**: Per-workspace rate limits prevent abuse
4. **Usage Tracking**: `last_used_at` timestamp for monitoring and cleanup

## Implementation Details

### Database Schema

```sql
CREATE TABLE workspace_tracking_keys (
  id SERIAL PRIMARY KEY,
  workspace_id VARCHAR NOT NULL,
  tracking_key VARCHAR NOT NULL UNIQUE,
  name VARCHAR,
  active BOOLEAN DEFAULT true,
  last_used_at TIMESTAMP,
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW()
);
```

### Authentication Methods

1. **Header Authentication** (Preferred)
   ```
   X-Hawkeye-Key: <workspace_tracking_key>
   ```

2. **Query Parameter** (Fallback for pixel tracking)
   ```
   /beacon/pixel?hawkeye_key=<workspace_tracking_key>
   ```

### Pipeline Integration

```elixir
pipeline :visitor_intelligence_api do
  plug :accepts, ["json"]
  plug TrackingKeyAuth          # Authenticates and sets workspace_id
  plug VisitorIntelligenceRateLimit  # Rate limits per workspace
end
```

## Key Management

### Creating Keys

```bash
# Via Mix task
mix tracking_keys.manage create --workspace-id "my-workspace" --name "Production"

# Via Elixir
{:ok, key} = TrackingKeys.create_tracking_key(%{
  workspace_id: "my-workspace",
  name: "Production Key"
})
```

### Key Rotation

```bash
# Rotate key (creates new, deactivates old)
mix tracking_keys.manage rotate --key-id 123

# Keep old key active during transition
mix tracking_keys.manage rotate --key-id 123 --keep-old
```

### Monitoring

```bash
# View workspace statistics
mix tracking_keys.manage stats --workspace-id "my-workspace"

# List all keys
mix tracking_keys.manage list --workspace-id "my-workspace"

# Clean up unused keys
mix tracking_keys.manage cleanup --days 90
```

## Security Features

### 1. Workspace Isolation
- Each tracking key is bound to a specific workspace
- Events are automatically tagged with `workspace_id`
- No cross-workspace data access

### 2. Key Validation
- Database lookup for every request
- Active/inactive status checking
- Cryptographically secure key generation (48 chars)

### 3. Rate Limiting
- Applied after authentication
- Per-workspace limits
- Prevents single workspace from monopolizing resources

### 4. Usage Tracking
- `last_used_at` timestamp updated asynchronously
- Identifies inactive keys for cleanup
- Audit trail for security analysis

### 5. CORS Support
- `X-Hawkeye-Key` header included in CORS allowed headers
- Supports preflight OPTIONS requests
- Cross-origin beacon requests properly handled

## Client Implementation

### JavaScript SDK

```javascript
// Initialize tracker with workspace key
const tracker = new HawkeyeTracker({
  apiKey: 'YOUR_WORKSPACE_TRACKING_KEY',
  endpoint: 'https://api.example.com/api/v1/visitor-intelligence'
});

// Events automatically include authentication
tracker.track('pageview', {
  url: window.location.href,
  title: document.title
});
```

### Direct API Call

```javascript
fetch('https://api.example.com/api/v1/visitor-intelligence/beacon', {
  method: 'POST',
  headers: {
    'Content-Type': 'application/json',
    'X-Hawkeye-Key': 'YOUR_WORKSPACE_TRACKING_KEY'
  },
  body: JSON.stringify({
    visitor_id: 'v_123',
    event_type: 'pageview',
    url: window.location.href
  })
});
```

### Pixel Tracking

```html
<img src="https://api.example.com/api/v1/visitor-intelligence/beacon/pixel?hawkeye_key=YOUR_KEY&vid=v_123"
     width="1" height="1" style="display:none" />
```

## Error Handling

### Authentication Failures

| Status Code | Reason | Response |
|------------|--------|----------|
| 401 | Missing key | `{"error": "Unauthorized", "message": "Valid tracking key required"}` |
| 401 | Invalid key | `{"error": "Unauthorized", "message": "Valid tracking key required"}` |
| 401 | Inactive key | `{"error": "Unauthorized", "message": "Valid tracking key required"}` |

### Development Mode

During development, authentication can be bypassed:

```elixir
# In config/dev.exs
config :prismatic, :environment, :dev

# In router pipeline
plug TrackingKeyAuth, bypass_in_dev: true
```

This assigns a default `workspace_id: "dev-workspace"` for testing.

## Best Practices

1. **Key Storage**
   - Store keys in environment variables
   - Never commit keys to version control
   - Use different keys for dev/staging/production

2. **Key Rotation**
   - Rotate keys regularly (quarterly recommended)
   - Use overlap period when rotating production keys
   - Monitor usage of old keys before deactivation

3. **Monitoring**
   - Set up alerts for authentication failures
   - Monitor rate limit violations per workspace
   - Track key usage patterns for anomalies

4. **Testing**
   - Use separate workspace for testing
   - Implement retry logic for network failures
   - Handle 401 errors gracefully in client code

## Migration Guide

For existing implementations without authentication:

1. **Phase 1**: Deploy authentication code (backward compatible)
   - Deploy TrackingKeyAuth plug with bypass option
   - Monitor unauthenticated requests

2. **Phase 2**: Create and distribute keys
   - Generate tracking keys for each workspace
   - Update client implementations with keys
   - Monitor adoption rate

3. **Phase 3**: Enforce authentication
   - Remove bypass option
   - Monitor for authentication failures
   - Support clients during transition

4. **Phase 4**: Cleanup
   - Deactivate unused keys
   - Remove legacy code paths
   - Document final implementation

## Security Considerations

1. **Key Generation**: Uses cryptographically secure random generation
2. **Database Security**: Keys stored with proper indexing and constraints
3. **Transport Security**: HTTPS required for production
4. **Rate Limiting**: Prevents abuse and DDoS attacks
5. **Audit Trail**: All key usage is logged for security analysis

## Support

For issues or questions regarding workspace tracking key authentication:

1. Check key status: `mix tracking_keys.manage list --workspace-id "your-workspace"`
2. Verify authentication: Check for `X-Hawkeye-Key` header in requests
3. Review logs: Authentication failures are logged with details
4. Contact support with workspace ID and timestamp for investigation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
