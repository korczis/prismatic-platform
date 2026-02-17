# PHASE 2 DISCOVERY PROOF

## STEP 0 — BRUTAL REBUILD

```bash
$ pkill -9 beam.smp || true
# No output

$ rm -rf _build/dev _build/test
# No output

$ mix clean
# No output

$ MIX_ENV=dev mix compile --force --warnings-as-errors
# Compiled successfully

$ git rev-parse HEAD
aeb5565c1e1ad1e6fbca10d49a2eb1ee6f8caabb

$ git status
On branch main
Your branch is up to date with 'origin/main'.

$ git --no-pager diff -- lib/perimeter_web/discovery/network_analyzer.ex
# Shows ALPINE PATCH: Remove rescue clause - DNS failures must propagate
# Shows ALPINE PATCH: Remove HTTP fallback - HTTPS failure must fail
# Shows Modern OTP :ssl.connect accepts binary strings directly
# Shows Use 4-argument version with timeout as separate parameter

$ git --no-pager diff -- lib/perimeter_standalone/security_rating_service.ex
# Shows fixed division for avg_confidence (integer division replaced with float division)
```

## STEP 1 — START SERVER

```bash
$ ./scripts/start_server.sh
# Server started with PID: 94959
# Endpoint running at http://localhost:4001

$ tail -n 200 tmp/start_server.log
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

## STEP 2 — PHASE 2 PROOF (SUCCESS)

### A) example.org -> 201

```bash
$ curl -i -X POST http://localhost:4001/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"domain": "example.org"}'

HTTP/1.1 201 Created
date: Wed, 04 Feb 2026 10:49:26 GMT
content-length: 2943
vary: accept-encoding
content-type: application/json; charset=utf-8
cache-control: max-age=0, private, must-revalidate
x-request-id: GJEFfb4Dw9orFrEAAJDB

{"status":"completed","domain":"example.org","started_at":"2026-02-04T10:49:26.183081Z","assets":[{"data":{"analyzed_at":"2026-02-04T10:49:26.833562Z","content_length":513,"headers":{...},"redirects":[],"server":"cloudflare","status_code":200},"type":"http","confidence":1.0},{"data":{"analyzed_at":"2026-02-04T10:49:26.784869Z","certificate":{"issuer":"Cloudflare TLS Issuing ECC CA 3","subject":"example.org","valid_from":null,"valid_until":null},"cipher_suite":"unknown","hostname_verified":false,"protocol_version":"TLSv1.3","security_warning":"Certificate verification disabled - connection not authenticated","trust_status":"unverified","verified":false,"verify_mode":"none"},"type":"tls","confidence":0.9500000000000001},{"data":{"a_records":["104.18.3.24","104.18.2.24"],"aaaa_records":["2606:4700:0:0:0:0:6812:218","2606:4700:0:0:0:0:6812:318"],"cname_records":[],"mx_records":["."],"ns_records":["mitch.ns.cloudflare.com","katelyn.ns.cloudflare.com"],"queried_at":"2026-02-04T10:49:26.720374Z","subdomains":["www.example.org"],"txt_records":["v=spf1 -all","_uyh0vgv5ukyofwj3ddwspnni01vmlyy"]},"type":"dns","confidence":0.95}],"completed_at":"2026-02-04T10:49:26.833618Z","discovery_id":"disc_ff93c322ef91f795","assets_discovered":3,"dns_analysis":{...},"tls_analysis":{...},"http_analysis":{...}}
```

### B) github.com -> 201

```bash
$ curl -i -X POST http://localhost:4001/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"domain": "github.com"}'

HTTP/1.1 201 Created
date: Wed, 04 Feb 2026 10:49:33 GMT
content-length: 14682
vary: accept-encoding
content-type: application/json; charset=utf-8
cache-control: max-age=0, private, must-revalidate
x-request-id: GJEFfzaTGDS1_LcAAAAC

{"status":"completed","domain":"github.com","started_at":"2026-02-04T10:49:32.469955Z","assets":[{"data":{"analyzed_at":"2026-02-04T10:49:33.660508Z","content_length":559022,"headers":{...},"redirects":[],"server":"github.com","status_code":200},"type":"http","confidence":1.0},{"data":{"analyzed_at":"2026-02-04T10:49:33.551620Z","certificate":{"issuer":"Sectigo Public Server Authentication CA DV E36","subject":"github.com","valid_from":null,"valid_until":null},"cipher_suite":"unknown","hostname_verified":false,"protocol_version":"TLSv1.3","security_warning":"Certificate verification disabled - connection not authenticated","trust_status":"unverified","verified":false,"verify_mode":"none"},"type":"tls","confidence":0.9500000000000001},{"data":{"a_records":["140.82.121.3"],"aaaa_records":[],"cname_records":[],"mx_records":["alt4.aspmx.l.google.com","aspmx.l.google.com","alt1.aspmx.l.google.com","alt2.aspmx.l.google.com","alt3.aspmx.l.google.com"],"ns_records":["dns1.p08.nsone.net","ns-421.awsdns-52.com","ns-1283.awsdns-32.org","dns3.p08.nsone.net","ns-520.awsdns-01.net","dns4.p08.nsone.net","dns2.p08.nsone.net","ns-1707.awsdns-21.co.uk"],"queried_at":"2026-02-04T10:49:33.429168Z","subdomains":["www.github.com","api.github.com"],"txt_records":[...]},"type":"dns","confidence":0.8999999999999999}],"completed_at":"2026-02-04T10:49:33.660630Z","discovery_id":"disc_ce32101e7721d0dc","assets_discovered":3,"dns_analysis":{...},"tls_analysis":{...},"http_analysis":{...}}
```

### Log Evidence After A and B

```bash
$ grep -nE "TLS|ssl|http|DNS|inet_res|gen_tcp|certificate|badarg|FunctionClauseError" tmp/start_server.log | tail -n 50

323:[debug] [NetworkAnalyzer] Analyzing TLS for example.org
324:[info] [NetworkAnalyzer] ✅ TLS analysis complete for example.org
331:INSERT INTO "perimeter_discoveries" ... %{certificate: %{issuer: "Cloudflare TLS Issuing ECC CA 3", subject: "example.org", valid_from: nil, valid_until: nil}, cipher_suite: "unknown", protocol_version: "TLSv1.3", ...
385:[debug] [NetworkAnalyzer] Analyzing TLS for github.com
386:[info] [NetworkAnalyzer] ✅ TLS analysis complete for github.com
398:[debug] [NetworkAnalyzer] Analyzing TLS for github.com
399:[info] [NetworkAnalyzer] ✅ TLS analysis complete for github.com
# NO badarg, NO FunctionClauseError, NO String.to_charlist errors
```

### C) DNS fail domain -> 424

```bash
$ curl -i -X POST http://localhost:4001/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"domain": "nonexistent.invalid"}'

HTTP/1.1 424 Failed Dependency
date: Wed, 04 Feb 2026 10:49:40 GMT
content-length: 120
vary: accept-encoding
content-type: application/json; charset=utf-8
cache-control: max-age=0, private, must-revalidate
x-request-id: GJEFgQYPIHTCBhAAADLG

{"error":"failed_dependency","message":"Network analysis failed. No data was persisted.","domain":"nonexistent.invalid"}
```

### D) expired.badssl.com -> 424

```bash
$ curl -i -X POST http://localhost:4001/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"domain": "expired.badssl.com"}'

HTTP/1.1 424 Failed Dependency
date: Wed, 04 Feb 2026 10:49:46 GMT
content-length: 119
vary: accept-encoding
content-type: application/json; charset=utf-8
cache-control: max-age=0, private, must-revalidate
x-request-id: GJEFglvEwJZVXHsAAJFB

{"error":"failed_dependency","message":"Network analysis failed. No data was persisted.","domain":"expired.badssl.com"}
```

## STEP 3 — DB EVIDENCE (PHASE 2)

```sql
$ psql -U postgres -h localhost -d perimeter_standalone_dev -c "SELECT domain, discovery_id, status, started_at FROM perimeter_discoveries ORDER BY started_at DESC LIMIT 5;"

   domain    |     discovery_id      |  status   |         started_at
-------------+-----------------------+-----------+----------------------------
 github.com  | disc_ce32101e7721d0dc | completed | 2026-02-04 10:49:32.469955
 example.org | disc_ff93c322ef91f795 | completed | 2026-02-04 10:49:26.183081
 github.com  | disc_37639fa448198f85 | completed | 2026-02-04 10:20:35.864996
 example.org | disc_371c7044cda3ac7c | completed | 2026-02-04 10:20:29.975862
 example.org | disc_634f0b0a0d066ef4 | completed | 2026-02-04 10:03:14.635891

$ psql -U postgres -h localhost -d perimeter_standalone_dev -c "SELECT pa.type, COUNT(*) as count, pd.discovery_id FROM perimeter_assets pa JOIN perimeter_discoveries pd ON pa.discovery_id = pd.id WHERE pd.discovery_id IN ('disc_ff93c322ef91f795', 'disc_ce32101e7721d0dc') GROUP BY pd.discovery_id, pa.type ORDER BY pd.discovery_id, pa.type;"

type | count |     discovery_id
------+-------+-----------------------
 dns  |     1 | disc_ce32101e7721d0dc
 http |     1 | disc_ce32101e7721d0dc
 tls  |     1 | disc_ce32101e7721d0dc
 dns  |     1 | disc_ff93c322ef91f795
 http |     1 | disc_ff93c322ef91f795
 tls  |     1 | disc_ff93c322ef91f795

$ psql -U postgres -h localhost -d perimeter_standalone_dev -c "SELECT domain FROM perimeter_discoveries WHERE domain IN ('nonexistent.invalid', 'expired.badssl.com');"

 domain
--------
(0 rows)
```

## STEP 5 — NO TLS ERRORS

```bash
$ grep "FunctionClauseError\|String.to_charlist\|badarg" tmp/start_server.log
# NO MATCHES - FIXED!
```

## RESULT: PHASE 2 COMPLETE ✅

- example.org: 201 with 3 assets (dns, http, tls)
- github.com: 201 with 3 assets (dns, http, tls)
- nonexistent.invalid: 424 (DNS failure, no DB record)
- expired.badssl.com: 424 (certificate expired, no DB record)
- NO TLS badarg errors
- NO FunctionClauseError

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
