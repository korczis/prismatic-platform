# Prismatic MCP Security Documentation

**Version**: 2.0.0  
**Last Updated**: 2026-05-23  
**Security Model**: Defense in Depth with Multi-Layer Protection  
**Threat Assessment**: Medium to High (Platform Integration)  

---

## Security Overview

The Prismatic MCP server implements a comprehensive security model designed to protect against unauthorized access, data exfiltration, and system compromise while enabling powerful Claude Code integration. This document outlines the security architecture, controls, and best practices.

### Security Posture

**✅ Implemented Protections**:
- Path validation with allowlist enforcement
- Content sanitization and size limits  
- Authentication and authorization controls
- Audit logging with tamper evidence
- Rate limiting and resource controls
- Transport security (TLS/SSL)
- Process isolation and privilege separation

**⚠️ Areas Requiring Attention**:
- File system access inherently risky
- Tool execution can modify system state
- Network exposure increases attack surface
- Shared blackboard state needs protection

---

## Threat Model

### Assets Protected

1. **File System**
   - Source code and configuration files
   - Sensitive credentials and certificates  
   - User data and project artifacts
   - System configuration and secrets

2. **Runtime Environment** 
   - Elixir/OTP processes and memory
   - Network connections and services
   - Database connections and state
   - Inter-process communication

3. **Platform State**
   - Session context and blackboard data
   - Agent coordination metadata
   - Cached results and temporary files
   - Audit trails and logs

### Threat Actors

1. **External Attackers**
   - Remote exploitation via network
   - Credential theft and replay
   - Data exfiltration attempts
   - Service disruption attacks

2. **Compromised Clients**
   - Malicious Claude Code instances
   - Stolen authentication tokens  
   - Insider threat scenarios
   - Lateral movement attempts

3. **Accidental Exposure**
   - Misconfigurations
   - Human errors
   - Unintended data disclosure
   - Permission escalation

---

## Security Architecture

### Multi-Layer Defense

```
┌─────────────────────────────────────────┐
│ Layer 7: Audit & Monitoring            │
│ • Comprehensive logging                 │ 
│ • Anomaly detection                     │
│ • Security event correlation           │
├─────────────────────────────────────────┤
│ Layer 6: Application Security          │
│ • Input validation & sanitization      │
│ • Business logic controls              │
│ • Secure coding practices              │
├─────────────────────────────────────────┤
│ Layer 5: Authentication & Authorization │
│ • API key validation                    │
│ • Role-based access control            │
│ • Session management                    │
├─────────────────────────────────────────┤
│ Layer 4: Resource Controls             │
│ • Rate limiting                         │
│ • Resource quotas                       │
│ • Timeout enforcement                   │
├─────────────────────────────────────────┤
│ Layer 3: Path & Content Validation     │
│ • Allowlist enforcement                 │
│ • Path traversal prevention            │
│ • Content size limits                   │
├─────────────────────────────────────────┤
│ Layer 2: Transport Security            │
│ • TLS/SSL encryption                    │
│ • Certificate validation               │
│ • Secure headers                        │
├─────────────────────────────────────────┤
│ Layer 1: Network & Process Security    │
│ • Firewall rules                        │
│ • Process isolation                     │
│ • Privilege separation                  │
└─────────────────────────────────────────┘
```

---

## Access Controls

### File System Security

#### Path Validation System

**Implementation**: `Prismatic.MCP.Foundation.PathGuard`

```elixir
# Secure path validation
config :prismatic_mcp,
  # Read access - restrictive allowlist
  allowed_read_paths: [
    ".",                    # Project root only
    "./tmp",                # Temporary files
    "./docs",               # Documentation 
    "./config"              # Config files (filtered)
  ],
  
  # Write access - very restrictive
  allowed_write_paths: [
    "./tmp/mcp_workspace",  # MCP workspace only
    "./output",             # Generated outputs
    "./logs/mcp"            # MCP logs only
  ],
  
  # Forbidden patterns (regex)
  forbidden_paths: [
    ".*\\.env.*",           # Environment files
    ".*secrets.*",          # Any secrets
    ".*\\.key",             # Private keys
    ".*\\.pem",             # Certificates
    "/etc/.*",              # System directories
    "/usr/.*",              # System binaries
    "/var/.*",              # System variables
    "\\.git/.*",            # Git internals
    "\\.ssh/.*",            # SSH keys
    ".*password.*",         # Password files
    ".*credential.*"        # Credential files
  ]
```

#### Content Validation

**Implementation**: `Prismatic.MCP.Foundation.ContentGuard`

```elixir
config :prismatic_mcp,
  # File size limits
  max_file_size_mb: 10,
  max_total_read_mb: 50,
  max_files_per_operation: 100,
  
  # Content filtering
  scan_for_secrets: true,
  block_binary_files: true,
  max_line_length: 10_000,
  
  # Forbidden content patterns
  forbidden_content: [
    # Credential patterns
    "password\\s*[:=]\\s*[\"']?\\w+",
    "api_key\\s*[:=]\\s*[\"']?\\w+",
    "secret\\s*[:=]\\s*[\"']?\\w+",
    "token\\s*[:=]\\s*[\"']?\\w+",
    
    # Private key patterns
    "-----BEGIN PRIVATE KEY-----",
    "-----BEGIN RSA PRIVATE KEY-----",
    
    # Database connection strings
    "postgres://.*:.*@",
    "mysql://.*:.*@",
    
    # AWS/Cloud credentials
    "AKIA[0-9A-Z]{16}",
    "aws_secret_access_key"
  ]
```

### Authentication & Authorization

#### API Authentication

**Development Mode** (disabled by default):
```elixir
config :prismatic_mcp,
  auth_enabled: false  # ⚠️ Development only
```

**Production Mode** (required):
```elixir
config :prismatic_mcp,
  auth_enabled: true,
  auth_provider: :token,  # or :oauth, :saml
  
  # Token-based auth
  api_tokens: %{
    "claude-desktop" => %{
      scopes: ["mcp:read", "mcp:exec"],
      rate_limit: 100,
      expires_at: ~U[2027-05-23 00:00:00Z]
    },
    "ci-system" => %{
      scopes: ["mcp:read"],
      rate_limit: 50,
      expires_at: nil  # No expiration
    }
  }
```

**Claude Code Configuration**:
```json
{
  "servers": {
    "prismatic-platform": {
      "auth": {
        "type": "bearer",
        "token": "${MCP_API_TOKEN}"
      },
      "env": {
        "MCP_API_TOKEN": "your-secure-token-here"
      }
    }
  }
}
```

#### Role-Based Access Control

```elixir
# Tool-level permissions
config :prismatic_mcp,
  tool_permissions: %{
    # Read-only tools (minimal risk)
    "platform.describe" => ["mcp:read"],
    "runtime.health" => ["mcp:read"], 
    "app.list" => ["mcp:read"],
    "search.glob" => ["mcp:read"],
    "search.grep" => ["mcp:read"],
    "file.read" => ["mcp:read"],
    
    # Execute tools (moderate risk)
    "compile.check" => ["mcp:exec"],
    "credo.check" => ["mcp:exec"],
    "test.run" => ["mcp:exec"],
    "dependency.trace" => ["mcp:exec"],
    
    # Write tools (high risk)
    "file.write" => ["mcp:exec", "mcp:write"],
    "file.edit" => ["mcp:exec", "mcp:write"],
    "blackboard.write" => ["mcp:exec", "mcp:write"],
    
    # Admin tools (highest risk)
    "agent.route" => ["mcp:admin"],
    "session_context.get" => ["mcp:admin"]
  }
```

---

## Transport Security

### TLS/SSL Configuration

**Production HTTPS Setup**:
```elixir
config :prismatic_mcp,
  # Force HTTPS in production
  force_ssl: true,
  
  # TLS configuration
  https: [
    port: 3443,
    cipher_suite: :strong,
    versions: [:"tlsv1.2", :"tlsv1.3"],
    certfile: "priv/ssl/cert.pem",
    keyfile: "priv/ssl/key.pem",
    cacertfile: "priv/ssl/ca-cert.pem"
  ],
  
  # Security headers
  security_headers: %{
    "Strict-Transport-Security" => "max-age=31536000; includeSubDomains",
    "X-Content-Type-Options" => "nosniff",
    "X-Frame-Options" => "DENY",
    "X-XSS-Protection" => "1; mode=block",
    "Referrer-Policy" => "strict-origin-when-cross-origin",
    "Content-Security-Policy" => "default-src 'self'"
  }
```

**Certificate Management**:
```bash
# Generate self-signed cert for development
openssl req -x509 -newkey rsa:4096 -keyout priv/ssl/key.pem \
  -out priv/ssl/cert.pem -days 365 -nodes \
  -subj "/C=US/ST=Dev/L=Local/O=Prismatic/CN=localhost"

# Production: Use Let's Encrypt or proper CA
certbot certonly --standalone -d mcp.yourserver.com
```

### Network Security

```elixir
config :prismatic_mcp,
  # IP allowlist (production)
  allowed_ips: [
    "127.0.0.1",           # Localhost
    "::1",                 # IPv6 localhost
    "10.0.0.0/8",          # Private network
    "192.168.0.0/16",      # Private network
    "172.16.0.0/12"        # Private network
  ],
  
  # Port binding
  ip: {127, 0, 0, 1},      # Localhost only
  port: 3333,
  
  # Connection limits
  max_connections: 100,
  connection_timeout_ms: 30_000,
  
  # Request limits  
  max_request_size_mb: 5,
  max_response_size_mb: 10
```

---

## Rate Limiting & Resource Controls

### Request Rate Limiting

```elixir
config :prismatic_mcp,
  rate_limiting: %{
    # Per-IP limits
    per_ip_per_minute: 60,
    per_ip_per_hour: 1000,
    
    # Per-token limits  
    per_token_per_minute: 100,
    per_token_per_hour: 5000,
    
    # Tool-specific limits
    tool_limits: %{
      "file.write" => {per_minute: 10},
      "file.edit" => {per_minute: 20},
      "compile.check" => {per_minute: 5},
      "test.run" => {per_minute: 3}
    }
  }
```

### Resource Quotas

```elixir
config :prismatic_mcp,
  resource_limits: %{
    # Process limits
    max_concurrent_tools: 10,
    max_memory_mb_per_tool: 100,
    max_execution_time_ms: 30_000,
    
    # File system limits
    max_open_files: 50,
    max_total_file_size_mb: 100,
    max_directory_depth: 10,
    
    # Cache limits
    max_cache_entries: 10_000,
    max_cache_size_mb: 500,
    cache_ttl_seconds: 300
  }
```

---

## Audit & Monitoring

### Security Event Logging

**Implementation**: Enhanced audit trail for all security-relevant events

```elixir
# Audit configuration
config :prismatic_mcp,
  audit: %{
    enabled: true,
    log_level: :info,
    file_path: "logs/mcp_audit.log",
    
    # Events to log
    events: [
      :authentication_attempt,
      :authentication_failure, 
      :authorization_failure,
      :tool_execution,
      :file_access,
      :admin_action,
      :rate_limit_exceeded,
      :suspicious_activity
    ],
    
    # PII redaction
    redact_patterns: [
      ~r/password[:=]\s*[\"']?(\w+)/i,
      ~r/token[:=]\s*[\"']?(\w+)/i,
      ~r/api[_-]?key[:=]\s*[\"']?(\w+)/i
    ]
  }
```

**Sample Audit Log Entry**:
```json
{
  "timestamp": "2026-05-23T15:30:45Z",
  "event_type": "tool_execution",
  "severity": "info", 
  "actor": {
    "client_id": "claude-desktop",
    "ip_address": "127.0.0.1",
    "user_agent": "Claude-Code/1.4.1"
  },
  "action": {
    "tool": "file.read",
    "parameters": {
      "path": "config/config.exs"
    },
    "result": "success",
    "execution_time_ms": 45
  },
  "security": {
    "auth_method": "bearer_token",
    "scopes": ["mcp:read"],
    "risk_score": "low"
  },
  "context": {
    "session_id": "sess_abc123",
    "request_id": "req_xyz789"
  }
}
```

### Security Monitoring

**Real-time Monitoring**:
```elixir
# Monitor for suspicious patterns
config :prismatic_mcp,
  monitoring: %{
    # Alert thresholds
    max_failed_auth_attempts: 5,
    max_file_access_per_minute: 50,
    max_tool_failures_per_hour: 10,
    
    # Anomaly detection
    enable_anomaly_detection: true,
    baseline_period_hours: 24,
    deviation_threshold: 3.0,
    
    # Notifications
    alert_webhook: "https://alerts.yourcompany.com/mcp",
    alert_email: "security@yourcompany.com"
  }
```

**Key Metrics to Monitor**:
- Authentication success/failure rates
- Tool execution patterns and failures
- File access patterns and violations
- Resource usage and quota violations
- Network connection patterns
- Error rates and types

---

## Secure Deployment Practices

### Production Deployment Checklist

**✅ Pre-Deployment Security**:
- [ ] Authentication enabled with strong tokens
- [ ] TLS/SSL configured with valid certificates  
- [ ] File path allowlists configured restrictively
- [ ] Rate limiting enabled and tuned
- [ ] Audit logging enabled and tested
- [ ] Security headers configured
- [ ] IP allowlists configured for known clients
- [ ] Resource limits set appropriately
- [ ] Firewall rules configured
- [ ] Monitoring and alerting configured

**✅ Runtime Security**:
- [ ] Regular security log review
- [ ] Token rotation schedule implemented
- [ ] Certificate renewal automated
- [ ] Security patch management process
- [ ] Incident response plan documented
- [ ] Backup and recovery tested
- [ ] Network segmentation verified
- [ ] Access control reviews scheduled

### Environment-Specific Configuration

**Development Environment**:
```elixir
# config/dev.exs - LESS RESTRICTIVE
config :prismatic_mcp,
  auth_enabled: false,                    # ⚠️ Dev only
  allowed_read_paths: [".", "/tmp"],      # Broader access
  audit_level: :debug,
  rate_limiting_enabled: false
```

**Staging Environment**:
```elixir
# config/staging.exs - PRODUCTION-LIKE
config :prismatic_mcp,
  auth_enabled: true,
  force_ssl: true,
  allowed_read_paths: ["./staging_data"],
  audit_level: :info,
  rate_limiting_enabled: true
```

**Production Environment**:
```elixir
# config/prod.exs - MOST RESTRICTIVE
config :prismatic_mcp,
  auth_enabled: true,
  force_ssl: true,
  allowed_read_paths: ["./production_workspace"],
  allowed_write_paths: ["./production_output"],
  audit_level: :info,
  rate_limiting_enabled: true,
  ip_allowlist_required: true,
  anomaly_detection_enabled: true
```

---

## Incident Response

### Security Incident Classification

**High Severity** (immediate response required):
- Unauthorized access to sensitive files
- Authentication bypass detected
- Privilege escalation attempts
- Data exfiltration suspected
- Service compromise indicators

**Medium Severity** (4-hour response):
- Repeated authentication failures
- Unusual file access patterns
- Rate limiting violations
- Configuration changes
- Suspicious tool usage

**Low Severity** (24-hour response):
- Minor policy violations
- Performance anomalies
- Client configuration errors
- Non-critical system errors

### Response Procedures

**Immediate Actions**:
1. **Isolate** - Stop MCP server if necessary
2. **Preserve** - Capture logs and system state
3. **Assess** - Determine scope and impact
4. **Contain** - Prevent further damage
5. **Document** - Record all actions taken

**Investigation Steps**:
```bash
# 1. Check recent audit logs
tail -1000 logs/mcp_audit.log | jq 'select(.severity == "error" or .severity == "warning")'

# 2. Analyze authentication patterns
grep "authentication" logs/mcp_audit.log | jq '.actor.ip_address' | sort | uniq -c

# 3. Review file access patterns
grep "file\." logs/mcp_audit.log | jq '.action.parameters.path' | sort | uniq -c

# 4. Check for privilege escalation
grep -E "(admin|root|sudo)" logs/mcp_audit.log

# 5. Network connection analysis
netstat -an | grep 3333
lsof -i :3333
```

**Recovery Actions**:
1. Rotate authentication tokens
2. Update IP allowlists if needed
3. Patch vulnerabilities identified
4. Update monitoring rules
5. Document lessons learned

---

## Security Testing

### Penetration Testing Checklist

**Authentication Testing**:
- [ ] Test with invalid tokens
- [ ] Test token expiration handling
- [ ] Test rate limiting bypass attempts
- [ ] Test privilege escalation

**Input Validation Testing**:
- [ ] Path traversal attempts (`../../../etc/passwd`)
- [ ] Injection attacks in parameters
- [ ] Large file upload attempts
- [ ] Binary file upload attempts
- [ ] Special character handling

**Network Security Testing**:
- [ ] TLS/SSL configuration verification
- [ ] Certificate validation testing
- [ ] Port scanning and service enumeration
- [ ] Man-in-the-middle resistance

**Resource Exhaustion Testing**:
- [ ] Memory exhaustion attacks
- [ ] CPU exhaustion via complex operations
- [ ] Disk space exhaustion
- [ ] Connection pool exhaustion

### Automated Security Testing

**Static Analysis**:
```bash
# Use Sobelow for Elixir security scanning
mix sobelow --config .sobelow-conf

# Custom security checks
mix compile --warnings-as-errors
mix credo --strict
mix dialyzer
```

**Dynamic Testing**:
```bash
# API security testing
./scripts/security_test.sh

# Load testing with security focus
./scripts/security_load_test.sh

# Vulnerability scanning
nmap -sC -sV localhost -p 3333
```

---

## Compliance & Standards

### Security Standards Compliance

**OWASP Compliance**:
- ✅ A01: Broken Access Control - Path validation and RBAC
- ✅ A02: Cryptographic Failures - TLS/SSL enforcement  
- ✅ A03: Injection - Input sanitization and validation
- ✅ A04: Insecure Design - Security-by-design architecture
- ✅ A05: Security Misconfiguration - Secure defaults
- ✅ A06: Vulnerable Components - Dependency management
- ✅ A07: Authentication Failures - Strong auth controls
- ✅ A08: Software Integrity - Code signing and verification
- ✅ A09: Logging Failures - Comprehensive audit logging
- ✅ A10: SSRF - Request validation and filtering

**ISO 27001 Alignment**:
- Information Security Management System (ISMS)
- Risk assessment and treatment
- Security controls implementation
- Continuous monitoring and improvement

### Privacy Protection

**Data Handling**:
- PII detection and redaction in logs
- Minimal data collection principle
- Data retention policies
- Secure data disposal

**Compliance Requirements**:
- GDPR (EU) - Data protection and privacy
- CCPA (California) - Consumer privacy rights
- SOC 2 Type II - Security and availability controls

---

## Security Contact & Reporting

### Vulnerability Disclosure

**Security Issues**: Report via:
- **Email**: security@prismatic-platform.org
- **Encrypted**: Use GPG key [fingerprint]
- **Response Time**: 24-48 hours acknowledgment

**Include in Reports**:
- Detailed description of vulnerability
- Steps to reproduce
- Impact assessment
- Suggested mitigation
- Your contact information

### Security Updates

**Notification Channels**:
- Security mailing list: security-announce@prismatic-platform.org
- GitHub Security Advisories
- Release notes with security sections

**Update Schedule**:
- Critical vulnerabilities: Emergency patches
- High severity: Within 7 days
- Medium/Low severity: Next scheduled release

---

*Security documentation v2.0.0 | Defense in Depth | Multi-Layer Protection | 2026-05-23*