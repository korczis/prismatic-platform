# Prismatic Perimeter — Canonical Phase 5-7 Specification
**CANONICAL — CONTRACTUAL SPECIFICATION**

**Generated**: 2026-02-04
**Status**: CANONICAL CONTRACTUAL SPECIFICATION
**Authority**: Implementation Contract for Phases 5-7
**Baseline**: Extends Phase 1-4 (Complete)
**Legal Status**: Technical specification only. No compliance, audit, or regulatory claims.

---

## 0. Scope & Invariants

### What Phases 5-7 ARE
- Enhanced data collection from public sources (Certificate Transparency, WHOIS/RDAP, ASN databases)
- Threat intelligence integration with user-provided API keys (VirusTotal, Shodan, Abuse.ch)
- Advanced analysis using real vulnerability data (CVE databases, TLS grading, port analysis)
- Evidence-based risk calculations from actual discovered threats

### What Phases 5-7 ARE NOT
- Network exploitation or vulnerability exploitation tools
- Active attacks or penetration testing capabilities
- Credential harvesting or password testing systems
- Traffic interception or man-in-the-middle capabilities
- Automated remediation or system modification tools

### Inherited Invariants from Phase 1-4
- **Synchronous execution model**: No background jobs, all operations block until complete
- **PostgreSQL persistence**: All data stored in database, survives restarts
- **Real data only**: No synthetic responses, mock data, or fabricated results
- **Explicit failure modes**: Every failure mapped to specific HTTP status code
- **Read-only network operations**: Never modify target systems

### Security Posture
- **No stored credentials**: API keys provided per-request, never persisted
- **Rate limiting enforced**: Respect third-party API quotas
- **Audit logging**: All external API calls logged with timestamps and targets
- **Data classification**: PII and sensitive data marked, access controlled
- **Timeout protection**: All network operations have maximum execution time

---

## 1. Phase 5: Enhanced Discovery

### 1.1 Certificate Transparency Log Integration

**Data Source**: Public CT logs via HTTP APIs
**Protocol**: REST API over HTTPS
**Access Model**: Free, no authentication required
**Rate Limits**: 10 requests/second per log server

**Implementation**:
```elixir
defmodule PrismaticPerimeter.Discovery.CertificateTransparency do
  @ct_logs [
    "https://ct.googleapis.com/logs/argon2023/",
    "https://ct.cloudflare.com/logs/nimbus2023/"
  ]

  def search_certificates(domain) do
    # Query CT logs for certificates matching domain
    # Returns list of certificates with issuance dates
  end
end
```

**Data Collected**:
- Certificate serial numbers
- Issuance timestamps
- Issuer organization names
- Subject alternative names
- Certificate validity periods

**Failure Behavior**:
- Connection timeout: 30 seconds
- Retry policy: 3 attempts with exponential backoff
- Partial failure: Continue with available logs
- Complete failure: Return {:error, :ct_unavailable}

**Evidence Produced**:

*Example: Data shape only (non-exhaustive). Field presence illustrative. Values are not normative.*

*Example: Data shape only (non-exhaustive). Field presence illustrative. Values are not normative.*

```elixir
%{
  type: "certificate_transparency",
  source: "ct.googleapis.com",
  certificates: [
    %{
      serial: "04:e6:fb:a2:...",
      issued_at: ~U[2024-01-15 12:00:00Z],
      issuer: "Let's Encrypt",
      san_domains: ["example.com", "*.example.com"]
    }
  ],
  query_timestamp: ~U[2026-02-04 10:30:00Z]
}
```

### 1.2 WHOIS/RDAP Integration

**Data Source**: RDAP servers for domain registrars
**Protocol**: RDAP (RFC 7482) over HTTPS
**Access Model**: Free, no authentication required
**Bootstrap**: IANA RDAP Bootstrap Service

**Implementation**:
```elixir
defmodule PrismaticPerimeter.Discovery.RDAP do
  @bootstrap_url "https://data.iana.org/rdap/dns.json"

  def query_domain(domain) do
    # 1. Query bootstrap service for authoritative RDAP server
    # 2. Query RDAP server for domain information
    # 3. Parse and normalize response
  end
end
```

**Data Collected**:
- Domain registration date
- Expiration date
- Registrar name
- Name servers
- Domain status flags
- Registrant country (if public)

**Failure Behavior**:
- RDAP server timeout: 15 seconds
- Fallback to legacy WHOIS if RDAP fails
- Rate limiting: Honor 429 responses
- Complete failure: Return {:error, :rdap_unavailable}

**Evidence Produced**:

*Example: Data shape only (non-exhaustive). Field presence illustrative. Values are not normative.*

*Example: Data shape only (non-exhaustive). Field presence illustrative. Values are not normative.*

```elixir
%{
  type: "domain_registration",
  source: "rdap.verisign.com",
  registration_date: ~D[2010-03-15],
  expiration_date: ~D[2025-03-15],
  registrar: "GoDaddy.com, LLC",
  name_servers: ["ns1.example.com", "ns2.example.com"],
  status: ["clientTransferProhibited", "clientUpdateProhibited"]
}
```

### 1.3 ASN (Autonomous System Number) Lookup

**Data Source**: Team Cymru IP-to-ASN service
**Protocol**: DNS queries to asn.cymru.com
**Access Model**: Free, no authentication
**Alternative**: MaxMind GeoLite2 ASN database (local file)

**Implementation**:
```elixir
defmodule PrismaticPerimeter.Discovery.ASN do
  def lookup_ip(ip_address) do
    # Reverse IP and query via DNS TXT record
    # Parse ASN, organization, country from response
  end
end
```

**Data Collected**:
- AS Number
- AS Organization name
- Network prefix
- Country code
- BGP announcement date

**Failure Behavior**:
- DNS timeout: 5 seconds
- Fallback to local MaxMind database if available
- Complete failure: Return nil ASN data

**Evidence Produced**:

*Example: Data shape only (non-exhaustive). Field presence illustrative. Values are not normative.*

*Example: Data shape only (non-exhaustive). Field presence illustrative. Values are not normative.*

```elixir
%{
  type: "asn_info",
  ip: "93.184.216.34",
  asn: 15133,
  organization: "Edgecast Inc.",
  network: "93.184.216.0/24",
  country: "US"
}
```

### 1.4 GeoIP Location

**Data Source**: MaxMind GeoLite2 City database
**Protocol**: Local MMDB file lookup
**Access Model**: Free with registration, updated weekly
**License**: Creative Commons Attribution-ShareAlike 4.0

**Implementation**:
```elixir
defmodule PrismaticPerimeter.Discovery.GeoIP do
  @database_path "/var/lib/geoip/GeoLite2-City.mmdb"

  def lookup(ip_address) do
    # Open MMDB file, lookup IP, return location data
  end
end
```

**Data Collected**:
- Country, region, city
- Latitude/longitude
- Timezone
- Accuracy radius

**Failure Behavior**:
- Database file missing: Log warning, return nil
- Invalid IP: Return nil
- No retry mechanism (local file)

**Evidence Produced**:

*Example: Data shape only (non-exhaustive). Field presence illustrative. Values are not normative.*

*Example: Data shape only (non-exhaustive). Field presence illustrative. Values are not normative.*

```elixir
%{
  type: "geo_location",
  ip: "93.184.216.34",
  country: "United States",
  city: "Los Angeles",
  coordinates: {34.0522, -118.2437},
  accuracy_radius_km: 10
}
```

### 1.5 Reverse DNS

**Data Source**: DNS PTR records
**Protocol**: DNS over UDP/TCP port 53
**Access Model**: Free, uses system resolver

**Implementation**:
```elixir
defmodule PrismaticPerimeter.Discovery.ReverseDNS do
  def lookup(ip_address) do
    :inet_res.gethostbyaddr(ip_tuple)
  end
end
```

**Data Collected**:
- PTR record hostnames
- Resolution timestamp

**Failure Behavior**:
- NXDOMAIN: Valid result (no PTR record)
- Timeout: 5 seconds
- Complete failure: Return nil

**Evidence Produced**:

*Example: Data shape only (non-exhaustive). Field presence illustrative. Values are not normative.*

*Example: Data shape only (non-exhaustive). Field presence illustrative. Values are not normative.*

```elixir
%{
  type: "reverse_dns",
  ip: "93.184.216.34",
  hostname: "example.com",
  resolved_at: ~U[2026-02-04 10:30:00Z]
}
```

---

## 2. Phase 6: Threat Intelligence

### Threat Intelligence Trust Model

**CRITICAL DISCLAIMER**: All threat intelligence data represents external assertions, not verified facts.

**System Posture**:
- All threat intelligence data is third-party opinion, not ground truth
- The system does not verify, validate, or reconcile conflicting intelligence
- The system does not endorse or confirm accuracy of any external claims
- Results are evidence references only, not security findings
- Absence of threat intelligence data does NOT imply absence of risk
- Conflicting reports from different sources are recorded without resolution

**Data Treatment**:
- External reputation scores are vendor opinions, not technical measurements
- Malware classifications reflect vendor detection heuristics, not behavioral analysis
- IP/domain blacklists represent external assertions, not verified malicious activity
- Historical data may be incomplete, outdated, or contextually irrelevant

**Evidence vs Findings**:
- System records: "VirusTotal vendor X reports classification Y"
- System does NOT record: "Domain is malicious" or "IP is compromised"
- Evidence includes confidence indicators when provided by external sources
- Evidence includes timestamps to reflect temporal nature of assessments

---

### 2.1 VirusTotal Integration

**Data Source**: VirusTotal API v3
**Protocol**: REST API over HTTPS
**Access Model**: API key required (user-provided)
**Quotas**: Free tier: 500 requests/day, 4 requests/minute

**Implementation**:
```elixir
defmodule PrismaticPerimeter.ThreatIntel.VirusTotal do
  @base_url "https://www.virustotal.com/api/v3"

  def check_domain(domain, api_key) do
    # GET /domains/{domain}
    # Returns reputation, detected URLs, samples
  end

  def check_ip(ip, api_key) do
    # GET /ip_addresses/{ip}
    # Returns reputation, detected URLs, samples
  end
end
```

**Data Collected**:
- Reputation score (0-100)
- Detection count by security vendors
- Categories (phishing, malware, etc.)
- Last analysis date
- Detected malicious URLs
- Associated malware samples

**Failure Behavior**:
- 401 Unauthorized: Invalid API key
- 429 Too Many Requests: Rate limit exceeded
- Timeout: 30 seconds
- Complete failure: Return {:error, :virustotal_unavailable}

**Evidence Produced**:

*Example: Data shape only (non-exhaustive). Field presence illustrative. Values are not normative.*
```elixir
%{
  type: "virustotal_reputation",
  target: "example.com",
  reputation_score: 0,  # 0 = clean, higher = worse
  malicious_detections: 0,
  suspicious_detections: 0,
  categories: [],
  last_analysis: ~U[2026-02-01 15:30:00Z],
  vendors_checked: 87
}
```

### 2.2 Shodan Integration

**Data Source**: Shodan API
**Protocol**: REST API over HTTPS
**Access Model**: API key required (user-provided)
**Quotas**: Free tier: 100 queries/month

**Implementation**:
```elixir
defmodule PrismaticPerimeter.ThreatIntel.Shodan do
  @base_url "https://api.shodan.io"

  def search_host(ip, api_key) do
    # GET /shodan/host/{ip}
    # Returns open ports, services, vulnerabilities
  end
end
```

**Data Collected**:
- Open ports and services
- Service banners
- Operating system detection
- Known vulnerabilities (CVEs)
- SSL/TLS certificate details
- Historical scan data

**Failure Behavior**:
- 401 Unauthorized: Invalid API key
- 402 Payment Required: Quota exceeded
- 404 Not Found: No data for IP
- Timeout: 30 seconds

**Evidence Produced**:

*Example: Data shape only (non-exhaustive). Field presence illustrative. Values are not normative.*
```elixir
%{
  type: "shodan_exposure",
  ip: "93.184.216.34",
  open_ports: [80, 443, 22],
  services: [
    %{port: 80, product: "nginx", version: "1.18.0"},
    %{port: 443, product: "nginx", version: "1.18.0"},
    %{port: 22, product: "OpenSSH", version: "7.4"}
  ],
  vulnerabilities: ["CVE-2021-23017"],
  last_scan: ~U[2026-01-28 09:15:00Z]
}
```

### 2.3 Abuse.ch Threat Feeds

**Data Source**: Abuse.ch threat intelligence feeds
**Protocol**: HTTPS download of CSV/JSON feeds
**Access Model**: Free, no authentication
**Update Frequency**: Hourly

**Feeds**:
- URLhaus: Malicious URLs
- Feodo Tracker: Banking trojans C&C
- SSL Blacklist: Malicious SSL certificates

**Implementation**:
```elixir
defmodule PrismaticPerimeter.ThreatIntel.AbuseCH do
  @feeds %{
    urlhaus: "https://urlhaus.abuse.ch/downloads/csv_recent/",
    feodo: "https://feodotracker.abuse.ch/downloads/ipblocklist_recommended.json",
    sslbl: "https://sslbl.abuse.ch/blacklist/sslblacklist.csv"
  }

  def check_indicators(domain, ip) do
    # Download feeds, check for matches
  end
end
```

**Data Collected**:
- Malicious URL listings
- C&C server indicators
- Malicious certificate fingerprints
- First seen/last seen dates
- Malware family associations

**Failure Behavior**:
- Download timeout: 60 seconds
- Parse error: Skip malformed entries
- Complete failure: Use cached feed if < 24 hours old

**Evidence Produced**:

*Example: Data shape only (non-exhaustive). Field presence illustrative. Values are not normative.*
```elixir
%{
  type: "abuse_ch_threats",
  matches: [
    %{
      feed: "urlhaus",
      indicator: "http://example.com/malware.exe",
      threat: "Emotet",
      first_seen: ~U[2026-01-15 08:00:00Z],
      confidence: "high"
    }
  ]
}
```

---

## 3. Phase 7: Advanced Analysis

### 3.1 Port Discovery

**AUTHORIZATION REQUIREMENT - MANDATORY**:
- Port scanning is DISABLED by default
- Port scanning requires explicit, user-provided authorization flag per request
- Without explicit authorization flag, the system MUST refuse execution and return HTTP 403
- Authorization flag must specify target domain/IP explicitly
- Evidence MUST record target, timestamp, and authorization flag presence

**Method**: TCP SYN scan of common ports
**Limitation**: Top 100 ports only (performance constraint)
**Protocol**: Raw sockets or TCP connect() fallback
**Legal Compliance**: User assumes full legal responsibility for authorization

**Implementation**:
```elixir
defmodule PrismaticPerimeter.Analysis.PortScanner do
  @common_ports [21, 22, 23, 25, 53, 80, 110, 443, 445, 3306, 3389, 8080, 8443]

  def scan_ports(ip, opts \\ []) do
    # Attempt TCP connection to each port
    # Record open/closed/filtered status
  end
end
```

**Data Collected**:
- Port number and state (open/closed/filtered)
- Service detection via banner grab
- Response time

**Failure Behavior**:
- Connection timeout: 5 seconds per port
- Host unreachable: Abort scan
- Permission denied: Fallback to connect() scan

**Evidence Produced**:

*Example: Data shape only (non-exhaustive). Field presence illustrative. Values are not normative.*
```elixir
%{
  type: "port_scan",
  ip: "93.184.216.34",
  ports: [
    %{port: 80, state: "open", service: "http"},
    %{port: 443, state: "open", service: "https"},
    %{port: 22, state: "closed"},
    %{port: 3306, state: "filtered"}
  ],
  scan_time_ms: 4523
}
```

### 3.2 CVE Vulnerability Mapping

**Data Source**: NIST NVD (National Vulnerability Database)
**Protocol**: REST API over HTTPS
**Access Model**: Free, optional API key for higher rate limits
**Update Method**: Daily sync to local database

**Implementation**:
```elixir
defmodule PrismaticPerimeter.Analysis.CVEMapper do
  @nvd_api "https://services.nvd.nist.gov/rest/json/cves/2.0"

  def find_cves(product, version) do
    # Query NVD for CVEs matching product/version
    # Calculate CVSS scores and severity
  end
end
```

**Data Collected**:
- CVE identifiers
- CVSS v3.1 scores and vectors
- Vulnerability descriptions
- CWE classifications
- Affected version ranges
- Patch availability

**Failure Behavior**:
- API timeout: 30 seconds
- Rate limit: 5 requests/30 seconds without key
- Fallback: Use local CVE database if available

**Evidence Produced**:

*Example: Data shape only (non-exhaustive). Field presence illustrative. Values are not normative.*
```elixir
%{
  type: "cve_vulnerabilities",
  product: "nginx",
  version: "1.18.0",
  vulnerabilities: [
    %{
      cve_id: "CVE-2021-23017",
      cvss_score: 7.5,
      severity: "high",
      vector: "CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:N/I:N/A:H",
      description: "DNS resolver vulnerability...",
      published: ~D[2021-05-25],
      patched_versions: ["1.20.1", "1.21.0"]
    }
  ]
}
```

### 3.3 TLS Security Grading

### Explicit TLS Posture Change

**BREAKING BEHAVIOR CHANGE FROM MVP PHASES 1-4**:

**Phase 1-4 TLS Posture**:
- TLS analysis was observational only
- Certificate verification MAY be disabled (verify: :verify_none)
- No authenticity guarantee claimed
- Connections accepted regardless of certificate validity
- Security warnings noted but did not block operations

**Phase 7 TLS Posture**:
- TLS verification is authenticated and enforced
- Certificate chain validation is REQUIRED
- Invalid or unverifiable certificates result in explicit failure states
- Expired certificates cause operation failure
- Self-signed certificates cause operation failure (unless explicitly bypassed)
- This represents a BREAKING BEHAVIOR CHANGE compared to MVP

**Migration Impact**: Phase 7 implementation will fail on targets that Phase 1-4 successfully analyzed if those targets have certificate validation issues.

**Method**: Mozilla SSL Configuration Scanner rules
**Reference**: SSL Labs grading methodology
**Implementation**: Local analysis of TLS handshake data with mandatory certificate validation

**Implementation**:
```elixir
defmodule PrismaticPerimeter.Analysis.TLSGrader do
  def grade_tls(tls_info) do
    # Analyze protocol versions, cipher suites, certificates
    # Apply scoring rules from Mozilla guidelines
  end
end
```

**Analysis Factors**:
- Protocol versions (penalty for SSLv3, TLSv1.0)
- Cipher strength (prefer AEAD ciphers)
- Perfect Forward Secrecy support
- Certificate validation (chain, expiry, key size)
- HSTS header presence
- Certificate Transparency compliance

**Scoring**:
- A+: Modern config with HSTS
- A: Modern config, no issues
- B: Intermediate config, minor issues
- C: Old config, security concerns
- F: Critical issues (expired cert, SSLv3)

**Evidence Produced**:

*Example: Data shape only (non-exhaustive). Field presence illustrative. Values are not normative.*
```elixir
%{
  type: "tls_grade",
  grade: "B",
  score: 75,
  findings: [
    %{issue: "TLSv1.0 enabled", severity: "medium", points_deducted: 20},
    %{issue: "Missing HSTS header", severity: "low", points_deducted: 5}
  ],
  recommended_config: "Mozilla Intermediate"
}
```

### 3.4 Real Vulnerability Data

**Sources**:
1. **Service version detection** → CVE mapping
2. **Weak TLS configurations** → Concrete attack vectors
3. **Missing security headers** → Exploitation risks
4. **Open administrative ports** → Access control failures

**Implementation**:
```elixir
defmodule PrismaticPerimeter.Analysis.VulnerabilityAnalyzer do
  def analyze_target(discovery_data) do
    vulns = []

    # Check service versions against CVE database
    vulns = vulns ++ check_service_cves(discovery_data.services)

    # Check TLS weaknesses
    vulns = vulns ++ check_tls_vulnerabilities(discovery_data.tls_data)

    # Check missing security headers
    vulns = vulns ++ check_header_vulnerabilities(discovery_data.http_headers)

    # Check exposed services
    vulns = vulns ++ check_exposed_services(discovery_data.ports)

    vulns
  end
end
```

**Vulnerability Categories**:
- **Critical**: RCE, authentication bypass, data exposure
- **High**: Privilege escalation, DoS with low complexity
- **Medium**: Information disclosure, weak crypto
- **Low**: Missing best practices, deprecated protocols

**Evidence Produced**:

*Example: Data shape only (non-exhaustive). Field presence illustrative. Values are not normative.*
```elixir
%{
  type: "vulnerability_assessment",
  vulnerabilities: [
    %{
      id: "NGINX-CVE-2021-23017",
      type: "known_cve",
      severity: "high",
      cvss: 7.5,
      description: "DNS resolver buffer overflow",
      evidence: %{
        detected_version: "1.18.0",
        vulnerable_range: "1.6.2-1.20.0"
      },
      remediation: "Upgrade to nginx 1.20.1 or later"
    },
    %{
      id: "TLS-WEAK-CIPHER",
      type: "configuration",
      severity: "medium",
      description: "Weak cipher suite enabled",
      evidence: %{
        cipher: "TLS_RSA_WITH_3DES_EDE_CBC_SHA",
        strength: "112-bit"
      },
      remediation: "Disable 3DES ciphers"
    }
  ],
  summary: %{
    critical: 0,
    high: 1,
    medium: 2,
    low: 5
  }
}
```

---

## 4. Non-Canonical Endpoint Resolution

### Current Synthetic Endpoints

The following endpoints currently return synthetic data and must be resolved:

#### 4.1 /api/v1/compliance

**Current State**: Returns mock NIS2/ZKB compliance scores
**Resolution**: Returns HTTP 501 Not Implemented until explicitly implemented as LLM interpretation only
**Rationale**: Legal compliance cannot be automated from network data
**Future Implementation**: LLM-based interpretation layer only (see Compliance Interpretation section below)

#### 4.2 /api/v1/risk-score

**Current State**: Returns random risk scores
**Resolution**: Implemented only after Phase 7, based strictly on real discovered data
**Implementation**: Evidence-based calculation using actual technical findings
```elixir
def calculate_risk_score(domain) do
  # Aggregate data from:
  # - Discovery (exposed services)
  # - Threat intel (reputation)
  # - Vulnerabilities (CVEs found)
  # - Configuration (TLS grade)

  base_score = 50

  # Adjust based on findings
  score = score - (critical_vulns * 15)
  score = score - (high_vulns * 10)
  score = score - (reputation_issues * 20)
  score = score - (weak_tls * 5)

  %{
    score: max(0, min(100, score)),
    factors: [...detailed factors...],
    confidence: 0.75,  # Based on data completeness
    calculation_method: "weighted_aggregate"
  }
end
```

#### 4.3 /api/v1/vulnerabilities

**Current State**: Returns example CVEs
**Resolution**: Implemented only after Phase 7, based strictly on real CVE mapping
**Implementation**:
- Query discovered services/versions against actual CVE database
- Return only actual vulnerabilities found through technical analysis
- Include real CVSS scores from NIST NVD
- Include actual remediation guidance where available
- No synthetic, mock, or demo vulnerability data

---

## 5. External Dependencies Matrix

### Phase 5 Dependencies

| Dependency | Type | Access | Mandatory | Failure Impact |
|------------|------|--------|-----------|----------------|
| CT Logs (Google, Cloudflare) | HTTPS API | Free | Optional | No certificate history |
| IANA RDAP Bootstrap | HTTPS | Free | Optional | No domain registration data |
| Team Cymru ASN | DNS | Free | Optional | No AS information |
| MaxMind GeoLite2 | Local file | Free registration | Optional | No geolocation |
| DNS Resolvers | System | Free | Mandatory | Phase fails |

### Phase 6 Dependencies

| Dependency | Type | Access | Mandatory | Failure Impact |
|------------|------|--------|-----------|----------------|
| VirusTotal API | HTTPS | API key | Optional | No reputation data |
| Shodan API | HTTPS | API key | Optional | No exposure data |
| Abuse.ch Feeds | HTTPS | Free | Optional | No threat matching |

### Phase 7 Dependencies

| Dependency | Type | Access | Mandatory | Failure Impact |
|------------|------|--------|-----------|----------------|
| NIST NVD API | HTTPS | Free | Recommended | No CVE mapping |
| Local CVE Database | File/DB | Mirror | Optional | Fallback for NVD |
| Port scan capability | OS | Root/CAP_NET_RAW | Optional | Limited to connect() scan |

---

## 6. Acceptance Criteria

### Phase 5 Acceptance

1. **Certificate Transparency**
   - [ ] Queries at least 2 CT logs successfully
   - [ ] Returns real certificates for domain
   - [ ] Handles CT log timeouts gracefully
   - [ ] Evidence includes certificate serial numbers

2. **WHOIS/RDAP**
   - [ ] Queries correct authoritative RDAP server
   - [ ] Falls back to WHOIS on RDAP failure
   - [ ] Parses registration/expiry dates correctly
   - [ ] Handles rate limits without crashing

3. **ASN Lookup**
   - [ ] Returns correct AS number for IP
   - [ ] Includes organization name
   - [ ] Works for both IPv4 and IPv6

4. **GeoIP**
   - [ ] Returns approximate location for IP
   - [ ] Handles missing database file gracefully
   - [ ] Updates database weekly (if configured)

5. **Reverse DNS**
   - [ ] Returns PTR records when available
   - [ ] Handles NXDOMAIN appropriately
   - [ ] Timeout protection in place

### Phase 6 Acceptance

1. **VirusTotal Integration**
   - [ ] Accepts user-provided API key
   - [ ] Never stores API key
   - [ ] Returns real reputation scores
   - [ ] Handles rate limits correctly
   - [ ] Invalid key returns 401

2. **Shodan Integration**
   - [ ] Returns real port/service data
   - [ ] Maps CVEs to services
   - [ ] Quota exceeded returns appropriate error
   - [ ] No data returns empty result, not error

3. **Abuse.ch Feeds**
   - [ ] Downloads current feeds
   - [ ] Caches for 1 hour minimum
   - [ ] Matches indicators correctly
   - [ ] Parse errors don't crash processing

### Phase 7 Acceptance

1. **Port Discovery**
   - [ ] Scans top 100 ports in < 30 seconds
   - [ ] Correctly identifies open/closed/filtered
   - [ ] Service detection via banner grab
   - [ ] Handles unreachable hosts

2. **CVE Mapping**
   - [ ] Maps services to real CVEs
   - [ ] CVSS scores are accurate
   - [ ] Includes remediation guidance
   - [ ] Local database fallback works

3. **TLS Grading**
   - [ ] Grade matches SSL Labs methodology
   - [ ] Identifies specific weaknesses
   - [ ] Provides actionable remediation
   - [ ] Handles non-TLS services

4. **Risk Score Calculation**
   - [ ] Based on real discovered data
   - [ ] Reproducible from same inputs
   - [ ] Factors are explainable
   - [ ] Confidence reflects data quality

---

## 7. Explicit Non-Goals

### What the System Will NOT Do

1. **Active Exploitation**
   - No vulnerability exploitation attempts
   - No password/credential testing
   - No denial of service testing
   - No data extraction beyond metadata

2. **Traffic Interception**
   - No packet capture/analysis
   - No man-in-the-middle capabilities
   - No SSL/TLS decryption
   - No protocol downgrade attacks

3. **Automated Remediation**
   - No automatic patching
   - No configuration changes
   - No firewall rule modifications
   - No service restarts

4. **Continuous Monitoring**
   - No real-time alerting
   - No scheduled scans
   - No change detection
   - No trend analysis

5. **Deep Vulnerability Assessment**
   - No authenticated scanning
   - No web application testing
   - No SQL injection detection
   - No XSS/CSRF detection

6. **Compliance Automation**
   - No automated compliance scoring
   - No regulatory requirement mapping
   - No audit report generation
   - No control assessment

### Data Collection Boundaries

1. **Network Layer**
   - DNS records: Public only
   - Certificates: Public CT logs only
   - Ports: TCP connect only, no UDP
   - Services: Banner grab only, no brute force

2. **Application Layer**
   - HTTP headers: Single GET request only
   - No form submission
   - No authentication attempts
   - No cookie manipulation

3. **Intelligence Layer**
   - Third-party APIs: User-provided keys only
   - No dark web scanning
   - No social media OSINT
   - No employee enumeration

### Legal & Ethical Boundaries

1. **Authorization**
   - Port scanning requires explicit permission
   - Document all scanning activities
   - Respect robots.txt for web requests
   - Honor rate limits always

2. **Data Handling**
   - No storage of credentials/passwords
   - No PII beyond domain registration
   - Audit logs retained 90 days maximum
   - User API keys never logged

3. **Third-Party Services**
   - Comply with all ToS
   - No account sharing
   - No quota circumvention
   - No API key harvesting

---

## Implementation Priority

### Phase 5 (2 weeks)
1. WHOIS/RDAP (most valuable for age/ownership)
2. Certificate Transparency (security posture indicator)
3. ASN lookup (infrastructure understanding)
4. GeoIP (lower priority, nice-to-have)
5. Reverse DNS (lowest priority)

### Phase 6 (1 week)
1. VirusTotal (if customer has key)
2. Abuse.ch feeds (free, high-value)
3. Shodan (if customer has key)

### Phase 7 (2 weeks)
1. CVE mapping (critical for risk assessment)
2. TLS grading (security posture)
3. Risk score calculation (aggregate metric)
4. Port discovery (regulatory requirement)

### Total Timeline: 5 weeks

---

## Technical Defensibility

Each data source and analysis method must be legally and technically defensible:

1. **Public Data Only**: All information gathered is publicly accessible
2. **Industry Standards**: Following NIST, OWASP, Mozilla guidelines
3. **Reproducible Results**: Same inputs produce same outputs
4. **Evidence-Based**: Every claim backed by concrete evidence
5. **Audit Trail**: Complete logging of all operations
6. **Error Transparency**: Failures are explicit and documented

---

## 8. Compliance Interpretation (LLM-Based, Non-Binding)

**MANDATORY DISCLAIMER**: This compliance functionality is NOT part of Phases 5-7 technical implementation.

**Compliance Layer Definition**:
- Compliance interpretation is an OPTIONAL, FINAL layer applied after Phase 7 completion
- Compliance interpretation uses Large Language Models (LLMs) to interpret EXISTING technical evidence only
- Compliance interpretation requires explicit user enablement (DISABLED by default)
- If LLM services are unavailable, compliance interpretation is unavailable (no fallback automation)

**Compliance Output Constraints**:
Compliance interpretation produces ONLY:
- Narrative explanations of technical findings
- Mappings of technical evidence to regulatory language
- Contextual descriptions of discovered data
- References to specific regulation sections

**Compliance MUST NOT Produce**:
- Compliance scores, percentages, or grades
- Pass/fail determinations
- Claims of regulatory fulfillment
- Audit conclusions or certifications
- Legal advice or recommendations

**Mandatory Disclaimers**:
All compliance interpretation outputs MUST include:
- "Results are not legal advice"
- "Results are not regulatory audits"
- "Results have no legal or regulatory standing"
- "Results require legal review for actual compliance assessment"
- "Technical findings do not constitute compliance verification"

**Input Constraints**:
- Compliance interpretation operates ONLY on technical evidence from Phases 1-7
- No external regulatory databases or legal frameworks are queried
- No compliance scoring algorithms are applied
- LLM receives only factual technical findings as context

**Legal Protection**:
- System makes no compliance claims
- System provides technical data interpretation only
- Legal responsibility remains with system users
- No warranty or guarantee of compliance accuracy

---

*This specification is canonical. Implementation must match exactly or document deviations.*

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
