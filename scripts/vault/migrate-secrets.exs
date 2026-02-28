#!/usr/bin/env elixir

# Script to migrate existing secrets from environment variables to HashiCorp Vault
# Usage: elixir scripts/vault/migrate-secrets.exs

Mix.install([
  {:finch, "~> 0.18"},
  {:jason, "~> 1.4"},
  {:table_rex, "~> 3.1"}
])

defmodule VaultSecretsMigration do
  @moduledoc """
  Migrates secrets from environment variables to HashiCorp Vault.

  This script:
  1. Collects all secrets from environment variables
  2. Categorizes them by type
  3. Stores them in appropriate Vault paths
  4. Generates a migration report
  """

  @vault_addr System.get_env("VAULT_ADDR", "https://prismatic-vault.fly.dev")
  @vault_token System.get_env("VAULT_TOKEN") || raise("VAULT_TOKEN must be set")

  # Secret categories and their Vault paths
  @secret_mappings %{
    # API Keys
    "OPENROUTER_API_KEY" => "kv/data/api-keys/openrouter",
    "ANTHROPIC_API_KEY" => "kv/data/api-keys/anthropic",
    "OPENAI_API_KEY" => "kv/data/api-keys/openai",
    "GEMINI_API_KEY" => "kv/data/api-keys/gemini",
    "GROQ_API_KEY" => "kv/data/api-keys/groq",
    "MISTRAL_API_KEY" => "kv/data/api-keys/mistral",
    "PERPLEXITY_API_KEY" => "kv/data/api-keys/perplexity",
    "TOGETHER_API_KEY" => "kv/data/api-keys/together",

    # Billing & Payments
    "STRIPE_SECRET_KEY" => "kv/data/api-keys/stripe",
    "STRIPE_PUBLISHABLE_KEY" => "kv/data/api-keys/stripe-public",
    "STRIPE_WEBHOOK_SECRET" => "kv/data/api-keys/stripe-webhook",

    # Communication
    "MAILGUN_API_KEY" => "kv/data/api-keys/mailgun",
    "SENDGRID_API_KEY" => "kv/data/api-keys/sendgrid",
    "TWILIO_ACCOUNT_SID" => "kv/data/api-keys/twilio-sid",
    "TWILIO_AUTH_TOKEN" => "kv/data/api-keys/twilio-token",

    # Database
    "DATABASE_URL" => "kv/data/database/url",
    "DB_HOST" => "kv/data/database/host",
    "DB_PORT" => "kv/data/database/port",
    "DB_USER" => "kv/data/database/user",
    "DB_PASSWORD" => "kv/data/database/password",
    "DB_NAME" => "kv/data/database/name",

    # Application Secrets
    "SECRET_KEY_BASE" => "kv/data/app/secret-key-base",
    "GUARDIAN_SECRET" => "kv/data/app/guardian-secret",
    "RELEASE_COOKIE" => "kv/data/app/release-cookie",
    "PHX_SERVER_SECRET" => "kv/data/app/phoenix-server-secret",

    # Services
    "MEILISEARCH_MASTER_KEY" => "kv/data/services/meilisearch",
    "REDIS_PASSWORD" => "kv/data/services/redis",
    "REDIS_URL" => "kv/data/services/redis-url",

    # AWS (for auto-unseal)
    "AWS_ACCESS_KEY_ID" => "kv/data/aws/access-key",
    "AWS_SECRET_ACCESS_KEY" => "kv/data/aws/secret-key",
    "AWS_REGION" => "kv/data/aws/region",

    # OAuth
    "GOOGLE_CLIENT_ID" => "kv/data/oauth/google-client-id",
    "GOOGLE_CLIENT_SECRET" => "kv/data/oauth/google-client-secret",
    "GITHUB_CLIENT_ID" => "kv/data/oauth/github-client-id",
    "GITHUB_CLIENT_SECRET" => "kv/data/oauth/github-client-secret",

    # MCP Tokens
    "MCP_AUTH_TOKEN" => "kv/data/mcp/auth-token",
    "MCP_SERVER_TOKEN" => "kv/data/mcp/server-token",

    # Feature Flags (as JSON)
    "FEATURE_FLAGS" => "kv/data/app/feature-flags"
  }

  def run do
    IO.puts("\n🔐 HashiCorp Vault Secrets Migration")
    IO.puts("=" |> String.duplicate(50))

    # Start Finch
    Finch.start_link(name: VaultMigrator)

    # Collect secrets
    secrets = collect_secrets()

    if map_size(secrets) == 0 do
      IO.puts("\n⚠️  No secrets found in environment variables")
      IO.puts("Make sure to set the environment variables before running migration")
      System.halt(1)
    end

    IO.puts("\n📊 Found #{map_size(secrets)} secrets to migrate")

    # Display summary
    display_summary(secrets)

    # Confirm migration
    unless confirm_migration() do
      IO.puts("\n❌ Migration cancelled")
      System.halt(0)
    end

    # Perform migration
    results = migrate_secrets(secrets)

    # Display results
    display_results(results)

    # Generate migration report
    generate_report(results)

    IO.puts("\n✅ Migration complete!")
    IO.puts("\n📝 Next steps:")
    IO.puts("  1. Verify secrets in Vault UI: #{@vault_addr}/ui")
    IO.puts("  2. Update config/runtime.exs to use PrismaticVault.Config")
    IO.puts("  3. Test application with Vault integration")
    IO.puts("  4. Remove secrets from .env files")
    IO.puts("  5. Update CI/CD pipelines")
  end

  defp collect_secrets do
    @secret_mappings
    |> Enum.map(fn {env_key, vault_path} ->
      case System.get_env(env_key) do
        nil -> nil
        "" -> nil
        value -> {env_key, %{value: value, vault_path: vault_path}}
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Map.new()
  end

  defp display_summary(secrets) do
    categories = %{
      "API Keys" => ~r/api-keys/,
      "Database" => ~r/database/,
      "Application" => ~r/app/,
      "Services" => ~r/services/,
      "OAuth" => ~r/oauth/,
      "AWS" => ~r/aws/,
      "MCP" => ~r/mcp/
    }

    IO.puts("\n📦 Secrets by category:")

    Enum.each(categories, fn {category, pattern} ->
      count =
        secrets
        |> Enum.count(fn {_key, %{vault_path: path}} ->
          path =~ pattern
        end)

      if count > 0 do
        IO.puts("  • #{category}: #{count}")
      end
    end)
  end

  defp confirm_migration do
    IO.puts("\n⚠️  This will migrate all secrets to Vault at: #{@vault_addr}")
    IO.write("Continue? (yes/no): ")

    case IO.read(:line) |> String.trim() |> String.downcase() do
      "yes" -> true
      "y" -> true
      _ -> false
    end
  end

  defp migrate_secrets(secrets) do
    IO.puts("\n🚀 Starting migration...")

    secrets
    |> Enum.map(fn {env_key, %{value: value, vault_path: path}} ->
      IO.write("  Migrating #{env_key}... ")

      result =
        case store_in_vault(path, value) do
          :ok ->
            IO.puts("✅")
            {:ok, env_key, path}

          {:error, reason} ->
            IO.puts("❌")
            IO.puts("    Error: #{inspect(reason)}")
            {:error, env_key, path, reason}
        end

      # Add small delay to avoid overwhelming Vault
      Process.sleep(100)

      result
    end)
  end

  defp store_in_vault(path, value) do
    headers = [
      {"X-Vault-Token", @vault_token},
      {"Content-Type", "application/json"}
    ]

    # Determine the data structure based on the path
    data =
      cond do
        # API keys use "key" field
        path =~ ~r/api-keys/ ->
          %{key: value}

        # Database uses specific field names
        path =~ ~r/database\/url/ ->
          %{url: value}

        path =~ ~r/database\/(host|port|user|password|name)/ ->
          field = path |> String.split("/") |> List.last()
          # Safe field conversion - only known database fields from regex
          field_map = %{"host" => :host, "port" => :port, "user" => :user, "password" => :password, "name" => :name}
          %{Map.get(field_map, field, :unknown) => value}

        # OAuth uses appropriate field names
        path =~ ~r/oauth.*client-id/ ->
          %{client_id: value}

        path =~ ~r/oauth.*client-secret/ ->
          %{client_secret: value}

        # Feature flags are JSON
        path =~ ~r/feature-flags/ ->
          case Jason.decode(value) do
            {:ok, flags} -> flags
            _ -> %{raw: value}
          end

        # Default uses "value" field
        true ->
          %{value: value}
      end

    body = Jason.encode!(%{data: data})

    url = "#{@vault_addr}/v1/#{path}"

    case Finch.build(:post, url, headers, body)
         |> Finch.request(VaultMigrator) do
      {:ok, %{status: status}} when status in [200, 204] ->
        :ok

      {:ok, %{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      {:error, reason} ->
        {:error, {:connection_error, reason}}
    end
  end

  defp display_results(results) do
    successful = Enum.count(results, &match?({:ok, _, _}, &1))
    failed = Enum.count(results, &match?({:error, _, _, _}, &1))

    IO.puts("\n📊 Migration Results:")
    IO.puts("  ✅ Successful: #{successful}")
    IO.puts("  ❌ Failed: #{failed}")

    if failed > 0 do
      IO.puts("\n❌ Failed migrations:")

      results
      |> Enum.filter(&match?({:error, _, _, _}, &1))
      |> Enum.each(fn {:error, key, path, reason} ->
        IO.puts("  • #{key} -> #{path}")
        IO.puts("    Reason: #{inspect(reason)}")
      end)
    end
  end

  defp generate_report(results) do
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601()
    filename = "vault-migration-report-#{Date.utc_today()}.md"

    content = """
    # Vault Secrets Migration Report

    **Date**: #{timestamp}
    **Vault Address**: #{@vault_addr}

    ## Summary

    Total Secrets Processed: #{length(results)}
    Successful: #{Enum.count(results, &match?({:ok, _, _}, &1))}
    Failed: #{Enum.count(results, &match?({:error, _, _, _}, &1))}

    ## Successful Migrations

    | Environment Variable | Vault Path |
    |---------------------|------------|
    #{format_successful(results)}

    ## Failed Migrations

    | Environment Variable | Vault Path | Error |
    |---------------------|------------|-------|
    #{format_failed(results)}

    ## Verification Commands

    ```bash
    # List all secrets
    vault kv list kv/

    # Read a specific secret
    vault kv get kv/api-keys/openrouter

    # Verify from application
    mix run -e "IO.inspect(PrismaticVault.get_secret(\\"kv/data/api-keys/openrouter\\"))"
    ```

    ## Next Steps

    1. Review failed migrations and retry manually if needed
    2. Update application configuration to use Vault
    3. Test all integrations
    4. Remove secrets from environment variables
    5. Update documentation
    """

    File.write!(filename, content)
    IO.puts("\n📄 Report saved to: #{filename}")
  end

  defp format_successful(results) do
    results
    |> Enum.filter(&match?({:ok, _, _}, &1))
    |> Enum.map(fn {:ok, key, path} ->
      "| #{key} | #{path} |"
    end)
    |> Enum.join("\n")
  end

  defp format_failed(results) do
    results
    |> Enum.filter(&match?({:error, _, _, _}, &1))
    |> Enum.map(fn {:error, key, path, reason} ->
      "| #{key} | #{path} | #{inspect(reason)} |"
    end)
    |> Enum.join("\n")
    |> case do
      "" -> "| None | - | - |"
      formatted -> formatted
    end
  end
end

# Run the migration
VaultSecretsMigration.run()