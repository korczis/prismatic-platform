# JWT API - Optional X-Workspace-ID Header

As of January 2026, the X-Workspace-ID header is **OPTIONAL** for JWT-authenticated endpoints. When not provided, the API automatically uses the user's default workspace (first available workspace).

## Endpoints Affected

The following JWT-authenticated endpoints now support optional X-Workspace-ID:

- `POST /api/v1/analyze_jwt` - Create analysis
- `GET /api/v1/analyses/:id` - Get analysis by ID
- `GET /api/v1/history` - Get analysis history
- `DELETE /api/v1/history/:id` - Delete analysis

## Behavior

### Without X-Workspace-ID Header (New Default)
When the X-Workspace-ID header is omitted, the API:
1. Fetches the user's workspace memberships
2. Uses the first available workspace
3. Returns an error if the user has no workspaces

### With X-Workspace-ID Header (Explicit)
When the X-Workspace-ID header is provided:
1. Uses the specified workspace
2. Validates user has access to that workspace
3. Returns an error if workspace doesn't exist or user lacks access

## Testing with curl

### Create Analysis (without X-Workspace-ID)
```bash
# Get JWT token (via login)
TOKEN="***REMOVED***-here"

# Create analysis - no X-Workspace-ID needed!
curl -X POST https://api.sparkline.app/api/v1/analyze_jwt?wait=false \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "This is amazing content to analyze!",
    "platform": "twitter"
  }'
```

### Get Analysis History (without X-Workspace-ID)
```bash
# Get recent analyses - no X-Workspace-ID needed!
curl -X GET https://api.sparkline.app/api/v1/history \
  -H "Authorization: Bearer $TOKEN"
```

### Get Specific Analysis (without X-Workspace-ID)
```bash
# Get analysis by ID - no X-Workspace-ID needed!
ANALYSIS_ID="abc123-def456-..."
curl -X GET "https://api.sparkline.app/api/v1/analyses/$ANALYSIS_ID" \
  -H "Authorization: Bearer $TOKEN"
```

## Testing with JavaScript/TypeScript

```typescript
// No need to track or pass workspace ID!
const headers = {
  'Authorization': `Bearer ${jwtToken}`,
  'Content-Type': 'application/json'
  // X-Workspace-ID header NOT needed anymore
};

// Create analysis
const response = await fetch('/api/v1/analyze_jwt?wait=false', {
  method: 'POST',
  headers,
  body: JSON.stringify({
    content: 'Amazing content to analyze',
    platform: 'twitter'
  })
});

// Get history
const history = await fetch('/api/v1/history', {
  method: 'GET',
  headers  // Just auth token needed
});

// Get specific analysis
const analysis = await fetch(`/api/v1/analyses/${analysisId}`, {
  method: 'GET',
  headers  // Just auth token needed
});
```

## Migration Guide

### Before (Required Header)
```javascript
// Old way - had to manage workspace ID
const headers = {
  'Authorization': `Bearer ${token}`,
  'X-Workspace-ID': workspaceId,  // ❌ Was required
  'Content-Type': 'application/json'
};
```

### After (Optional Header)
```javascript
// New way - just the token!
const headers = {
  'Authorization': `Bearer ${token}`,
  'Content-Type': 'application/json'
  // ✅ X-Workspace-ID is optional
};
```

## Error Handling

### User Has No Workspaces
```json
{
  "error": {
    "code": "bad_request",
    "message": "User has no workspaces. Please create or join a workspace first."
  }
}
```

### Invalid Workspace ID (when explicitly provided)
```json
{
  "error": {
    "code": "not_found",
    "message": "Workspace not found"
  }
}
```

### No Access to Workspace (when explicitly provided)
```json
{
  "error": {
    "code": "forbidden",
    "message": "User is not a member of this workspace"
  }
}
```

## Swagger/OpenAPI Updates

The OpenAPI specification has been updated to mark the X-Workspace-ID header as optional:

```yaml
parameters:
  - name: X-Workspace-ID
    in: header
    required: false  # Changed from true
    description: Optional workspace ID. If not provided, uses user's default workspace.
    schema:
      type: string
      format: uuid
```

## Benefits

1. **Simplified Integration**: No need to manage workspace IDs in client code
2. **Better UX**: Users with single workspace don't need to specify it
3. **Backwards Compatible**: Existing code with X-Workspace-ID still works
4. **Cleaner Code**: Fewer headers to manage in API calls

## Implementation Details

The implementation uses a fallback mechanism in the `analysis_controller.ex`:

1. Check for X-Workspace-ID header
2. If present, use it (existing behavior)
3. If missing, query user's workspaces via `Sparkline.Workspace.list_user_workspaces/1`
4. Use the first available workspace
5. Return error if user has no workspaces

This change maintains full backwards compatibility while significantly simplifying the API for common use cases.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
