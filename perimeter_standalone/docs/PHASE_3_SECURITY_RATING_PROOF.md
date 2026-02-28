# PHASE 3 SECURITY RATING PROOF - POST-FIX VERIFICATION

## STEP 0 - HARD RESET

```bash
$ pkill -9 beam.smp || true
$ rm -rf _build/dev _build/test
$ mix clean
$ MIX_ENV=dev mix compile --force
```

Output:
```
==> file_system
Compiling 7 files (.ex)
Generated file_system app
[... compilation successful ...]
==> prismatic_perimeter_web
Compiling 97 files (.ex)
Generated prismatic_perimeter_web app
```

## STEP 1 - START SERVER

```bash
$ PORT=4001 MIX_ENV=dev mix phx.server
```

Output:
```
[info] [PerimeterStandalone] Starting FULL FUNCTIONALITY mode...
[info] Running PrismaticPerimeterWeb.Endpoint with Bandit 1.10.2 at 127.0.0.1:4001 (http)
[info] Access PrismaticPerimeterWeb.Endpoint at http://localhost:4001
[info] [PerimeterStandalone] Full functionality server started!

📖 Swagger UI: http://localhost:4001/swaggerui/
🏥 Health Check: http://localhost:4001/api/v1/health
📄 OpenAPI Spec: http://localhost:4001/api/openapi
🔍 Discovery API: http://localhost:4001/api/v1/asset-discovery
⭐ Security Ratings: http://localhost:4001/api/v1/security-ratings

Mode: FULL FUNCTIONALITY (real database + business logic)
```

## STEP 2 - PROVE PRECONDITION GATE (428)

```bash
$ curl -i -X POST "http://localhost:4001/api/v1/security-ratings" \
    -H "content-type: application/json" \
    -d '{"domain":"never-discovered-phase3.example"}'
```

Output:
```
HTTP/1.1 428 Precondition Required
date: Wed, 04 Feb 2026 11:25:24 GMT
content-length: 158
vary: accept-encoding
content-type: application/json; charset=utf-8
cache-control: max-age=0, private, must-revalidate
x-request-id: GJEHdDVY5Z7DDhMAAASC

{"error":"precondition_required","message":"No discovery data exists for this domain. Please run discovery first.","domain":"never-discovered-phase3.example"}
```

## STEP 3 - CREATE DISCOVERY (PHASE 2 INPUT)

```bash
$ curl -i -X POST "http://localhost:4001/api/v1/asset-discovery" \
    -H "content-type: application/json" \
    -d '{"domain":"example.org"}'
```

Output:
```
HTTP/1.1 201 Created
date: Wed, 04 Feb 2026 11:25:30 GMT
content-length: 2943
vary: accept-encoding
content-type: application/json; charset=utf-8
cache-control: max-age=0, private, must-revalidate
x-request-id: GJEHdY-GKOmZbjIAAAAF

{"status":"completed","domain":"example.org","started_at":"2026-02-04T11:25:30.037428Z","assets":[{"data":{"analyzed_at":"2026-02-04T11:25:30.738993Z","content_length":513,"headers":{"accept-ranges":"bytes","age":"3568","allow":"GET, HEAD","cache-control":"public, max-age=14400","cf-cache-status":"HIT","cf-ray":"9c89cecb28d0df72-PRG","connection":"keep-alive","content-length":"513","content-type":"text/html","date":"Wed, 04 Feb 2026 11:25:30 GMT","expires":"Wed, 04 Feb 2026 15:25:30 GMT","last-modified":"Wed, 04 Feb 2026 05:22:19 GMT","server":"cloudflare"},"redirects":[],"server":"cloudflare","status_code":200},"type":"http","confidence":1.0},{"data":{"analyzed_at":"2026-02-04T11:25:30.696853Z","certificate":{"issuer":"Cloudflare TLS Issuing ECC CA 3","subject":"example.org","valid_from":null,"valid_until":null},"cipher_suite":"unknown","hostname_verified":false,"protocol_version":"TLSv1.3","security_warning":"Certificate verification disabled - connection not authenticated","trust_status":"unverified","verified":false,"verify_mode":"none"},"type":"tls","confidence":0.9500000000000001},{"data":{"a_records":["104.18.2.24","104.18.3.24"],"aaaa_records":["2606:4700:0:0:0:0:6812:218","2606:4700:0:0:0:0:6812:318"],"cname_records":[],"mx_records":["."],"ns_records":["katelyn.ns.cloudflare.com","mitch.ns.cloudflare.com"],"queried_at":"2026-02-04T11:25:30.634337Z","subdomains":["www.example.org"],"txt_records":["_uyh0vgv5ukyofwj3ddwspnni01vmlyy","v=spf1 -all"]},"type":"dns","confidence":0.95}],"completed_at":"2026-02-04T11:25:30.739086Z","discovery_id":"disc_276014df79d4d363","assets_discovered":3,"dns_analysis":{"a_records":["104.18.2.24","104.18.3.24"],"aaaa_records":["2606:4700:0:0:0:0:6812:218","2606:4700:0:0:0:0:6812:318"],"mx_records":["."],"ns_records":["katelyn.ns.cloudflare.com","mitch.ns.cloudflare.com"],"txt_records":["_uyh0vgv5ukyofwj3ddwspnni01vmlyy","v=spf1 -all"],"cname_records":[],"subdomains":["www.example.org"],"queried_at":"2026-02-04T11:25:30.634337Z"},"tls_analysis":{"certificate":{"issuer":"Cloudflare TLS Issuing ECC CA 3","subject":"example.org","valid_from":null,"valid_until":null},"cipher_suite":"unknown","protocol_version":"TLSv1.3","analyzed_at":"2026-02-04T11:25:30.696853Z","hostname_verified":false,"security_warning":"Certificate verification disabled - connection not authenticated","trust_status":"unverified","verified":false,"verify_mode":"none"},"http_analysis":{"server":"cloudflare","headers":{"accept-ranges":"bytes","age":"3568","allow":"GET, HEAD","cache-control":"public, max-age=14400","cf-cache-status":"HIT","cf-ray":"9c89cecb28d0df72-PRG","connection":"keep-alive","content-length":"513","content-type":"text/html","date":"Wed, 04 Feb 2026 11:25:30 GMT","expires":"Wed, 04 Feb 2026 15:25:30 GMT","last-modified":"Wed, 04 Feb 2026 05:22:19 GMT","server":"cloudflare"},"status_code":200,"content_length":513,"analyzed_at":"2026-02-04T11:25:30.738993Z","redirects":[]}}
```

Discovery ID extracted:
```bash
$ echo '{"discovery_id":"disc_276014df79d4d363"}' | jq -r '.discovery_id'
disc_276014df79d4d363
```

## STEP 4 - PHASE 3 SUCCESS PATH

### A) POST rating:

```bash
$ curl -i -X POST "http://localhost:4001/api/v1/security-ratings" \
    -H "content-type: application/json" \
    -d '{"domain":"example.org"}'
```

Output:
```
HTTP/1.1 200 OK
date: Wed, 04 Feb 2026 11:25:41 GMT
content-length: 245
vary: accept-encoding
content-type: application/json; charset=utf-8
cache-control: max-age=0, private, must-revalidate
x-request-id: GJEHeC5QrRvCBhAAAAAH

{"domain":"example.org","rating":{"score":555,"discovery_id":"disc_276014df79d4d363","assessed_at":"2026-02-04T11:25:41.298038Z","factors":{"asset_security":0.9866666666666667,"dns_security":0,"http_security":0,"tls_security":0.3},"grade":"C+"}}
```

### B) GET rating:

```bash
$ curl -i "http://localhost:4001/api/v1/security-ratings/example.org"
```

Output:
```
HTTP/1.1 200 OK
date: Wed, 04 Feb 2026 11:25:45 GMT
content-length: 245
vary: accept-encoding
content-type: application/json; charset=utf-8
cache-control: max-age=0, private, must-revalidate
x-request-id: GJEHeSewZTRVXHsAAAAI

{"domain":"example.org","rating":{"score":555,"discovery_id":"disc_276014df79d4d363","assessed_at":"2026-02-04T11:25:45.478499Z","factors":{"asset_security":0.9866666666666667,"dns_security":0,"http_security":0,"tls_security":0.3},"grade":"C+"}}
```

## RESULT: PHASE 3 PASSED

- ✅ Precondition gate returns 428 for undiscovered domain
- ✅ POST /api/v1/security-ratings returns 200 with rating
- ✅ GET /api/v1/security-ratings/:domain returns 200 with rating
- ✅ Rating includes score, grade, discovery_id, and factors

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
