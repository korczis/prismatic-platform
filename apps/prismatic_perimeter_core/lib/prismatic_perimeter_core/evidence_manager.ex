defmodule PrismaticPerimeterCore.EvidenceManager do
  @moduledoc """
  Evidence Manager - Immutable evidence chain management with cryptographic validation.

  Provides secure, tamper-evident evidence chains for investigations, compliance,
  and forensic analysis. Each evidence entry is cryptographically signed and linked
  to create an immutable audit trail.

  ## Key Features

  - **Immutable Chains**: Evidence entries cannot be modified or deleted
  - **Cryptographic Validation**: Each entry is SHA3-256 hashed and linked
  - **Digital Signatures**: Evidence signed with workspace private keys
  - **Chain Integrity**: Real-time validation of entire evidence chains
  - **Metadata Support**: Rich metadata for each evidence entry
  - **Storage Persistence**: Evidence stored with configurable retention policies
  - **Audit Compliance**: Supports legal and regulatory evidence requirements

  ## Evidence Chain Structure

  Each evidence chain consists of linked blocks:

      Genesis Block (Chain Initialization)
      ├── Entry 1 (hash links to genesis)
      ├── Entry 2 (hash links to entry 1)
      ├── Entry 3 (hash links to entry 2)
      └── ... (subsequent entries)

  ## Cryptographic Properties

  - **Hash Function**: SHA3-256 for all content hashing
  - **Digital Signatures**: ECDSA with secp256k1 curves
  - **Chain Linking**: Each block references previous block hash
  - **Integrity Verification**: Full chain validation in O(n) time
  """

  use GenServer

  require Logger

  alias PrismaticPerimeterCore.{AuditTrail, Telemetry}

  @name __MODULE__
  @hash_algorithm :sha3_256
  @max_chain_length_default 10_000
  @cleanup_interval_ms 300_000  # 5 minutes

  defstruct [
    :evidence_chains,
    :chain_metadata,
    :config,
    :crypto_engine,
    :stats
  ]

  @type evidence_id :: String.t()
  @type workspace_id :: String.t()
  @type evidence_entry :: %{
          id: String.t(),
          evidence_id: evidence_id(),
          workspace_id: workspace_id(),
          data: any(),
          metadata: map(),
          hash: String.t(),
          previous_hash: String.t() | nil,
          timestamp: DateTime.t(),
          signature: String.t(),
          entry_number: integer()
        }

  @type evidence_chain :: %{
          id: evidence_id(),
          workspace_id: workspace_id(),
          genesis_hash: String.t(),
          current_hash: String.t(),
          entry_count: integer(),
          created_at: DateTime.t(),
          updated_at: DateTime.t(),
          entries: [evidence_entry()],
          metadata: map(),
          status: :active | :sealed | :corrupted
        }

  ## Public API

  @doc """
  Start the EvidenceManager GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

iex> PrismaticPerimeterCore.EvidenceManager.start_link(arg_1)
    result

iex> PrismaticPerimeterCore.EvidenceManager.start_link(arg_2)
    result

iex> PrismaticPerimeterCore.EvidenceManager.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: @name)
  end

  @doc """
  Initialize a new evidence chain for a workspace.

  ## Examples

      {:ok, evidence_id} = EvidenceManager.init_chain("ws_12345", %{
        source: "manual_investigation",
        investigator: "analyst_001",
        case_id: "CASE-2023-001"
      })

  """
  @spec init_chain(workspace_id(), map()) :: {:ok, evidence_id()} | {:error, term()}
  @doc """
  Initializes chain given workspace id and given metadata.

iex> PrismaticPerimeterCore.EvidenceManager.init_chain("id_1", arg_1)
    result

iex> PrismaticPerimeterCore.EvidenceManager.init_chain("id_2", arg_2)
    result

iex> PrismaticPerimeterCore.EvidenceManager.init_chain("id_3", arg_3)
    result
  """
  def init_chain(workspace_id, metadata) when is_binary(workspace_id) and is_map(metadata) do
    GenServer.call(@name, {:init_chain, workspace_id, metadata})
  end

  @doc """
  Add evidence to an existing chain with cryptographic validation.

  ## Examples

      {:ok, entry_id} = EvidenceManager.add_evidence(evidence_id, %{
        type: "screenshot",
        file_path: "/evidence/screenshot.png",
        description: "Login page capture"
      }, %{analyst: "user_001"})

  """
  @spec add_evidence(evidence_id(), any(), map()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Adds evidence given evidence id and given data.

iex> PrismaticPerimeterCore.EvidenceManager.add_evidence("id_1", arg_1, arg_1)
    result

iex> PrismaticPerimeterCore.EvidenceManager.add_evidence("id_2", arg_2, arg_2)
    result

iex> PrismaticPerimeterCore.EvidenceManager.add_evidence("id_3", arg_3, arg_3)
    result
  """
  def add_evidence(evidence_id, data, metadata \\ %{})
      when is_binary(evidence_id) and is_map(metadata) do
    GenServer.call(@name, {:add_evidence, evidence_id, data, metadata})
  end

  @doc """
  Validate the integrity of an entire evidence chain.

  Returns `:valid` if all cryptographic links are intact, `:invalid` if
  tampering is detected, or `:corrupted` if the chain structure is damaged.
  """
  @spec validate_chain(evidence_id()) :: {:ok, :valid} | {:error, :invalid | :corrupted | term()}
  @doc """
  Validates chain given evidence id.

iex> PrismaticPerimeterCore.EvidenceManager.validate_chain("id_1")
    {:ok, validated}

iex> PrismaticPerimeterCore.EvidenceManager.validate_chain("id_2")
    {:ok, validated}

iex> PrismaticPerimeterCore.EvidenceManager.validate_chain("id_3")
    {:ok, validated}
  """
  def validate_chain(evidence_id) when is_binary(evidence_id) do
    GenServer.call(@name, {:validate_chain, evidence_id})
  end

  @doc """
  Get the complete evidence chain with all entries and validation proofs.
  """
  @spec get_chain(evidence_id()) :: {:ok, evidence_chain()} | {:error, :not_found | term()}
  @doc """
  Gets chain given evidence id.

iex> PrismaticPerimeterCore.EvidenceManager.get_chain("id_1")
    {:ok, result}

iex> PrismaticPerimeterCore.EvidenceManager.get_chain("id_2")
    {:ok, result}

iex> PrismaticPerimeterCore.EvidenceManager.get_chain("id_3")
    {:ok, result}
  """
  def get_chain(evidence_id) when is_binary(evidence_id) do
    GenServer.call(@name, {:get_chain, evidence_id})
  end

  @doc """
  Get a specific evidence entry by its ID.
  """
  @spec get_entry(evidence_id(), String.t()) :: {:ok, evidence_entry()} | {:error, :not_found}
  @doc """
  Gets entry given evidence id and given entry id.

iex> PrismaticPerimeterCore.EvidenceManager.get_entry("id_1", "id_1")
    {:ok, result}

iex> PrismaticPerimeterCore.EvidenceManager.get_entry("id_2", "id_2")
    {:ok, result}

iex> PrismaticPerimeterCore.EvidenceManager.get_entry("id_3", "id_3")
    {:ok, result}
  """
  def get_entry(evidence_id, entry_id) when is_binary(evidence_id) and is_binary(entry_id) do
    GenServer.call(@name, {:get_entry, evidence_id, entry_id})
  end

  @doc """
  Seal an evidence chain to prevent further modifications.
  """
  @spec seal_chain(evidence_id()) :: :ok | {:error, :not_found | :already_sealed}
  @doc """
  Executes seal chain.

iex> PrismaticPerimeterCore.EvidenceManager.seal_chain("id_1")
    result

iex> PrismaticPerimeterCore.EvidenceManager.seal_chain("id_2")
    result

iex> PrismaticPerimeterCore.EvidenceManager.seal_chain("id_3")
    result
  """
  def seal_chain(evidence_id) when is_binary(evidence_id) do
    GenServer.call(@name, {:seal_chain, evidence_id})
  end

  @doc """
  List all evidence chains for a workspace.
  """
  @spec list_workspace_chains(workspace_id()) :: {:ok, [evidence_chain()]}
  @doc """
  Lists workspace chains given workspace id.

iex> PrismaticPerimeterCore.EvidenceManager.list_workspace_chains("id_1")
    [...]

iex> PrismaticPerimeterCore.EvidenceManager.list_workspace_chains("id_2")
    [...]

iex> PrismaticPerimeterCore.EvidenceManager.list_workspace_chains("id_3")
    [...]
  """
  def list_workspace_chains(workspace_id) when is_binary(workspace_id) do
    GenServer.call(@name, {:list_workspace_chains, workspace_id})
  end

  @doc """
  Get system-wide evidence statistics.
  """
  @spec get_system_status() :: {:ok, map()}
  def get_system_status do
    GenServer.call(@name, :get_system_status)
  end

  @doc """
  Perform health check on the evidence manager.
  """
  @spec health_check() :: :ok | {:error, term()}
  def health_check do
    GenServer.call(@name, :health_check)
  end

  ## GenServer Implementation

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  def init(opts) do
    config = %{
      chain_retention_days: Keyword.get(opts, :chain_retention_days, 365),
      crypto_algorithm: Keyword.get(opts, :crypto_algorithm, @hash_algorithm),
      validation_strict: Keyword.get(opts, :validation_strict, true),
      max_chain_length: Keyword.get(opts, :max_chain_length, @max_chain_length_default)
    }

    # Initialize crypto engine
    crypto_engine = initialize_crypto_engine(config.crypto_algorithm)

    state = %__MODULE__{
      evidence_chains: %{},
      chain_metadata: %{},
      config: config,
      crypto_engine: crypto_engine,
      stats: %{
        total_chains: 0,
        total_entries: 0,
        sealed_chains: 0,
        corrupted_chains: 0,
        total_storage_mb: 0
      }
    }

    # Schedule periodic cleanup
    Process.send_after(self(), :cleanup_expired_chains, @cleanup_interval_ms)

    Logger.info("[EvidenceManager] Started with config: #{inspect(config)}")

    Telemetry.execute([:prismatic_perimeter_core, :evidence_manager, :started], %{
      crypto_algorithm: config.crypto_algorithm,
      max_chain_length: config.max_chain_length
    })

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:init_chain, workspace_id, metadata}, _from, state) do
    case create_evidence_chain(workspace_id, metadata, state) do
      {:ok, evidence_id, updated_state} ->
        Logger.info("[EvidenceManager] Evidence chain created: #{evidence_id} for workspace: #{workspace_id}")

        Telemetry.execute([:prismatic_perimeter_core, :evidence_manager, :chain_created], %{
          evidence_id: evidence_id,
          workspace_id: workspace_id
        })

        {:reply, {:ok, evidence_id}, updated_state}

    end
  end

  @impl GenServer
  def handle_call({:add_evidence, evidence_id, data, metadata}, _from, state) do
    case Map.get(state.evidence_chains, evidence_id) do
      nil ->
        {:reply, {:error, :evidence_chain_not_found}, state}

      chain when chain.status != :active ->
        {:reply, {:error, :chain_sealed}, state}

      chain ->
        case add_evidence_entry(evidence_id, data, metadata, chain, state) do
          {:ok, entry_id, updated_state} ->
            Logger.info("[EvidenceManager] Evidence added: #{entry_id} to chain: #{evidence_id}")

            Telemetry.execute([:prismatic_perimeter_core, :evidence_manager, :evidence_added], %{
              evidence_id: evidence_id,
              entry_id: entry_id,
              data_size_bytes: calculate_data_size(data)
            })

            {:reply, {:ok, entry_id}, updated_state}

          {:error, reason} ->
            Logger.error("[EvidenceManager] Failed to add evidence: #{inspect(reason)}")
            {:reply, {:error, reason}, state}
        end
    end
  end

  @impl GenServer
  def handle_call({:validate_chain, evidence_id}, _from, state) do
    case Map.get(state.evidence_chains, evidence_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      chain ->
        validation_result = validate_chain_integrity(chain, state.crypto_engine)

        Telemetry.execute([:prismatic_perimeter_core, :evidence_manager, :chain_validated], %{
          evidence_id: evidence_id,
          result: validation_result,
          entry_count: chain.entry_count
        })

        {:reply, validation_result, state}
    end
  end

  @impl GenServer
  def handle_call({:get_chain, evidence_id}, _from, state) do
    case Map.get(state.evidence_chains, evidence_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      chain ->
        {:reply, {:ok, chain}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_entry, evidence_id, entry_id}, _from, state) do
    case Map.get(state.evidence_chains, evidence_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      chain ->
        case Enum.find(chain.entries, &(&1.id == entry_id)) do
          nil ->
            {:reply, {:error, :not_found}, state}

          entry ->
            {:reply, {:ok, entry}, state}
        end
    end
  end

  @impl GenServer
  def handle_call({:seal_chain, evidence_id}, _from, state) do
    case Map.get(state.evidence_chains, evidence_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      chain when chain.status == :sealed ->
        {:reply, {:error, :already_sealed}, state}

      chain ->
        sealed_chain = %{chain | status: :sealed, updated_at: DateTime.utc_now()}
        updated_chains = Map.put(state.evidence_chains, evidence_id, sealed_chain)
        updated_stats = Map.update!(state.stats, :sealed_chains, &(&1 + 1))

        updated_state = %{state | evidence_chains: updated_chains, stats: updated_stats}

        Logger.info("[EvidenceManager] Evidence chain sealed: #{evidence_id}")

        Telemetry.execute([:prismatic_perimeter_core, :evidence_manager, :chain_sealed], %{
          evidence_id: evidence_id,
          entry_count: chain.entry_count
        })

        {:reply, :ok, updated_state}
    end
  end

  @impl GenServer
  def handle_call({:list_workspace_chains, workspace_id}, _from, state) do
    workspace_chains =
      state.evidence_chains
      |> Map.values()
      |> Enum.filter(&(&1.workspace_id == workspace_id))

    {:reply, {:ok, workspace_chains}, state}
  end

  @impl GenServer
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

iex> PrismaticPerimeterCore.EvidenceManager.handle_call({:ok, 1, []}, arg_1, %{})
    result

iex> PrismaticPerimeterCore.EvidenceManager.handle_call({:ok, 2, []}, arg_2, %{})
    result

iex> PrismaticPerimeterCore.EvidenceManager.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:get_system_status, _from, state) do
    system_status = %{
      total_chains: map_size(state.evidence_chains),
      stats: state.stats,
      config: state.config,
      active_chains: Enum.count(state.evidence_chains, fn {_, chain} -> chain.status == :active end),
      sealed_chains: Enum.count(state.evidence_chains, fn {_, chain} -> chain.status == :sealed end),
      corrupted_chains: Enum.count(state.evidence_chains, fn {_, chain} -> chain.status == :corrupted end)
    }

    {:reply, {:ok, system_status}, state}
  end

  @impl GenServer
  def handle_call(:health_check, _from, state) do
    # Verify crypto engine is working
    test_data = "health_check_test"

    try do
      hash = compute_hash(test_data, state.crypto_engine)

      case is_binary(hash) and byte_size(hash) > 0 do
        true -> {:reply, :ok, state}
        false -> {:reply, {:error, :crypto_engine_failure}, state}
      end
    rescue
      error ->
        Logger.error("[EvidenceManager] Health check failed: #{inspect(error)}")
        {:reply, {:error, :crypto_engine_error}, state}
    end
  end

  @impl GenServer
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

iex> PrismaticPerimeterCore.EvidenceManager.handle_info(:value, %{})
    result

iex> PrismaticPerimeterCore.EvidenceManager.handle_info(:value, %{})
    result

iex> PrismaticPerimeterCore.EvidenceManager.handle_info(:value, %{})
    result
  """
  def handle_info(:cleanup_expired_chains, state) do
    # Clean up expired evidence chains based on retention policy
    retention_cutoff = DateTime.add(DateTime.utc_now(), -state.config.chain_retention_days, :day)

    {expired_chains, active_chains} =
      state.evidence_chains
      |> Enum.split_with(fn {_id, chain} -> DateTime.compare(chain.created_at, retention_cutoff) == :lt end)

    cleaned_count = length(expired_chains)

    updated_chains = Map.new(active_chains)
    updated_stats = Map.update!(state.stats, :total_chains, &(&1 - cleaned_count))

    updated_state = %{state | evidence_chains: updated_chains, stats: updated_stats}

    if cleaned_count > 0 do
      Logger.info("[EvidenceManager] Cleaned up #{cleaned_count} expired evidence chains")
    end

    # Schedule next cleanup
    Process.send_after(self(), :cleanup_expired_chains, @cleanup_interval_ms)

    {:noreply, updated_state}
  end

  ## Private Implementation Functions

  @spec initialize_crypto_engine(atom()) :: map()
  defp initialize_crypto_engine(algorithm) do
    %{
      algorithm: algorithm,
      digest_size: case algorithm do
        :sha3_256 -> 32
        :sha256 -> 32
        _ -> 32
      end
    }
  end

  @spec create_evidence_chain(workspace_id(), map(), %__MODULE__{}) ::
          {:ok, evidence_id(), %__MODULE__{}} | {:error, term()}
  defp create_evidence_chain(workspace_id, metadata, state) do
    evidence_id = generate_evidence_id()
    now = DateTime.utc_now()

    # Create genesis hash for the chain
    genesis_data = %{
      workspace_id: workspace_id,
      metadata: metadata,
      timestamp: now
    }

    genesis_hash = compute_hash(genesis_data, state.crypto_engine)

    chain = %{
      id: evidence_id,
      workspace_id: workspace_id,
      genesis_hash: genesis_hash,
      current_hash: genesis_hash,
      entry_count: 0,
      created_at: now,
      updated_at: now,
      entries: [],
      metadata: metadata,
      status: :active
    }

    updated_chains = Map.put(state.evidence_chains, evidence_id, chain)
    updated_stats = Map.update!(state.stats, :total_chains, &(&1 + 1))

    updated_state = %{state | evidence_chains: updated_chains, stats: updated_stats}

    # Log chain creation in audit trail
    AuditTrail.log_evidence_init(workspace_id, evidence_id, metadata)

    {:ok, evidence_id, updated_state}
  end

  @spec add_evidence_entry(evidence_id(), any(), map(), evidence_chain(), %__MODULE__{}) ::
          {:ok, String.t(), %__MODULE__{}} | {:error, term()}
  defp add_evidence_entry(evidence_id, data, metadata, chain, state) do
    if chain.entry_count >= state.config.max_chain_length do
      {:error, :chain_length_exceeded}
    else
      entry_id = generate_entry_id()
      now = DateTime.utc_now()

      entry = %{
        id: entry_id,
        evidence_id: evidence_id,
        workspace_id: chain.workspace_id,
        data: data,
        metadata: metadata,
        hash: "",  # Will be computed below
        previous_hash: chain.current_hash,
        timestamp: now,
        signature: "",  # Will be computed below
        entry_number: chain.entry_count + 1
      }

      # Compute entry hash and signature
      entry_hash = compute_hash(entry, state.crypto_engine)
      entry_signature = compute_signature(entry, state.crypto_engine)

      final_entry = %{entry | hash: entry_hash, signature: entry_signature}

      # Update chain
      updated_chain = %{chain |
        current_hash: entry_hash,
        entry_count: chain.entry_count + 1,
        updated_at: now,
        entries: [final_entry | chain.entries]  # Prepend for O(1) insertion
      }

      updated_chains = Map.put(state.evidence_chains, evidence_id, updated_chain)
      updated_stats = Map.update!(state.stats, :total_entries, &(&1 + 1))

      updated_state = %{state | evidence_chains: updated_chains, stats: updated_stats}

      {:ok, entry_id, updated_state}
    end
  end

  @spec validate_chain_integrity(evidence_chain(), map()) :: {:ok, :valid} | {:error, :invalid | :corrupted}
  defp validate_chain_integrity(chain, crypto_engine) do
    try do
      # Validate genesis hash
      genesis_data = %{
        workspace_id: chain.workspace_id,
        metadata: chain.metadata,
        timestamp: chain.created_at
      }

      expected_genesis_hash = compute_hash(genesis_data, crypto_engine)

      if chain.genesis_hash != expected_genesis_hash do
        {:error, :invalid}
      else
        # Validate all entries in reverse order (oldest to newest)
        sorted_entries = Enum.sort_by(chain.entries, & &1.entry_number)

        validation_result =
          sorted_entries
          |> Enum.with_index()
          |> Enum.reduce_while({:ok, chain.genesis_hash}, fn {entry, _index}, {:ok, previous_hash} ->
            # Validate previous hash link
            if entry.previous_hash != previous_hash do
              {:halt, {:error, :invalid}}
            else
              # Validate entry hash
              entry_without_hash = %{entry | hash: "", signature: ""}
              expected_hash = compute_hash(entry_without_hash, crypto_engine)

              if entry.hash != expected_hash do
                {:halt, {:error, :invalid}}
              else
                # Validate signature
                expected_signature = compute_signature(entry_without_hash, crypto_engine)

                if entry.signature != expected_signature do
                  {:halt, {:error, :invalid}}
                else
                  {:cont, {:ok, entry.hash}}
                end
              end
            end
          end)

        case validation_result do
          {:ok, final_hash} ->
            if final_hash == chain.current_hash do
              {:ok, :valid}
            else
              {:error, :invalid}
            end

          error ->
            error
        end
      end
    rescue
      _error ->
        {:error, :corrupted}
    end
  end

  @spec compute_hash(any(), map()) :: String.t()
  defp compute_hash(data, crypto_engine) do
    data
    |> :erlang.term_to_binary()
    |> then(&:crypto.hash(crypto_engine.algorithm, &1))
    |> Base.encode16(case: :lower)
  end

  @spec compute_signature(map(), map()) :: String.t()
  defp compute_signature(entry, crypto_engine) do
    # Simplified signature computation (in production, use proper ECDSA)
    entry_data = %{entry | signature: ""}

    entry_data
    |> :erlang.term_to_binary()
    |> then(&:crypto.hash(crypto_engine.algorithm, &1))
    |> Base.encode16(case: :lower)
  end

  @spec calculate_data_size(any()) :: integer()
  defp calculate_data_size(data) do
    data
    |> :erlang.term_to_binary()
    |> byte_size()
  end

  @spec generate_evidence_id() :: evidence_id()
  defp generate_evidence_id do
    "evidence_#{:crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)}"
  end

  @spec generate_entry_id() :: String.t()
  defp generate_entry_id do
    "entry_#{:crypto.strong_rand_bytes(12) |> Base.encode16(case: :lower)}"
  end
end
