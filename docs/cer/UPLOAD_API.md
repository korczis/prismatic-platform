# CER Report Upload API

**Endpoint**: `POST /api/cer/reports/upload`

Upload CER audit reports from local execution to Fly.io backend for centralized storage and querying.

## Purpose

This endpoint allows local `mix cer.audit` executions to optionally upload generated HTML+JSON reports to the backend database. Upload is controlled by `CER_UPLOAD_ENABLED=true` environment variable.

## Authentication

**Bearer Token** authentication via `Authorization` header.

```
Authorization: Bearer <CER_UPLOAD_API_KEY>
```

The API key must match the `CER_UPLOAD_API_KEY` environment variable configured on the server.

## Request

### Headers

| Header | Required | Description |
|--------|----------|-------------|
| `Content-Type` | Yes | Must be `application/json` |
| `Authorization` | Yes | `Bearer <CER_UPLOAD_API_KEY>` |

### Payload

```json
{
  "case_id": "20251208T182533-SUP-60779713",
  "ico": "60779713",
  "audit_type": "supplier_vetting",
  "depth": "comprehensive",
  "metadata": {
    "risk_level": "critical",
    "risk_score": 0.75,
    "compliant": false,
    "company_name": "Example s.r.o.",
    "beneficial_owners_count": 3,
    "legal_issues_count": 2
  },
  "html_report": "<html><body>...</body></html>",
  "json_report": {
    "summary": "Critical risk supplier",
    "recommendations": ["Immediate review required"]
  }
}
```

### Required Fields

| Field | Type | Description |
|-------|------|-------------|
| `case_id` | String | Unique audit case identifier (max 255 chars) |
| `audit_type` | String | `"supplier_vetting"` or `"employee_screening"` |
| `html_report` | String | Complete HTML report content |
| `metadata` | Object | Metadata object (can be empty `{}`) |

### Optional Fields

| Field | Type | Description |
|-------|------|-------------|
| `ico` | String | Czech business identifier (8 digits) |
| `depth` | String | Analysis depth: `"basic"`, `"standard"`, or `"comprehensive"` |
| `json_report` | Object | Structured JSON data from audit |

## Responses

### ✅ Success (201 Created)

Upload successful, report created in database.

```json
{
  "status": "success",
  "report_id": "550e8400-e29b-41d4-a716-446655440000",
  "case_id": "20251208T182533-SUP-60779713",
  "uploaded_at": "2025-12-08T18:25:33Z"
}
```

### ❌ 401 Unauthorized - Missing Authorization Header

```json
{
  "status": "error",
  "error": "unauthorized",
  "message": "Missing Authorization header. Expected: Authorization: Bearer <token>"
}
```

### ❌ 401 Unauthorized - Invalid Token

```json
{
  "status": "error",
  "error": "unauthorized",
  "message": "Invalid API key"
}
```

### ❌ 401 Unauthorized - Invalid Format

Request sent with non-Bearer authentication (e.g., Basic auth):

```json
{
  "status": "error",
  "error": "unauthorized",
  "message": "Invalid Authorization format. Expected: Authorization: Bearer <token>"
}
```

### ❌ 422 Unprocessable Entity - Missing Required Fields

```json
{
  "status": "error",
  "error": "unprocessable_entity",
  "message": "Missing required fields: case_id, audit_type"
}
```

### ❌ 422 Unprocessable Entity - Duplicate case_id

Report with same `case_id` already exists:

```json
{
  "status": "error",
  "error": "unprocessable_entity",
  "message": "Report with this case_id already exists"
}
```

### ❌ 422 Unprocessable Entity - Invalid ICO Format

ICO must be exactly 8 digits:

```json
{
  "status": "error",
  "error": "unprocessable_entity",
  "message": "ico must be 8 digits"
}
```

### ❌ 500 Internal Server Error

Server error during processing:

```json
{
  "status": "error",
  "error": "internal_server_error",
  "message": "An internal error occurred"
}
```

## Example Usage

### cURL

```bash
# Successful upload
curl -X POST https://prismatic-prod.fly.dev/api/cer/reports/upload \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ***REMOVED***" \
  -d '{
    "case_id": "20251208T182533-SUP-60779713",
    "ico": "60779713",
    "audit_type": "supplier_vetting",
    "depth": "comprehensive",
    "metadata": {
      "risk_level": "critical",
      "risk_score": 0.75,
      "compliant": false,
      "company_name": "Example s.r.o."
    },
    "html_report": "<html><body><h1>Supplier Vetting Report</h1></body></html>",
    "json_report": {
      "summary": "Critical risk supplier",
      "recommendations": ["Immediate review required"]
    }
  }'
```

### HTTPie

```bash
http POST https://prismatic-prod.fly.dev/api/cer/reports/upload \
  Authorization:"Bearer ***REMOVED***" \
  case_id="20251208T182533-SUP-60779713" \
  ico="60779713" \
  audit_type="supplier_vetting" \
  depth="comprehensive" \
  metadata:='{"risk_level": "critical", "risk_score": 0.75, "compliant": false}' \
  html_report="<html>...</html>" \
  json_report:='{"summary": "Critical risk"}'
```

### Elixir (Req)

```elixir
upload_api_key = System.get_env("CER_UPLOAD_API_KEY")

payload = %{
  case_id: "20251208T182533-SUP-60779713",
  ico: "60779713",
  audit_type: "supplier_vetting",
  depth: "comprehensive",
  metadata: %{
    risk_level: "critical",
    risk_score: 0.75,
    compliant: false,
    company_name: "Example s.r.o."
  },
  html_report: "<html>...</html>",
  json_report: %{
    summary: "Critical risk supplier",
    recommendations: ["Immediate review required"]
  }
}

case Req.post("https://prismatic-prod.fly.dev/api/cer/reports/upload",
  json: payload,
  headers: [{"authorization", "Bearer #{upload_api_key}"}]
) do
  {:ok, %{status: 201, body: body}} ->
    IO.puts("Upload successful: #{body["report_id"]}")

  {:ok, %{status: 401}} ->
    IO.puts("Authentication failed - check CER_UPLOAD_API_KEY")

  {:ok, %{status: 422, body: body}} ->
    IO.puts("Validation error: #{body["message"]}")

  {:error, reason} ->
    IO.puts("Network error: #{inspect(reason)}")
end
```

## Environment Configuration

### Backend (Fly.io)

Set the upload API key as a secret:

```bash
fly secrets set CER_UPLOAD_API_KEY="your-secure-api-key-here" --app prismatic-prod
```

### Local Client

Enable upload and configure API key:

```bash
# .env
CER_UPLOAD_ENABLED=true
CER_UPLOAD_API_KEY=your-secure-api-key-here
CER_UPLOAD_URL=https://prismatic-prod.fly.dev/api/cer/reports/upload
```

## Integration with mix cer.audit

When `CER_UPLOAD_ENABLED=true`, the audit command will automatically attempt to upload reports after generation:

```bash
# Audit with automatic upload
CER_UPLOAD_ENABLED=true mix cer.audit supplier 60779713

# Output:
# ✅ Audit complete: 20251208T182533-SUP-60779713
# ✅ Report generated: cer_reports/20251208T182533-SUP-60779713.html
# 📤 Uploading to backend...
# ✅ Upload successful: report_id=550e8400-...
```

**Important**: Upload failure does NOT fail the audit. If upload fails, a warning is logged and the audit continues:

```bash
# Upload failure example
⚠️  Upload failed: 401 Unauthorized - Invalid API key
⚠️  Report saved locally: cer_reports/20251208T182533-SUP-60779713.html
✅ Audit completed successfully
```

## Security Considerations

1. **API Key Rotation**: Regularly rotate `CER_UPLOAD_API_KEY` for security.
2. **HTTPS Only**: All requests must use HTTPS in production.
3. **Key Storage**: Never commit API keys to version control.
4. **Minimal Permissions**: Upload API key only grants write access to reports endpoint.

## Rate Limiting

This endpoint is NOT rate-limited, as uploads are infrequent and come from trusted local execution environments. If abuse is detected, rate limiting can be added via the existing `CerRateLimiter` plug.

## Troubleshooting

### Upload fails with 401

- Verify `CER_UPLOAD_API_KEY` matches on both client and server
- Check Authorization header format: `Bearer <key>` (case-insensitive)
- Ensure no extra whitespace in the token

### Upload fails with 422 - Missing fields

- Verify all required fields are present: `case_id`, `audit_type`, `html_report`, `metadata`
- Ensure `metadata` is an object, not `null`

### Upload fails with 422 - Duplicate case_id

- Report with this `case_id` already exists in database
- Use a different `case_id` or delete the existing report first

### Upload succeeds but report not found in database

- Check database connection on backend
- Verify `cer_reports` table exists: `mix ecto.migrate`
- Check backend logs for errors

## Related Documentation

- [CER Compliance Platform](../../apps/prismatic_cer/CLAUDE.md) - Main CER documentation
- [CER Vetting API](../../apps/prismatic_cer/CLAUDE.md#quick-start) - Other CER API endpoints
- [Migration Guide](../../apps/prismatic_cer/priv/repo/migrations/20251208000001_create_cer_reports.exs) - Database schema

---

**Last Updated**: 2025-12-08
**Version**: 1.0.0
**Author**: ARCHER SUPREME CER Phase 2 Implementation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
