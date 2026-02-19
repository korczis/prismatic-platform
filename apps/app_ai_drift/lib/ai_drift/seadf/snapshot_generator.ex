defmodule AppAiDrift.SEADF.SnapshotGenerator do
  @moduledoc """
  S9: Weekly Snapshot Generation with Cryptographic Signatures.

  Generates tamper-evident weekly snapshot bundles of governance memory:
  - snapshot.json: Aggregated governance state summary
  - snapshot.sig: Ed25519 signature of canonical snapshot data

  ## Snapshot Format

  ```json
  {
    "snapshot_version": "1.0.0",
    "week_start": "2026-02-17",
    "week_end": "2026-02-23",
    "total_entries": 42,
    "final_chain_hash": "sha256:...",
    "store_hashes": {
      "runs_hash": "sha256:...",
      "verdicts_hash": "sha256:...",
      "fitness_hash": "sha256:...",
      "chain_hash": "sha256:..."
    },
    "signature": {
      "alg": "Ed25519",
      "key_fingerprint": "***REMOVED***",
      "key_id": "ed25519:a1b2c3d4e5f6"
    },
    "timestamp": "2026-02-19T12:00:00.000000Z"
  }
  ```

  ## Signature

  - Ed25519 signature of SHA256(canonical_json(snapshot))
  - Local keypair generation for dev mode
  - Base64-encoded signature in snapshot.sig

  ## P0 Constraints

  - No network calls
  - Deterministic canonical JSON
  - Local-only cryptographic keys
  - Week boundaries: Monday-Sunday
  - Atomic file operations
  """

  alias AppAiDrift.Evidence.CanonicalJson
  alias AppAiDrift.SEADF.{KnowledgeStore, HashChain}
  require Logger

  @type snapshot :: %{
          snapshot_version: String.t(),
          week_start: String.t(),
          week_end: String.t(),
          total_entries: integer(),
          final_chain_hash: String.t(),
          store_hashes: %{
            runs_hash: String.t(),
            verdicts_hash: String.t(),
            fitness_hash: String.t(),
            chain_hash: String.t()
          },
          signature: %{
            String.t() => String.t() | nil
          },
          timestamp: String.t()
        }

  @snapshot_version "1.0.0"
  @default_history_root ".claude/quality-dna/ai_drift"

  @doc """
  Generates a weekly snapshot bundle for the given week.

  Week boundaries are Monday (start) to Sunday (end).
  Returns {:ok, snapshot_path, signature_path} or {:error, reason}.

  Options:
  - `:timestamp` - deterministic timestamp (ISO8601 string), defaults to week_end at T00:00:00.000000Z
  - `:key_source` - key management: `:env` | `:dev_key` | {:file, path} | `:unsigned`
  - `:key_path` - custom path for keypair file (when key_source is {:file, path})
  """
  @spec generate_weekly_snapshot(Date.t(), Date.t(), String.t(), keyword()) ::
          {:ok, String.t(), String.t()} | {:ok, String.t()} | {:error, term()}
  def generate_weekly_snapshot(
        week_start,
        week_end,
        history_root \\ @default_history_root,
        opts \\ []
      ) do
    # Validate week boundaries (Monday to Sunday)
    if Date.day_of_week(week_start) != 1 do
      {:error, {:invalid_week_start, "Week must start on Monday"}}
    else
      if Date.day_of_week(week_end) != 7 do
        {:error, {:invalid_week_end, "Week must end on Sunday"}}
      else
        generate_snapshot_files(week_start, week_end, history_root, opts)
      end
    end
  end

  @doc """
  Generates a snapshot for the current governance state.

  Uses current date to determine week boundaries.
  Returns {:ok, snapshot_path, signature_path} or {:error, reason}.
  """
  @spec generate_current_snapshot(String.t(), keyword()) ::
          {:ok, String.t(), String.t()} | {:error, term()}
  def generate_current_snapshot(history_root \\ @default_history_root, opts \\ []) do
    today = Date.utc_today()
    {week_start, week_end} = calculate_week_boundaries(today)
    generate_weekly_snapshot(week_start, week_end, history_root, opts)
  end

  @doc """
  Verifies a snapshot signature.

  Returns :ok if signature is valid, {:error, reason} otherwise.

  S12: Supports key allowlist verification via opts[:keys] (path to keys.json).
  If keys.json provided, uses snapshot signature metadata to locate matching key.
  If keys.json not provided, falls back to existing behavior (opts[:key_path], env, dev key).
  """
  @spec verify_snapshot_signature(String.t(), String.t(), keyword()) :: :ok | {:error, term()}
  def verify_snapshot_signature(snapshot_path, signature_path, opts \\ []) do
    with {:ok, snapshot_content} <- File.read(snapshot_path),
         {:ok, signature_content} <- File.read(signature_path),
         {:ok, snapshot_data} <- Jason.decode(snapshot_content) do
      # Check if this is an unsigned signature file
      signature_content_trimmed = String.trim(signature_content)

      if String.starts_with?(signature_content_trimmed, "# UNSIGNED MODE") do
        {:error, :unsigned_snapshot}
      else
        with {:ok, signature} <- Base.decode64(signature_content_trimmed),
             {:ok, public_key} <- resolve_verification_key(snapshot_data, opts) do
          canonical_snapshot = CanonicalJson.canonical_json(snapshot_data)
          snapshot_hash = :crypto.hash(:sha256, canonical_snapshot)

          case :crypto.verify(:eddsa, :none, snapshot_hash, signature, [public_key, :ed25519]) do
            true -> :ok
            false -> {:error, :invalid_signature}
          end
        else
          {:error, reason} -> {:error, reason}
        end
      end
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Computes store hashes for all governance files.

  Returns map with hashes for runs.json, verdicts.json, fitness.json, chain.json.
  """
  @spec compute_store_hashes(String.t()) :: {:ok, map()} | {:error, term()}
  def compute_store_hashes(history_root \\ @default_history_root) do
    files = [
      {"runs_hash", "runs.json"},
      {"verdicts_hash", "verdicts.json"},
      {"fitness_hash", "fitness.json"},
      {"chain_hash", "chain.json"}
    ]

    results =
      Enum.map(files, fn {key, filename} ->
        file_path = Path.join(history_root, filename)
        hash = compute_file_hash(file_path)
        {String.to_atom(key), hash}
      end)

    {:ok, Map.new(results)}
  end

  # ---------------------------------------------------------------------------
  # Private Functions
  # ---------------------------------------------------------------------------

  defp generate_snapshot_files(week_start, week_end, history_root, opts) do
    try do
      # Create snapshots directory
      snapshots_dir = Path.join(history_root, "snapshots")
      File.mkdir_p!(snapshots_dir)

      # Generate snapshot data
      {:ok, snapshot} = build_snapshot(week_start, week_end, history_root, opts)

      # Create snapshot filename
      week_start_str = Date.to_iso8601(week_start)
      snapshot_filename = "snapshot_#{week_start_str}.json"
      signature_filename = "snapshot_#{week_start_str}.sig"

      snapshot_path = Path.join(snapshots_dir, snapshot_filename)
      signature_path = Path.join(snapshots_dir, signature_filename)

      # Write snapshot file
      canonical_json = CanonicalJson.canonical_json(snapshot)
      pretty_json = Jason.encode!(snapshot, pretty: true)

      case File.write(snapshot_path, pretty_json) do
        :ok ->
          # Generate signature
          case generate_signature(canonical_json, signature_path, opts) do
            :ok -> {:ok, snapshot_path, signature_path}
            {:error, reason} -> {:error, reason}
          end

        {:error, reason} ->
          {:error, {:write_snapshot_failed, reason}}
      end
    catch
      error -> {:error, {:snapshot_generation_failed, error}}
    end
  end

  defp build_snapshot(week_start, week_end, history_root, opts) do
    # Load governance data
    {:ok, runs} = KnowledgeStore.load_runs(history_root)

    {:ok, chain} =
      case HashChain.load_chain(history_root) do
        {:ok, c} -> {:ok, c}
        {:error, :enoent} -> {:ok, []}
        {:error, reason} -> throw({:chain_load_error, reason})
      end

    # Compute store hashes
    {:ok, store_hashes} = compute_store_hashes(history_root)

    # Get final chain hash
    final_chain_hash =
      case List.last(chain) do
        nil -> HashChain.genesis_hash()
        entry -> Map.get(entry, :chain_hash, HashChain.genesis_hash())
      end

    # Deterministic timestamp: use injected timestamp OR derive from week_end
    timestamp =
      case opts[:timestamp] do
        nil ->
          # Derive from week_end at T00:00:00.000000Z
          "#{Date.to_iso8601(week_end)}T00:00:00.000000Z"

        injected ->
          injected
      end

    # S12: Compute signature metadata (key identity)
    signature_metadata = compute_signature_metadata(opts)

    snapshot = %{
      snapshot_version: @snapshot_version,
      week_start: Date.to_iso8601(week_start),
      week_end: Date.to_iso8601(week_end),
      total_entries: length(runs),
      final_chain_hash: final_chain_hash,
      store_hashes: store_hashes,
      signature: signature_metadata,
      timestamp: timestamp
    }

    {:ok, snapshot}
  end

  defp generate_signature(canonical_data, signature_path, opts) do
    case resolve_key_source(opts) do
      {:ok, {_public_key, private_key}} ->
        data_hash = :crypto.hash(:sha256, canonical_data)
        signature = :crypto.sign(:eddsa, :none, data_hash, [private_key, :ed25519])
        signature_b64 = Base.encode64(signature)

        case File.write(signature_path, signature_b64) do
          :ok ->
            Logger.info("Generated signature for snapshot: #{signature_path}")
            :ok

          {:error, reason} ->
            {:error, {:write_signature_failed, reason}}
        end

      {:ok, :unsigned} ->
        # Unsigned mode: create empty signature file
        case File.write(signature_path, "# UNSIGNED MODE - NO SIGNATURE\n") do
          :ok ->
            Logger.info("Created unsigned snapshot marker: #{signature_path}")
            {:ok, signature_path}

          {:error, reason} ->
            {:error, {:write_signature_failed, reason}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp resolve_key_source(opts) do
    # Enterprise key resolution order:
    # 1. ENV SEADF_ED25519_PRIVATE_KEY_B64
    # 2. opts[:key_path] file
    # 3. opts[:dev_key] flag (auto-generate)
    # 4. opts[:unsigned] flag (unsigned mode)
    # 5. refuse (exit with error)

    cond do
      env_key_b64 = System.get_env("SEADF_ED25519_PRIVATE_KEY_B64") ->
        case Base.decode64(env_key_b64) do
          {:ok, private_key} when byte_size(private_key) == 32 ->
            {public_key, _} = :crypto.generate_key(:eddsa, :ed25519, private_key)
            {:ok, {public_key, private_key}}

          {:ok, _} ->
            {:error, {:invalid_env_key, "Private key must be 32 bytes"}}

          :error ->
            {:error, {:invalid_env_key, "Invalid Base64 encoding"}}
        end

      key_path = opts[:key_path] ->
        load_keypair_from_file(key_path)

      opts[:dev_key] ->
        load_or_generate_keypair()

      opts[:unsigned] ->
        {:ok, :unsigned}

      true ->
        {:error,
         {:key_source_required, "Must provide ENV key, --key-path, --dev-key, or --unsigned"}}
    end
  end

  defp load_or_generate_keypair() do
    keypair_path = Path.join([System.user_home(), ".seadf", "ed25519_keypair.json"])

    case File.read(keypair_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, %{"public_key" => pub_b64, "private_key" => priv_b64}} ->
            with {:ok, public_key} <- Base.decode64(pub_b64),
                 {:ok, private_key} <- Base.decode64(priv_b64) do
              {:ok, {public_key, private_key}}
            else
              _ -> {:error, :invalid_keypair_format}
            end

          _ ->
            {:error, :invalid_keypair_json}
        end

      {:error, :enoent} ->
        generate_and_save_keypair(keypair_path)

      {:error, reason} ->
        {:error, {:keypair_read_failed, reason}}
    end
  end

  defp load_keypair_from_file(key_path) do
    case File.read(key_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, %{"public_key" => pub_b64, "private_key" => priv_b64}} ->
            with {:ok, public_key} <- Base.decode64(pub_b64),
                 {:ok, private_key} <- Base.decode64(priv_b64) do
              {:ok, {public_key, private_key}}
            else
              _ -> {:error, {:invalid_keypair_format, key_path}}
            end

          _ ->
            {:error, {:invalid_keypair_json, key_path}}
        end

      {:error, :enoent} ->
        {:error, {:keypair_not_found, key_path}}

      {:error, reason} ->
        {:error, {:keypair_read_failed, reason}}
    end
  end

  defp generate_and_save_keypair(keypair_path) do
    # Generate Ed25519 keypair
    {public_key, private_key} = :crypto.generate_key(:eddsa, :ed25519)

    keypair_data = %{
      "algorithm" => "Ed25519",
      "created_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
      "public_key" => Base.encode64(public_key),
      "private_key" => Base.encode64(private_key),
      "comment" => "SEADF snapshot signing key - DO NOT SHARE PRIVATE KEY"
    }

    # Ensure directory exists
    File.mkdir_p!(Path.dirname(keypair_path))

    case File.write(keypair_path, Jason.encode!(keypair_data, pretty: true)) do
      :ok ->
        # Set restrictive permissions on keypair file
        File.chmod!(keypair_path, 0o600)
        Logger.info("Generated new Ed25519 keypair: #{keypair_path}")
        {:ok, {public_key, private_key}}

      {:error, reason} ->
        {:error, {:keypair_save_failed, reason}}
    end
  end

  defp compute_file_hash(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        CanonicalJson.sha256_hex(content)

      {:error, :enoent} ->
        # File doesn't exist, use empty content hash
        CanonicalJson.sha256_hex("")

      {:error, _reason} ->
        # Error reading file, use error sentinel
        "sha256:error"
    end
  end

  defp calculate_week_boundaries(date) do
    # Find Monday of current week
    days_from_monday = Date.day_of_week(date) - 1
    week_start = Date.add(date, -days_from_monday)
    # Find Sunday of current week
    week_end = Date.add(week_start, 6)
    {week_start, week_end}
  end

  # S12: Compute signature metadata (key fingerprint + key_id)
  defp compute_signature_metadata(opts) do
    case resolve_key_source(opts) do
      {:ok, {public_key, _private_key}} ->
        # Compute key fingerprint: SHA256(public_key) as lowercase hex
        key_fingerprint =
          public_key
          |> :crypto.hash(:sha256)
          |> Base.encode16(case: :lower)

        # Key ID: ed25519:<first_12_chars_of_fingerprint>
        key_id = "ed25519:" <> String.slice(key_fingerprint, 0, 12)

        %{
          "alg" => "Ed25519",
          "key_fingerprint" => key_fingerprint,
          "key_id" => key_id
        }

      {:ok, :unsigned} ->
        %{
          "alg" => "none",
          "key_fingerprint" => nil,
          "key_id" => nil
        }

      {:error, _reason} ->
        # Fallback for unresolved keys - this shouldn't happen in normal operation
        %{
          "alg" => "unknown",
          "key_fingerprint" => nil,
          "key_id" => nil
        }
    end
  end

  # S12: Resolve verification key from snapshot metadata or fallback sources
  defp resolve_verification_key(snapshot_data, opts) do
    cond do
      # S12: Use key allowlist if provided
      keys_file = opts[:keys] ->
        resolve_key_from_allowlist(snapshot_data, keys_file, opts)

      # Backward compatibility: Use traditional key resolution
      true ->
        case resolve_key_source(opts) do
          {:ok, {public_key, _private_key}} -> {:ok, public_key}
          {:error, reason} -> {:error, reason}
        end
    end
  end

  # S12: Load key from allowlist using snapshot signature metadata
  defp resolve_key_from_allowlist(snapshot_data, keys_file, opts) do
    with {:ok, keys_content} <- File.read(keys_file),
         {:ok, keys_registry} <- Jason.decode(keys_content),
         {:ok, signature_metadata} <- extract_signature_metadata(snapshot_data),
         {:ok, key_fingerprint} <- get_key_fingerprint(signature_metadata),
         {:ok, key_entry} <- find_key_in_registry(keys_registry, key_fingerprint),
         {:ok, public_key} <- decode_public_key(key_entry),
         :ok <- validate_key_status(key_entry, snapshot_data, opts) do
      {:ok, public_key}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  defp extract_signature_metadata(snapshot_data) do
    case Map.get(snapshot_data, "signature") do
      nil ->
        # Backward compatibility: older snapshots without signature metadata
        {:error, :no_signature_metadata}

      signature_metadata when is_map(signature_metadata) ->
        {:ok, signature_metadata}

      _ ->
        {:error, :invalid_signature_metadata}
    end
  end

  defp get_key_fingerprint(signature_metadata) do
    case Map.get(signature_metadata, "key_fingerprint") do
      nil -> {:error, :no_key_fingerprint}
      fingerprint when is_binary(fingerprint) -> {:ok, fingerprint}
      _ -> {:error, :invalid_key_fingerprint}
    end
  end

  defp find_key_in_registry(keys_registry, key_fingerprint) do
    keys = Map.get(keys_registry, "keys", [])

    case Enum.find(keys, fn key -> Map.get(key, "key_fingerprint") == key_fingerprint end) do
      nil -> {:error, {:key_not_found, key_fingerprint}}
      key_entry -> {:ok, key_entry}
    end
  end

  defp decode_public_key(key_entry) do
    case Map.get(key_entry, "public_key_b64") do
      nil ->
        {:error, :missing_public_key}

      public_key_b64 when is_binary(public_key_b64) ->
        case Base.decode64(public_key_b64) do
          {:ok, public_key} -> {:ok, public_key}
          :error -> {:error, :invalid_public_key_encoding}
        end

      _ ->
        {:error, :invalid_public_key_format}
    end
  end

  defp validate_key_status(key_entry, snapshot_data, _opts) do
    status = Map.get(key_entry, "status", "active")
    timestamp = Map.get(snapshot_data, "timestamp")

    case status do
      "revoked" ->
        {:error, {:key_revoked, Map.get(key_entry, "key_fingerprint")}}

      status when status in ["active", "retired"] ->
        # Check not_before and not_after if present
        validate_key_time_bounds(key_entry, timestamp)

      _ ->
        {:error, {:invalid_key_status, status}}
    end
  end

  defp validate_key_time_bounds(key_entry, timestamp) do
    # S12: Validate not_before and not_after bounds using snapshot timestamp
    with :ok <- check_not_before(key_entry, timestamp),
         :ok <- check_not_after(key_entry, timestamp) do
      :ok
    else
      {:error, reason} -> {:error, reason}
    end
  end

  defp check_not_before(key_entry, timestamp) do
    case Map.get(key_entry, "not_before") do
      nil ->
        :ok

      not_before when is_binary(not_before) and is_binary(timestamp) ->
        if timestamp >= not_before do
          :ok
        else
          {:error, {:key_not_yet_valid, not_before}}
        end

      _ ->
        {:error, :invalid_not_before_format}
    end
  end

  defp check_not_after(key_entry, timestamp) do
    case Map.get(key_entry, "not_after") do
      nil ->
        :ok

      not_after when is_binary(not_after) and is_binary(timestamp) ->
        if timestamp <= not_after do
          :ok
        else
          {:error, {:key_expired, not_after}}
        end

      _ ->
        {:error, :invalid_not_after_format}
    end
  end
end
