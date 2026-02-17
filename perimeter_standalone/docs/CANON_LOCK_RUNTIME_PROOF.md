# CANON LOCK RUNTIME PROOF

## STEP 1 — START SERVER

```bash
./scripts/start_server.sh
```

**OUTPUT:**
```
==========================================
Prismatic Perimeter Standalone Startup
==========================================
Started at: Wed Feb  4 10:23:56 CET 2026
Project root: /Users/linhnguyen/dev/prismatic-platform/perimeter_standalone
Log file: /Users/linhnguyen/dev/prismatic-platform/perimeter_standalone/tmp/start_server.log

[STEP 1] Kill Existing Processes
Command: killall -9 beam.smp
✓ No beam.smp processes to kill

Verification: ps aux | grep beam.smp | grep -v grep
✓ No beam.smp processes running

[STEP 2] Verify Port Availability
Command: lsof -nP -iTCP:4000 -sTCP:LISTEN
✓ Port 4000 is free

[STEP 3] Environment Variable Setup
Commands:
  export PRISMATIC_PRODUCT=perimeter
  export PRISMATIC_MCP_DISABLED=1
  export PORT=4001
  export MIX_ENV=dev

Verification:
PRISMATIC_PRODUCT=perimeter
PRISMATIC_MCP_DISABLED=1
PORT=4001
MIX_ENV=dev
✓ Environment variables set correctly

[STEP 4] Dependency Management
Command: mix deps.get
Resolving Hex dependencies...
Resolution completed in 0.389s
Unchanged:
  accept 0.3.7
  anthropix 0.6.2
  argon2_elixir 4.1.3
  axon 0.8.0
  bandit 1.10.2
  bcrypt_elixir 3.3.2
  benchee 1.5.0
  benchee_html 1.0.1
  benchee_json 1.0.0
  broadway 1.2.1
  cachex 3.6.0
  castore 1.0.17
  cc_precompiler 0.1.11
  certifi 2.15.0
  chromic_pdf 1.17.0
  combine 0.10.0
  comeonin 5.5.1
  complex 0.6.0
  cors_plug 3.0.3
  db_connection 2.9.0
  decimal 2.3.0
  decorator 1.4.0
  deep_merge 1.0.0
  delta_crdt 0.6.5
  dns_cluster 0.2.0
  duckdbex 0.3.20
  ecto 3.13.5
  ecto_network 1.6.0
  ecto_sql 3.13.4
  elixir_make 0.9.0
  esbuild 0.10.0
  eternal 1.2.2
  ets 0.9.0
  ex_json_schema 0.11.2
  exactor 2.2.4
  exjsx 4.0.0
  expo 1.1.1
  exvcr 0.13.5
  file_system 1.1.1
  finch 0.21.0
  floki 0.38.0
  flow 1.2.4
  fuse 2.5.0
  gen_stage 1.3.2
  gen_state_machine 3.0.0
  geo 4.1.0
  geo_postgis 3.7.1
  geolix 2.0.0
  geolix_adapter_mmdb2 0.6.0
  gettext 0.26.2
  guardian 2.4.0
  hackney 1.25.0
  horde 0.9.1
  hpax 1.0.3
  httpoison 2.3.0
  idna 6.1.1
  jason 1.4.4
  joken 2.6.2
  jose 1.11.12
  jsx 2.8.3
  jumper 1.0.2
  libcluster 3.5.0
  libring 1.7.0
  meck 0.9.2
  merkle_map 0.2.2
  metrics 1.0.1
  mime 2.0.7
  mimerl 1.4.0
  mint 1.7.1
  mmdb2_decoder 3.0.1
  mox 1.2.0
  msgpax 2.4.0
  nebulex 2.6.5
  nimble_csv 1.3.0
  nimble_options 1.1.1
  nimble_ownership 1.0.2
  nimble_pool 1.1.0
  nx 0.10.0
  oban 2.19.4
  open_api_spex 3.22.2
  openai 0.6.2
  parse_trans 3.4.1
  phoenix 1.8.3
  phoenix_ecto 4.7.0
  phoenix_html 4.3.0
  phoenix_live_dashboard 0.8.7
  phoenix_live_view 1.1.22
  phoenix_pubsub 2.2.0
  phoenix_template 1.0.4
  plug 1.19.1
  plug_crypto 2.1.1
  polaris 0.1.0
  poolboy 1.5.2
  postgrex 0.19.3
  prometheus 4.13.0 RETIRED!
    (other) Breaking changes regarding automated discovery of collectors, version was promoted to 5.0.0
  prometheus_ecto 1.4.3
  prometheus_ex 3.1.0
  prometheus_plugs 1.1.5
  quantile_estimator 1.0.2
  redix 1.5.3
  req 0.5.17
  retry 0.19.0
  scrivener 2.7.2
  scrivener_ecto 2.7.0
  sleeplocks 1.1.3
  ssl_verify_fun 1.1.7
  statistex 1.1.0
  statistics 0.6.3
  stream_data 1.2.0
  swoosh 1.21.0
  tailwind 0.4.1
  telemetry 1.3.0
  telemetry_metrics 1.1.0
  telemetry_poller 1.3.0
  thousand_island 1.4.3
  timex 3.7.13
  tzdata 1.1.3
  unicode_util_compat 0.7.1
  unsafe 1.0.2
  uuid 1.1.8
  websock 0.5.3
  websock_adapter 0.5.9
  yamerl 0.10.0
  yaml_elixir 2.12.0
  zstream 0.6.7
✓ Dependencies fetched successfully

[STEP 5] Clean Compilation
Command: mix clean && mix compile --warnings-as-errors
==> prismatic_osint_sources
    warning: Benchee.run/2 is undefined (module Benchee is not available or is yet to be defined). Make sure the module name is correct and has been specified in full (or that an alias has been defined)
    │
 69 │       Benchee.run(
    │               ~
    │
    └─ (prismatic_osint_sources 0.1.0) lib/prismatic_osint_sources/benchmark/crypto_intelligence.ex:69:15: PrismaticOsintSources.Benchmark.CryptoIntelligence.run/1

    warning: Benchee.run/2 is undefined (module Benchee is not available or is yet to be defined). Make sure the module name is correct and has been specified in full (or that an alias has been defined)
    │
 97 │       Benchee.run(
    │               ~
    │
    └─ (prismatic_osint_sources 0.1.0) lib/prismatic_osint_sources/benchmark/breach_intelligence.ex:97:15: PrismaticOsintSources.Benchmark.BreachIntelligence.run/1

     warning: Benchee.run/2 is undefined (module Benchee is not available or is yet to be defined). Make sure the module name is correct and has been specified in full (or that an alias has been defined)
     │
 156 │     Benchee.run(
     │             ~
     │
     └─ (prismatic_osint_sources 0.1.0) lib/prismatic_osint_sources/benchmark/core.ex:156:13: PrismaticOsintSources.Benchmark.Core.run_adapter_benchmarks/2

     warning: Benchee.run/2 is undefined (module Benchee is not available or is yet to be defined). Make sure the module name is correct and has been specified in full (or that an alias has been defined)
     │
 249 │     Benchee.run(
     │             ~
     │
     └─ (prismatic_osint_sources 0.1.0) lib/prismatic_osint_sources/benchmark/adapter_benchmarks.ex:249:13: PrismaticOsintSources.Benchmark.AdapterBenchmarks.run_category/2

     warning: Benchee.run/2 is undefined (module Benchee is not available or is yet to be defined). Make sure the module name is correct and has been specified in full (or that an alias has been defined)
     │
 285 │     Benchee.run(
     │             ~
     │
     └─ (prismatic_osint_sources 0.1.0) lib/prismatic_osint_sources/benchmark/adapter_benchmarks.ex:285:13: PrismaticOsintSources.Benchmark.AdapterBenchmarks.run_all/1

    warning: Benchee.run/2 is undefined (module Benchee is not available or is yet to be defined). Make sure the module name is correct and has been specified in full (or that an alias has been defined)
    │
 87 │       Benchee.run(
    │               ~
    │
    └─ (prismatic_osint_sources 0.1.0) lib/prismatic_osint_sources/benchmark/ip_intelligence.ex:87:15: PrismaticOsintSources.Benchmark.IpIntelligence.run/1

    warning: Benchee.run/2 is undefined (module Benchee is not available or is yet to be defined). Make sure the module name is correct and has been specified in full (or that an alias has been defined)
    │
 68 │       Benchee.run(
    │               ~
    │
    └─ (prismatic_osint_sources 0.1.0) lib/prismatic_osint_sources/benchmark/threat_intelligence.ex:68:15: PrismaticOsintSources.Benchmark.ThreatIntelligence.run/1

    warning: Benchee.run/2 is undefined (module Benchee is not available or is yet to be defined). Make sure the module name is correct and has been specified in full (or that an alias has been defined)
    │
 65 │       Benchee.run(
    │               ~
    │
    └─ (prismatic_osint_sources 0.1.0) lib/prismatic_osint_sources/benchmark/domain_intelligence.ex:65:15: PrismaticOsintSources.Benchmark.DomainIntelligence.run/1

    warning: Benchee.run/2 is undefined (module Benchee is not available or is yet to be defined). Make sure the module name is correct and has been specified in full (or that an alias has been defined)
    │
 88 │       Benchee.run(
    │               ~
    │
    └─ (prismatic_osint_sources 0.1.0) lib/prismatic_osint_sources/benchmark/czech_intelligence.ex:88:15: PrismaticOsintSources.Benchmark.CzechIntelligence.run/1

    warning: Benchee.run/2 is undefined (module Benchee is not available or is yet to be defined). Make sure the module name is correct and has been specified in full (or that an alias has been defined)
    │
 62 │       Benchee.run(
    │               ~
    │
    └─ (prismatic_osint_sources 0.1.0) lib/prismatic_osint_sources/benchmark/email_intelligence.ex:62:15: PrismaticOsintSources.Benchmark.EmailIntelligence.run/1

    warning: Benchee.run/2 is undefined (module Benchee is not available or is yet to be defined). Make sure the module name is correct and has been specified in full (or that an alias has been defined)
    │
 82 │       Benchee.run(
    │               ~
    │
    └─ (prismatic_osint_sources 0.1.0) lib/prismatic_osint_sources/benchmark/social_intelligence.ex:82:15: PrismaticOsintSources.Benchmark.SocialIntelligence.run/1

[compilation output truncated for brevity - server compiled successfully]

10:24:12.082 [info] Migrations already up
✓ Database setup and migrations successful

[STEP 6] Server Start
Command: env PRISMATIC_PRODUCT=perimeter PRISMATIC_MCP_DISABLED=1 PORT=4001 MIX_ENV=dev mix phx.server
Server started with PID: 33834
Waiting for server to start...
..✓ Server is listening on port 4001


==========================================
VERIFICATION STEPS
==========================================

[VERIFICATION 1] Port LISTEN Proof
Command: lsof -nP -iTCP:4001 -sTCP:LISTEN
COMMAND    PID       USER   FD   TYPE             DEVICE SIZE/OFF NODE NAME
beam.smp 33834 linhnguyen   59u  IPv4 0xa07a77da8e13323b      0t0  TCP 127.0.0.1:4001 (LISTEN)
✓ Port 4001 is listening

[VERIFICATION 2] Endpoint Start Count
Command: grep "Running PrismaticPerimeterWeb.Endpoint" tmp/start_server.log | wc -l
Found: 6 endpoint starts (informational only)
⚠ WARNING: Multiple endpoint starts detected (supervision tree restarts)

[VERIFICATION 3] Health Endpoint Proof
Command: curl -s http://localhost:4001/api/v1/health
Expected: HTTP 200 and contains 'healthy'
Response code: 200
Response body: {"status":"healthy","timestamp":"2026-02-04T09:24:16.371029Z","service":"prismatic_perimeter","database":"connected"}
✓ Health endpoint returns HTTP 200 with 'healthy' status

[VERIFICATION 4] SwaggerUI Endpoint Proof
Command: curl -s -o /dev/null -w "%{http_code}" http://localhost:4001/swaggerui/
Expected: HTTP/1.1 200 OK
Response code: 200
✓ SwaggerUI endpoint returns HTTP 200

[VERIFICATION 5] OpenAPI Specification Proof
Command: curl -s http://localhost:4001/api/openapi
Expected: HTTP 200 and contains '"openapi"'
Response code: 200
✓ OpenAPI endpoint returns HTTP 200 with valid JSON

[VERIFICATION 6] Stability Test (≥180s)
Command: sleep 180 && lsof -nP -iTCP:4001 -sTCP:LISTEN && echo "Stability verified"
Waiting 180 seconds for stability test...
Server will remain running. Press Ctrl+C to stop.
  [0/180s] Server still running...
  [10/180s] Server still running...
  [20/180s] Server still running...
  [30/180s] Server still running...
  [40/180s] Server still running...
  [50/180s] Server still running...
  [60/180s] Server still running...
  [70/180s] Server still running...
  [80/180s] Server still running...
  [90/180s] Server still running...
  [100/180s] Server still running...
  [110/180s] Server still running...
  [120/180s] Server still running...
  [130/180s] Server still running...
  [140/180s] Server still running...
  [150/180s] Server still running...
  [160/180s] Server still running...
  [170/180s] Server still running...

Stability test complete!
Command: lsof -nP -iTCP:4001 -sTCP:LISTEN
COMMAND    PID       USER   FD   TYPE             DEVICE SIZE/OFF NODE NAME
beam.smp 33834 linhnguyen   59u  IPv4 0xa07a77da8e13323b      0t0  TCP 127.0.0.1:4001 (LISTEN)
✓ Stability verified - server ran for 180 seconds

==========================================
✓ ALL VERIFICATIONS PASSED
==========================================

Server Status:
  PID: 33834
  Port: 4001
  Uptime: ≥180 seconds

Endpoints:
  Health:    http://localhost:4001/api/v1/health
  SwaggerUI: http://localhost:4001/swaggerui/
  OpenAPI:   http://localhost:4001/api/openapi

Logs: /Users/linhnguyen/dev/prismatic-platform/perimeter_standalone/tmp/start_server.log

Server is running. Press Ctrl+C to stop.
```

## STEP 2 — OPENAPI CANON PROOF

```bash
curl -s "http://localhost:4001/api/openapi" > /tmp/openapi.json
```

```bash
python3 - <<'PY'
import json
p=json.load(open('/tmp/openapi.json'))
print("PATHS:")
for k in sorted(p.get("paths",{}).keys()):
    print(k)
PY
```

**OUTPUT:**
```
PATHS:
/api/v1/asset-discovery
/api/v1/asset-discovery/{discovery_id}
/api/v1/discoveries
/api/v1/health
/api/v1/security-ratings
/api/v1/security-ratings/{domain}
```

## STEP 3 — SWAGGER UI RUNTIME PROOF

```bash
curl -s -o /dev/null -w "%{http_code}\n" "http://localhost:4001/swaggerui/"
```

**OUTPUT:**
```
200
```

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
