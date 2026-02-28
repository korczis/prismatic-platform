# Perimeter External Integrations Audit

## External Dependencies Identified

### 1. DNS Resolution
- **Library**: Built-in Erlang `:inet_res`
- **Configuration**: No external config needed
- **Location**: `apps/prismatic_perimeter_web/lib/perimeter_web/discovery/network_analyzer.ex:63`
- **Runtime Mode**: REAL - performs actual DNS lookups
- **Failure Mode**: Returns empty list on query failure
- **MVP Requirement**: FUNCTIONAL - no additional config needed

### 2. HTTP Client
- **Library**: Built-in Erlang `:httpc`
- **Configuration**: No external config needed
- **Location**: `apps/prismatic_perimeter_web/lib/perimeter_web/discovery/network_analyzer.ex:115`
- **Runtime Mode**: REAL - performs actual HTTP requests
- **Failure Mode**: Returns `:http_failed` on connection errors
- **MVP Requirement**: FUNCTIONAL - no additional config needed

### 3. TLS Inspection
- **Library**: Custom implementation via `perform_tls_handshake/1`
- **Configuration**: No external config visible
- **Location**: `apps/prismatic_perimeter_web/lib/perimeter_web/discovery/network_analyzer.ex:89`
- **Runtime Mode**: REAL - performs actual TLS handshakes
- **Failure Mode**: Returns `:tls_failed` on handshake errors
- **MVP Requirement**: FUNCTIONAL - basic TLS check works

### 4. OSINT Providers (REFERENCED but NOT INTEGRATED)

References found (EVID-015) but no actual integrations:

#### Shodan
- **References**: Benchmark files, sandbox audit logger, documentation
- **Environment Variable**: None found (EVID-016)
- **Actual Integration**: NONE
- **Required for MVP**: Would enhance asset discovery
- **Enable Steps**:
  1. Add SHODAN_API_KEY to environment
  2. Implement adapter in PrismaticOsintSources.Adapters.Global.Shodan
  3. Wire into NetworkAnalyzer

#### VirusTotal
- **References**: Benchmark files, documentation
- **Environment Variable**: None found (EVID-016)
- **Actual Integration**: NONE
- **Required for MVP**: Would enhance threat intelligence
- **Enable Steps**:
  1. Add VIRUSTOTAL_API_KEY to environment
  2. Implement adapter
  3. Wire into threat intelligence pipeline

#### AbuseIPDB
- **References**: Benchmark files
- **Environment Variable**: None found (EVID-016)
- **Actual Integration**: NONE
- **Required for MVP**: Would enhance IP reputation
- **Enable Steps**: Similar to above

#### Censys
- **References**: Documentation only
- **Environment Variable**: None found
- **Actual Integration**: NONE
- **Required for MVP**: Would enhance certificate discovery

### 5. PostgreSQL Database
- **Status**: CONNECTED (EVID-003 shows "database":"connected")
- **Tables**: perimeter_discoveries, perimeter_assets exist (EVID-011)
- **Configuration**: Standard Ecto config in config files
- **Runtime Mode**: REAL - connected and functional
- **Failure Mode**: Phase 5 not enabled, so persistence bypassed
- **MVP Requirement**: Enable Phase 5 to use existing tables

### 6. MCP (Model Context Protocol)
- **Status**: DISABLED but still trying to connect
- **Environment Variable**: PRISMATIC_MCP_DISABLED=1
- **Error**: Connection refused errors in logs (EVID-010)
- **Location**: PrismaticClaude.Bridges.McpConnector
- **Runtime Mode**: BROKEN - attempting connection despite being disabled
- **Failure Mode**: Logs warnings every 5 seconds
- **MVP Requirement**: NOT REQUIRED - should be fully disabled

### 7. Background Job Processing
- **Library**: Not identified
- **Configuration**: None visible
- **Runtime Mode**: No evidence of job processing
- **MVP Requirement**: Would be needed for async discovery

### 8. Redis/Cache
- **Library**: Not actively used
- **Environment Variable**: None found
- **Runtime Mode**: NOT CONFIGURED
- **MVP Requirement**: Optional for performance

### 9. Email/Notification Services
- **Library**: Not identified
- **Configuration**: None visible
- **Runtime Mode**: NOT CONFIGURED
- **MVP Requirement**: Optional for alerts

### 10. Certificate Transparency Logs
- **Service**: crt.sh referenced in documentation
- **Configuration**: None found
- **Runtime Mode**: NOT INTEGRATED
- **MVP Requirement**: Would enhance certificate discovery

## Summary of External Integration Status

### Fully Functional (No Config Needed)
1. DNS Resolution (via :inet_res)
2. HTTP Client (via :httpc)
3. TLS Inspection (custom implementation)
4. PostgreSQL (connected but unused due to Phase 5 disabled)

### Broken/Misconfigured
1. MCP Connector (should be fully disabled but isn't)

### Referenced but Not Integrated
1. Shodan API
2. VirusTotal API
3. AbuseIPDB
4. Censys
5. GreyNoise
6. BinaryEdge
7. AlienVault OTX
8. Certificate Transparency logs

### Not Present
1. Background job processing
2. Redis/caching
3. Email notifications
4. Webhook delivery

## Minimal Steps to Enable Core Functionality

### Priority 1: Enable Phase 2 (Discovery)
**Config-only change**:
```elixir
# In apps/prismatic_perimeter_web/config/dev.exs add:
config :prismatic_perimeter_web, :enabled_phases, [1, 2]
```
**Result**: Discovery endpoints would become available with existing DNS/TLS/HTTP analyzers

### Priority 2: Enable Phase 5 (Persistence)
**Config-only change**:
```elixir
config :prismatic_perimeter_web, :enabled_phases, [1, 2, 3, 4, 5]
```
**Result**: Data would persist to existing database tables

### Priority 3: Fix MCP Connector
**Code change needed**: Properly respect PRISMATIC_MCP_DISABLED environment variable
**Location**: `apps/prismatic_claude/lib/prismatic_claude/bridges/mcp_connector.ex`

### Priority 4: Add OSINT Provider (Example: Shodan)
**Config + Code changes**:
1. Set environment: `export SHODAN_API_KEY=your_key`
2. Implement adapter at expected location
3. Wire into discovery pipeline

## Evidence References
- External service references: EVID-015
- Missing API keys: EVID-016
- Database connectivity: EVID-003, EVID-011
- MCP errors: EVID-010
- Network analyzer code: Direct file inspection

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
