defmodule Mix.Tasks.AiDrift.Seadf.Keys.Manage do
  @shortdoc "Manage SEADF snapshot signing keys for enterprise rotation"

  @moduledoc """
  Manages SEADF Ed25519 keys for snapshot signing with enterprise rotation support.

  ## Usage

      mix ai_drift.seadf.keys.manage [command] [options]

  ## Commands

    * `generate` - Generate new key entry for keys.json
    * `status` - Update key status (active/retired/revoked)
    * `list` - List keys from registry with status
    * `fingerprint` - Show active key fingerprint

  ## Options

    * `--keys-file PATH` - Path to keys.json registry (default: .claude/quality-dna/ai_drift/keys.json)
    * `--public-key PATH` - Path to public key file for generate command
    * `--private-key PATH` - Path to private key file (derives public key if provided)
    * `--key-fingerprint HEX` - 64-char hex fingerprint for status command
    * `--status STATUS` - New status: active, retired, revoked
    * `--not-before DATE` - ISO 8601 date (YYYY-MM-DD) for key validity start
    * `--not-after DATE` - ISO 8601 date (YYYY-MM-DD) for key validity end
    * `--force` - Force operation without confirmation
    * `--verbose` - Detailed output including fingerprints

  ## Examples

      # Generate from private key (derives public key)
      mix ai_drift.seadf.keys.manage generate --private-key /path/to/private.key

      # Generate from public key file
      mix ai_drift.seadf.keys.manage generate --public-key /path/to/public.key --not-after 2027-12-31

      # Mark key as retired
      mix ai_drift.seadf.keys.manage status --key-fingerprint abc123...def --status retired

      # List all keys
      mix ai_drift.seadf.keys.manage list --verbose

      # Show active key fingerprint
      mix ai_drift.seadf.keys.manage fingerprint

  ## Key Registry Format (keys.json)

  ```json
  {
    "format_version": "1.0.0",
    "keys": [
      {
        "key_fingerprint": "64-char-hex-sha256-of-public-key",
        "public_key_b64": "base64-encoded-public-key-32-bytes",
        "status": "active",
        "created_at": "2026-02-19T12:00:00Z",
        "not_before": "2026-02-19",
        "not_after": "2027-02-19",
        "description": "Production signing key Q1 2026"
      }
    ]
  }
  ```

  ## Status Values

    * `active` - Key is valid and can be used for signing/verification
    * `retired` - Key should not be used for new signatures but verification still works
    * `revoked` - Key is compromised, verification fails with error

  ## Exit Codes

    * `0` - Success
    * `1` - Operation failed (key not found, invalid format, etc.)
    * `2` - Usage error or invalid arguments
  """

  use Mix.Task
  require Logger

  @default_keys_file ".claude/quality-dna/ai_drift/keys.json"

  @impl Mix.Task
  def run(args) do
    case parse_args(args) do
      {:ok, {command, opts}} ->
        execute_command(command, opts)

      {:error, :help} ->
        print_help()
        System.halt(0)

      {:error, reason} ->
        Mix.shell().error("Error: #{reason}")
        System.halt(2)
    end
  end

  defp parse_args([]), do: {:error, "Missing command. Use --help for usage."}
  defp parse_args(["--help"]), do: {:error, :help}
  defp parse_args(["-h"]), do: {:error, :help}

  defp parse_args([command | rest]) when command in ~w(generate status list fingerprint) do
    {parsed, remaining, invalid} =
      OptionParser.parse(rest,
        strict: [
          keys_file: :string,
          public_key: :string,
          private_key: :string,
          key_fingerprint: :string,
          status: :string,
          not_before: :string,
          not_after: :string,
          force: :boolean,
          verbose: :boolean
        ],
        aliases: [
          v: :verbose,
          f: :force
        ]
      )

    cond do
      length(invalid) > 0 ->
        {:error, "Invalid options: #{inspect(invalid)}"}

      remaining != [] ->
        {:error, "Unexpected arguments: #{inspect(remaining)}"}

      true ->
        opts = [
          keys_file: Keyword.get(parsed, :keys_file) || @default_keys_file,
          public_key: Keyword.get(parsed, :public_key),
          private_key: Keyword.get(parsed, :private_key),
          key_fingerprint: Keyword.get(parsed, :key_fingerprint),
          status: Keyword.get(parsed, :status),
          not_before: Keyword.get(parsed, :not_before),
          not_after: Keyword.get(parsed, :not_after),
          force: Keyword.get(parsed, :force, false),
          verbose: Keyword.get(parsed, :verbose, false)
        ]

        {:ok, {String.to_atom(command), opts}}
    end
  end

  defp parse_args([command | _]) do
    {:error, "Unknown command: #{command}. Valid commands: generate, status, list, fingerprint"}
  end

  defp execute_command(:generate, opts), do: generate_key_entry(opts)
  defp execute_command(:status, opts), do: update_key_status(opts)
  defp execute_command(:list, opts), do: list_keys(opts)
  defp execute_command(:fingerprint, opts), do: show_active_fingerprint(opts)

  # Generate new key entry for keys.json
  defp generate_key_entry(opts) do
    keys_file = opts[:keys_file]

    # Load or create registry
    case load_or_create_registry(keys_file) do
      {:ok, registry} ->
        case extract_public_key(opts) do
          {:ok, public_key_bytes} ->
            key_fingerprint = compute_fingerprint(public_key_bytes)
            public_key_b64 = Base.encode64(public_key_bytes)

            # Check if key already exists
            existing_key =
              Enum.find(registry["keys"], fn key ->
                key["key_fingerprint"] == key_fingerprint
              end)

            if existing_key && !opts[:force] do
              Mix.shell().error("Key already exists in registry:")
              Mix.shell().info("  Fingerprint: #{key_fingerprint}")
              Mix.shell().info("  Status: #{existing_key["status"]}")
              Mix.shell().info("Use --force to update the entry")
              System.halt(1)
            end

            # Create new key entry
            key_entry = %{
              "key_fingerprint" => key_fingerprint,
              "public_key_b64" => public_key_b64,
              "status" => "active",
              "created_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
              "not_before" => opts[:not_before],
              "not_after" => opts[:not_after],
              "description" => "Generated by Mix task on #{Date.utc_today()}"
            }

            # Add or update key in registry
            updated_keys =
              if existing_key do
                Enum.map(registry["keys"], fn key ->
                  if key["key_fingerprint"] == key_fingerprint, do: key_entry, else: key
                end)
              else
                [key_entry | registry["keys"]]
              end

            updated_registry = Map.put(registry, "keys", updated_keys)

            # Write updated registry
            case write_registry(keys_file, updated_registry) do
              :ok ->
                Mix.shell().info("✅ Key entry generated successfully")
                Mix.shell().info("   Fingerprint: #{key_fingerprint}")
                Mix.shell().info("   Key ID: ed25519:#{String.slice(key_fingerprint, 0, 12)}")
                Mix.shell().info("   Status: #{key_entry["status"]}")

                if opts[:verbose] do
                  Mix.shell().info("   Public Key (B64): #{public_key_b64}")
                end

                System.halt(0)

              {:error, reason} ->
                Mix.shell().error("Failed to write registry: #{inspect(reason)}")
                System.halt(1)
            end

          {:error, reason} ->
            Mix.shell().error("Failed to extract public key: #{reason}")
            System.halt(1)
        end

      {:error, reason} ->
        Mix.shell().error("Failed to load registry: #{inspect(reason)}")
        System.halt(1)
    end
  end

  # Update key status
  defp update_key_status(opts) do
    keys_file = opts[:keys_file]
    fingerprint = opts[:key_fingerprint]
    new_status = opts[:status]

    unless fingerprint do
      Mix.shell().error("--key-fingerprint is required for status command")
      System.halt(2)
    end

    unless new_status in ~w(active retired revoked) do
      Mix.shell().error("--status must be one of: active, retired, revoked")
      System.halt(2)
    end

    case load_registry(keys_file) do
      {:ok, registry} ->
        case Enum.find_index(registry["keys"], fn key ->
               key["key_fingerprint"] == fingerprint
             end) do
          nil ->
            Mix.shell().error("Key not found with fingerprint: #{fingerprint}")
            System.halt(1)

          index ->
            old_key = Enum.at(registry["keys"], index)

            if old_key["status"] == new_status && !opts[:force] do
              Mix.shell().info("Key already has status: #{new_status}")
              System.halt(0)
            end

            updated_key = Map.put(old_key, "status", new_status)
            updated_keys = List.replace_at(registry["keys"], index, updated_key)
            updated_registry = Map.put(registry, "keys", updated_keys)

            case write_registry(keys_file, updated_registry) do
              :ok ->
                Mix.shell().info("✅ Key status updated successfully")
                Mix.shell().info("   Fingerprint: #{fingerprint}")
                Mix.shell().info("   Old Status: #{old_key["status"]}")
                Mix.shell().info("   New Status: #{new_status}")
                System.halt(0)

              {:error, reason} ->
                Mix.shell().error("Failed to write registry: #{inspect(reason)}")
                System.halt(1)
            end
        end

      {:error, reason} ->
        Mix.shell().error("Failed to load registry: #{inspect(reason)}")
        System.halt(1)
    end
  end

  # List keys from registry
  defp list_keys(opts) do
    keys_file = opts[:keys_file]

    case load_registry(keys_file) do
      {:ok, registry} ->
        keys = registry["keys"]

        if keys == [] do
          Mix.shell().info("No keys found in registry: #{keys_file}")
        else
          Mix.shell().info("📋 SEADF Key Registry (#{length(keys)} keys)")
          Mix.shell().info("   Registry: #{keys_file}")
          Mix.shell().info("   Format Version: #{registry["format_version"]}")
          Mix.shell().info("")

          Enum.with_index(keys, 1)
          |> Enum.each(fn {key, index} ->
            status_icon =
              case key["status"] do
                "active" -> "✅"
                "retired" -> "📅"
                "revoked" -> "❌"
                _ -> "❓"
              end

            Mix.shell().info("#{index}. #{status_icon} #{key["status"] |> String.upcase()}")
            Mix.shell().info("   Key ID: ed25519:#{String.slice(key["key_fingerprint"], 0, 12)}")

            if opts[:verbose] do
              Mix.shell().info("   Fingerprint: #{key["key_fingerprint"]}")
            end

            Mix.shell().info("   Created: #{key["created_at"]}")

            if key["not_before"] do
              Mix.shell().info("   Valid From: #{key["not_before"]}")
            end

            if key["not_after"] do
              Mix.shell().info("   Valid Until: #{key["not_after"]}")
            end

            if key["description"] do
              Mix.shell().info("   Description: #{key["description"]}")
            end

            Mix.shell().info("")
          end)
        end

        System.halt(0)

      {:error, :enoent} ->
        Mix.shell().info("No registry found at: #{keys_file}")
        Mix.shell().info("Use 'generate' command to create the first key entry")
        System.halt(0)

      {:error, reason} ->
        Mix.shell().error("Failed to load registry: #{inspect(reason)}")
        System.halt(1)
    end
  end

  # Show active key fingerprint
  defp show_active_fingerprint(opts) do
    keys_file = opts[:keys_file]

    case load_registry(keys_file) do
      {:ok, registry} ->
        active_keys =
          Enum.filter(registry["keys"], fn key ->
            key["status"] == "active"
          end)

        case active_keys do
          [] ->
            Mix.shell().error("No active keys found in registry")
            System.halt(1)

          [key] ->
            Mix.shell().info("🔑 Active Key Fingerprint")
            Mix.shell().info("   #{key["key_fingerprint"]}")
            Mix.shell().info("   Key ID: ed25519:#{String.slice(key["key_fingerprint"], 0, 12)}")
            System.halt(0)

          keys ->
            Mix.shell().info("⚠️  Multiple active keys found (#{length(keys)}):")

            Enum.each(keys, fn key ->
              Mix.shell().info("   #{key["key_fingerprint"]}")
            end)

            Mix.shell().info("Consider retiring older keys for security")
            System.halt(0)
        end

      {:error, :enoent} ->
        Mix.shell().error("No registry found at: #{keys_file}")
        System.halt(1)

      {:error, reason} ->
        Mix.shell().error("Failed to load registry: #{inspect(reason)}")
        System.halt(1)
    end
  end

  # Helper functions
  defp extract_public_key(opts) do
    cond do
      private_key_path = opts[:private_key] ->
        # Read private key and derive public key
        case File.read(private_key_path) do
          {:ok, content} ->
            # Assume raw 32-byte private key or base64-encoded
            private_key_bytes =
              case Base.decode64(String.trim(content)) do
                {:ok, bytes} when byte_size(bytes) == 32 ->
                  bytes

                _ ->
                  trimmed = String.trim(content)
                  if byte_size(trimmed) == 32, do: trimmed, else: nil
              end

            if private_key_bytes do
              # Derive public key using :crypto.generate_key/2
              case :crypto.generate_key(:eddsa, :ed25519, private_key_bytes) do
                {public_key, _private_key} -> {:ok, public_key}
                error -> {:error, "Failed to derive public key: #{inspect(error)}"}
              end
            else
              {:error, "Invalid private key format (expected 32 bytes raw or base64)"}
            end

          {:error, reason} ->
            {:error, "Cannot read private key file: #{inspect(reason)}"}
        end

      public_key_path = opts[:public_key] ->
        # Read public key directly
        case File.read(public_key_path) do
          {:ok, content} ->
            # Assume raw 32-byte public key or base64-encoded
            public_key_bytes =
              case Base.decode64(String.trim(content)) do
                {:ok, bytes} when byte_size(bytes) == 32 ->
                  bytes

                _ ->
                  trimmed = String.trim(content)
                  if byte_size(trimmed) == 32, do: trimmed, else: nil
              end

            if public_key_bytes do
              {:ok, public_key_bytes}
            else
              {:error, "Invalid public key format (expected 32 bytes raw or base64)"}
            end

          {:error, reason} ->
            {:error, "Cannot read public key file: #{inspect(reason)}"}
        end

      true ->
        {:error, "Either --private-key or --public-key is required for generate command"}
    end
  end

  defp compute_fingerprint(public_key_bytes) do
    public_key_bytes
    |> :crypto.hash(:sha256)
    |> Base.encode16(case: :lower)
  end

  defp load_or_create_registry(keys_file) do
    case load_registry(keys_file) do
      {:ok, registry} ->
        {:ok, registry}

      {:error, :enoent} ->
        # Create new registry
        registry = %{
          "format_version" => "1.0.0",
          "keys" => []
        }

        {:ok, registry}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp load_registry(keys_file) do
    case File.read(keys_file) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, registry} -> {:ok, registry}
          {:error, reason} -> {:error, {:json_decode, reason}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp write_registry(keys_file, registry) do
    File.mkdir_p!(Path.dirname(keys_file))

    json_content = Jason.encode!(registry, pretty: true)

    case File.write(keys_file, json_content) do
      :ok -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp print_help do
    Mix.shell().info(@moduledoc)
  end
end
