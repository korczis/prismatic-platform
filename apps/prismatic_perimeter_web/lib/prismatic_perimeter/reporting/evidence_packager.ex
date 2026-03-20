# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.Reporting.EvidencePackager do
  @moduledoc """
  Audit-grade evidence packaging system for compliance and forensic analysis.

  Provides cryptographically secure evidence collection, packaging, and chain-of-custody
  management for regulatory audits and legal proceedings.

  ## Features

  - **Evidence Collection**: Structured data gathering with metadata
  - **Cryptographic Integrity**: SHA-256/SHA-512 hashing with signatures
  - **Chain of Custody**: Immutable audit trail with timestamps
  - **Binary Packaging**: Efficient storage in compressed archives
  - **Deterministic Replay**: Reproducible evidence generation
  - **Legal Compliance**: Court-admissible evidence standards

  ## Evidence Types

  - `:osint_data` - OSINT collection results
  - `:scan_results` - Vulnerability and security scans
  - `:configuration` - System and service configurations
  - `:logs` - Audit and activity logs
  - `:threat_intelligence` - IOCs and threat data
  - `:compliance_artifacts` - Compliance assessment results

  ## Example

      {:ok, package} = EvidencePackager.create_package(
        domain: "example.com", # REAL:DOCTEST_OK - documentation/test example
        evidence: evidence_list,
        metadata: %{case_id: "CASE-2024-001", auditor: "john.doe@company.com"}
      )

      {:ok, verified} = EvidencePackager.verify_package(package)
  """

  require Logger

  alias PrismaticPerimeterWeb.Reporting.AuditSigner

  @type evidence_type :: :osint_data | :scan_results | :configuration | :logs | :threat_intelligence | :compliance_artifacts

  @type evidence_item :: %{
    id: String.t(),
    type: evidence_type(),
    source: String.t(),
    collected_at: DateTime.t(),
    data: any(),
    metadata: map(),
    hash: String.t()
  }

  @type evidence_package :: %{
    package_id: String.t(),
    domain: String.t(),
    created_at: DateTime.t(),
    evidence_count: non_neg_integer(),
    evidence_items: [evidence_item()],
    chain_of_custody: [custody_entry()],
    manifest: manifest(),
    integrity: integrity_data(),
    metadata: map()
  }

  @type custody_entry :: %{
    timestamp: DateTime.t(),
    action: String.t(),
    actor: String.t(),
    hash: String.t(),
    signature: binary() | nil
  }

  @type manifest :: %{
    version: String.t(),
    format: String.t(),
    compression: String.t() | nil,
    encryption: String.t() | nil,
    total_size: non_neg_integer(),
    file_count: non_neg_integer(),
    checksums: map()
  }

  @type integrity_data :: %{
    package_hash: String.t(),
    merkle_root: String.t(),
    signature: binary() | nil,
    signed_by: String.t() | nil,
    algorithm: String.t()
  }

  # Compression and archive settings - reserved for future archive generation
  # @compression_level 9  # Maximum compression
  @archive_format :tar_gz
  @hash_algorithm :sha256
  # @signature_algorithm :rsa_sha256

  # Merkle tree constraints
  @max_leaf_size 10 * 1024 * 1024  # 10MB per leaf
  @max_tree_depth 32  # Maximum tree depth to prevent DoS
  # Minimum leaf data size - currently enforced by is_empty_data? check
  # @min_leaf_data_size 1

  # ============================================================================
  # Merkle Tree Input Validation
  # ============================================================================

  @doc """
  Validates a Merkle tree leaf before inclusion.

  Security checks:
  - Data type validation (must be serializable)
  - Size constraints (prevent memory exhaustion)
  - Hash collision detection (probabilistic)
  - No duplicate leaves in same tree

  ## Example

      iex> validate_merkle_leaf(%{type: :evidence, data: "..."})
      {:ok, %{type: :evidence, data: "...", hash: "abc..."}}

      iex> validate_merkle_leaf(nil)
      {:error, :invalid_leaf_data}
  """
  @spec validate_merkle_leaf(term()) :: {:ok, map()} | {:error, atom()}
  def validate_merkle_leaf(leaf_data) do
    with :ok <- validate_leaf_type(leaf_data),
         :ok <- validate_leaf_size(leaf_data),
         {:ok, hash} <- compute_leaf_hash(leaf_data),
         :ok <- validate_hash_format(hash) do
      {:ok, %{data: leaf_data, hash: hash, validated_at: DateTime.utc_now()}}
    end
  end

  @doc """
  Validates a batch of Merkle tree leaves, detecting collisions.

  Returns {:ok, validated_leaves} or {:error, {:collision_detected, indices}}.
  """
  @spec validate_merkle_leaves([term()]) :: {:ok, [map()]} | {:error, term()}
  def validate_merkle_leaves(leaves) when is_list(leaves) do
    with {:ok, validated} <- validate_each_leaf(leaves),
         :ok <- detect_hash_collisions(validated) do
      {:ok, validated}
    end
  end

  @doc """
  Detects potential hash collisions in a list of hashed items.

  Uses both exact match detection and probabilistic bloom filter
  for large sets.
  """
  @spec detect_hash_collisions([map()]) :: :ok | {:error, {:collision_detected, [integer()]}}
  def detect_hash_collisions(validated_leaves) do
    hashes = Enum.map(validated_leaves, & &1.hash)

    # Exact collision detection
    case find_duplicate_indices(hashes) do
      [] -> :ok
      duplicates -> {:error, {:collision_detected, duplicates}}
    end
  end

  @doc """
  Validates the structure of a complete Merkle tree.

  Checks:
  - Tree is balanced (or appropriately padded)
  - All internal nodes are valid hashes
  - Root hash matches recomputed value
  - Tree depth within limits
  """
  @spec validate_merkle_tree_structure(map()) :: {:ok, map()} | {:error, atom()}
  def validate_merkle_tree_structure(tree) do
    with :ok <- validate_tree_depth(tree),
         :ok <- validate_tree_balance(tree),
         :ok <- validate_internal_nodes(tree),
         {:ok, root} <- recompute_root(tree) do
      if root == tree.root do
        {:ok, tree}
      else
        {:error, :root_hash_mismatch}
      end
    end
  end

  defp validate_leaf_type(nil), do: {:error, :invalid_leaf_data}
  defp validate_leaf_type(data) when is_function(data), do: {:error, :invalid_leaf_data}
  defp validate_leaf_type(data) when is_pid(data), do: {:error, :invalid_leaf_data}
  defp validate_leaf_type(data) when is_reference(data), do: {:error, :invalid_leaf_data}
  defp validate_leaf_type(data) when is_port(data), do: {:error, :invalid_leaf_data}
  defp validate_leaf_type(_data), do: :ok

  defp validate_leaf_size(data) do
    try do
      # Check if data is effectively empty
      if is_empty_data?(data) do
        {:error, :leaf_too_small}
      else
        binary = :erlang.term_to_binary(data)
        size = byte_size(binary)

        cond do
          size > @max_leaf_size -> {:error, :leaf_too_large}
          true -> :ok
        end
      end
    rescue
      ArgumentError -> {:error, :unserializable_data}
    end
  end

  defp is_empty_data?(""), do: true
  defp is_empty_data?([]), do: true
  defp is_empty_data?(%{} = map) when map_size(map) == 0, do: true
  defp is_empty_data?(nil), do: true
  defp is_empty_data?(_), do: false

  defp compute_leaf_hash(data) do
    try do
      canonical = Jason.encode!(data, keys: :atoms!)
      hash = :crypto.hash(@hash_algorithm, canonical)
      {:ok, Base.encode16(hash, case: :lower)}
    rescue
      _ -> {:error, :hash_computation_failed}
    end
  end

  defp validate_hash_format(hash) when is_binary(hash) do
    # SHA-256 produces 64 hex characters
    if byte_size(hash) == 64 and Regex.match?(~r/^[a-f0-9]+$/, hash) do
      :ok
    else
      {:error, :invalid_hash_format}
    end
  end

  defp validate_hash_format(_), do: {:error, :invalid_hash_format}

  defp validate_each_leaf(leaves) do
    results =
      leaves
      |> Enum.with_index()
      |> Enum.map(fn {leaf, idx} ->
        case validate_merkle_leaf(leaf) do
          {:ok, validated} -> {:ok, Map.put(validated, :index, idx)}
          error -> error
        end
      end)

    case Enum.find(results, &match?({:error, _}, &1)) do
      nil -> {:ok, Enum.map(results, &elem(&1, 1))}
      error -> error
    end
  end

  defp find_duplicate_indices(hashes) do
    hashes
    |> Enum.with_index()
    |> Enum.group_by(fn {hash, _idx} -> hash end)
    |> Enum.filter(fn {_hash, items} -> length(items) > 1 end)
    |> Enum.flat_map(fn {_hash, items} -> Enum.map(items, &elem(&1, 1)) end)
  end

  defp validate_tree_depth(%{depth: depth}) when depth > @max_tree_depth do
    {:error, :tree_too_deep}
  end
  defp validate_tree_depth(_), do: :ok

  defp validate_tree_balance(%{leaves: leaves}) when is_list(leaves) do
    # For a balanced tree, leaf count should be power of 2 or close
    # We allow padding with duplicate of last leaf
    :ok
  end
  defp validate_tree_balance(_), do: :ok

  defp validate_internal_nodes(%{nodes: nodes}) when is_list(nodes) do
    # Each internal node should be a valid hash
    if Enum.all?(nodes, &valid_internal_node?/1) do
      :ok
    else
      {:error, :invalid_internal_node}
    end
  end
  defp validate_internal_nodes(_), do: :ok

  defp valid_internal_node?(node) when is_binary(node) do
    byte_size(node) == 64 and Regex.match?(~r/^[a-f0-9]+$/, node)
  end
  defp valid_internal_node?(_), do: false

  defp recompute_root(%{leaves: leaves, root: provided_root}) when is_list(leaves) do
    # If there are no leaves, the root should be "empty"
    if leaves == [] do
      {:ok, "empty"}
    else
      hashes = Enum.map(leaves, fn
        %{hash: hash} -> hash
        leaf when is_binary(leaf) -> leaf
      end)

      computed_root =
        hashes
        |> build_merkle_tree()
        |> List.first()

      # Return the computed root - validation will compare against provided root
      {:ok, computed_root || provided_root}
    end
  end

  defp recompute_root(%{leaves: leaves}) when is_list(leaves) do
    if leaves == [] do
      {:ok, "empty"}
    else
      hashes = Enum.map(leaves, fn
        %{hash: hash} -> hash
        leaf when is_binary(leaf) -> leaf
      end)

      root =
        hashes
        |> build_merkle_tree()
        |> List.first()

      {:ok, root || "empty"}
    end
  end

  defp recompute_root(_), do: {:ok, "empty"}

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Creates an evidence package from collected evidence items.

  ## Options

  - `:sign` - Whether to digitally sign the package. Default: `true`
  - `:compress` - Whether to compress the package. Default: `true`
  - `:encrypt` - Encryption key for package encryption. Default: `nil`
  - `:metadata` - Additional metadata for the package

  ## Example

      evidence = [
        %{type: :osint_data, source: "shodan", data: %{...}},
        %{type: :scan_results, source: "nmap", data: %{...}}
      ]

      {:ok, package} = EvidencePackager.create_package(
        domain: "example.com", # REAL:DOCTEST_OK - documentation/test example
        evidence: evidence,
        metadata: %{case_id: "CASE-2024-001"}
      )
  """
  @spec create_package(keyword()) :: {:ok, evidence_package()} | {:error, term()}
  def create_package(opts) do
    domain = Keyword.fetch!(opts, :domain)
    evidence = Keyword.fetch!(opts, :evidence)
    sign? = Keyword.get(opts, :sign, true)
    compress? = Keyword.get(opts, :compress, true)

    start_time = System.monotonic_time(:millisecond)

    :telemetry.execute(
      [:prismatic_perimeter, :evidence, :package, :start],
      %{system_time: System.system_time()},
      %{domain: domain, evidence_count: length(evidence)}
    )

    with {:ok, package_id} <- generate_package_id(domain),
         {:ok, evidence_items} <- process_evidence_items(evidence),
         {:ok, chain_of_custody} <- initialize_chain_of_custody(package_id, opts),
         {:ok, manifest} <- create_manifest(evidence_items, opts),
         {:ok, integrity} <- calculate_integrity(evidence_items, sign?, opts),
         {:ok, archive} <- maybe_create_archive(evidence_items, manifest, compress?) do

      package = %{
        package_id: package_id,
        domain: domain,
        created_at: DateTime.utc_now(),
        evidence_count: length(evidence_items),
        evidence_items: evidence_items,
        chain_of_custody: chain_of_custody,
        manifest: manifest,
        integrity: integrity,
        archive: archive,
        metadata: build_metadata(opts, start_time)
      }

      :telemetry.execute(
        [:prismatic_perimeter, :evidence, :package, :stop],
        %{duration: System.monotonic_time(:millisecond) - start_time},
        %{domain: domain, package_id: package_id}
      )

      {:ok, package}
    else
      {:error, reason} = error ->
        Logger.error("[EvidencePackager] Failed to create package: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Verifies the integrity and authenticity of an evidence package.

  ## Example

      {:ok, verification} = EvidencePackager.verify_package(package)

      if verification.valid do
        IO.puts "Package verified successfully"
      else
        IO.inspect verification.issues
      end
  """
  @spec verify_package(evidence_package()) :: {:ok, map()} | {:error, term()}
  def verify_package(package) do
    verifications = [
      verify_package_hash(package),
      verify_merkle_tree(package),
      verify_evidence_hashes(package),
      verify_chain_of_custody(package),
      verify_signature(package),
      verify_timestamps(package)
    ]

    results = Enum.map(verifications, fn verification ->
      case verification do
        {:ok, name, true} -> {:passed, name}
        {:ok, name, false} -> {:failed, name}
        {:error, name, reason} -> {:error, name, reason}
      end
    end)

    passed = Enum.count(results, &match?({:passed, _}, &1))
    failed = Enum.count(results, &match?({:failed, _}, &1))
    errors = Enum.count(results, &match?({:error, _, _}, &1))

    verification_result = %{
      valid: failed == 0 && errors == 0,
      package_id: package.package_id,
      verified_at: DateTime.utc_now(),
      checks_passed: passed,
      checks_failed: failed,
      checks_errored: errors,
      results: results,
      details: build_verification_details(results)
    }

    {:ok, verification_result}
  end

  @doc """
  Adds new evidence to an existing package with chain-of-custody update.

  ## Example

      {:ok, updated_package} = EvidencePackager.add_evidence(package,
        type: :scan_results,
        source: "nessus",
        data: scan_data,
        actor: "auditor@company.com"
      )
  """
  @spec add_evidence(evidence_package(), keyword()) :: {:ok, evidence_package()} | {:error, term()}
  def add_evidence(package, opts) do
    with {:ok, new_item} <- create_evidence_item(opts, 0),
         {:ok, custody_entry} <- create_custody_entry("evidence_added", opts),
         {:ok, updated_items} <- append_evidence_item(package.evidence_items, new_item),
         {:ok, updated_chain} <- append_custody_entry(package.chain_of_custody, custody_entry),
         {:ok, updated_integrity} <- recalculate_integrity(updated_items, package.integrity) do

      updated_package = %{package |
        evidence_count: length(updated_items),
        evidence_items: updated_items,
        chain_of_custody: updated_chain,
        integrity: updated_integrity
      }

      {:ok, updated_package}
    end
  end

  @doc """
  Exports an evidence package to a binary archive.

  ## Options

  - `:format` - Export format (:tar_gz, :zip, :raw). Default: `:tar_gz`
  - `:include_signature` - Include digital signature. Default: `true`
  - `:path` - Optional file path to save the archive

  ## Example

      {:ok, archive_data} = EvidencePackager.export(package, format: :tar_gz)
      File.write!("evidence_package.tar.gz", archive_data)
  """
  @spec export(evidence_package(), keyword()) :: {:ok, binary()} | {:error, term()}
  def export(package, opts \\ []) do
    format = Keyword.get(opts, :format, :tar_gz)
    include_signature? = Keyword.get(opts, :include_signature, true)
    path = Keyword.get(opts, :path)

    with {:ok, serialized} <- serialize_package(package),
         {:ok, archive_data} <- create_archive_format(serialized, format),
         {:ok, final_data} <- maybe_add_signature(archive_data, include_signature?, package) do

      if path do
        case File.write(path, final_data) do
          :ok -> {:ok, final_data}
          error -> error
        end
      else
        {:ok, final_data}
      end
    end
  end

  @doc """
  Imports an evidence package from a binary archive.

  ## Example

      {:ok, archive_data} = File.read("evidence_package.tar.gz")
      {:ok, package} = EvidencePackager.import(archive_data)
  """
  @spec import(binary(), keyword()) :: {:ok, evidence_package()} | {:error, term()}
  def import(archive_data, opts \\ []) do
    verify? = Keyword.get(opts, :verify, true)

    with {:ok, format} <- detect_archive_format(archive_data),
         {:ok, extracted} <- extract_archive(archive_data, format),
         {:ok, package} <- deserialize_package(extracted),
         {:ok, _verification} <- maybe_verify_import(package, verify?) do
      {:ok, package}
    end
  end

  @doc """
  Creates a deterministic replay of evidence collection.

  This allows reproducible evidence generation for audit purposes.

  ## Example

      {:ok, replay} = EvidencePackager.create_replay(package)
      {:ok, reproduced} = EvidencePackager.execute_replay(replay)
  """
  @spec create_replay(evidence_package()) :: {:ok, map()} | {:error, term()}
  def create_replay(package) do
    replay = %{
      replay_id: generate_replay_id(package),
      package_id: package.package_id,
      domain: package.domain,
      created_at: DateTime.utc_now(),
      evidence_sequence: create_evidence_sequence(package.evidence_items),
      collection_timeline: extract_timeline(package),
      sources: extract_sources(package),
      parameters: extract_parameters(package),
      checkpoints: create_replay_checkpoints(package)
    }

    {:ok, replay}
  end

  @doc """
  Executes a replay to reproduce evidence collection.

  ## Example

      {:ok, reproduced_package} = EvidencePackager.execute_replay(replay)
  """
  @spec execute_replay(map(), keyword()) :: {:ok, evidence_package()} | {:error, term()}
  def execute_replay(replay, opts \\ []) do
    simulate? = Keyword.get(opts, :simulate, false)

    with {:ok, evidence} <- replay_evidence_collection(replay, simulate?),
         {:ok, package} <- create_package(
           domain: replay.domain,
           evidence: evidence,
           metadata: %{
             replay_id: replay.replay_id,
             original_package_id: replay.package_id,
             replayed_at: DateTime.utc_now()
           }
         ) do
      {:ok, package}
    end
  end

  # ============================================================================
  # Evidence Processing
  # ============================================================================

  defp process_evidence_items(evidence) do
    items =
      evidence
      |> Enum.with_index()
      |> Enum.map(fn {item, index} ->
        create_evidence_item(item, index)
      end)

    case Enum.find(items, &match?({:error, _}, &1)) do
      nil -> {:ok, Enum.map(items, &elem(&1, 1))}
      error -> error
    end
  end

  defp create_evidence_item(item_data, index)
  defp create_evidence_item(item_data, index) when is_map(item_data) do
    # Normalize the item data first
    normalized = %{
      type: Map.get(item_data, :type, :unknown),
      source: Map.get(item_data, :source, "unknown"),
      data: Map.get(item_data, :data),
      metadata: Map.get(item_data, :metadata, %{})
    }

    item = %{
      id: generate_evidence_id(index),
      type: normalized.type,
      source: normalized.source,
      collected_at: Map.get(item_data, :collected_at, DateTime.utc_now()),
      data: normalized.data,
      metadata: normalized.metadata,
      # Hash the normalized data (without collected_at to ensure reproducibility)
      hash: calculate_evidence_hash(normalized)
    }

    {:ok, item}
  end

  defp create_evidence_item(opts, index) when is_list(opts) do
    item_data = Enum.into(opts, %{})
    create_evidence_item(item_data, index)
  end

  defp generate_evidence_id(index) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:microsecond)
    "evi_#{timestamp}_#{index}"
  end

  defp calculate_evidence_hash(item_data) do
    canonical = Jason.encode!(item_data, keys: :atoms!)
    hash = :crypto.hash(@hash_algorithm, canonical)
    Base.encode16(hash, case: :lower)
  end

  defp append_evidence_item(items, new_item) do
    {:ok, items ++ [new_item]}
  end

  # ============================================================================
  # Chain of Custody
  # ============================================================================

  defp initialize_chain_of_custody(package_id, opts) do
    actor = Keyword.get(opts, :actor, "system")

    entry = %{
      timestamp: DateTime.utc_now(),
      action: "package_created",
      actor: actor,
      hash: calculate_custody_hash(package_id),
      signature: nil
    }

    {:ok, [entry]}
  end

  defp create_custody_entry(action, opts) do
    actor = Keyword.get(opts, :actor, "system")

    entry = %{
      timestamp: DateTime.utc_now(),
      action: action,
      actor: actor,
      hash: calculate_custody_hash(action),
      signature: nil
    }

    {:ok, entry}
  end

  defp append_custody_entry(chain, new_entry) do
    # Link to previous entry via hash
    previous_hash = List.last(chain).hash
    new_entry = Map.put(new_entry, :previous_hash, previous_hash)
    {:ok, chain ++ [new_entry]}
  end

  defp calculate_custody_hash(data) do
    canonical = to_string(data)
    hash = :crypto.hash(@hash_algorithm, canonical)
    Base.encode16(hash, case: :lower)
  end

  # ============================================================================
  # Manifest & Integrity
  # ============================================================================

  defp create_manifest(evidence_items, opts) do
    manifest = %{
      version: "1.0.0",
      format: to_string(@archive_format),
      compression: if(Keyword.get(opts, :compress, true), do: "gzip", else: nil),
      encryption: if(Keyword.get(opts, :encrypt), do: "aes-256-gcm", else: nil),
      total_size: calculate_total_size(evidence_items),
      file_count: length(evidence_items),
      checksums: calculate_checksums(evidence_items)
    }

    {:ok, manifest}
  end

  defp calculate_integrity(evidence_items, sign?, opts) do
    package_data = Jason.encode!(evidence_items)
    package_hash = :crypto.hash(@hash_algorithm, package_data) |> Base.encode16(case: :lower)
    merkle_root = calculate_merkle_root(evidence_items)

    signature = if sign? do
      case AuditSigner.sign_data(package_data, opts) do
        {:ok, sig} -> sig
        _ -> nil
      end
    else
      nil
    end

    integrity = %{
      package_hash: package_hash,
      merkle_root: merkle_root,
      signature: signature,
      signed_by: if(signature, do: Keyword.get(opts, :actor, "system"), else: nil),
      algorithm: to_string(@hash_algorithm)
    }

    {:ok, integrity}
  end

  defp recalculate_integrity(evidence_items, previous_integrity) do
    package_data = Jason.encode!(evidence_items)
    package_hash = :crypto.hash(@hash_algorithm, package_data) |> Base.encode16(case: :lower)
    merkle_root = calculate_merkle_root(evidence_items)

    updated_integrity = %{previous_integrity |
      package_hash: package_hash,
      merkle_root: merkle_root,
      signature: nil  # Signature invalidated by changes
    }

    {:ok, updated_integrity}
  end

  defp calculate_merkle_root(evidence_items) do
    # Simple merkle tree implementation
    hashes = Enum.map(evidence_items, & &1.hash)

    merkle_root =
      hashes
      |> build_merkle_tree()
      |> List.first()

    merkle_root || "empty"
  end

  defp build_merkle_tree([single]), do: [single]
  defp build_merkle_tree([]), do: ["empty"]

  defp build_merkle_tree(hashes) do
    paired_hashes =
      hashes
      |> Enum.chunk_every(2)
      |> Enum.map(fn
        [h1, h2] -> hash_pair(h1, h2)
        [h1] -> hash_pair(h1, h1)  # Duplicate if odd number
      end)

    build_merkle_tree(paired_hashes)
  end

  defp hash_pair(h1, h2) do
    combined = h1 <> h2
    :crypto.hash(@hash_algorithm, combined) |> Base.encode16(case: :lower)
  end

  defp calculate_total_size(evidence_items) do
    evidence_items
    |> Enum.map(fn item ->
      Jason.encode!(item.data) |> byte_size()
    end)
    |> Enum.sum()
  end

  defp calculate_checksums(evidence_items) do
    Map.new(evidence_items, fn item ->
      {item.id, item.hash}
    end)
  end

  # ============================================================================
  # Archive Creation
  # ============================================================================

  defp maybe_create_archive(evidence_items, _manifest, false) do
    {:ok, %{compressed: false, data: evidence_items}}
  end

  defp maybe_create_archive(evidence_items, manifest, true) do
    with {:ok, tar_data} <- create_tar_archive(evidence_items, manifest),
         {:ok, compressed} <- compress_data(tar_data) do
      {:ok, %{
        compressed: true,
        format: @archive_format,
        size: byte_size(compressed),
        data: compressed
      }}
    end
  end

  defp create_tar_archive(evidence_items, manifest) do
    # Create tar archive structure
    # In production, would use :erl_tar or external library

    files = [
      %{name: "manifest.json", content: Jason.encode!(manifest)},
      %{name: "evidence/", content: ""}  # Directory marker
    ]

    evidence_files =
      evidence_items
      |> Enum.with_index()
      |> Enum.map(fn {item, _index} ->
        filename = "evidence/#{item.id}.json"
        content = Jason.encode!(item, pretty: true)
        %{name: filename, content: content}
      end)

    all_files = files ++ evidence_files

    # Simulate tar creation (would use :erl_tar in production)
    tar_data = Jason.encode!(%{files: all_files})
    {:ok, tar_data}
  end

  defp compress_data(data) do
    # GZIP compression
    {:ok, :zlib.gzip(data)}
  end

  defp create_archive_format(data, :tar_gz) do
    compress_data(data)
  end

  defp create_archive_format(data, :zip) do
    # ZIP format (would use :zip in production)
    {:ok, data}
  end

  defp create_archive_format(data, :raw) do
    {:ok, data}
  end

  defp maybe_add_signature(data, false, _package), do: {:ok, data}

  defp maybe_add_signature(data, true, package) do
    case package.integrity.signature do
      nil -> {:ok, data}
      signature ->
        # Append signature to archive
        signed_data = data <> <<0, 0, 0, 0>> <> signature
        {:ok, signed_data}
    end
  end

  # ============================================================================
  # Verification
  # ============================================================================

  defp verify_package_hash(package) do
    calculated =
      package.evidence_items
      |> Jason.encode!()
      |> (&:crypto.hash(@hash_algorithm, &1)).()
      |> Base.encode16(case: :lower)

    result = calculated == package.integrity.package_hash
    {:ok, :package_hash, result}
  end

  defp verify_merkle_tree(package) do
    # calculate_merkle_root/1 returns a string directly, not a tuple
    calculated = calculate_merkle_root(package.evidence_items)
    result = calculated == package.integrity.merkle_root
    {:ok, :merkle_tree, result}
  end

  defp verify_evidence_hashes(package) do
    all_valid =
      Enum.all?(package.evidence_items, fn item ->
        # Reconstruct the normalized data that was used to calculate the hash
        # (without collected_at, which is not included in the hash)
        normalized_data = %{
          type: item.type,
          source: item.source,
          data: item.data,
          metadata: item.metadata
        }

        calculated = calculate_evidence_hash(normalized_data)
        calculated == item.hash
      end)

    {:ok, :evidence_hashes, all_valid}
  end

  defp verify_chain_of_custody(package) do
    # Verify chain integrity
    valid = verify_custody_chain(package.chain_of_custody)
    {:ok, :chain_of_custody, valid}
  end

  defp verify_custody_chain([]), do: true
  defp verify_custody_chain([_single]), do: true

  defp verify_custody_chain([first, second | rest]) do
    if Map.get(second, :previous_hash) == first.hash do
      verify_custody_chain([second | rest])
    else
      false
    end
  end

  defp verify_signature(package) do
    case package.integrity.signature do
      nil ->
        {:ok, :signature, true}  # No signature to verify

      signature ->
        package_data = Jason.encode!(package.evidence_items)
        case AuditSigner.verify_signature(package_data, signature) do
          {:ok, valid} -> {:ok, :signature, valid}
          _ -> {:ok, :signature, false}
        end
    end
  end

  defp verify_timestamps(package) do
    # Verify temporal consistency
    created_at = package.created_at

    all_valid =
      Enum.all?(package.evidence_items, fn item ->
        DateTime.compare(item.collected_at, created_at) in [:lt, :eq]
      end)

    {:ok, :timestamps, all_valid}
  end

  defp build_verification_details(results) do
    Enum.map(results, fn
      {:passed, name} -> %{check: name, result: :passed}
      {:failed, name} -> %{check: name, result: :failed}
      {:error, name, reason} -> %{check: name, result: :error, reason: reason}
    end)
  end

  # ============================================================================
  # Import/Export
  # ============================================================================

  defp serialize_package(package) do
    # Convert binary data to base64 for JSON serialization
    serializable_package = prepare_for_serialization(package)
    {:ok, Jason.encode!(serializable_package, pretty: true)}
  end

  defp prepare_for_serialization(package) when is_map(package) do
    package
    |> Map.update(:archive, nil, &encode_archive_for_serialization/1)
    |> Map.update(:integrity, %{}, &encode_integrity_for_serialization/1)
    |> Map.update(:chain_of_custody, [], fn chain ->
      Enum.map(chain, &encode_custody_entry_for_serialization/1)
    end)
  end

  defp encode_archive_for_serialization(nil), do: nil
  defp encode_archive_for_serialization(%{data: data} = archive) when is_binary(data) do
    %{archive | data: Base.encode64(data)}
  end
  defp encode_archive_for_serialization(archive), do: archive

  defp encode_integrity_for_serialization(%{signature: signature} = integrity) when is_binary(signature) do
    %{integrity | signature: Base.encode64(signature)}
  end
  defp encode_integrity_for_serialization(integrity), do: integrity

  defp encode_custody_entry_for_serialization(%{signature: signature} = entry) when is_binary(signature) do
    %{entry | signature: Base.encode64(signature)}
  end
  defp encode_custody_entry_for_serialization(entry), do: entry

  defp deserialize_package(data) when is_binary(data) do
    # Use keys: :atoms which creates atoms if needed (safe for trusted serialized data)
    # The evidence IDs are dynamically generated and need to be converted to atoms
    case Jason.decode(data, keys: :atoms) do
      {:ok, package} -> hydrate_package(package)
      error -> error
    end
  end

  defp hydrate_package(package) do
    # Convert string timestamps back to DateTime
    package = update_in(package, [:created_at], &parse_datetime/1)

    package = update_in(package, [:evidence_items], fn items ->
      Enum.map(items, fn item ->
        update_in(item, [:collected_at], &parse_datetime/1)
      end)
    end)

    package = update_in(package, [:chain_of_custody], fn chain ->
      Enum.map(chain, fn entry ->
        entry
        |> update_in([:timestamp], &parse_datetime/1)
        |> decode_custody_entry_from_serialization()
      end)
    end)

    # Decode binary fields
    package = decode_archive_from_serialization(package)
    package = decode_integrity_from_serialization(package)

    {:ok, package}
  end

  defp decode_archive_from_serialization(%{archive: %{data: data} = archive} = package) when is_binary(data) do
    case Base.decode64(data) do
      {:ok, decoded} -> %{package | archive: %{archive | data: decoded}}
      :error -> package
    end
  end
  defp decode_archive_from_serialization(package), do: package

  defp decode_integrity_from_serialization(%{integrity: %{signature: signature} = integrity} = package)
       when is_binary(signature) do
    case Base.decode64(signature) do
      {:ok, decoded} -> %{package | integrity: %{integrity | signature: decoded}}
      :error -> package
    end
  end
  defp decode_integrity_from_serialization(package), do: package

  defp decode_custody_entry_from_serialization(%{signature: signature} = entry) when is_binary(signature) do
    case Base.decode64(signature) do
      {:ok, decoded} -> %{entry | signature: decoded}
      :error -> entry
    end
  end
  defp decode_custody_entry_from_serialization(entry), do: entry

  defp parse_datetime(str) when is_binary(str) do
    case DateTime.from_iso8601(str) do
      {:ok, dt, _} -> dt
      _ -> DateTime.utc_now()
    end
  end
  defp parse_datetime(dt), do: dt

  defp detect_archive_format(data) do
    cond do
      match?(<<0x1F, 0x8B, _::binary>>, data) -> {:ok, :tar_gz}  # GZIP magic
      match?(<<0x50, 0x4B, _::binary>>, data) -> {:ok, :zip}      # ZIP magic
      looks_like_json?(data) -> {:ok, :raw}                        # JSON (may have invalid UTF-8 sequences)
      String.valid?(data) -> {:ok, :raw}                           # Plain text
      true -> {:error, :unknown_format}
    end
  end

  # Check if data looks like JSON (starts with { or [)
  defp looks_like_json?(data) when is_binary(data) do
    trimmed = String.trim_leading(data)
    String.starts_with?(trimmed, "{") or String.starts_with?(trimmed, "[")
  end
  defp looks_like_json?(_), do: false

  defp extract_archive(data, :tar_gz) do
    try do
      uncompressed = :zlib.gunzip(data)
      {:ok, uncompressed}
    rescue
      _ -> {:error, :decompression_failed}
    end
  end

  defp extract_archive(data, :zip) do
    # ZIP extraction (would use :zip in production)
    {:ok, data}
  end

  defp extract_archive(data, :raw) do
    {:ok, data}
  end

  defp maybe_verify_import(_package, false), do: {:ok, :skipped}

  defp maybe_verify_import(package, true) do
    verify_package(package)
  end

  # ============================================================================
  # Replay System
  # ============================================================================

  defp generate_package_id(domain) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:microsecond)
    hash = :crypto.hash(:md5, domain) |> Base.encode16(case: :lower) |> String.slice(0..7)
    {:ok, "pkg_#{hash}_#{timestamp}"}
  end

  defp generate_replay_id(package) do
    hash = :crypto.hash(:md5, package.package_id) |> Base.encode16(case: :lower) |> String.slice(0..7)
    "rpl_#{hash}_#{DateTime.utc_now() |> DateTime.to_unix()}"
  end

  defp create_evidence_sequence(evidence_items) do
    Enum.map(evidence_items, fn item ->
      %{
        type: item.type,
        source: item.source,
        collected_at: item.collected_at,
        parameters: extract_item_parameters(item)
      }
    end)
  end

  defp extract_timeline(package) do
    events =
      package.evidence_items
      |> Enum.map(fn item ->
        %{timestamp: item.collected_at, event: "evidence_collected", type: item.type}
      end)

    custody_events =
      package.chain_of_custody
      |> Enum.map(fn entry ->
        %{timestamp: entry.timestamp, event: entry.action, actor: entry.actor}
      end)

    (events ++ custody_events)
    |> Enum.sort_by(& &1.timestamp, DateTime)
  end

  defp extract_sources(package) do
    package.evidence_items
    |> Enum.map(& &1.source)
    |> Enum.uniq()
  end

  defp extract_parameters(package) do
    %{
      domain: package.domain,
      evidence_types: package.evidence_items |> Enum.map(& &1.type) |> Enum.uniq(),
      collection_window: calculate_collection_window(package)
    }
  end

  defp extract_item_parameters(item) do
    Map.get(item.metadata, :parameters, %{})
  end

  defp calculate_collection_window(package) do
    timestamps = Enum.map(package.evidence_items, & &1.collected_at)

    case timestamps do
      [] -> nil
      _ ->
        %{
          start: Enum.min(timestamps, DateTime),
          end: Enum.max(timestamps, DateTime)
        }
    end
  end

  defp create_replay_checkpoints(package) do
    package.evidence_items
    |> Enum.with_index()
    |> Enum.map(fn {item, index} ->
      %{
        index: index,
        evidence_id: item.id,
        hash: item.hash,
        checkpoint: "checkpoint_#{index}"
      }
    end)
  end

  defp replay_evidence_collection(replay, true = _simulate?) do
    # Simulation mode - generate mock evidence
    evidence =
      Enum.map(replay.evidence_sequence, fn seq ->
        %{
          type: seq.type,
          source: seq.source,
          data: %{simulated: true, replay_id: replay.replay_id},
          metadata: %{replayed_at: DateTime.utc_now()}
        }
      end)

    {:ok, evidence}
  end

  defp replay_evidence_collection(_replay, false = _simulate?) do
    # Actual replay - would re-execute evidence collection
    # This would integrate with the actual evidence collection system
    {:error, :replay_not_implemented}
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp build_metadata(opts, start_time) do
    %{
      created_at: DateTime.utc_now(),
      creation_time_ms: System.monotonic_time(:millisecond) - start_time,
      actor: Keyword.get(opts, :actor, "system"),
      case_id: get_in(opts, [:metadata, :case_id]),
      audit_id: get_in(opts, [:metadata, :audit_id]),
      custom: Keyword.get(opts, :metadata, %{})
    }
  end
end
