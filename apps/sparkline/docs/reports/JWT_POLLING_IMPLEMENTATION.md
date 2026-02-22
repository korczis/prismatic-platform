# JWT Polling Endpoint Implementation

## Summary

Implemented a JWT-based polling endpoint for Lovable integration that resolves the authentication mismatch between JWT creation and API key polling.

## Implementation Details

### New Endpoint
- **Route**: `GET /api/v1/analyses/:id`
- **Authentication**: JWT Bearer token
- **Required Header**: `X-Workspace-ID`

### Files Modified

1. **Router** (`lib/sparkline_web/router.ex`)
   - Added route in JWT auth pipeline (line 308)

2. **Controller** (`lib/sparkline_web/controllers/api/v1/analysis_controller.ex`)
   - Added `show_jwt/2` function (lines 464-500)
   - Added OpenAPI operation spec (lines 408-445)
   - Mirrors create_jwt authentication exactly

3. **Tests** (`test/sparkline_web/controllers/api/v1/analysis_jwt_polling_test.exs`)
   - Comprehensive test suite with 13 passing tests
   - Tests all authentication scenarios and edge cases

## Usage Examples for Lovable

### 1. Create Analysis (Existing)
```bash
curl -X POST https://sparkline-staging.fly.dev/api/v1/analyze_jwt \
  -H "Authorization: Bearer <JWT_TOKEN>" \
  -H "X-Workspace-ID: <WORKSPACE_UUID>" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Check out our new product launch! 🚀"
  }'
```

Response:
```json
{
  "data": {
    "id": "550e8400-e29b-41d4-a716-446655440000",
    "permalink": "https://sparkline-staging.fly.dev/analyses/550e8400-e29b-41d4-a716-446655440000",
    "status": "pending"
  }
}
```

### 2. Poll for Result (NEW)
```bash
curl -X GET https://sparkline-staging.fly.dev/api/v1/analyses/550e8400-e29b-41d4-a716-446655440000 \
  -H "Authorization: Bearer <JWT_TOKEN>" \
  -H "X-Workspace-ID: <WORKSPACE_UUID>"
```

Response (Processing):
```json
{
  "data": {
    "id": "550e8400-e29b-41d4-a716-446655440000",
    "status": "processing",
    "input": {
      "type": "text",
      "content": "Check out our new product launch! 🚀"
    },
    "result": null
  }
}
```

Response (Completed):
```json
{
  "data": {
    "id": "550e8400-e29b-41d4-a716-446655440000",
    "status": "completed",
    "input": {
      "type": "text",
      "content": "Check out our new product launch! 🚀"
    },
    "result": {
      "content_analysis": {
        "quality_score": 85,
        "sentiment": "positive"
      },
      "recommendations": [
        "Add specific product details",
        "Include call-to-action"
      ]
    }
  }
}
```

## Key Features

1. **Consistent Authentication**: Both creation and polling use JWT + X-Workspace-ID header
2. **Automatic API Key Provisioning**: Self-healing mechanism creates API keys when needed
3. **Workspace Validation**: Ensures users can only access analyses from their workspaces
4. **Same Response Format**: Returns identical response structure as API key endpoint

## Error Handling

| Status | Description | Example |
|--------|-------------|---------|
| 200 | Success | Analysis retrieved |
| 400 | Bad Request | Missing/invalid X-Workspace-ID header |
| 401 | Unauthorized | Invalid/missing JWT |
| 403 | Forbidden | User not member of workspace |
| 404 | Not Found | Analysis or workspace not found |

## Migration Guide for Lovable

### Current Implementation (API Key Polling)
```javascript
// Create with JWT
const response = await fetch('/api/v1/analyze_jwt', {
  headers: {
    'Authorization': `Bearer ${jwt}`,
    'X-Workspace-ID': workspaceId
  },
  body: JSON.stringify({ content })
});
const { id } = await response.json();

// Poll with API key (MISMATCH!)
const result = await fetch(`/api/v1/analyses/${id}`, {
  headers: {
    'Authorization': `Bearer ${apiKey}` // Different auth!
  }
});
```

### New Implementation (JWT Polling)
```javascript
// Create with JWT
const response = await fetch('/api/v1/analyze_jwt', {
  headers: {
    'Authorization': `Bearer ${jwt}`,
    'X-Workspace-ID': workspaceId
  },
  body: JSON.stringify({ content })
});
const { id } = await response.json();

// Poll with JWT (CONSISTENT!)
const result = await fetch(`/api/v1/analyses/${id}`, {
  headers: {
    'Authorization': `Bearer ${jwt}`,     // Same auth!
    'X-Workspace-ID': workspaceId         // Same header!
  }
});
```

## Testing

Run the test suite:
```bash
mix test test/sparkline_web/controllers/api/v1/analysis_jwt_polling_test.exs
```

Test coverage:
- ✅ Successful retrieval with valid JWT and workspace
- ✅ 400 when X-Workspace-ID header missing
- ✅ 400 when X-Workspace-ID invalid UUID
- ✅ 401 when JWT missing
- ✅ 401 when JWT invalid
- ✅ 403 when user not workspace member
- ✅ 404 when workspace doesn't exist
- ✅ 404 when analysis doesn't exist
- ✅ 404 when analysis belongs to different workspace
- ✅ Invalid analysis ID format handling
- ✅ Auto-provisions API key when needed
- ✅ Supports different analysis statuses (pending/processing/completed)
- ✅ Header case-insensitivity

## Deployment

This is ready for deployment to staging:

1. The implementation is backward-compatible (existing API key endpoints unchanged)
2. Zero impact on existing clients using API keys
3. Self-healing mechanisms prevent errors from missing API keys
4. Comprehensive test coverage ensures reliability

## Next Steps for Lovable

1. Update client code to use new JWT polling endpoint
2. Test in staging environment
3. Remove API key management code from frontend
4. Deploy to production once validated

## Technical Notes

- The endpoint reuses existing `show` logic to avoid code duplication
- Workspace validation mirrors `create_jwt` exactly for consistency
- Auto-provisioning prevents 409 errors when API keys don't exist
- Response format is identical to API key endpoint for easy migration

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
