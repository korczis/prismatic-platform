defmodule PrismaticHydra.Change.Detector do
  @moduledoc """
  Change detection and classification engine.

  Compares current adapter results against previously stored fingerprints
  to detect and classify changes. Maintains a fingerprint store in ETS
  for fast concurrent access.

  ## Change Classifications

  - `:new` - First time this adapter+entity combination is seen
  - `:modified` - Data has changed since last observation
  - `:confirmed` - Data is identical to last observation (no change)
  - `:error` - Adapter returned an error (previous data retained)
  - `:removed` - Entity was present before but not in current results

  ## Usage

      # Detect changes for a single result
      {:ok, change} = Detector.detect("czech_ares", "entity_123", current_data)
      # => %{classification: :modified, previous_fingerprint: "abc...", current_fingerprint: "def..."}

      # Detect changes for a batch
      changes = Detector.detect_batch("czech_ares", results)
  """

  use GenServer

  alias PrismaticHydra.Change.Fingerprint

  @table_name :prismatic_hydra_fingerprints

  @type classification :: :new | :modified | :confirmed | :error | :removed

  @type change_record :: %{
          adapter_key: String.t(),
          entity_key: String.t(),
          classification: classification(),
          previous_fingerprint: String.t() | nil,
          current_fingerprint: String.t() | nil,
          detected_at: DateTime.t(),
          metadata: map()
        }

  # -- Public API --

  @doc """
  Starts the change detector GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Detects changes for a single adapter result.

  Returns a change record describing what changed.
  """
  @spec detect(String.t(), String.t(), term()) :: {:ok, change_record()}
  def detect(adapter_key, entity_key, current_data)
      when is_binary(adapter_key) and is_binary(entity_key) do
    current_fp = Fingerprint.generate(current_data)
    composite_key = build_key(adapter_key, entity_key)

    case lookup_fingerprint(composite_key) do
      nil ->
        store_fingerprint(composite_key, current_fp)

        {:ok,
         build_change_record(adapter_key, entity_key, :new, nil, current_fp)}

      {^current_fp, _stored_at} ->
        {:ok,
         build_change_record(adapter_key, entity_key, :confirmed, current_fp, current_fp)}

      {previous_fp, _stored_at} ->
        store_fingerprint(composite_key, current_fp)

        {:ok,
         build_change_record(adapter_key, entity_key, :modified, previous_fp, current_fp)}
    end
  end

  @doc """
  Records an error for an adapter+entity combination.

  Does not update the stored fingerprint, preserving the last known good state.
  """
  @spec record_error(String.t(), String.t(), term()) :: {:ok, change_record()}
  def record_error(adapter_key, entity_key, error_metadata \\ %{})
      when is_binary(adapter_key) and is_binary(entity_key) do
    composite_key = build_key(adapter_key, entity_key)

    previous_fp =
      case lookup_fingerprint(composite_key) do
        {fp, _stored_at} -> fp
        nil -> nil
      end

    {:ok,
     build_change_record(adapter_key, entity_key, :error, previous_fp, nil, error_metadata)}
  end

  @doc """
  Detects changes for a batch of results from a single adapter.

  Each result must be a tuple of `{entity_key, data}`.
  """
  @spec detect_batch(String.t(), [{String.t(), term()}]) :: [change_record()]
  def detect_batch(adapter_key, results) when is_binary(adapter_key) and is_list(results) do
    Enum.map(results, fn {entity_key, data} ->
      {:ok, change} = detect(adapter_key, entity_key, data)
      change
    end)
  end

  @doc """
  Returns the stored fingerprint for a given adapter+entity combination.
  """
  @spec get_fingerprint(String.t(), String.t()) :: {:ok, String.t()} | {:error, :not_found}
  def get_fingerprint(adapter_key, entity_key)
      when is_binary(adapter_key) and is_binary(entity_key) do
    composite_key = build_key(adapter_key, entity_key)

    case lookup_fingerprint(composite_key) do
      {fp, _stored_at} -> {:ok, fp}
      nil -> {:error, :not_found}
    end
  end

  @doc """
  Returns statistics about the fingerprint store.
  """
  @spec stats() :: map()
  def stats do
    %{
      total_fingerprints: :ets.info(@table_name, :size),
      table: @table_name,
      memory_bytes: :ets.info(@table_name, :memory) * :erlang.system_info(:wordsize)
    }
  end

  @doc """
  Clears all stored fingerprints.
  """
  @spec clear() :: :ok
  def clear do
    GenServer.call(__MODULE__, :clear)
  end

  # -- GenServer Callbacks --

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    table =
      :ets.new(@table_name, [
        :named_table,
        :set,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])

    emit_telemetry(:detector_started, %{})
    {:ok, %{table: table}}
  end

  @impl true
  @spec handle_call(term(), GenServer.from(), map()) :: {:reply, term(), map()}
  def handle_call(:clear, _from, state) do
    :ets.delete_all_objects(@table_name)
    emit_telemetry(:detector_cleared, %{})
    {:reply, :ok, state}
  end

  # -- Private Functions --

  @spec build_key(String.t(), String.t()) :: String.t()
  defp build_key(adapter_key, entity_key) do
    "#{adapter_key}:#{entity_key}"
  end

  @spec lookup_fingerprint(String.t()) :: {String.t(), DateTime.t()} | nil
  defp lookup_fingerprint(composite_key) do
    case :ets.lookup(@table_name, composite_key) do
      [{^composite_key, fingerprint, stored_at}] -> {fingerprint, stored_at}
      [] -> nil
    end
  end

  @spec store_fingerprint(String.t(), String.t()) :: true
  defp store_fingerprint(composite_key, fingerprint) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    :ets.insert(@table_name, {composite_key, fingerprint, now})
  end

  @spec build_change_record(String.t(), String.t(), classification(), String.t() | nil, String.t() | nil, map()) ::
          change_record()
  defp build_change_record(adapter_key, entity_key, classification, previous_fp, current_fp, metadata \\ %{}) do
    %{
      adapter_key: adapter_key,
      entity_key: entity_key,
      classification: classification,
      previous_fingerprint: previous_fp,
      current_fingerprint: current_fp,
      detected_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: metadata
    }
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_hydra, :change_detector, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end
