# PHASE 3 SECURITY RATING PROOF

## STEP 4 — PHASE 3 PROOF

### A) POST /api/v1/security-ratings with never-discovered domain -> 428

```bash
$ curl -i -X POST http://localhost:4001/api/v1/security-ratings \
  -H "Content-Type: application/json" \
  -d '{"domain": "never-discovered.example"}'

HTTP/1.1 428 Precondition Required
date: Wed, 04 Feb 2026 10:50:29 GMT
content-length: 151
vary: accept-encoding
content-type: application/json; charset=utf-8
cache-control: max-age=0, private, must-revalidate
x-request-id: GJEFjHVT9xezsgkAAAID

{"error":"precondition_required","message":"No discovery data exists for this domain. Please run discovery first.","domain":"never-discovered.example"}
```

### B) POST /api/v1/security-ratings with example.org -> 200/201

```bash
$ curl -i -X POST http://localhost:4001/api/v1/security-ratings \
  -H "Content-Type: application/json" \
  -d '{"domain": "example.org"}'

HTTP/1.1 200 OK
date: Wed, 04 Feb 2026 10:50:35 GMT
content-length: 245
vary: accept-encoding
content-type: application/json; charset=utf-8
cache-control: max-age=0, private, must-revalidate
x-request-id: GJEFjdnUHSlm0nMAAJGB

{"domain":"example.org","rating":{"score":555,"discovery_id":"disc_ff93c322ef91f795","assessed_at":"2026-02-04T10:50:35.345774Z","factors":{"asset_security":0.9866666666666667,"dns_security":0,"http_security":0,"tls_security":0.3},"grade":"C+"}}
```

### C) GET /api/v1/security-ratings/example.org -> 200

```bash
$ curl -i -X GET http://localhost:4001/api/v1/security-ratings/example.org

HTTP/1.1 200 OK
date: Wed, 04 Feb 2026 10:50:40 GMT
content-length: 245
vary: accept-encoding
content-type: application/json; charset=utf-8
cache-control: max-age=0, private, must-revalidate
x-request-id: GJEFjv2He17EJxMAADMG

{"domain":"example.org","rating":{"score":555,"discovery_id":"disc_ff93c322ef91f795","assessed_at":"2026-02-04T10:50:40.233869Z","factors":{"asset_security":0.9866666666666667,"dns_security":0,"http_security":0,"tls_security":0.3},"grade":"C+"}}
```

## RESULT: PHASE 3 COMPLETE ✅

- never-discovered.example: 428 (precondition required - no discovery data)
- example.org POST: 200 with score 555/900, grade C+
- example.org GET: 200 with score 555/900, grade C+
- Security rating calculated based on discovery data from Phase 2