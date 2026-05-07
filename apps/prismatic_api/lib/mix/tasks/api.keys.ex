defmodule Mix.Tasks.Api.Keys do
  @moduledoc """
  API Key management commands for production use.

  Provides comprehensive API key lifecycle management:
  - Generate new API keys with specific permissions
  - List existing keys for users
  - Rotate keys for security
  - Revoke compromised or unused keys
  - View usage statistics and analytics

  ## Commands

      # Generate a new API key
      mix api.keys.generate --user-id user123 --scopes read,write --tier pro

      # List API keys for a user
      mix api.keys.list --user-id user123

      # Rotate an API key
      mix api.keys.rotate --key pak_xxxxx --grace-period 24h

      # Revoke an API key
      mix api.keys.revoke --key pak_xxxxx

      # View usage statistics
      mix api.keys.stats --key pak_xxxxx --period 30d

      # Bulk operations for administration
      mix api.keys.cleanup --expired
      mix api.keys.export --format csv --output keys.csv

  ## Security Notes

  - API keys are displayed only once during generation
  - Keys are stored as hashes, not plaintext
  - All operations are logged for audit purposes
  - Rotation includes configurable grace periods
  - Revocation is immediate and irreversible
  """

  use Mix.Task

  alias PrismaticApi.Security.ApiKeyManager

  @requirements ["app.start"]

  @impl Mix.Task
  def run(["generate" | args]) do
    generate_key(args)
  end

  def run(["list" | args]) do
    list_keys(args)
  end

  def run(["rotate" | args]) do
    rotate_key(args)
  end

  def run(["revoke" | args]) do
    revoke_key(args)
  end

  def run(["stats" | args]) do
    show_stats(args)
  end

  def run(["cleanup" | args]) do
    cleanup_keys(args)
  end

  def run(["export" | args]) do
    export_keys(args)
  end

  def run(_) do
    Mix.shell().info("""
    API Key Management Commands

    Usage:
      mix api.keys.generate [options]    # Generate a new API key
      mix api.keys.list [options]        # List API keys for a user
      mix api.keys.rotate [options]      # Rotate an existing API key
      mix api.keys.revoke [options]      # Revoke an API key
      mix api.keys.stats [options]       # Show usage statistics
      mix api.keys.cleanup [options]     # Clean up expired/revoked keys
      mix api.keys.export [options]      # Export keys to file

    Options:
      --user-id USER_ID              # Target user identifier
      --key API_KEY                  # Target API key
      --scopes SCOPE1,SCOPE2         # Permission scopes (read,write,admin)
      --tier TIER                    # Rate limiting tier (free,pro,enterprise)
      --description "DESCRIPTION"    # Human-readable description
      --domain-restrictions DOM1,DOM2 # Allowed domains
      --expires-in DURATION          # Expiration (e.g., 30d, 1y, never)
      --grace-period DURATION        # Grace period for rotation
      --format FORMAT                # Output format (table,json,csv)
      --output FILE                  # Output file path

    Examples:
      mix api.keys.generate --user-id user123 --scopes read,write --tier pro
      mix api.keys.list --user-id user123 --format json
      mix api.keys.rotate --key pak_xxxxx --grace-period 24h
      mix api.keys.revoke --key pak_xxxxx
    """)
  end

  defp generate_key(args) do
    {opts, _} =
      OptionParser.parse!(args,
        strict: [
          user_id: :string,
          scopes: :string,
          tier: :string,
          description: :string,
          domain_restrictions: :string,
          expires_in: :string,
          format: :string
        ]
      )

    user_id = Keyword.get(opts, :user_id) || prompt_for("User ID")
    scopes = parse_scopes(Keyword.get(opts, :scopes, "read"))
    tier = parse_tier(Keyword.get(opts, :tier, "free"))
    description = Keyword.get(opts, :description)
    domain_restrictions = parse_domains(Keyword.get(opts, :domain_restrictions))
    expires_at = parse_expiration(Keyword.get(opts, :expires_in))
    format = Keyword.get(opts, :format, "table")

    params = %{
      user_id: user_id,
      scopes: scopes,
      tier: tier,
      description: description,
      domain_restrictions: domain_restrictions,
      expires_at: expires_at
    }

    case ApiKeyManager.generate_key(params) do
      {:ok, %{key: api_key, id: key_id}} ->
        Mix.shell().info("✅ API Key generated successfully!")
        Mix.shell().info("")

        case format do
          "json" ->
            result = %{
              id: key_id,
              key: api_key,
              user_id: user_id,
              scopes: scopes,
              tier: tier,
              description: description,
              expires_at: expires_at
            }

            Mix.shell().info(Jason.encode!(result, pretty: true))

          _ ->
            Mix.shell().info("🔑 API Key: #{api_key}")
            Mix.shell().info("🆔 Key ID: #{key_id}")
            Mix.shell().info("👤 User: #{user_id}")
            Mix.shell().info("🔐 Scopes: #{Enum.join(scopes, ", ")}")
            Mix.shell().info("🎯 Tier: #{tier}")
            if description, do: Mix.shell().info("📝 Description: #{description}")
            if expires_at, do: Mix.shell().info("⏰ Expires: #{expires_at}")
        end

        Mix.shell().info("")
        Mix.shell().error("⚠️  IMPORTANT: Store this key securely - it cannot be recovered!")

      {:error, reason} ->
        Mix.shell().error("❌ Failed to generate API key: #{inspect(reason)}")
    end
  end

  defp list_keys(args) do
    {opts, _} =
      OptionParser.parse!(args,
        strict: [
          user_id: :string,
          format: :string,
          include_revoked: :boolean
        ]
      )

    user_id = Keyword.get(opts, :user_id) || prompt_for("User ID")
    format = Keyword.get(opts, :format, "table")
    include_revoked = Keyword.get(opts, :include_revoked, false)

    list_opts = if include_revoked, do: [include_revoked: true], else: []
    keys = ApiKeyManager.list_keys(user_id, list_opts)

    case format do
      "json" ->
        Mix.shell().info(Jason.encode!(keys, pretty: true))

      "csv" ->
        print_csv(keys)

      _ ->
        print_table(keys)
    end
  end

  defp rotate_key(args) do
    {opts, _} =
      OptionParser.parse!(args,
        strict: [
          key: :string,
          grace_period: :string
        ]
      )

    api_key = Keyword.get(opts, :key) || prompt_for("API Key")
    grace_period = parse_duration(Keyword.get(opts, :grace_period, "24h"))

    Mix.shell().info("🔄 Rotating API key...")

    case ApiKeyManager.rotate_key(api_key, grace_period) do
      {:ok, %{key: new_key, id: key_id}} ->
        Mix.shell().info("✅ API Key rotated successfully!")
        Mix.shell().info("")
        Mix.shell().info("🔑 New API Key: #{new_key}")
        Mix.shell().info("🆔 Key ID: #{key_id}")
        Mix.shell().info("⏰ Grace Period: #{grace_period} seconds")
        Mix.shell().info("")
        Mix.shell().error("⚠️  Update your applications with the new key!")

      {:error, reason} ->
        Mix.shell().error("❌ Failed to rotate API key: #{inspect(reason)}")
    end
  end

  defp revoke_key(args) do
    {opts, _} =
      OptionParser.parse!(args,
        strict: [
          key: :string,
          confirm: :boolean
        ]
      )

    api_key = Keyword.get(opts, :key) || prompt_for("API Key")
    confirmed = Keyword.get(opts, :confirm, false)

    should_proceed =
      if confirmed do
        true
      else
        response =
          prompt_for("Are you sure you want to revoke this key? This cannot be undone. (y/N)")

        String.downcase(response) == "y"
      end

    if should_proceed do
      case ApiKeyManager.revoke_key(api_key) do
        :ok ->
          Mix.shell().info("✅ API Key revoked successfully!")
          Mix.shell().info("The key is now permanently disabled.")

        {:error, reason} ->
          Mix.shell().error("❌ Failed to revoke API key: #{inspect(reason)}")
      end
    else
      Mix.shell().info("Operation cancelled.")
    end
  end

  defp show_stats(args) do
    {opts, _} =
      OptionParser.parse!(args,
        strict: [
          key: :string,
          period: :string,
          format: :string
        ]
      )

    api_key = Keyword.get(opts, :key) || prompt_for("API Key")
    format = Keyword.get(opts, :format, "table")

    stats = ApiKeyManager.get_usage_stats(api_key)

    case format do
      "json" ->
        Mix.shell().info(Jason.encode!(stats, pretty: true))

      _ ->
        Mix.shell().info("📊 Usage Statistics")
        Mix.shell().info("==================")
        Mix.shell().info("Total Requests: #{stats[:usage_count] || 0}")
        Mix.shell().info("Last Used: #{format_datetime(stats[:last_used_at])}")
        Mix.shell().info("Created: #{format_datetime(stats[:created_at])}")
    end
  end

  defp cleanup_keys(args) do
    {opts, _} =
      OptionParser.parse!(args,
        strict: [
          expired: :boolean,
          revoked: :boolean,
          unused: :boolean,
          dry_run: :boolean
        ]
      )

    dry_run = Keyword.get(opts, :dry_run, false)

    Mix.shell().info("🧹 Cleaning up API keys...")

    if dry_run do
      Mix.shell().info("DRY RUN: No keys will be actually deleted")
    end

    # This would implement cleanup logic
    Mix.shell().info("Cleanup functionality not yet implemented")
  end

  defp export_keys(args) do
    {opts, _} =
      OptionParser.parse!(args,
        strict: [
          user_id: :string,
          format: :string,
          output: :string
        ]
      )

    _format = Keyword.get(opts, :format, "csv")
    _output_file = Keyword.get(opts, :output)

    Mix.shell().info("Export functionality not yet implemented")
  end

  # Helper Functions

  defp parse_scopes(nil), do: [:read]

  defp parse_scopes(scopes_str) do
    scopes_str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(&String.to_existing_atom/1)
  rescue
    _ -> [:read]
  end

  defp parse_tier(nil), do: :free

  defp parse_tier(tier_str) do
    case String.downcase(tier_str) do
      "free" -> :free
      "pro" -> :pro
      "enterprise" -> :enterprise
      _ -> :free
    end
  end

  defp parse_domains(nil), do: []

  defp parse_domains(domains_str) do
    domains_str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp parse_expiration(nil), do: nil
  defp parse_expiration("never"), do: nil

  defp parse_expiration(duration_str) do
    case parse_duration(duration_str) do
      nil -> nil
      seconds -> DateTime.add(DateTime.utc_now(), seconds, :second)
    end
  end

  defp parse_duration(duration_str) do
    cond do
      String.ends_with?(duration_str, "h") ->
        {hours, _} = Integer.parse(String.trim_trailing(duration_str, "h"))
        hours * 3600

      String.ends_with?(duration_str, "d") ->
        {days, _} = Integer.parse(String.trim_trailing(duration_str, "d"))
        days * 86_400

      String.ends_with?(duration_str, "w") ->
        {weeks, _} = Integer.parse(String.trim_trailing(duration_str, "w"))
        weeks * 604_800

      String.ends_with?(duration_str, "y") ->
        {years, _} = Integer.parse(String.trim_trailing(duration_str, "y"))
        years * 31_536_000

      true ->
        case Integer.parse(duration_str) do
          {seconds, _} -> seconds
          _ -> nil
        end
    end
  rescue
    _ -> nil
  end

  defp prompt_for(field) do
    Mix.shell().prompt("#{field}: ") |> String.trim()
  end

  defp print_table([]), do: Mix.shell().info("No API keys found.")

  defp print_table(keys) do
    Mix.shell().info("API Keys")
    Mix.shell().info("========")

    Enum.each(keys, fn key ->
      Mix.shell().info("ID: #{key.id}")
      Mix.shell().info("Preview: #{key.key_preview}")
      Mix.shell().info("Scopes: #{Enum.join(key.scopes, ", ")}")
      Mix.shell().info("Tier: #{key.tier}")
      Mix.shell().info("Created: #{format_datetime(key.created_at)}")
      Mix.shell().info("Last Used: #{format_datetime(key.last_used_at)}")
      Mix.shell().info("Usage Count: #{key.usage_count}")
      if key.expires_at, do: Mix.shell().info("Expires: #{format_datetime(key.expires_at)}")
      Mix.shell().info("---")
    end)
  end

  defp print_csv(keys) do
    # CSV header
    Mix.shell().info("id,key_preview,scopes,tier,created_at,last_used_at,usage_count,expires_at")

    # CSV rows
    Enum.each(keys, fn key ->
      row =
        [
          key.id,
          key.key_preview,
          Enum.join(key.scopes, "|"),
          key.tier,
          format_datetime(key.created_at),
          format_datetime(key.last_used_at),
          key.usage_count,
          format_datetime(key.expires_at)
        ]
        |> Enum.map(&csv_escape/1)
        |> Enum.join(",")

      Mix.shell().info(row)
    end)
  end

  defp csv_escape(nil), do: ""

  defp csv_escape(value) when is_binary(value) do
    if String.contains?(value, [",", "\"", "\n"]) do
      "\"#{String.replace(value, "\"", "\"\"")}\""
    else
      value
    end
  end

  defp csv_escape(value), do: to_string(value)

  defp format_datetime(nil), do: "never"

  defp format_datetime(datetime) do
    DateTime.to_iso8601(datetime)
  end
end
