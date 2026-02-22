# Testing CER Upload API

**Test Suite**: `test/prismatic_web/controllers/api/cer_controller_upload_test.exs`

This document describes how to run and troubleshoot tests for the CER report upload endpoint.

## Quick Start

### 1. Run Database Migrations

First time setup - create the `cer_reports` table:

```bash
MIX_ENV=test mix ecto.migrate
```

This will run all migrations including the CER reports table creation.

### 2. Run Upload API Tests

```bash
# Run only upload API tests
mix test test/prismatic_web/controllers/api/cer_controller_upload_test.exs

# Run all tests
mix test
```

### Expected Output

```
Finished in 0.1 seconds (0.00s async, 0.1s sync)
9 tests, 0 failures
```

## Test Coverage

The test suite covers 9 scenarios:

### ✅ Success Cases (1 test)

1. **Successful upload** - Valid Bearer token and complete payload (201 Created)

### ❌ Authentication Errors (4 tests)

2. **Missing Authorization header** (401 Unauthorized)
3. **Invalid Bearer token** (401 Unauthorized)
4. **Malformed Authorization header** - Non-Bearer format (401 Unauthorized)
5. **Case-insensitive Bearer token** - Tests `bearer` vs `Bearer` (201 Created)

### ❌ Validation Errors (3 tests)

6. **Missing required fields** (400 Bad Request)
7. **Duplicate case_id** (422 Unprocessable Entity)
8. **Minimal valid payload** - Tests optional fields (201 Created)

### ✅ Audit Types (1 test)

9. **Employee screening audit type** - Tests `employee_screening` vs `supplier_vetting` (201 Created)

## Troubleshooting

### Error: "relation \"cer_reports\" does not exist"

**Cause**: Database migration not run in test environment.

**Solution**:
```bash
MIX_ENV=test mix ecto.migrate
```

### Error: "Report with this case_id already exists"

**Cause**: Test data not cleaned up between runs (database not using sandbox mode).

**Solution**: Tests use `Repo.delete_all(Report)` in setup block. If this fails, manually clean:

```bash
MIX_ENV=test mix run -e "Prismatic.Repo.delete_all(PrismaticCer.Report)"
```

### Error: "CER_UPLOAD_API_KEY not configured"

**Cause**: Upload API key environment variable not set.

**Solution**: Tests set this automatically in setup block:

```elixir
setup do
  System.put_env("CER_UPLOAD_API_KEY", "test-upload-api-key-12345")
  :ok
end
```

No manual configuration needed for tests.

### Error: "function PrismaticCer.Repo.delete_all/1 is undefined"

**Cause**: Missing delegate in `PrismaticCer.Repo` wrapper.

**Solution**: Already fixed in `apps/prismatic_cer/lib/prismatic_cer/repo.ex`:

```elixir
defdelegate delete_all(queryable, opts \\ []), to: Prismatic.Repo
```

## Test Database Schema

The tests use the `cer_reports` table with this schema:

```sql
CREATE TABLE cer_reports (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  case_id VARCHAR(255) NOT NULL UNIQUE,
  ico VARCHAR(8),
  audit_type VARCHAR(50) NOT NULL,
  depth VARCHAR(50),
  metadata JSONB NOT NULL DEFAULT '{}',
  html_report TEXT NOT NULL,
  json_report JSONB,
  inserted_at TIMESTAMP NOT NULL,
  updated_at TIMESTAMP NOT NULL
);

CREATE INDEX ON cer_reports (ico);
CREATE INDEX ON cer_reports (audit_type);
CREATE INDEX ON cer_reports USING gin(metadata);
```

## Running Tests with Coverage

```bash
# Run with coverage report
mix test --cover test/prismatic_web/controllers/api/cer_controller_upload_test.exs

# Generate HTML coverage report
mix coveralls.html
open cover/excoveralls.html
```

## Integration with CI/CD

The upload API tests are automatically included in the CI/CD test suite:

```yaml
# .gitlab-ci.yml or .github/workflows/test.yml
test:
  script:
    - MIX_ENV=test mix ecto.migrate
    - mix test
```

## Manual Testing

For manual testing of the upload endpoint, see [UPLOAD_API.md](./UPLOAD_API.md) for:

- cURL examples
- HTTPie examples
- Elixir client examples

## Test Data Examples

### Valid Upload Payload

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
    "company_name": "Example s.r.o."
  },
  "html_report": "<html><body><h1>Test Report</h1></body></html>",
  "json_report": {
    "summary": "Critical risk supplier"
  }
}
```

### Minimal Valid Payload

```json
{
  "case_id": "20251208T182533-EMP-12345678",
  "audit_type": "employee_screening",
  "html_report": "<html>minimal report</html>",
  "metadata": {}
}
```

## Related Documentation

- [UPLOAD_API.md](./UPLOAD_API.md) - Complete API documentation
- [CER CLAUDE.md](../../apps/prismatic_cer/CLAUDE.md) - CER platform overview
- [Migration](../../apps/prismatic/priv/repo/migrations/20251208000001_create_cer_reports.exs) - Database schema

---

**Last Updated**: 2025-12-08
**Test Suite Version**: 1.0.0
**Status**: ✅ All 9 tests passing

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
