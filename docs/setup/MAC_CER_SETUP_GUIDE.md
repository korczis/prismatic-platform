# CER Local Backend Setup Guide - MacBook Pro (Apple Silicon)

**Target**: Local CER (Czech Entity Resilience) backend for compliance analysis
**Platform**: MacBook Pro (Apple Silicon M-series)
**Phase**: Phase 1 - Local Backend Only
**No Regression**: Production Fly.io deployment unaffected

## Overview

This guide enables you to run CER backend locally on your MacBook Pro for Czech company compliance analysis. You can generate file-based reports without needing the full production stack.

## Prerequisites

### Required Software

1. **Homebrew** (if not installed):
   ```bash
   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
   ```

2. **PostgreSQL** (required for CER data storage):
   ```bash
   brew install postgresql@15
   brew services start postgresql
   ```

3. **Elixir 1.19+ with Erlang 27** (required runtime):
   ```bash
   brew install elixir
   # Verify installation
   elixir --version  # Should show Elixir 1.19+ and Erlang/OTP 27
   ```

4. **Git** (for project management):
   ```bash
   brew install git  # Usually pre-installed on macOS
   ```

5. **Just** (command runner for ergonomic CLI):
   ```bash
   brew install just
   ```

### System Requirements

- **macOS**: 12.0+ (Monterey or later)
- **Memory**: 8GB+ RAM recommended
- **Storage**: 5GB+ free space
- **Network**: Internet connection for Czech registry queries

## Setup Steps

### 1. Project Setup

```bash
# Navigate to the Prismatic Platform directory
cd /path/to/prismatic-platform

# Install Elixir dependencies
mix deps.get

# Compile the project
mix compile
```

### 2. Database Setup

```bash
# Create local CER database
createdb prismatic_cer_dev

# Run database migrations
MIX_ENV=dev mix ecto.migrate

# Verify database is ready
psql prismatic_cer_dev -c "SELECT version();"
```

### 3. Environment Configuration

Create local environment configuration:

```bash
# Create .env.local file (optional, uses defaults)
cat > .env.local << 'EOF'
# CER Local Configuration
CER_ENV=dev
POSTGRES_URL=postgres://postgres:postgres@localhost/prismatic_cer_dev
CER_LOCAL_MODE=true
PHX_SERVER=false
EOF
```

### 4. CER Backend Setup

Set up CER backend services:

```bash
# Setup CER database and verify configuration
just cer-setup
```

Expected output:
```
🗄️ Setting up CER local database...
Database already exists
✅ CER database ready
```

### 5. Verify Installation

Test that everything works:

```bash
# Start CER backend (test startup)
just cer-server
# Press Ctrl+C twice to exit after verification

# Test quick CER audit
just cer-audit 60779713

# Verify reports were generated
just cer-reports
```

## Usage Guide

### Available Commands

All CER operations are available through `just` commands for easy usage:

```bash
# List all CER commands
just --list | grep cer
```

Available commands:

1. **Start CER Backend**:
   ```bash
   just cer-server
   ```
   - Starts local CER backend with PostgreSQL connection
   - Provides IEx console for direct CER function calls
   - Press Ctrl+C twice to exit

2. **Quick Company Audit**:
   ```bash
   just cer-audit <ICO>
   # Example: just cer-audit 60779713
   ```

3. **Comprehensive Analysis**:
   ```bash
   just cer-comprehensive <ICO>
   # Example: just cer-comprehensive 25192460
   ```

4. **Employee Screening**:
   ```bash
   just cer-employee "Jan Novak"
   ```

5. **View Reports**:
   ```bash
   just cer-reports
   ```

6. **Setup Database**:
   ```bash
   just cer-setup
   ```

### Direct Mix Commands

You can also use Mix tasks directly:

```bash
# Supplier vetting (basic)
mix cer.audit ico=60779713

# Supplier vetting (comprehensive with subsidiaries)
mix cer.audit ico=25192460 depth=comprehensive include_subsidiaries=true

# Employee screening
mix cer.audit employee="Jan Novak" birth_date="1985-03-15"

# Custom output directory
mix cer.audit ico=12345678 output=./my_reports

# Help
mix help cer.audit
```

### API Usage from IEx Console

Start the backend and use CER functions directly:

```bash
# Start backend
just cer-server
```

In the IEx console:

```elixir
# Supplier vetting
{:ok, result} = PrismaticCer.vet_supplier("60779713")

# Employee screening
{:ok, result} = PrismaticCer.screen_employee(%{
  name: "Jan Novak",
  birth_date: ~D[1985-03-15]
})

# Check result details
result.risk_level     # :low, :medium, :high, :critical
result.compliant      # true/false
result.risk_score     # 0.0-1.0
```

## Test Cases & Examples

### Test Case 1: HOPAX s.r.o. (High Risk Company)

```bash
just cer-audit 60779713
```

**Expected Results**:
- Risk Level: **CRITICAL**
- Compliance: **Non-compliant**
- Issues: Court rulings, legal problems
- Report Files: HTML + JSON in `./cer_reports/`

### Test Case 2: Knihovna Praha (Standard Analysis)

```bash
just cer-comprehensive 25192460
```

**Expected Results**:
- Risk Level: **LOW**
- Compliance: **Compliant**
- Report Files: HTML + JSON with comprehensive analysis

### Test Case 3: Employee Screening

```bash
just cer-employee "Jan Novak"
```

**Expected Results**:
- Person risk assessment
- OSINT findings summary
- Compliance recommendation

## Report Output

All analyses generate timestamped reports in `./cer_reports/`:

```
cer_reports/
├── 20251208T182533.103820Z-SUP-60779713.html    # Human-readable report
├── 20251208T182533.103820Z-SUP-60779713.json    # Machine-readable data
├── 20251208T182628.032320Z-SUP-25192460.html
└── 20251208T182628.032320Z-SUP-25192460.json
```

### HTML Reports

Professional HTML reports with:
- Risk level color coding (Critical=red, High=orange, Medium=yellow, Low=green)
- Company information summary
- Beneficial owners table
- Legal issues breakdown
- Raw analysis data

### JSON Reports

Machine-readable JSON with:
- Complete analysis metadata
- Risk scoring details
- Data source results
- Integration-ready format

## Architecture Details

### OTP Applications Started Locally

The CER backend starts these Prismatic applications:

- **prismatic_cer**: Core compliance logic
- **prismatic_osint_sources**: Czech registry adapters (ARES, ISIR, OR, InfoSoud)
- **prismatic_osint_czech_legal**: Czech legal domain intelligence
- **prismatic_storage**: Storage abstraction layer
- **prismatic_storage_ets**: ETS-based caching
- **prismatic_storage_ecto**: PostgreSQL persistence

### What's NOT Started (Production-Only)

- **Phoenix web server**: No LiveView dashboard locally
- **prismatic_web**: No web interface
- **Fly.io services**: No cloud deployment affected

### Data Sources Accessed

The CER backend connects to these Czech government registries:

| Source | Purpose | API |
|--------|---------|-----|
| ARES | Company basic information | api.gov.cz |
| ISIR | Insolvency proceedings | isir.justice.cz |
| OR | Commercial register | or.justice.cz |
| InfoSoud | Court cases | infosoud.justice.cz |
| Exekuce | Enforcement proceedings | Various |

## Troubleshooting

### Common Issues

1. **PostgreSQL Connection Error**:
   ```
   ❌ PostgreSQL not available at: postgres://...
   ```
   **Solution**:
   ```bash
   brew services start postgresql
   createdb prismatic_cer_dev
   ```

2. **Elixir Version Issues**:
   ```
   ** (Version error) You're using Elixir X but need 1.19+
   ```
   **Solution**:
   ```bash
   brew upgrade elixir
   elixir --version  # Verify 1.19+
   ```

3. **Mix Dependencies Error**:
   ```
   ** (Mix) Could not find dependency...
   ```
   **Solution**:
   ```bash
   mix clean
   mix deps.get
   mix compile
   ```

4. **Invalid ICO Error**:
   ```
   ❌ Vetting failed: {:error, :invalid_ico}
   ```
   **Solution**: Use valid 8-digit Czech ICO numbers (e.g., 60779713, 25192460)

### Performance Tips

1. **Speed Up Analysis**:
   - Use standard depth (not comprehensive) for faster results
   - Cache results are preserved between runs
   - Network-dependent (Czech registry response times)

2. **Memory Usage**:
   - Normal usage: ~200-500MB RAM
   - Comprehensive analysis: ~500MB-1GB RAM
   - Multiple concurrent analyses may require more memory

### Configuration

Default configuration (can be customized):

```elixir
# apps/prismatic_cer/config/dev.exs
config :prismatic_cer,
  depth: :standard,                    # or :comprehensive
  include_subsidiaries: false,         # or true
  output_dir: "./cer_reports",
  format: :both,                       # :html, :json, or :both
  cache_ttl: 3600                      # Cache for 1 hour
```

## Automatic Report Upload to Fly.io (Optional)

### Overview

You can optionally configure automatic upload of generated CER reports to the Fly.io production database. This allows you to:
- Generate reports locally (for speed and offline capability)
- Automatically upload results to production for centralized storage
- Keep audit trail in production database
- Access reports via production web dashboard

### Upload Configuration

To enable automatic upload, set these environment variables:

```bash
# Enable automatic upload (default: false)
export CER_UPLOAD_ENABLED=true

# API endpoint (default: production Fly.io)
export CER_UPLOAD_URL=https://prismatic-prod.fly.dev/api/cer/reports/upload

# Authentication token (required when upload enabled)
export CER_UPLOAD_API_KEY=***REMOVED***
```

**Getting an API key**:
1. Contact platform administrator
2. Or generate via production dashboard: `/admin/api-keys/new`
3. Keep the key secure - treat it like a password

### Upload Behavior

#### When Upload is Disabled (Default)

```bash
# Run audit without upload configuration
just cer-audit 60779713
```

**Behavior**:
- ✅ Audit runs normally
- ✅ Reports saved to `./cer_reports/`
- ℹ️  No upload attempted
- ✅ Exit code 0 on success

**Output**:
```
🏹 ARCHER SUPREME CER AUDIT
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Mode: Supplier Vetting
Output: ./cer_reports
Timestamp: 2025-12-08T21:30:00Z

🏢 Starting supplier vetting for ICO: 60779713
✅ Vetting completed in 2,450ms
   Risk Level: critical
   Compliant: false
   Legal Issues: 3
   Beneficial Owners: 2

📄 JSON report saved: ./cer_reports/20251208T213000-SUP-60779713.json
🌐 HTML report saved: ./cer_reports/20251208T213000-SUP-60779713.html
```

#### When Upload is Enabled and Successful

```bash
# Configure upload
export CER_UPLOAD_ENABLED=true
export CER_UPLOAD_API_KEY=***REMOVED***

# Run audit with upload
just cer-audit 60779713
```

**Behavior**:
- ✅ Audit runs normally
- ✅ Reports saved to `./cer_reports/`
- ✅ Reports uploaded to Fly.io
- ✅ Exit code 0 on success

**Output**:
```
🏹 ARCHER SUPREME CER AUDIT
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Mode: Supplier Vetting
Output: ./cer_reports
Timestamp: 2025-12-08T21:30:00Z

🏢 Starting supplier vetting for ICO: 60779713
✅ Vetting completed in 2,450ms
   Risk Level: critical
   Compliant: false
   Legal Issues: 3
   Beneficial Owners: 2

📄 JSON report saved: ./cer_reports/20251208T213000-SUP-60779713.json
🌐 HTML report saved: ./cer_reports/20251208T213000-SUP-60779713.html

📤 Uploading reports to Fly.io...
✅ Report uploaded successfully!
   Upload URL: https://prismatic-prod.fly.dev/api/cer/reports/upload
   Case ID: SUP-60779713
   Report ID: rpt_abc123xyz
```

#### When Upload is Enabled but Fails

```bash
# Wrong API key or network issue
export CER_UPLOAD_ENABLED=true
export CER_UPLOAD_API_KEY=***REMOVED***

# Run audit
just cer-audit 60779713
```

**Behavior**:
- ✅ Audit runs normally
- ✅ Reports saved to `./cer_reports/`
- ⚠️  Upload fails (non-blocking)
- ✅ Exit code 0 (audit success)

**Output**:
```
🏹 ARCHER SUPREME CER AUDIT
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Mode: Supplier Vetting
Output: ./cer_reports
Timestamp: 2025-12-08T21:30:00Z

🏢 Starting supplier vetting for ICO: 60779713
✅ Vetting completed in 2,450ms
   Risk Level: critical
   Compliant: false
   Legal Issues: 3
   Beneficial Owners: 2

📄 JSON report saved: ./cer_reports/20251208T213000-SUP-60779713.json
🌐 HTML report saved: ./cer_reports/20251208T213000-SUP-60779713.html

📤 Uploading reports to Fly.io...
⚠️  [WARN] Upload failed with HTTP 401
   Response: %{"error" => "Unauthorized", "code" => "CER_AUTH_001"}
   Audit completed successfully, but upload failed
```

### Upload Failure Handling

**Important**: Upload failures do NOT cause audit failures. The audit is considered successful as long as:
- ✅ CER analysis completed
- ✅ Reports saved to `./cer_reports/`

Upload failures are logged as warnings with clear error messages:
- Missing API key: `⚠️  [WARN] Upload failed: CER_UPLOAD_API_KEY not configured`
- Auth error: `⚠️  [WARN] Upload failed with HTTP 401`
- Network error: `⚠️  [WARN] Upload failed: Network error`
- Server error: `⚠️  [WARN] Upload failed with HTTP 500`

### Recommended Workflow

**Development/Testing** (Default - No Upload):
```bash
# No environment variables needed
just cer-audit 60779713
just cer-comprehensive 25192460
```

**Production Audits** (With Upload):
```bash
# Configure once in your shell profile (~/.zshrc or ~/.bashrc)
export CER_UPLOAD_ENABLED=true
export CER_UPLOAD_API_KEY=***REMOVED***

# Then run audits normally
just cer-audit 60779713
```

**One-Time Upload**:
```bash
# Enable upload for single command
CER_UPLOAD_ENABLED=true CER_UPLOAD_API_KEY=xxx just cer-audit 60779713
```

### Security Best Practices

1. **Never commit API keys** to version control
2. **Store API key in secure location** (e.g., password manager)
3. **Use environment variable** or shell profile for persistent config
4. **Rotate keys periodically** (every 90 days recommended)
5. **Use different keys** for different environments (dev/staging/prod)

### Testing Upload Configuration

```bash
# Test with staging endpoint (if available)
export CER_UPLOAD_URL=https://prismatic-staging.fly.dev/api/cer/reports/upload
export CER_UPLOAD_API_KEY=cer_staging_xyz...
export CER_UPLOAD_ENABLED=true

# Run test audit
just cer-audit 60779713

# Verify upload in staging dashboard
open https://prismatic-staging.fly.dev/admin/cer-reports
```

## Integration with Production

### No Regression Guarantee

This local setup is completely isolated from production:

- **Different database**: Local PostgreSQL vs production database
- **Different environment**: `MIX_ENV=dev` vs `MIX_ENV=prod`
- **No web server**: `PHX_SERVER=false` prevents port conflicts
- **Separate configuration**: Local-only environment variables

### Production Features NOT Available Locally

- LiveView dashboard UI
- User authentication
- File upload API
- Multi-tenant organization support
- Advanced monitoring and alerting
- Webhook notifications

## Next Steps

After Phase 1 is working:

- **Phase 2**: Web interface integration
- **Phase 3**: File upload API
- **Phase 4**: Multi-tenant support
- **Phase 5**: Advanced monitoring

## Support

For issues with this setup:

1. Check this troubleshooting section
2. Verify all prerequisites are installed correctly
3. Ensure PostgreSQL is running and accessible
4. Check that reports are being generated in `./cer_reports/`

---

**Phase 1 Complete**: Local CER backend operational on MacBook Pro
**Created**: 2025-12-08
**Status**: Production Ready - No Regression Risk

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
