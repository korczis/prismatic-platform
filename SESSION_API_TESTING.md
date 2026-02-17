# Session API Testing Guide

This guide explains how to test the Guest User Session API endpoints.

## Quick Start

1. **Start the Phoenix server:**
   ```bash
   mix phx.server
   ```

2. **Run the test scripts:**
   ```bash
   # Using curl (recommended)
   ./test_session_api.sh

   # Using wget (alternative)
   ./test_session_api_wget.sh
   ```

## API Endpoints

| Method | Endpoint | Description |
|--------|----------|-------------|
| `GET` | `/api/session` | Get current session information |
| `POST` | `/api/session/guest` | Create a guest session |
| `DELETE` | `/api/session` | Destroy current session |

## Manual Testing

### Get Current Session
```bash
curl -H "Content-Type: application/json" \
     http://localhost:4000/api/session
```

**Expected Response:**
```json
{
  "user": {
    "id": "00000000-0000-0000-0000-000000000001",
    "email": "guest@prismatic.local",
    "confirmed_at": "2025-01-02T10:00:00Z",
    "guest": true
  },
  "guest": true,
  "session_active": false,
  "timestamp": "2025-01-02T10:00:00Z"
}
```

### Create Guest Session
```bash
curl -X POST \
     -H "Content-Type: application/json" \
     http://localhost:4000/api/session/guest
```

**Expected Response:**
```json
{
  "user": {
    "id": "00000000-0000-0000-0000-000000000001",
    "email": "guest@prismatic.local",
    "confirmed_at": "2025-01-02T10:00:00Z",
    "guest": true
  },
  "guest": true,
  "message": "Guest session created successfully",
  "timestamp": "2025-01-02T10:00:00Z"
}
```

### Destroy Session
```bash
curl -X DELETE \
     -H "Content-Type: application/json" \
     http://localhost:4000/api/session
```

**Expected Response:**
```json
{
  "message": "Session destroyed successfully",
  "guest": true,
  "session_active": false,
  "timestamp": "2025-01-02T10:00:00Z"
}
```

## SwaggerUI Documentation

Once the server is running, you can access interactive API documentation:

- **OpenAPI Specification**: http://localhost:4000/api/openapi
- **SwaggerUI Interface**: http://localhost:4000/swaggerui

The SwaggerUI provides an interactive interface to test all API endpoints with proper request/response examples.

## Guest User Details

The guest user is automatically created during database seeding with:

- **ID**: `00000000-0000-0000-0000-000000000001` (stable UUID)
- **Email**: `guest@prismatic.local`
- **Password**: None (cannot login directly)
- **Purpose**: Transparent fallback for unauthenticated sessions

## Behavior

1. **No Authentication**: When no user token is present, the system automatically assigns the guest user
2. **Transparent Assignment**: All LiveView and API endpoints receive `current_user` and `guest?` assigns
3. **Session Management**: API endpoints allow explicit guest session creation and destruction
4. **Idempotent Seeding**: Guest user is created idempotently during `mix ecto.setup` or `mix run priv/repo/seeds.exs`

## Error Handling

- **Guest User Missing**: If guest user is not in database, a fallback user struct is used
- **Invalid Tokens**: Invalid session tokens are cleared and guest user is assigned
- **Server Errors**: Test scripts provide clear error messages and status codes

## Testing in Production

For production environments, replace `localhost:4000` with your domain:

```bash
./test_session_api.sh https://your-domain.com
./test_session_api_wget.sh https://your-domain.com
```

## Dependencies

- **curl**: Required for `test_session_api.sh`
- **wget**: Required for `test_session_api_wget.sh`
- **jq**: Optional, for pretty JSON formatting

Install missing dependencies:
```bash
# macOS
brew install curl wget jq

# Ubuntu/Debian
apt-get install curl wget jq
```

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
