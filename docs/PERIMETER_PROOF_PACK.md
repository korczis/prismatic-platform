# Perimeter Proof Pack - Raw Evidence

## Evidence Registry

### EVID-001: Git commit hash
```bash
git log -1 --oneline
```
```
16a6edaa4 fix(perimeter): Fix TLS handshake + security rating bugs with regression tests
```

### EVID-002: Server listening port verification
```bash
lsof -nP -iTCP:4001 -sTCP:LISTEN
```
```
COMMAND    PID       USER   FD   TYPE             DEVICE SIZE/OFF NODE NAME
beam.smp 40442 linhnguyen   93u  IPv4 0x1293955d5db4d956      0t0  TCP 127.0.0.1:4001 (LISTEN)
```

### EVID-003: Health endpoint working
```bash
curl -i http://localhost:4001/health
```
```
HTTP/1.1 200 OK
cache-control: max-age=0, private, must-revalidate
content-length: 117
content-type: application/json; charset=utf-8
date: Wed, 04 Feb 2026 11:42:21 GMT
server: Cowboy
x-request-id: GJEIYRv4ALoObacAAPpE

{"status":"healthy","timestamp":"2026-02-04T11:42:21.989520Z","service":"prismatic_perimeter","database":"connected"}
```

### EVID-004: Health endpoint not at /api/v1
```bash
curl -i http://localhost:4001/api/v1/health
```
```
HTTP/1.1 404 Not Found
cache-control: max-age=0, private, must-revalidate
content-length: 60966
content-type: text/html; charset=utf-8
date: Wed, 04 Feb 2026 11:42:13 GMT
server: Cowboy
[HTML error page truncated]
```

### EVID-005: OpenAPI spec available
```bash
curl -s http://localhost:4001/api/perimeter/openapi.json > /tmp/openapi.json && echo "OpenAPI spec saved"
```
```
OpenAPI spec saved
```

### EVID-006: OpenAPI spec only has health endpoint
```bash
python3 -c "
import json
with open('/tmp/openapi.json', 'r') as f:
    spec = json.load(f)
for path, methods in spec.get('paths', {}).items():
    for method, details in methods.items():
        if method in ['get', 'post', 'put', 'delete', 'patch']:
            print(f'{method.upper():7} {path}')
"
```
```
ENDPOINTS FROM OPENAPI:
=======================
GET     /health
```

### EVID-007: SwaggerUI accessible
```bash
curl -s http://localhost:4001/api/perimeter/swaggerui 2>/dev/null | head -20
```
```
<!-- HTML for static distribution bundle build -->
  <!DOCTYPE html>
  <html lang="en">
  <head>
    <meta charset="UTF-8">
    <title>Swagger UI</title>
    <link rel="stylesheet" type="text/css" href="https://cdnjs.cloudflare.com/ajax/libs/swagger-ui/5.17.14/swagger-ui.css" >
    [truncated]
```

### EVID-008: Phase 2 endpoints NOT available
```bash
curl -i -X POST http://localhost:4001/api/v1/asset-discovery -H "Content-Type: application/json" -d '{"domain":"example.com"}'
```
```
HTTP/1.1 404 Not Found
cache-control: max-age=0, private, must-revalidate
content-length: 61316
content-type: text/html; charset=utf-8
date: Wed, 04 Feb 2026 11:43:25 GMT
server: Cowboy
[HTML error page with "no route found for POST /api/v1/asset-discovery"]
```

### EVID-009: Available routes from 404 page
```
Available routes from 404 page:
              health_path  GET  /health                      PrismaticPerimeterWeb.HealthController :index
                docs_path  GET  /api/perimeter/docs          PrismaticPerimeterWeb.DocsController :index
            open_api_path  GET  /api/perimeter/openapi.json  PrismaticPerimeterWeb.OpenAPIController :spec
render_open_api_spec_path  GET  /api/perimeter/openapi       PrismaticPerimeterWeb.Plugs.RenderOpenAPISpec []
          swagger_ui_path  GET  /api/perimeter/swagger       OpenApiSpex.Plug.SwaggerUI [path: "/api/perimeter/openapi"]
          swagger_ui_path  GET  /api/perimeter/swaggerui     OpenApiSpex.Plug.SwaggerUI [path: "/api/perimeter/openapi"]
```

### EVID-010: Server startup logs showing warnings
```bash
tail -20 /tmp/perimeter_server2.log
```
```
[warning] [McpConnector] Failed to connect: {:connection_error, %Mint.TransportError{reason: :econnrefused}}, retrying in 5000ms...
[info] [EntropyDampening] Current entropy variance: 0.0
[warning] Health check :quality timed out after 10000ms
[warning] Health check :quality is slow (10000ms)
[info] Health check completed: warning (score: 80.0) in 19267ms
```

### EVID-011: Database tables exist
```bash
psql -h localhost -U postgres -d prismatic_dev -c "SELECT tablename FROM pg_tables WHERE schemaname = 'public' AND tablename LIKE '%perimeter%' ORDER BY tablename;" 2>&1
```
```
tablename
-----------------------
 perimeter_assets
 perimeter_discoveries
(2 rows)
```

### EVID-012: Perimeter discoveries table has data
```bash
psql -h localhost -U postgres -d prismatic_dev -c "SELECT COUNT(*) FROM perimeter_discoveries;" 2>&1
```
```
 count
-------
     2
(1 row)
```

### EVID-013: No security rating tables exist
```bash
psql -h localhost -U postgres -d prismatic_dev -c "SELECT tablename FROM pg_tables WHERE schemaname = 'public' AND (tablename LIKE '%security%rating%' OR tablename LIKE '%compliance%') ORDER BY tablename;" 2>&1
```
```
tablename
-----------
(0 rows)
```

### EVID-014: Mock/stub/placeholder markers found
```bash
rg -i "mock|fixture|stub|seed|fake|dummy|placeholder|TODO|FIXME|not_implemented" apps/prismatic_perimeter_web/lib --type=elixir | head -10
```
```
apps/prismatic_perimeter_web/lib/perimeter_web/openapi_json_encoder.ex:        # For now, return a placeholder schema
apps/prismatic_perimeter_web/lib/prismatic_perimeter/dashboard/executive_dashboard.ex:    # Mock implementation - would fetch from database
apps/prismatic_perimeter_web/lib/prismatic_perimeter/dashboard/executive_dashboard.ex:    # Mock implementation
apps/prismatic_perimeter_web/lib/prismatic_perimeter/dashboard/executive_dashboard.ex:  # Mock helper functions for remaining features
apps/prismatic_perimeter_web/lib/prismatic_perimeter/reporting/security_rating.ex:    # Placeholder - would integrate with DNS checks
apps/prismatic_perimeter_web/lib/prismatic_perimeter/reporting/report_generator.ex:  - `:pdf` - PDF document (placeholder)
apps/prismatic_perimeter_web/lib/prismatic_perimeter/reporting/pdf_generator.ex:  - `:include_charts` - Include visualization placeholders. Default: `true`
apps/prismatic_perimeter_web/lib/prismatic_perimeter/reporting/audit_signer.ex:    # NEVER hardcoded - this is a placeholder for secure key retrieval
apps/prismatic_perimeter_web/lib/prismatic_perimeter/reporting/audit_signer.ex:    # For now, return mock certificate data
apps/prismatic_perimeter_web/lib/prismatic_perimeter/reporting/audit_signer.ex:    # For now, create mock timestamp token
```

### EVID-015: OSINT provider references but no config
```bash
rg -i "shodan|censys|virustotal|abuseipdb|greynoise|binaryedge" apps/prismatic_perimeter_web --type=elixir | head -5
```
```
apps/prismatic_perimeter_web/bench/perimeter_bench.exs:    feeds = ["alienvault_otx", "abuseipdb", "urlhaus", "phishtank", "emerging_threats"]
apps/prismatic_perimeter_web/bench/mvp_performance_bench.exs:        source: Enum.random(["virustotal", "shodan", "alienvault", "abuseipdb"]),
apps/prismatic_perimeter_web/lib/prismatic_perimeter/sandbox/audit_logger.ex:      AuditLogger.log_network_access("api.shodan.io", true, %{category: :osint_api})
apps/prismatic_perimeter_web/lib/prismatic_perimeter/sandbox/audit_logger.ex:      AuditLogger.log_network_access("api.shodan.io", true, %{category: :osint_api})
apps/prismatic_perimeter_web/lib/prismatic_perimeter/intelligence/supervisor.ex:  │   └── Queries: VirusTotal, Shodan, AlienVault OTX, ThreatFox,
```

### EVID-016: Environment variables show no OSINT API keys
```bash
env | grep -E "(SHODAN|CENSYS|VIRUSTOTAL|ABUSEIPDB)" | wc -l
```
```
0
```

### EVID-017: Docs endpoint accessible
```bash
curl -i http://localhost:4001/api/perimeter/docs 2>&1 | head -10
```
```
HTTP/1.1 200 OK
cache-control: max-age=0, private, must-revalidate
content-length: 1732
content-type: text/html; charset=utf-8
date: Wed, 04 Feb 2026 11:45:11 GMT
server: Cowboy
x-request-id: GJEIiLbfEnHilGsAAP0E

<!DOCTYPE html>
<html lang="en">
```

### EVID-018: Phase 2 discovery endpoint not available (alternate path)
```bash
curl -i -X POST http://localhost:4001/api/v1/discovery -H "Content-Type: application/json" -d '{"domain":"example.com"}' 2>&1 | head -5
```
```
HTTP/1.1 404 Not Found
cache-control: max-age=0, private, must-revalidate
content-length: 61274
content-type: text/html; charset=utf-8
date: Wed, 04 Feb 2026 11:45:18 GMT
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
