# OpenAPI Response Format Fix Implementation

## Confirmed Issue
- **41 instances** of incorrect response format across 6 controllers
- Using keyword lists `[ok: {...}]` instead of maps `%{200 => {...}}`
- This causes OpenApiSpex to fail JSON serialization, leaking Elixir structs

## Affected Files (Priority Order)

1. `lib/sparkline_web/controllers/api/v1/billing_controller.ex` - 15 operations
2. `lib/sparkline_web/controllers/api/v1/auth_controller.ex` - 8 operations
3. `lib/sparkline_web/controllers/api/v1/user_controller.ex` - 5 operations
4. `lib/sparkline_web/controllers/api/v1/analysis_controller.ex` - 6 operations
5. `lib/sparkline_web/controllers/api/v1/dev_controller.ex` - 4 operations
6. `lib/sparkline_web/controllers/api/v1/dev/billing_sandbox_controller.ex` - 3 operations

## Fix Pattern

### Replace This (INCORRECT):
```elixir
operation :operation_name,
  summary: "...",
  responses: [
    ok: {"Description", "application/json", SchemaRef},
    not_found: {"Description", "application/json", ErrorRef},
    unauthorized: {"Description", "application/json", ErrorRef}
  ]
```

### With This (CORRECT):
```elixir
operation :operation_name,
  summary: "...",
  responses: %{
    200 => {"Description", "application/json", SchemaRef},
    404 => {"Description", "application/json", ErrorRef},
    401 => {"Description", "application/json", ErrorRef}
  }
```

## Status Code Mappings

| Atom | HTTP Code | Description |
|------|-----------|-------------|
| `:ok` | `200` | Success |
| `:created` | `201` | Resource created |
| `:accepted` | `202` | Accepted for processing |
| `:no_content` | `204` | Success with no content |
| `:bad_request` | `400` | Bad request |
| `:unauthorized` | `401` | Authentication required |
| `:payment_required` | `402` | Payment required |
| `:forbidden` | `403` | Access forbidden |
| `:not_found` | `404` | Resource not found |
| `:conflict` | `409` | Resource conflict |
| `:unprocessable_entity` | `422` | Validation error |
| `:internal_server_error` | `500` | Server error |

## Automated Fix Script

```bash
#!/bin/bash
# fix_responses.sh

# Backup original files
for file in lib/sparkline_web/controllers/api/v1/*.ex; do
  cp "$file" "$file.backup"
done

# Fix billing_controller.ex
sed -i '' 's/responses: \[/responses: %{/' lib/sparkline_web/controllers/api/v1/billing_controller.ex
sed -i '' 's/ok: /200 => /' lib/sparkline_web/controllers/api/v1/billing_controller.ex
sed -i '' 's/not_found: /404 => /' lib/sparkline_web/controllers/api/v1/billing_controller.ex
sed -i '' 's/unauthorized: /401 => /' lib/sparkline_web/controllers/api/v1/billing_controller.ex
sed -i '' 's/payment_required: /402 => /' lib/sparkline_web/controllers/api/v1/billing_controller.ex
sed -i '' 's/unprocessable_entity: /422 => /' lib/sparkline_web/controllers/api/v1/billing_controller.ex
sed -i '' 's/no_content: /204 => /' lib/sparkline_web/controllers/api/v1/billing_controller.ex
sed -i '' 's/\],$/},/' lib/sparkline_web/controllers/api/v1/billing_controller.ex

# Repeat for other controllers...
```

## Verification Commands

```bash
# 1. Check for remaining keyword list responses
grep -r "responses: \[" lib/sparkline_web/controllers/

# 2. Start server and test OpenAPI JSON
mix phx.server
curl -s http://localhost:4000/api/openapi | jq . > openapi.json

# 3. Verify no struct contamination
grep "__struct__" openapi.json

# 4. Test Swagger UI
open http://localhost:4000/api/swaggerui
```

## Testing Checklist

- [ ] All controllers updated to use map format
- [ ] OpenAPI JSON generates without errors
- [ ] No "__struct__" fields in generated JSON
- [ ] Swagger UI loads without JavaScript errors
- [ ] All endpoints visible in Swagger UI
- [ ] "Try it out" functionality works
- [ ] Existing API tests still pass

## Manual Fix Example (billing_controller.ex)

```elixir
# Before
operation :subscription,
  responses: [
    ok: {"Subscription details", "application/json",
        %OpenApiSpex.Reference{"$ref": "#/components/schemas/SubscriptionResponse"}},
    not_found: {"No subscription found", "application/json",
               %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}}
  ]

# After
operation :subscription,
  responses: %{
    200 => {"Subscription details", "application/json",
            %OpenApiSpex.Reference{"$ref": "#/components/schemas/SubscriptionResponse"}},
    404 => {"No subscription found", "application/json",
            %OpenApiSpex.Reference{"$ref": "#/components/schemas/ErrorResponse"}}
  }
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
