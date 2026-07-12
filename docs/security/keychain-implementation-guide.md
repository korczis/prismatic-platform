# macOS Keychain-Backed Secrets Implementation Guide

**Version**: 1.0.0  
**Status**: DRAFT  
**Classification**: INTERNAL  
**Date**: 2026-05-30

## Overview

This document provides step-by-step implementation guidance for integrating macOS Keychain with the Prismatic Platform's secrets management system. It covers the `Prismatic.Secrets.KeychainLoader` module, validation logic, and operational procedures.

---

## Table of Contents

1. [Module Architecture](#module-architecture)
2. [Implementation Checklist](#implementation-checklist)
3. [Code Structure](#code-structure)
4. [Testing Strategy](#testing-strategy)
5. [Operational Procedures](#operational-procedures)
6. [Troubleshooting](#troubleshooting)

---

## Module Architecture

### Design Principles

- **Graceful Degradation**: Keychain → Environment Variables → Fallback Files → Defaults
- **Zero Log Leakage**: Never log actual secret values, only metadata
- **Telemetry First**: Every secret access emitted as telemetry event
- **Audit Ready**: All operations logged for compliance and forensics
- **Cross-Platform**: Works on macOS, Linux, Windows with appropriate fallbacks

### Module: `Prismatic.Secrets.KeychainLoader`

**Path**: `apps/prismatic/lib/prismatic/secrets/keychain_loader.ex`

**Responsibilities**:
- Load secrets from Keychain on macOS
- Fallback to environment variables on non-macOS
- Validate secret format and entropy
- Cache secrets for performance
- Emit telemetry for audit trail

**Public API**:
```elixir
# Load secret with fallback chain
load_secret(service, account, opts)
load_secret!(service, account, opts)

# Check Keychain availability
keychain_available?()

# Validation and entropy checking
validate_secret(secret, secret_type)
check_entropy(secret)

# Cache management
get_cached_secret(service, account)
clear_cache()
```

---

## Implementation Checklist

### Phase 1: Module Creation (4 hours)

- [ ] Create `Prismatic.Secrets.KeychainLoader` module
- [ ] Implement `load_secret/3` with fallback chain
- [ ] Implement `keychain_available?/0` OS detection
- [ ] Implement `query_keychain/2` using System.cmd/3
- [ ] Add error handling and logging
- [ ] Write unit tests (80%+ coverage)

### Phase 2: Validation Layer (2 hours)

- [ ] Create `Prismatic.Secrets.Validator` module
- [ ] Implement format validation for each secret type
- [ ] Implement entropy checking (Shannon entropy)
- [ ] Add age-based warnings for stale secrets
- [ ] Wire validators into loader

### Phase 3: Caching Layer (1 hour)

- [ ] Create ETS table for secret cache
- [ ] Implement cache get/set with TTL
- [ ] Add cache invalidation on rotation
- [ ] Performance test (< 5ms cache hit)

### Phase 4: Telemetry Integration (1 hour)

- [ ] Define telemetry events (access, rotation, fallback, validation)
- [ ] Wire telemetry into loader module
- [ ] Create telemetry handler for audit logging
- [ ] Test event emission

### Phase 5: Configuration (1 hour)

- [ ] Create config schema in `config/config.exs`
- [ ] Add runtime config in `config/runtime.exs`
- [ ] Support environment variable overrides
- [ ] Document all configuration options

### Phase 6: Operational Tools (2 hours)

- [ ] Create Mix task `mix prismatic.keychain.add`
- [ ] Create Mix task `mix prismatic.keychain.init`
- [ ] Create Mix task `mix prismatic.keychain.rotate`
- [ ] Create Mix task `mix prismatic.keychain.list`
- [ ] Create Mix task `mix prismatic.keychain.verify`

### Phase 7: Testing & Documentation (3 hours)

- [ ] Integration tests (macOS, Linux, Windows)
- [ ] Property-based tests for validation
- [ ] Manual testing on macOS
- [ ] Write operational runbooks
- [ ] Create troubleshooting guide

---

## Code Structure

### Directory Layout

```
apps/prismatic/lib/prismatic/secrets/
├── keychain_loader.ex          # Main loader module
├── validator.ex                 # Secret validation
├── cache.ex                     # ETS-based caching
├── telemetry_handler.ex        # Event handlers
└── supporte.ex                 # Supervisor for cache

lib/mix/tasks/
├── prismatic.keychain.add.ex   # Add secret to Keychain
├── prismatic.keychain.init.ex  # Initialize all secrets
├── prismatic.keychain.rotate.ex # Rotate a secret
├── prismatic.keychain.list.ex  # List Keychain entries
└── prismatic.keychain.verify.ex # Verify secret setup
```

### Core Module Template

```elixir
defmodule Prismatic.Secrets.KeychainLoader do
  @moduledoc """
  Loads secrets from macOS Keychain with graceful fallback to environment variables.
  
  ## Fallback Chain
  
  1. macOS Keychain (if available)
  2. Environment variable (all systems)
  3. Encrypted file (optional)
  4. Hard-coded default (dev/test only)
  
  ## Usage
  
      {:ok, secret} = KeychainLoader.load_secret("prismatic_api", "anthropic_api_key")
      secret = KeychainLoader.load_secret!("prismatic_api", "anthropic_api_key")
  """
  
  require Logger
  
  @type secret_type :: :jwt | :api_key | :password | :salt
  @type load_result :: {:ok, String.t()} | {:error, atom() | String.t()}
  
  # === Public API ===
  
  @doc """
  Load a secret from Keychain or environment variables.
  
  Returns {:ok, secret} on success, {:error, reason} on failure.
  """
  @spec load_secret(String.t(), String.t(), keyword()) :: load_result()
  def load_secret(service, account, opts \\ []) do
    environment = Keyword.get(opts, :environment, Mix.env())
    secret_type = Keyword.get(opts, :type, :generic)
    required = Keyword.get(opts, :required, false)
    default = Keyword.get(opts, :default)
    
    # Build namespaced account name
    account_ns = "#{service}:#{environment}:#{account}"
    
    result =
      cond do
        keychain_available?() ->
          # Try Keychain first
          query_keychain(service, account_ns)
        
        true ->
          # Fall back to environment variable
          env_var_name = String.upcase(account)
          query_environment(env_var_name, default)
      end
    
    case result do
      {:ok, secret} ->
        # Validate and cache
        with :ok <- validate_secret(secret, secret_type),
             :ok <- cache_secret(service, account, secret) do
          log_access(service, account, :keychain, :success)
          {:ok, secret}
        else
          {:error, reason} ->
            log_access(service, account, :keychain, {:validation_failed, reason})
            {:error, reason}
        end
      
      {:error, reason} ->
        case reason do
          :not_found when required ->
            {:error, {:secret_required, "#{account} is required"}}
          
          :not_found ->
            log_access(service, account, :keychain, :not_found)
            {:error, :not_found}
          
          other ->
            log_access(service, account, :keychain, {:error, other})
            {:error, other}
        end
    end
  end
  
  @doc """
  Load a secret and raise if not found.
  """
  @spec load_secret!(String.t(), String.t(), keyword()) :: String.t() | no_return()
  def load_secret!(service, account, opts \\ []) do
    case load_secret(service, account, Keyword.put(opts, :required, true)) do
      {:ok, secret} -> secret
      {:error, reason} -> raise "Secret load failed: #{inspect(reason)}"
    end
  end
  
  # === Detection ===
  
  @doc """
  Check if macOS Keychain is available on this system.
  """
  @spec keychain_available?() :: boolean()
  def keychain_available? do
    case :os.type() do
      {:unix, :darwin} ->
        # Check if security command exists
        case System.cmd("which", ["security"]) do
          {_output, 0} -> true
          {_output, _non_zero} -> false
        end
      
      _ -> false
    end
  end
  
  # === Private Implementation ===
  
  @spec query_keychain(String.t(), String.t()) :: load_result()
  defp query_keychain(service, account) do
    # Build command: security find-generic-password -s SERVICE -a ACCOUNT -w
    case System.cmd("security", [
      "find-generic-password",
      "-s", service,
      "-a", account,
      "-w"
    ]) do
      {output, 0} ->
        secret = String.trim(output)
        {:ok, secret}
      
      {_output, 44} ->
        # Exit code 44 = item not found
        {:error, :not_found}
      
      {_output, 128} ->
        # Exit code 128 = user cancelled
        {:error, :user_cancelled}
      
      {error_text, exit_code} ->
        Logger.error("Keychain query failed for #{service}:#{account} - exit: #{exit_code}")
        {:error, {:keychain_error, error_text}}
    end
  end
  
  @spec query_environment(String.t(), any()) :: load_result()
  defp query_environment(env_var, default) do
    case System.get_env(env_var) do
      value when is_binary(value) and value != "" ->
        {:ok, value}
      
      nil ->
        if default, do: {:ok, default}, else: {:error, :not_found}
      
      _empty ->
        if default, do: {:ok, default}, else: {:error, :not_found}
    end
  end
  
  @spec validate_secret(String.t(), secret_type()) :: :ok | {:error, atom()}
  defp validate_secret(secret, type) do
    cond do
      not is_binary(secret) or secret == "" ->
        {:error, :empty_secret}
      
      String.contains?(secret, "\0") ->
        {:error, :null_byte_in_secret}
      
      type == :jwt and byte_size(secret) < 32 ->
        {:error, :jwt_too_short}
      
      true ->
        :ok
    end
  end
  
  @spec cache_secret(String.t(), String.t(), String.t()) :: :ok
  defp cache_secret(_service, _account, _secret) do
    # TODO: Implement ETS caching
    :ok
  end
  
  @spec log_access(String.t(), String.t(), atom(), any()) :: :ok
  defp log_access(service, account, source, status) do
    :telemetry.execute(
      [:prismatic_secrets, :access],
      %{count: 1},
      %{service: service, account: account, source: source, status: status}
    )
    
    Logger.debug("Secret access: #{service}:#{account} from #{source} - #{status}")
    :ok
  end
end
```

---

## Testing Strategy

### Unit Tests

```elixir
# test/prismatic/secrets/keychain_loader_test.exs

describe "load_secret/3" do
  test "loads from Keychain on macOS" do
    # Mock System.cmd to return secret
    # Assert {:ok, secret} returned
  end
  
  test "falls back to environment variable on non-macOS" do
    # Mock keychain_available? to return false
    # Set environment variable
    # Assert {:ok, secret} returned
  end
  
  test "returns error when secret not found" do
    # No Keychain, no env var, no default
    # Assert {:error, :not_found} returned
  end
end
```

### Integration Tests

- macOS system: Real Keychain access
- Linux system: Environment variable fallback
- Windows system: Environment variable fallback
- Docker container: Environment variable fallback

### Property-Based Tests

```elixir
property "all loaded secrets pass validation" do
  forall secret <- string(:latin1, min_length: 8, max_length: 256) do
    case validate_secret(secret, :generic) do
      :ok -> true
      {:error, reason} -> Logger.warn("Validation: #{reason}")
    end
  end
end
```

---

## Operational Procedures

### Initial Setup

```bash
# 1. Install dependencies
mix deps.get

# 2. Create initial secrets
mix prismatic.keychain.init --environment=development

# 3. Verify setup
mix prismatic.keychain.verify

# 4. Start application
mix phx.server
```

### Secret Rotation

```bash
# Rotate JWT secret
mix prismatic.keychain.rotate jwt_secret --environment=development

# Rotate all API keys
mix prismatic.keychain.rotate --service=prismatic_api

# List available secrets
mix prismatic.keychain.list
```

### Troubleshooting

```bash
# Verify Keychain access
security find-generic-password -s prismatic_platform -a "prismatic:dev:jwt_secret" -w

# Check Keychain access controls
security get-generic-password-acl -s prismatic_platform -a "prismatic:dev:jwt_secret"

# View application logs
tail -f logs/dev.log | grep -i secret
```

---

## Compliance & Audit

### What Gets Audited

- ✅ Every secret access (successful or failed)
- ✅ Secret rotation events
- ✅ Validation failures
- ✅ Fallback source usage
- ❌ The actual secret value (never logged)

### Audit Trail Query

```elixir
# Via telemetry event handler
defmodule Prismatic.Secrets.AuditHandler do
  def attach do
    :telemetry.attach_many(
      "prismatic_secrets_audit",
      [
        [:prismatic_secrets, :access],
        [:prismatic_secrets, :rotated],
        [:prismatic_secrets, :validation_failed]
      ],
      &__MODULE__.handle_event/4,
      nil
    )
  end
  
  def handle_event(event_name, measurements, metadata, _config) do
    Logger.info("Audit: #{inspect(event_name)} - #{inspect(metadata)}")
    # Emit to centralized logging: Splunk, Datadog, etc.
  end
end
```

---

## See Also

- [Security: Keychain Strategy](../../.aiad/strategies/keychain-secrets-strategy.json)
- [SEAL Pillar](../../.aiad/policies/seal-security-enforcement.policy.md)
- Operations: Secret Rotation Runbook (`docs/operations/secret-rotation.md`, planned — not yet written)

---

**Built with precision. Secured from day one.**
