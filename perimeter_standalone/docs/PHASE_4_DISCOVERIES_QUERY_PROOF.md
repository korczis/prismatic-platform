# PHASE 4 DISCOVERIES QUERY PROOF - POST-FIX VERIFICATION

## STEP 5 - VERIFY ENDPOINT EXISTS

```bash
$ curl -s "http://localhost:4001/api/openapi" > /tmp/openapi.json
$ python3 -c "import json; p=json.load(open('/tmp/openapi.json')); print([k for k in sorted(p.get('paths',{}).keys()) if k == '/api/v1/discoveries'])"
```

Output:
```
['/api/v1/discoveries']
```

## STEP 6 - BASE QUERY (WITH DOMAIN)

```bash
$ curl -i "http://localhost:4001/api/v1/discoveries?domain=example.org"
```

Output:
```
HTTP/1.1 200 OK
date: Wed, 04 Feb 2026 11:26:06 GMT
content-length: 738
vary: accept-encoding
content-type: application/json; charset=utf-8
cache-control: max-age=0, private, must-revalidate
x-request-id: GJEHfheC1TY3LY4AAACH

{"count":4,"domain":"example.org","discoveries":[{"status":"completed","started_at":"2026-02-04T11:25:30.037428Z","completed_at":"2026-02-04T11:25:30.739086Z","discovery_id":"disc_276014df79d4d363","assets_discovered":3},{"status":"completed","started_at":"2026-02-04T10:49:26.183081Z","completed_at":"2026-02-04T10:49:26.833618Z","discovery_id":"disc_ff93c322ef91f795","assets_discovered":3},{"status":"completed","started_at":"2026-02-04T10:20:29.975862Z","completed_at":"2026-02-04T10:20:30.702312Z","discovery_id":"disc_371c7044cda3ac7c","assets_discovered":3},{"status":"completed","started_at":"2026-02-04T10:03:14.635891Z","completed_at":"2026-02-04T10:03:15.379820Z","discovery_id":"disc_634f0b0a0d066ef4","assets_discovered":3}]}
```

## STEP 7 - LIMIT / ORDERING (CANON)

```bash
$ curl -s "http://localhost:4001/api/v1/discoveries?domain=example.org&limit=1"
```

Output:
```json
{
  "count": 1,
  "domain": "example.org",
  "discoveries": [
    {
      "status": "completed",
      "started_at": "2026-02-04T11:25:30.037428Z",
      "completed_at": "2026-02-04T11:25:30.739086Z",
      "discovery_id": "disc_276014df79d4d363",
      "assets_discovered": 3
    }
  ]
}
```

### Ordering Verification (after creating new discovery):

```bash
$ curl -s -X POST "http://localhost:4001/api/v1/asset-discovery" \
    -H "content-type: application/json" \
    -d '{"domain":"example.org"}' | jq '.discovery_id'
```

Output:
```
"disc_d1beb02ea2b52ba9"
```

```bash
$ curl -s "http://localhost:4001/api/v1/discoveries?domain=example.org&limit=2" | \
    jq '.discoveries[0].discovery_id, .discoveries[1].discovery_id'
```

Output:
```
"disc_d1beb02ea2b52ba9"
"disc_276014df79d4d363"
```

Timestamps confirm descending order (most recent first).

## STEP 8 - DB CONSISTENCY

```bash
$ PGPASSWORD=postgres psql -h localhost -U postgres -d perimeter_standalone_dev \
    -c "SELECT discovery_id, domain, completed_at FROM perimeter_discoveries \
        WHERE domain='example.org' ORDER BY completed_at DESC LIMIT 3" -t
```

Output:
```
 disc_d1beb02ea2b52ba9 | example.org | 2026-02-04 11:26:16.465473
 disc_276014df79d4d363 | example.org | 2026-02-04 11:25:30.739086
 disc_ff93c322ef91f795 | example.org | 2026-02-04 10:49:26.833618
```

Database order matches API response order (completed_at DESC).

## RESULT: PHASE 4 PASSED

- ✅ /api/v1/discoveries endpoint exists in OpenAPI spec
- ✅ Endpoint returns 200 with discoveries array
- ✅ limit parameter works correctly
- ✅ Ordering is descending by completed_at (most recent first)
- ✅ DB consistency verified - API output matches DB order

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
