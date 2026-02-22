# Dev/Staging Credit Grant Endpoint

## Overview

A development/staging-only endpoint has been added to enable non-developers to grant test credits through Swagger UI for complete testing workflows without terminal access.

## Endpoint Details

### API Specification

```
POST /api/v1/dev/credits/grant
```

**Authentication**: Bearer JWT Token (required)

**Request Body**:
```json
{
  "amount": 100,
  "note": "Optional note for the credit grant"
}
```

**Response**:
```json
{
  "data": {
    "granted": 100,
    "balance": 250,
    "workspace_id": "550e8400-e29b-41d4-a716-446655440000",
    "message": "Test credits granted successfully"
  }
}
```

## Complete Testing Workflow

Non-developers can now complete the full testing workflow through Swagger UI:

1. **Login** → `POST /api/v1/auth/login`
   - Get JWT token

2. **Grant Credits** → `POST /api/v1/dev/credits/grant`
   - Add test credits to workspace

3. **Analyze** → `POST /api/v1/analyze`
   - Use credits for analysis testing

## Production Safety Mechanisms

This endpoint has **multiple layers of production safety**:

### 1. Router-Level Environment Check
```elixir
# Only routes in dev/staging/test environments
if Application.compile_env(:sparkline, :environment, :dev) in [:dev, :staging, :test] do
  # Route definition
end
```

### 2. Controller-Level Environment Guard
```elixir
plug :enforce_environment_safety when action in [:grant]

defp enforce_environment_safety(conn, _opts) do
  case Application.get_env(:sparkline, :environment, :dev) do
    :dev -> conn
    :staging -> conn
    :test -> conn
    _ -> # Block with 403 Forbidden
  end
end
```

### 3. Clear Error Messages
If someone attempts to access this endpoint in production:
```json
{
  "error": {
    "message": "This endpoint is not available in production environment",
    "code": "production_protection",
    "environment": "production",
    "description": "This is a development/staging-only endpoint for testing purposes"
  }
}
```

## Implementation Files

### Created Files
1. **Controller**: `lib/sparkline_web/controllers/api/v1/dev/credits_controller.ex`
   - Implements the credit grant logic with environment safety
   - Integrates with existing billing/ledger system
   - Includes comprehensive audit logging

2. **Schemas**: `lib/sparkline_web/schemas/dev/credit_grant_schemas.ex`
   - OpenAPI schema definitions for request/response
   - Proper validation rules (amount: 1-10000)

3. **Tests**: `test/sparkline_web/controllers/api/v1/dev/credits_controller_test.exs`
   - Comprehensive test coverage
   - Environment safety verification

### Modified Files
1. **Router**: `lib/sparkline_web/router.ex`
   - Added new route with environment protection
   - Uses JWT authentication with workspace loading

## Features

### Credit Management
- Grants credits directly to authenticated user's workspace
- Integrates with existing `CreditLedgerRepository`
- Creates proper audit trail with transaction records
- Returns current balance after grant

### Request Validation
- Accepts integer amounts (1-10000)
- Handles string amounts with parsing
- Optional note field for documentation
- Clear error messages for invalid inputs

### Audit Trail
- All grants logged with timestamp
- Includes user ID and workspace ID
- Environment tracking (dev/staging)
- Reference type: "dev_grant" for easy filtering

## Testing in Swagger UI

1. Navigate to: `http://localhost:4000/api/swaggerui`
2. Find the endpoint under "Development Tools" tag
3. Click "Try it out"
4. Authenticate with Bearer token
5. Enter amount (e.g., 100)
6. Optionally add a note
7. Execute request
8. Check response for new balance

## Security Considerations

- **JWT Authentication Required**: No anonymous access
- **Workspace Context**: Credits tied to authenticated user's workspace
- **Environment Restricted**: Never accessible in production
- **Audit Logging**: All grants tracked for accountability
- **Amount Limits**: Max 10,000 credits per grant

## Usage Examples

### Basic Grant
```bash
curl -X POST http://localhost:4000/api/v1/dev/credits/grant \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"amount": 100}'
```

### Grant with Note
```bash
curl -X POST http://localhost:4000/api/v1/dev/credits/grant \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"amount": 500, "note": "Testing vision analysis workflow"}'
```

## Monitoring

All credit grants are logged with INFO level:
```
[DEV_CREDIT_GRANT] Granted 100 credits to workspace 550e8400...
  workspace_id: 550e8400-e29b-41d4-a716-446655440000
  amount: 100
  new_balance: 250
  user_id: 123e4567-e89b-12d3-a456-426614174000
  environment: dev
```

## Future Enhancements

Potential improvements for future iterations:
1. Rate limiting per user/workspace
2. Daily/monthly grant limits
3. Admin approval for large amounts
4. Credit expiration for test credits
5. Separate test credit pool from production credits

## Acceptance Criteria Met

✅ Non-developers can complete full testing workflow in Swagger UI
✅ Endpoint only accessible in dev/staging environments
✅ Production environment fully protected (multiple safety layers)
✅ Credits properly added to user's workspace
✅ Analysis endpoints work after credit grant
✅ Clear OpenAPI documentation with warnings
✅ Comprehensive test coverage including safety tests

---

This implementation enables efficient testing workflows while maintaining absolute production safety through multiple protection layers.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
