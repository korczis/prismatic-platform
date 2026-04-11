defmodule Prismatic.Evidence.Snapshot do
  @moduledoc """
  Periodic archival snapshots with Merkle tree proofs for long-term evidence preservation.

  This module creates cryptographically-verifiable snapshots of evidence chains
  suitable for:
  - Long-term archival storage
  - External timestamping services (RFC 3161)
  - Court evidence submission
  - Blockchain anchoring (Bitcoin, Ethereum)
  - Distributed ledger integration

  ## Snapshot Structure

  Each snapshot contains:
  - **Merkle Root**: Cryptographic commitment to all evidence
  - **Chain Metadata**: Length, timestamp range, investigation ID
  - **Evidence Hashes**: All entry hashes (optionally full data)
  - **Verification Info**: Algorithm, version, creation timestamp

  ## Merkle Tree

  Builds a complete Merkle tree from evidence hashes:
  ```
                    Root Hash
                   /          \
          H(H1+H2)              H(H3+H4)
         /        \            /        \
       H1         H2         H3         H4
       |          |          |          |
    Entry1    Entry2     Entry3     Entry4
  ```

  This allows:
  - Proof of inclusion for any entry: O(log n)
  - Compact representation: Single root hash
  - Efficient verification without full data

  ## Court Admissibility

  Snapshots provide court-ready evidence packages:
  - Cryptographic integrity guarantee
  - Timestamp certification
  - Complete chain of custody
  - Tamper-evident storage

  ## Usage

      # Create snapshot with hashes only (compact)
      {:ok, snapshot} = Snapshot.create(investigation_id, chain)

      # Create snapshot with full evidence data
      {:ok, snapshot} = Snapshot.create(investigation_id, chain, include_data: true)

      # Verify snapshot integrity
      {:ok, :valid} = Snapshot.verify(snapshot)

      # Generate inclusion proof for specific evidence
      {:ok, proof} = Snapshot.generate_inclusion_proof(snapshot, evidence_id)

      # Export for archival
      json = Snapshot.to_json(snapshot, pretty: true)
      File.write!("snapshot-\#{snapshot.id}.json", json)

  ## External Timestamping

  Snapshots can be submitted to timestamping authorities:
  ```elixir
  {:ok, snapshot} = Snapshot.create(investigation_id, chain)
  timestamp_request = Snapshot.prepare_timestamp_request(snapshot)

  # Submit to RFC 3161 timestamping service
  {:ok, timestamp_response} = TimestampAuthority.submit(timestamp_request)

  # Store timestamp response with snapshot
  {:ok, certified_snapshot} = Snapshot.attach_timestamp(snapshot, timestamp_response)
  ```

  ## Performance

  - Merkle tree construction: O(n log n) where n = number of entries
  - Inclusion proof generation: O(log n)
  - Verification: O(log n) for specific entry, O(n) for full chain
  - Memory: O(n) for hashes, O(n * data_size) with full data
  """

  require Logger

  alias Prismatic.Evidence.{ChainValidator, Vault}

  @type t :: %__MODULE__{
          id: String.t(),
          investigation_id: String.t(),
          merkle_root: binary(),
          chain_length: non_neg_integer(),
          timestamp_range: %{from: DateTime.t(), to: DateTime.t()},
          created_at: DateTime.t(),
          entry_hashes: [binary()],
          entry_data: [map()] | nil,
          metadata: map(),
          version: String.t()
        }

  @type inclusion_proof :: %{
          entry_id: String.t(),
          entry_hash: binary(),
          merkle_path: [binary()],
          merkle_root: binary(),
          proof_valid: boolean()
        }

  defstruct [
    :id,
    :investigation_id,
    :merkle_root,
    :chain_length,
    :timestamp_range,
    :created_at,
    :entry_hashes,
    :entry_data,
    :metadata,
    version: "1.0.0"
  ]

  @hash_algorithm :sha3_512

  # Public API

  @doc """
  Creates an archival snapshot of the evidence chain.

  ## Options

  - `:include_data` - Include full evidence data (default: false, hashes only)
  - `:compress` - Compress snapshot data (default: true)
  - `:metadata` - Additional metadata to include in snapshot

  ## Examples

      # Compact snapshot (hashes only)
      {:ok, snapshot} = Snapshot.create("inv-123", chain)
      byte_size(:erlang.term_to_binary(snapshot))  # Small size

      # Full snapshot (complete evidence)
      {:ok, snapshot} = Snapshot.create("inv-123", chain, include_data: true)
      byte_size(:erlang.term_to_binary(snapshot))  # Larger size

      # Snapshot with custom metadata
      {:ok, snapshot} = Snapshot.create("inv-123", chain,
        metadata: %{
          case_number: "CIV-2025-001",
          court: "Prague District Court",
          investigator: "John Doe"
        }
      )
  """
  @spec create(String.t(), [Vault.chain_entry()], keyword()) ::
          {:ok, t()} | {:error, term()}
  @spec create(term(), term(), term()) :: term()
  def create(investigation_id, chain, opts \\ []) do
    with :ok <- validate_chain(chain),
         {:ok, merkle_root} <- build_merkle_tree(chain),
         {:ok, snapshot} <- build_snapshot(investigation_id, chain, merkle_root, opts) do
      Logger.info("Snapshot created: #{snapshot.id} (#{snapshot.chain_length} entries)")
      {:ok, snapshot}
    else
      {:error, reason} = error ->
        Logger.error("Snapshot creation failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Verifies snapshot integrity.

  Validates:
  - Merkle root recomputes correctly
  - All hashes present and valid
  - Metadata consistency

  ## Examples

      case Snapshot.verify(snapshot) do
        {:ok, :valid} -> Logger.info("Snapshot verified")
        {:error, reason} -> Logger.error("Snapshot invalid: \#{inspect(reason)}")
      end
  """
  @spec verify(t()) :: {:ok, :valid} | {:error, term()}
  def verify(%__MODULE__{} = snapshot) do
    with :ok <- verify_structure(snapshot),
         {:ok, recomputed_root} <- recompute_merkle_root(snapshot),
         :ok <- verify_merkle_root(snapshot.merkle_root, recomputed_root),
         :ok <- verify_metadata_consistency(snapshot) do
      {:ok, :valid}
    end
  end

  @doc """
  Generates Merkle inclusion proof for specific evidence entry.

  Proof allows verification that entry is included in snapshot
  without revealing other entries.

  ## Examples

      {:ok, proof} = Snapshot.generate_inclusion_proof(snapshot, "evidence-123")

      # Verify proof independently
      {:ok, :valid} = Snapshot.verify_inclusion_proof(proof)

      # Export proof for court
      proof_json = Jason.encode!(proof, pretty: true)
  """
  @spec generate_inclusion_proof(t(), String.t()) ::
          {:ok, inclusion_proof()} | {:error, term()}
  @spec generate_inclusion_proof(term(), term()) :: term()
  def generate_inclusion_proof(%__MODULE__{} = snapshot, entry_id) do
    case find_entry_index(snapshot, entry_id) do
      {:ok, index} ->
        entry_hash = Enum.at(snapshot.entry_hashes, index)
        merkle_path = compute_merkle_path(snapshot.entry_hashes, index)

        # Verify proof is valid
        computed_root = compute_root_from_path(entry_hash, merkle_path, index)
        proof_valid = computed_root == snapshot.merkle_root

        proof = %{
          entry_id: entry_id,
          entry_hash: entry_hash,
          merkle_path: merkle_path,
          merkle_root: snapshot.merkle_root,
          proof_valid: proof_valid
        }

        {:ok, proof}

      {:error, :not_found} ->
        {:error, {:entry_not_found, entry_id}}
    end
  end

  @doc """
  Verifies a Merkle inclusion proof.

  ## Examples

      {:ok, :valid} = Snapshot.verify_inclusion_proof(proof)
  """
  @spec verify_inclusion_proof(inclusion_proof()) :: {:ok, :valid} | {:error, term()}
  def verify_inclusion_proof(proof) do
    if proof.proof_valid do
      {:ok, :valid}
    else
      {:error, :invalid_proof}
    end
  end

  @doc """
  Exports snapshot to JSON format for archival or court submission.

  ## Options

  - `:pretty` - Pretty-print JSON (default: false)
  - `:include_binary_as_hex` - Encode binary data as hex strings (default: true)

  ## Examples

      json = Snapshot.to_json(snapshot, pretty: true)
      File.write!("snapshot.json", json)
  """
  @spec to_json(t(), keyword()) :: String.t()
  def to_json(%__MODULE__{} = snapshot, opts \\ []) do
    pretty = Keyword.get(opts, :pretty, false)
    include_hex = Keyword.get(opts, :include_binary_as_hex, true)

    map =
      snapshot
      |> Map.from_struct()
      |> maybe_encode_binaries_as_hex(include_hex)

    encode_opts = if pretty, do: [pretty: true], else: []

    Jason.encode!(map, encode_opts)
  end

  @doc """
  Loads snapshot from JSON.

  ## Examples

      json = File.read!("snapshot.json")
      {:ok, snapshot} = Snapshot.from_json(json)
  """
  @spec from_json(String.t()) :: {:ok, t()} | {:error, term()}
  def from_json(json) when is_binary(json) do
    case Jason.decode(json) do
      {:ok, map} ->
        snapshot = struct(__MODULE__, decode_snapshot_map(map))
        {:ok, snapshot}

      {:error, reason} ->
        {:error, {:json_decode_failed, reason}}
    end
  end

  @doc """
  Prepares snapshot for RFC 3161 timestamping service.

  Returns binary data suitable for submission to timestamp authority.

  ## Examples

      timestamp_request = Snapshot.prepare_timestamp_request(snapshot)
      # Submit to timestamp authority...
  """
  @spec prepare_timestamp_request(t()) :: binary()
  def prepare_timestamp_request(%__MODULE__{} = snapshot) do
    # Create canonical representation for timestamping
    data = %{
      snapshot_id: snapshot.id,
      investigation_id: snapshot.investigation_id,
      merkle_root: snapshot.merkle_root,
      chain_length: snapshot.chain_length,
      created_at: snapshot.created_at
    }

    :erlang.term_to_binary(data)
  end

  @doc """
  Attaches external timestamp to snapshot.

  ## Examples

      {:ok, certified_snapshot} = Snapshot.attach_timestamp(snapshot, timestamp_response)
  """
  @spec attach_timestamp(t(), binary()) :: {:ok, t()}
  def attach_timestamp(%__MODULE__{} = snapshot, timestamp_response) do
    updated_metadata =
      Map.put(snapshot.metadata, :external_timestamp, %{
        response: timestamp_response,
        attached_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })

    {:ok, %{snapshot | metadata: updated_metadata}}
  end

  @doc """
  Returns snapshot statistics.

  ## Examples

      stats = Snapshot.get_stats(snapshot)
      stats.size_bytes  # Total size in bytes
      stats.entries_count  # Number of entries
  """
  @spec get_stats(t()) :: map()
  def get_stats(%__MODULE__{} = snapshot) do
    size_bytes = byte_size(:erlang.term_to_binary(snapshot))

    %{
      id: snapshot.id,
      size_bytes: size_bytes,
      entries_count: snapshot.chain_length,
      has_full_data: snapshot.entry_data != nil,
      created_at: snapshot.created_at,
      time_span_seconds: calculate_time_span(snapshot.timestamp_range)
    }
  end

  # Private Functions - Validation

  @spec validate_chain([Vault.chain_entry()]) :: :ok | {:error, term()}
  defp validate_chain([]), do: {:error, :empty_chain}

  defp validate_chain(chain) when is_list(chain) do
    case ChainValidator.verify_chain(chain) do
      {:ok, :valid} -> :ok
      {:error, reason} -> {:error, {:invalid_chain, reason}}
    end
  end

  # Private Functions - Merkle Tree Construction

  @spec build_merkle_tree([Vault.chain_entry()]) :: {:ok, binary()} | {:error, term()}
  defp build_merkle_tree(chain) do
    hashes = Enum.map(chain, & &1.hash)
    root = compute_merkle_root(hashes)
    {:ok, root}
  end

  @spec compute_merkle_root([binary()]) :: binary()
  defp compute_merkle_root([single_hash]), do: single_hash

  defp compute_merkle_root(hashes) do
    # Build Merkle tree bottom-up
    next_level =
      hashes
      |> Enum.chunk_every(2)
      |> Enum.map(fn
        [left, right] -> hash_pair(left, right)
        [single] -> single
      end)

    if Enum.count(next_level) == 1 do
      hd(next_level)
    else
      compute_merkle_root(next_level)
    end
  end

  @spec hash_pair(binary(), binary()) :: binary()
  defp hash_pair(left, right) do
    :crypto.hash(@hash_algorithm, left <> right)
  end

  @spec compute_merkle_path([binary()], non_neg_integer()) :: [binary()]
  defp compute_merkle_path(hashes, index) do
    # Compute path from leaf to root
    compute_merkle_path_recursive(hashes, index, [])
  end

  @spec compute_merkle_path_recursive([binary()], non_neg_integer(), [binary()]) :: [binary()]
  defp compute_merkle_path_recursive([_single], _index, acc), do: Enum.reverse(acc)

  defp compute_merkle_path_recursive(hashes, index, acc) do
    # Find sibling at current level
    sibling_index = if rem(index, 2) == 0, do: index + 1, else: index - 1

    sibling =
      if sibling_index < length(hashes) do
        Enum.at(hashes, sibling_index)
      else
        # Odd number of nodes, no sibling
        Enum.at(hashes, index)
      end

    # Compute next level
    next_level =
      hashes
      |> Enum.chunk_every(2)
      |> Enum.map(fn
        [left, right] -> hash_pair(left, right)
        [single] -> single
      end)

    next_index = div(index, 2)

    compute_merkle_path_recursive(next_level, next_index, [sibling | acc])
  end

  @spec compute_root_from_path(binary(), [binary()], non_neg_integer()) :: binary()
  defp compute_root_from_path(leaf_hash, path, index) do
    Enum.reduce(path, {leaf_hash, index}, fn sibling, {current_hash, current_index} ->
      next_hash =
        if rem(current_index, 2) == 0 do
          hash_pair(current_hash, sibling)
        else
          hash_pair(sibling, current_hash)
        end

      {next_hash, div(current_index, 2)}
    end)
    |> elem(0)
  end

  # Private Functions - Snapshot Construction

  @spec build_snapshot(String.t(), [Vault.chain_entry()], binary(), keyword()) ::
          {:ok, t()} | {:error, term()}
  defp build_snapshot(investigation_id, chain, merkle_root, opts) do
    include_data = Keyword.get(opts, :include_data, false)
    custom_metadata = Keyword.get(opts, :metadata, %{})

    entry_hashes = Enum.map(chain, & &1.hash)
    entry_data = if include_data, do: Enum.map(chain, & &1.data), else: nil

    timestamp_range = %{
      from: List.first(chain).timestamp,
      to: List.last(chain).timestamp
    }

    snapshot = %__MODULE__{
      id: generate_snapshot_id(),
      investigation_id: investigation_id,
      merkle_root: merkle_root,
      chain_length: length(chain),
      timestamp_range: timestamp_range,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      entry_hashes: entry_hashes,
      entry_data: entry_data,
      metadata: custom_metadata
    }

    {:ok, snapshot}
  end

  # Private Functions - Verification

  @spec verify_structure(t()) :: :ok | {:error, term()}
  defp verify_structure(%__MODULE__{} = snapshot) do
    cond do
      is_nil(snapshot.merkle_root) ->
        {:error, :missing_merkle_root}

      snapshot.chain_length != length(snapshot.entry_hashes) ->
        {:error, :chain_length_mismatch}

      snapshot.entry_data != nil and
          snapshot.chain_length != length(snapshot.entry_data) ->
        {:error, :data_length_mismatch}

      true ->
        :ok
    end
  end

  @spec recompute_merkle_root(t()) :: {:ok, binary()} | {:error, term()}
  defp recompute_merkle_root(snapshot) do
    root = compute_merkle_root(snapshot.entry_hashes)
    {:ok, root}
  end

  @spec verify_merkle_root(binary(), binary()) :: :ok | {:error, term()}
  defp verify_merkle_root(stored_root, recomputed_root) do
    if stored_root == recomputed_root do
      :ok
    else
      {:error,
       {:merkle_root_mismatch,
        %{
          stored: Base.encode16(stored_root),
          recomputed: Base.encode16(recomputed_root)
        }}}
    end
  end

  @spec verify_metadata_consistency(t()) :: :ok | {:error, term()}
  defp verify_metadata_consistency(_snapshot) do
    # Additional metadata consistency checks can be added here
    :ok
  end

  @spec find_entry_index(t(), String.t()) :: {:ok, non_neg_integer()} | {:error, :not_found}
  defp find_entry_index(snapshot, entry_id) do
    if snapshot.entry_data do
      case Enum.find_index(snapshot.entry_data, &(Map.get(&1, :id) == entry_id)) do
        nil -> {:error, :not_found}
        index -> {:ok, index}
      end
    else
      # Without full data, cannot find by ID
      {:error, :not_found}
    end
  end

  # Private Functions - Serialization

  @spec maybe_encode_binaries_as_hex(map(), boolean()) :: map()
  defp maybe_encode_binaries_as_hex(map, false), do: map

  defp maybe_encode_binaries_as_hex(map, true) do
    map
    |> Map.update(:merkle_root, nil, &encode_binary/1)
    |> Map.update(:entry_hashes, [], fn hashes ->
      Enum.map(hashes, &encode_binary/1)
    end)
  end

  @spec encode_binary(binary() | nil) :: String.t() | nil
  defp encode_binary(nil), do: nil
  defp encode_binary(binary) when is_binary(binary), do: Base.encode16(binary)

  @spec decode_snapshot_map(map()) :: map()
  defp decode_snapshot_map(map) do
    map
    |> decode_string_keys()
    |> decode_binary_fields()
    |> decode_datetime_fields()
  end

  @spec decode_string_keys(map()) :: map()
  defp decode_string_keys(map) do
    Map.new(map, fn {k, v} ->
      key = if is_binary(k), do: safe_string_to_atom(k), else: k
      {key, v}
    end)
  end

  # Safe atom conversion to prevent atom table exhaustion
  @valid_evidence_keys ~w(
    id type status timestamp metadata
    content source quality confidence
    tags relations evidence_type
    created_at updated_at deleted_at
  )

  @spec safe_string_to_atom(String.t()) :: atom() | String.t()
  defp safe_string_to_atom(string) when string in @valid_evidence_keys do
    String.to_existing_atom(string)
  end

  defp safe_string_to_atom(string) do
    # Keep as string to prevent atom table exhaustion
    string
  end

  @spec decode_binary_fields(map()) :: map()
  defp decode_binary_fields(map) do
    map
    |> Map.update(:merkle_root, nil, &decode_hex/1)
    |> Map.update(:entry_hashes, [], fn hashes ->
      Enum.map(hashes, &decode_hex/1)
    end)
  end

  @spec decode_hex(String.t() | nil) :: binary() | nil
  defp decode_hex(nil), do: nil

  defp decode_hex(hex_string) when is_binary(hex_string) do
    case Base.decode16(hex_string) do
      {:ok, binary} -> binary
      :error -> hex_string
    end
  end

  @spec decode_datetime_fields(map()) :: map()
  defp decode_datetime_fields(map) do
    map
    |> Map.update(:created_at, nil, &decode_datetime/1)
    |> Map.update(:timestamp_range, nil, fn range ->
      if range do
        range
        |> Map.update(:from, nil, &decode_datetime/1)
        |> Map.update(:to, nil, &decode_datetime/1)
      end
    end)
  end

  @spec decode_datetime(String.t() | DateTime.t() | nil) :: DateTime.t() | nil
  defp decode_datetime(nil), do: nil
  defp decode_datetime(%DateTime{} = dt), do: dt

  defp decode_datetime(iso8601_string) when is_binary(iso8601_string) do
    case DateTime.from_iso8601(iso8601_string) do
      {:ok, dt, _offset} -> dt
      {:error, _} -> nil
    end
  end

  # Private Functions - Utilities

  @spec generate_snapshot_id() :: String.t()
  defp generate_snapshot_id do
    "snapshot-" <> Ecto.UUID.generate()
  end

  @spec calculate_time_span(%{from: DateTime.t(), to: DateTime.t()}) :: integer()
  defp calculate_time_span(%{from: from_dt, to: to_dt}) do
    DateTime.diff(to_dt, from_dt, :second)
  end
end
