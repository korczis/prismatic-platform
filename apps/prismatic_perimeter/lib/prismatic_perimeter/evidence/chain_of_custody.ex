defmodule PrismaticPerimeter.Evidence.ChainOfCustody do
  @moduledoc """
  Chain of Custody tracking for evidence integrity and legal compliance.

  Implements an immutable, cryptographically-linked chain of custody records
  for all evidence operations. Each entry is hashed and linked to the previous
  entry, creating an auditable trail for legal proceedings.

  ## Compliance

  Designed for compliance with:
  - NIS2 Directive audit requirements
  - Czech ZKB 264/2025 Sb. evidence handling
  - GDPR data processing records
  - Court-admissible evidence standards

  ## Chain Structure

  Each custody entry contains:
  - Unique entry ID
  - Evidence ID reference
  - Action performed
  - Actor (user/system) who performed action
  - Timestamp
  - Hash of entry
  - Previous entry hash (creating the chain)
  - Optional signature
  - Optional metadata

  ## Usage

      # Record an action
      :ok = ChainOfCustody.record_action(evidence_id, :collected, "system", %{})

      # Get chain for evidence
      chain = ChainOfCustody.get_chain(evidence_id)

      # Verify chain integrity
      true = ChainOfCustody.verify_chain(evidence_id)
  """

  use GenServer
  require Logger

  alias PrismaticPerimeter.Evidence.Types

  @type state :: %{
          chains: %{Types.evidence_id() => [Types.custody_entry()]},
          entry_count: non_neg_integer()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Chain of Custody tracker.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Records an action in the chain of custody.
  """
  @spec record_action(Types.evidence_id(), Types.custody_action(), String.t(), map()) ::
          :ok | {:error, term()}
  def record_action(evidence_id, action, actor, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:record_action, evidence_id, action, actor, metadata}, 5_000)
  end

  @doc """
  Gets the complete chain of custody for an evidence item.
  """
  @spec get_chain(Types.evidence_id()) :: [Types.custody_entry()]
  def get_chain(evidence_id) do
    GenServer.call(__MODULE__, {:get_chain, evidence_id}, 5_000)
  end

  @doc """
  Verifies the integrity of a chain of custody.
  """
  @spec verify_chain(Types.evidence_id()) :: boolean()
  def verify_chain(evidence_id) do
    GenServer.call(__MODULE__, {:verify_chain, evidence_id}, 5_000)
  end

  @doc """
  Gets the last entry in a chain.
  """
  @spec get_last_entry(Types.evidence_id()) :: Types.custody_entry() | nil
  def get_last_entry(evidence_id) do
    GenServer.call(__MODULE__, {:get_last_entry, evidence_id}, 5_000)
  end

  @doc """
  Returns statistics about the custody tracking.
  """
  @spec stats() :: {:ok, map()}
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  @doc """
  Health check for the Chain of Custody tracker.
  """
  @spec health_check() :: :ok
  def health_check do
    GenServer.call(__MODULE__, :health_check, 5_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl GenServer
  def init(_opts) do
    Logger.info("[ChainOfCustody] Starting chain of custody tracker")

    state = %{
      chains: %{},
      entry_count: 0
    }

    :telemetry.execute(
      [:prismatic_perimeter, :evidence, :custody, :start],
      %{timestamp: System.system_time()},
      %{}
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:record_action, evidence_id, action, actor, metadata}, _from, state) do
    if Types.valid_custody_action?(action) do
      {entry, new_state} = do_record_action(evidence_id, action, actor, metadata, state)

      :telemetry.execute(
        [:prismatic_perimeter, :evidence, :custody, :action],
        %{count: 1},
        %{action: action, evidence_id: evidence_id}
      )

      Logger.debug("[ChainOfCustody] Recorded #{action} for #{evidence_id} by #{actor}")
      {:reply, {:ok, entry}, new_state}
    else
      {:reply, {:error, :invalid_action}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_chain, evidence_id}, _from, state) do
    chain = Map.get(state.chains, evidence_id, [])
    {:reply, Enum.reverse(chain), state}
  end

  @impl GenServer
  def handle_call({:verify_chain, evidence_id}, _from, state) do
    chain = Map.get(state.chains, evidence_id, [])
    valid = do_verify_chain(Enum.reverse(chain))
    {:reply, valid, state}
  end

  @impl GenServer
  def handle_call({:get_last_entry, evidence_id}, _from, state) do
    entry =
      case Map.get(state.chains, evidence_id) do
        nil -> nil
        [] -> nil
        [head | _] -> head
      end

    {:reply, entry, state}
  end

  @impl GenServer
  def handle_call(:stats, _from, state) do
    stats = %{
      total_chains: map_size(state.chains),
      total_entries: state.entry_count,
      avg_chain_length:
        if map_size(state.chains) > 0 do
          state.entry_count / map_size(state.chains)
        else
          0.0
        end
    }

    {:reply, {:ok, stats}, state}
  end

  @impl GenServer
  def handle_call(:health_check, _from, state) do
    {:reply, :ok, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp do_record_action(evidence_id, action, actor, metadata, state) do
    existing_chain = Map.get(state.chains, evidence_id, [])

    previous_hash =
      case existing_chain do
        [] -> nil
        [last | _] -> last.hash
      end

    entry_id = generate_entry_id()
    now = DateTime.utc_now()

    entry_data = %{
      id: entry_id,
      evidence_id: evidence_id,
      action: action,
      actor: actor,
      timestamp: now,
      previous_hash: previous_hash,
      metadata: metadata
    }

    hash = compute_entry_hash(entry_data)
    entry = Map.put(entry_data, :hash, hash)

    new_chain = [entry | existing_chain]
    new_chains = Map.put(state.chains, evidence_id, new_chain)
    new_state = %{state | chains: new_chains, entry_count: state.entry_count + 1}

    {entry, new_state}
  end

  defp do_verify_chain([]), do: true
  defp do_verify_chain([_single]), do: true

  defp do_verify_chain([first | rest]) do
    verify_chain_links(first, rest)
  end

  defp verify_chain_links(_current, []), do: true

  defp verify_chain_links(current, [next | rest]) do
    # Verify the next entry's previous_hash matches the current entry's hash
    # (walking chronologically: current came before next)
    if next.previous_hash == current.hash do
      # Also verify the hash of the current entry is valid
      expected_hash = compute_entry_hash(Map.delete(current, :hash))

      if expected_hash == current.hash do
        verify_chain_links(next, rest)
      else
        false
      end
    else
      false
    end
  end

  defp generate_entry_id do
    "coc_" <> (:crypto.strong_rand_bytes(12) |> Base.encode16(case: :lower))
  end

  defp compute_entry_hash(entry) do
    # Create a deterministic representation for hashing
    hashable = %{
      id: entry.id,
      evidence_id: entry.evidence_id,
      action: entry.action,
      actor: entry.actor,
      timestamp: DateTime.to_iso8601(entry.timestamp),
      previous_hash: entry.previous_hash
    }

    hashable
    |> :erlang.term_to_binary()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end
end
