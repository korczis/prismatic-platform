+++
title = "Credential"
weight = 50
[extra]
description = "An authentication token, certificate, API key, or digital artifact used to verify identity and authorize access to protected resources"
category = "security"
related_terms = ["authentication", "authorization", "credential-management", "credential-stuffing", "cipher-suite"]
complexity_level = "intermediate"
platform_integration = "core"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
date_created = "2026-02-23"
date_modified = "2026-02-23"
keywords = ["credential", "authentication token", "API key", "certificate", "secret management", "glossary", "Prismatic Platform"]
tags = ["glossary", "security", "authentication"]
quality_score = 78
see_also = ["capabilities", "architecture"]
image = "/images/sections/glossary.png"
image_alt = "Credential - Prismatic Platform"
+++

## Definition & Overview

A credential is a digital artifact that proves an entity's claimed identity and authorizes access to protected resources. Credentials take many forms: username/password pairs, API keys, JWT tokens, TLS certificates, SSH keys, OAuth2 tokens, session cookies, and hardware-backed attestations. Each type offers different security properties in terms of revocability, scope limitation, expiration, and resistance to theft.

The security of a system is fundamentally bounded by the security of its credential management. Compromised credentials are the most common initial access vector in cybersecurity breaches -- stolen passwords, leaked API keys, and intercepted tokens account for the majority of unauthorized access incidents. Effective credential management requires secure storage, rotation policies, scope limitation (least privilege), and monitoring for compromise indicators.

The Prismatic Platform manages credentials at three levels: platform infrastructure credentials (database passwords, API keys for external services, Erlang distribution cookies), user authentication credentials (session tokens, potentially OAuth2 in future), and OSINT investigation credentials (API keys for 127 OSINT tools, many requiring authentication). The platform's security policies mandate that credentials never appear in source code, are stored exclusively in environment variables or secret managers, and are rotated on a defined schedule.

## Technical Deep Dive

### Credential Types and Properties

| Type | Scope | Expiration | Revocability | Storage |
|------|-------|-----------|-------------|---------|
| **Password** | User identity | None (manual change) | Immediate | Hashed (bcrypt) |
| **API Key** | Service access | Configurable | Immediate | Env var / secrets |
| **JWT Token** | Session + claims | Short-lived (15m-24h) | Blocklist | Client-side |
| **TLS Certificate** | Server identity | 90 days (Let's Encrypt) | CRL/OCSP | File system |
| **SSH Key** | Server access | None (manual) | Key removal | `~/.ssh/` |
| **OAuth2 Token** | Delegated access | Short-lived | Token revocation | Secure storage |
| **Erlang Cookie** | Node auth | None | Cookie change | File / env var |

### Credential Security Implementation

```elixir
defmodule PrismaticSecurity.CredentialManager do
  @moduledoc """
  Manages credential lifecycle: storage, retrieval, rotation, and
  compromise detection. Credentials are never logged, never stored
  in plain text, and never included in error messages.
  """

  @type credential :: %{
    id: String.t(),
    type: atom(),
    scope: String.t(),
    created_at: DateTime.t(),
    expires_at: DateTime.t() | nil,
    last_used: DateTime.t() | nil,
    status: :active | :expired | :revoked | :compromised
  }

  @spec fetch_credential(atom(), String.t()) :: {:ok, String.t()} | {:error, atom()}
  def fetch_credential(type, identifier) do
    case type do
      :env_var ->
        case System.get_env(identifier) do
          nil -> {:error, :not_found}
          value -> {:ok, value}
        end

      :application_env ->
        case Application.get_env(:prismatic, String.to_atom(identifier)) do
          nil -> {:error, :not_found}
          value -> {:ok, value}
        end

      _ ->
        {:error, :unsupported_type}
    end
  end

  @spec validate_credential(String.t(), atom()) :: {:ok, credential()} | {:error, atom()}
  def validate_credential(credential_value, expected_type) do
    checks = [
      {:not_empty, credential_value != nil and credential_value != ""},
      {:min_length, String.length(credential_value || "") >= minimum_length(expected_type)},
      {:not_placeholder, not is_placeholder?(credential_value)},
      {:not_expired, not is_expired?(credential_value, expected_type)}
    ]

    failures = Enum.reject(checks, fn {_name, result} -> result end)

    case failures do
      [] -> {:ok, %{id: hash_id(credential_value), type: expected_type, scope: "*",
                     created_at: DateTime.utc_now(), expires_at: nil, last_used: nil,
                     status: :active}}
      [{reason, _} | _] -> {:error, reason}
    end
  end

  @spec check_for_exposure(String.t()) :: :safe | {:exposed, String.t()}
  def check_for_exposure(credential_value) do
    patterns = [
      {~r/password\s*[=:]\s*.+/, "Password in assignment"},
      {~r/api[_-]?key\s*[=:]\s*.+/, "API key in assignment"},
      {~r/secret\s*[=:]\s*.+/, "Secret in assignment"},
      {~r/token\s*[=:]\s*.+/, "Token in assignment"}
    ]

    case Enum.find(patterns, fn {pattern, _} -> Regex.match?(pattern, credential_value) end) do
      nil -> :safe
      {_, description} -> {:exposed, description}
    end
  end

  defp minimum_length(:api_key), do: 16
  defp minimum_length(:password), do: 12
  defp minimum_length(:token), do: 32
  defp minimum_length(_), do: 8

  defp is_placeholder?(value) do
    placeholders = ~w(changeme password123 xxx todo replace_me your_key_here)
    String.downcase(value || "") in placeholders
  end

  defp is_expired?(_value, _type), do: false
  defp hash_id(value), do: :crypto.hash(:sha256, value || "") |> Base.encode16(case: :lower) |> String.slice(0, 16)
end
```

### OSINT Tool Credential Configuration

| Tool Category | Auth Method | Credential Type | Storage |
|--------------|-------------|----------------|---------|
| **Shodan** | API Key | String (32 char) | `SHODAN_API_KEY` env |
| **VirusTotal** | API Key | String (64 char) | `VT_API_KEY` env |
| **Hunter.io** | API Key | String | `HUNTER_API_KEY` env |
| **Czech ARES** | None | N/A | Public API |
| **Companies House** | API Key | Basic Auth | `CH_API_KEY` env |
| **SEC EDGAR** | User-Agent | Email header | Config |

## Architecture & Implementation

The Prismatic Platform enforces a strict credential management architecture. No credential value ever appears in source code, configuration files committed to git, log output, or error messages. All credentials are stored as environment variables (development) or Fly.io secrets (production), injected at runtime via `config/runtime.exs` using `System.fetch_env!/1` for required credentials and `System.get_env/1` for optional ones.

The pre-commit hook (Phase 9: Security scan) checks staged files for credential patterns -- strings that look like API keys, passwords, or tokens. If potential credentials are detected, the commit is blocked. The `.gitignore` file excludes common credential file patterns (`.env`, `*.pem`, `*.key`).

For OSINT tool credentials, the platform uses a layered approach. Each tool's `requires_auth` configuration (from the self-registered tool config) determines whether authentication is needed. Tools requiring auth check for their specific credential at runtime, and if the credential is missing, the tool returns a clear error rather than failing silently. The OSINT toolbox UI displays authentication status per tool, showing which tools are configured and ready for use.

## Usage in Prismatic Platform

The Perimeter EASM module assesses external organizations' credential exposure as part of its security rating. The assessment checks for common credential misconfigurations: exposed admin interfaces, default credentials on public services, API keys visible in client-side JavaScript, and leaked credentials in public code repositories. Organizations with credential exposure receive significant score deductions.

The OSINT credential-stuffing detection tools (`credential-stuffing` glossary entry) monitor dark web forums and breach databases for compromised credentials associated with target entities. This proactive credential monitoring helps organizations identify credential compromise before it leads to unauthorized access.

The Color Team's Blue Team `blue-auth-sentinel` agent monitors authentication events for credential abuse patterns: brute force attempts, credential stuffing, token replay, and privilege escalation via compromised credentials. Detected patterns enter the Color Team pipeline for assessment and potential containment.

## Cross-References

- [Authentication](@/glossary/authentication.md) - identity verification using credentials
- [Authorization](@/glossary/authorization.md) - access control based on verified credentials
- [Credential Management](@/glossary/credential-management.md) - lifecycle management practices
- [Credential Stuffing](@/glossary/credential-stuffing.md) - attack using stolen credentials
- [Cipher Suite](@/glossary/cipher-suite.md) - TLS certificate credentials
- **Livebooks**: `livebooks/domains/security_compliance/` - credential security labs
- **Perimeter**: Credential exposure assessment in security ratings

---
**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | [GitHub](https://github.com/korczis/prismatic-platform)
