# Discovery Module

**Classification**: Network Reconnaissance Infrastructure
**Status**: Production Ready
**Last Updated**: 2026-01-02

---

## Overview

The Discovery module provides advanced network scanning and reconnaissance capabilities for OSINT investigations. It integrates industry-leading security tools through safe, controlled Elixir adapters.

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                      HardcoreScanner                            │
│              (Unified Facade & Orchestrator)                    │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│   ┌─────────────────────┐    ┌─────────────────────┐           │
│   │      Masscan        │    │       Nmap          │           │
│   │  (High-Speed Scan)  │    │  (Deep Analysis)    │           │
│   │                     │    │                     │           │
│   │  * Port discovery   │    │  * Service detect   │           │
│   │  * CIDR ranges      │    │  * OS fingerprint   │           │
│   │  * Banner grab      │    │  * NSE scripts      │           │
│   │  * Rate limiting    │    │  * Vuln detection   │           │
│   └─────────────────────┘    └─────────────────────┘           │
│                                                                 │
├─────────────────────────────────────────────────────────────────┤
│  Supporting Modules:                                            │
│  ActiveScanner | PassiveDNS | CloudDetector | ServiceFingerprint│
│  PerimeterMapper | Methodology                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

## Modules (9 Total)

| Module | Purpose | CLI Dependency |
|--------|---------|----------------|
| `Masscan` | Ultra-fast port scanning | `masscan` |
| `Nmap` | Deep service analysis | `nmap` |
| `HardcoreScanner` | Unified scanning facade | Both |
| `ActiveScanner` | Active reconnaissance | - |
| `PassiveDNS` | Passive DNS intelligence | - |
| `CloudDetector` | Cloud provider detection | - |
| `ServiceFingerprint` | Service identification | - |
| `PerimeterMapper` | Attack surface mapping | - |
| `Methodology` | Scanning methodology | - |

---

## Core Components

### Masscan Adapter (`masscan.ex`)

World's fastest port scanner - capable of scanning the entire Internet in under 6 minutes.

**Capabilities**:
- High-speed port discovery (millions of packets/second)
- CIDR range scanning
- Configurable rate limiting (safety enforced)
- Banner grabbing
- JSON output parsing

**Usage**:
```elixir
alias PrismaticOsintNetwork.Discovery.Masscan

# Check availability
Masscan.available?()
# => true

# Basic port scan
{:ok, results} = Masscan.scan("example.com", ports: [80, 443])

# Scan CIDR range with rate limiting
{:ok, results} = Masscan.scan("192.168.1.0/24",
  ports: 1..1000,
  rate: 500
)

# With banner grabbing
{:ok, results} = Masscan.scan("target.com",
  ports: [22, 80, 443],
  banners: true
)
```

**Safety Features**:
- Maximum rate: 10,000 pps (default: 1,000)
- Target validation
- Timeout enforcement (default: 60s)
- Result sanitization

---

### Nmap Adapter (`nmap.ex`)

The industry-standard network mapper with comprehensive analysis capabilities.

**Capabilities**:
- Multiple scan types (SYN, Connect, UDP, ACK, etc.)
- Service version detection (-sV)
- OS fingerprinting (-O)
- NSE script execution
- XML output parsing
- Timing templates (T0-T5)

**Scan Types**:
| Type | Flag | Description | Root Required |
|------|------|-------------|---------------|
| `:syn` | -sS | TCP SYN (stealth) | Yes |
| `:connect` | -sT | TCP Connect | No |
| `:udp` | -sU | UDP scan | Yes |
| `:ack` | -sA | Firewall detection | Yes |
| `:null` | -sN | TCP Null | Yes |
| `:fin` | -sF | TCP FIN | Yes |
| `:xmas` | -sX | TCP Xmas | Yes |

**Usage**:
```elixir
alias PrismaticOsintNetwork.Discovery.Nmap

# Check availability
Nmap.available?()
# => true

# Basic scan
{:ok, results} = Nmap.scan("example.com", ports: [80, 443])

# Service detection
{:ok, results} = Nmap.scan("example.com",
  ports: [22, 80, 443],
  service_detection: true
)

# OS fingerprinting (requires root)
{:ok, results} = Nmap.scan("example.com", os_detection: true)

# NSE script scan
{:ok, results} = Nmap.scan("example.com",
  scripts: ["ssl-enum-ciphers", "http-headers"],
  ports: [443]
)

# Aggressive timing
{:ok, results} = Nmap.scan("example.com",
  timing: :aggressive,
  service_detection: true
)
```

**Timing Templates**:
| Name | Value | Description |
|------|-------|-------------|
| `:paranoid` | T0 | IDS evasion, very slow |
| `:sneaky` | T1 | IDS evasion |
| `:polite` | T2 | Reduced bandwidth |
| `:normal` | T3 | Default timing |
| `:aggressive` | T4 | Fast network |
| `:insane` | T5 | Fastest, may miss ports |

---

### HardcoreScanner Facade (`hardcore_scanner.ex`)

Unified scanning facade combining masscan speed with nmap depth.

**Two-Phase Workflow**:
1. **Phase 1**: Masscan for rapid port discovery
2. **Phase 2**: Nmap for detailed fingerprinting

**Usage**:
```elixir
alias PrismaticOsintNetwork.Discovery.HardcoreScanner

# Check tool availability
HardcoreScanner.check_tools()
# => %{masscan: true, nmap: true}

# Comprehensive scan (two-phase)
{:ok, results} = HardcoreScanner.comprehensive_scan("example.com")
# Returns: target, hosts, ports, services, risk_level

# Fast discovery only
{:ok, results} = HardcoreScanner.fast_discovery("10.0.0.0/24")

# Deep analysis of specific ports
{:ok, results} = HardcoreScanner.deep_analysis("example.com",
  ports: [22, 80, 443]
)

# Full security assessment
{:ok, results} = HardcoreScanner.full_assessment("example.com")
```

**Unified Result Format**:
```elixir
%{
  target: "example.com",
  scan_start: ~U[2026-01-02 00:00:00Z],
  scan_end: ~U[2026-01-02 00:01:30Z],
  hosts: [
    %{
      ip: "93.184.216.34",
      hostname: "example.com",
      state: :up,
      ports: [...],
      risk_score: 0.3
    }
  ],
  summary: %{
    hosts_up: 1,
    open_ports: 2,
    services_detected: 2,
    risk_level: :low
  },
  tools_used: [:masscan, :nmap]
}
```

---

## Risk Assessment

The HardcoreScanner provides automatic risk scoring:

| Level | Score Range | Indicators |
|-------|-------------|------------|
| `:critical` | 0.9+ | Known vulns, exposed admin |
| `:high` | 0.7-0.9 | Outdated services, weak ciphers |
| `:medium` | 0.5-0.7 | Minor issues, information leak |
| `:low` | 0.3-0.5 | Few findings, good posture |
| `:minimal` | 0.0-0.3 | Well-hardened |

---

## Installation

### Required CLI Tools

```bash
# macOS
brew install masscan nmap

# Ubuntu/Debian
sudo apt-get install masscan nmap

# RHEL/CentOS
sudo yum install masscan nmap
```

### Verification

```bash
# Check installation
which masscan && masscan --version
which nmap && nmap --version
```

---

## Configuration

```elixir
# config/config.exs
config :prismatic_osint_network, :discovery,
  masscan: [
    default_rate: 1000,
    max_rate: 10_000,
    timeout: 60_000
  ],
  nmap: [
    default_timing: :normal,
    timeout: 300_000
  ]
```

---

## Safety & Ethics

### Built-in Protections

1. **Rate Limiting** - Enforced packet rate limits
2. **Target Validation** - Blocks RFC1918 by default
3. **Timeout Enforcement** - Prevents runaway scans
4. **Result Sanitization** - Clean output handling

### Legal Requirements

- Only scan targets you own or have explicit permission to scan
- Comply with local laws and regulations
- Document authorization for all assessments
- Respect rate limits and terms of service

### Responsible Usage

```elixir
# Good: Authorized security assessment
{:ok, results} = HardcoreScanner.comprehensive_scan("my-company.com",
  rate: 500,
  timing: :polite
)

# Bad: Unauthorized scanning (DON'T DO THIS)
# Masscan.scan("random-website.com")  # Unauthorized
```

---

## Testing

```bash
# Run all discovery tests
cd apps/prismatic_osint_network
mix test test/discovery/

# Real-world target tests
mix test test/discovery/ --include real_world

# Czech infrastructure tests
mix test test/discovery/ --include czech_targets
```

See [Test README](../../test/discovery/README.md) for complete testing documentation.

---

## Related Documentation

- [OSINT Network CLAUDE.md](../../../CLAUDE.md)
- [Test Suite README](../../test/discovery/README.md)
- [Platform Knowledge Index](../../../../../.claude/KNOWLEDGE_INDEX.md)

---

## API Reference

### Masscan Module

| Function | Description |
|----------|-------------|
| `available?/0` | Check if masscan is installed |
| `version/0` | Get masscan version |
| `scan/2` | Execute port scan |

### Nmap Module

| Function | Description |
|----------|-------------|
| `available?/0` | Check if nmap is installed |
| `version/0` | Get nmap version |
| `scan/2` | Execute scan with options |

### HardcoreScanner Module

| Function | Description |
|----------|-------------|
| `check_tools/0` | Check both tools availability |
| `comprehensive_scan/2` | Two-phase complete scan |
| `fast_discovery/2` | Quick port discovery |
| `deep_analysis/2` | Detailed fingerprinting |
| `full_assessment/2` | Complete security assessment |

---

**Maintained by**: Prismatic Platform
**Classification**: OSINT Infrastructure
**Doctrine**: NO MERCY, NO DOUBTS

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
