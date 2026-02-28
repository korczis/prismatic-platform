# OSINT External Tools Installation Guide

## Overview

The Prismatic Weak Signal Engine uses external OSINT tools for hypothesis-driven investigations. All tools are installed locally in `bin/external/` (git-ignored) and exposed via PATH using direnv.

## Quick Start

```bash
# 1. Allow direnv (adds bin/external to PATH)
direnv allow

# 2. Bootstrap OSINT tools
./scripts/bootstrap_osint_tools.sh

# 3. Verify installation
command -v httpx
httpx -version

# 4. Run MVP investigation
mix prismatic.osint.mvp --tenant t1 --case c42 --target domain#example.com
```

## Prerequisites

- **direnv**: Path management (`brew install direnv` / `apt install direnv`)
- **curl** or **wget**: For downloading tools
- **tar** / **unzip**: For extraction
- **No root access required**

## Supported Tools (MVP-20)

| Category | Tool | Version | Install Type | Description |
|----------|------|---------|--------------|-------------|
| **Core Reality** | httpx | 1.6.9 | github_release | Fast HTTP probe |
| | waybackurls | 0.1.0 | github_release | Wayback Machine URLs |
| | gau | 2.2.4 | github_release | Get All URLs |
| | dig | system | manual | DNS lookup |
| | whois | system | manual | Domain registration |
| **Infrastructure** | amass | 4.2.0 | github_release | Attack surface mapping |
| | subfinder | 2.6.7 | github_release | Subdomain discovery |
| | nuclei | 3.3.6 | github_release | Vulnerability scanner |
| | naabu | 2.3.2 | github_release | Port scanner |
| | dnsx | 1.2.1 | github_release | DNS toolkit |
| | katana | 1.1.0 | github_release | Web crawler |
| | ffuf | 2.1.0 | github_release | Web fuzzer |
| | tlsx | 1.1.7 | github_release | TLS scanner |
| | nmap | 7.95 | manual | Network scanner |
| **Identity** | sherlock | 0.14.4 | manual (pip) | Username search |
| | maigret | 0.4.4 | manual (pip) | Username OSINT |
| | holehe | 1.61 | manual (pip) | Email checker |
| | gh | 2.62.0 | github_release | GitHub CLI |
| **Artifacts** | exiftool | 12.76 | manual | Metadata reader |
| | pdftotext | system | manual | PDF text extraction |
| **Noisy Collectors** | spiderfoot | 4.0 | manual (pip) | OSINT automation |
| | recon-ng | 5.1.2 | manual (pip) | Recon framework |
| | theHarvester | 4.6.0 | manual (pip) | OSINT gathering |
| **Glue** | jq | 1.7.1 | github_release | JSON processor |
| | yq | 4.44.6 | github_release | YAML/JSON processor |
| | ripgrep | 14.1.1 | github_release | Fast grep |

## Per-OS Instructions

### macOS (Apple Silicon / Intel)

```bash
# Prerequisites
xcode-select --install  # Command Line Tools

# Optional: Homebrew for manual tools
brew install nmap exiftool poppler

# Python tools
pip install theHarvester sherlock-project maigret holehe

# Bootstrap auto-installable tools
./scripts/bootstrap_osint_tools.sh
```

### Linux (Ubuntu/Debian)

```bash
# Prerequisites
sudo apt update
sudo apt install curl tar unzip

# Manual tools
sudo apt install nmap libimage-exiftool-perl poppler-utils bind9-dnsutils whois

# Python tools
pip install theHarvester sherlock-project maigret holehe spiderfoot recon-ng

# Bootstrap auto-installable tools
./scripts/bootstrap_osint_tools.sh
```

### Windows (WSL2)

Use Linux instructions inside WSL2. Native Windows is not supported.

## Manual Tool Installation

### Python-based tools

```bash
# Create virtual environment (recommended)
python -m venv .venv
source .venv/bin/activate

# Install tools
pip install theHarvester
pip install sherlock-project
pip install maigret
pip install holehe
pip install spiderfoot
pip install recon-ng
```

### System tools

```bash
# macOS
brew install nmap exiftool poppler

# Linux
sudo apt install nmap libimage-exiftool-perl poppler-utils
```

## Tool Status Verification

After bootstrap, verify tool availability:

```bash
# List all external tools
ls -la bin/external/

# Check specific tool
command -v httpx
httpx -version

# Check tool resolver
mix run -e "IO.inspect(PrismaticOsintCore.Tools.Resolver.availability_summary())"
```

## Troubleshooting

### Tool not found after bootstrap

1. Ensure direnv is allowed: `direnv allow`
2. Check PATH includes bin/external: `echo $PATH | grep bin/external`
3. Re-run bootstrap: `./scripts/bootstrap_osint_tools.sh`

### Download failures

1. Check internet connection
2. Verify GitHub is accessible: `curl -I https://github.com`
3. Check for rate limiting (GitHub API)
4. Try manual download from release page

### Version mismatch

1. Delete the tool: `rm bin/external/<tool>`
2. Re-run bootstrap: `./scripts/bootstrap_osint_tools.sh`

### Stub script instead of real tool

Some tools create stub scripts when installation fails. The stub will output:

```json
{
  "type": "tool_unavailable",
  "tool": "tool_name",
  "required_version": "1.0.0",
  "hint": "installation instructions"
}
```

This is intentional - the system handles missing tools gracefully.

## Adapter Integration

The `PrismaticOsintCore.Tools.Resolver` module handles tool discovery:

```elixir
# Check if tool is available
PrismaticOsintCore.Tools.Resolver.available?("httpx")
# => true

# Resolve tool path
PrismaticOsintCore.Tools.Resolver.resolve("httpx")
# => {:ok, "/path/to/bin/external/httpx"}

# Handle missing tool
PrismaticOsintCore.Tools.Resolver.resolve("missing_tool")
# => {:tool_unavailable, %{tool: "missing_tool", hint: "..."}}
```

## Security Considerations

- All tools are downloaded from official GitHub releases
- SHA256 checksums are verified when available
- No root access required for installation
- Tools run in user space only
- Review stub scripts before running in production

## Configuration Files

| File | Purpose |
|------|---------|
| `config/osint_tools.manifest.toml` | Full tool manifest with metadata |
| `config/osint_tools.versions` | Simple version file for shell parsing |
| `scripts/bootstrap_osint_tools.sh` | Installation script |
| `.envrc` | direnv PATH configuration |

## Related Documentation

- [Hypothesis MVP Documentation](osint_hypothesis_mvp.md)
- [Trinity Gate Architecture](architecture/trinity_gate.md)
- [OSINT Core Module](../apps/prismatic_osint_core/README.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
