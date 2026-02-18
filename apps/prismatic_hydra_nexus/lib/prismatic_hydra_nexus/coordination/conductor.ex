defmodule PrismaticHydraNexus.Coordination.Conductor do
  @moduledoc """
  Orchestrates the data flow between Hydra (intelligence pipeline) and
  Nexus (entity resolution).

  The Conductor is responsible for:

  - Accepting raw adapter output from Hydra
  - Routing data through the EntityEmitter for transformation
  - Ensuring entities are stored in the Nexus entity store
  - Tracking pipeline metrics (entities processed, errors, latency)
  - Managing pipeline health and backpressure

  ## Metrics Tracked

  - `entities_emitted` - Total entities created/updated
  - `errors` - Total processing errors
  - `adapters_processed` - Distinct adapters that produced output
  - `last_activity` - Timestamp of last pipeline activity
  """

  use GenServer

  @type metrics :: %{
          entities_emitted: non_neg_integer(),
          errors: non_neg_integer(),
          adapters_processed: non_neg_integer(),
          last_activity: DateTime.t() | nil,
          started_at: DateTime.t()
        }

  @type state :: %{
          metrics: metrics(),
          processed_adapters: MapSet.t(String.t())
        }

  # -- Public API --

  @doc """
  Starts the Conductor GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Processes raw adapter output through the coordination pipeline.

  Accepts output from an adapter, transforms it into canonical entities,
  and stores them in the Nexus entity store.

  ## Parameters

  - `adapter_name` - Name of the source adapter
  - `category` - Adapter category
  - `raw_data` - Raw data from the adapter

  ## Returns

  - `{:ok, entity_count}` on success
  - `{:error, reason}` on failure
  """
  @spec process_adapter_output(String.t(), atom(), map()) ::
          {:ok, non_neg_integer()} | {:error, term()}
  def process_adapter_output(adapter_name, category, raw_data)
      when is_binary(adapter_name) and is_atom(category) and is_map(raw_data) do
    GenServer.call(__MODULE__, {:process, adapter_name, category, raw_data})
  end

  @doc """
  Returns current pipeline metrics.
  """
  @spec metrics() :: metrics()
  def metrics do
    GenServer.call(__MODULE__, :metrics)
  end

  @doc """
  Resets pipeline metrics.
  """
  @spec reset_metrics() :: :ok
  def reset_metrics do
    GenServer.call(__MODULE__, :reset_metrics)
  end

  # -- GenServer Callbacks --

  @impl true
  @spec init(keyword()) :: {:ok, state()}
  def init(_opts) do
    state = %{
      metrics: initial_metrics(),
      processed_adapters: MapSet.new()
    }

    emit_telemetry(:conductor_started, %{})
    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), GenServer.from(), state()) :: {:reply, term(), state()}
  def handle_call({:process, adapter_name, category, raw_data}, _from, state) do
    case PrismaticHydraNexus.Coordination.EntityEmitter.emit(
           adapter_name,
           category,
           raw_data
         ) do
      {:ok, entities} ->
        entity_count = length(entities)

        new_state =
          state
          |> update_metrics(:entities_emitted, entity_count)
          |> update_metrics(:adapters_processed, adapter_name)
          |> update_last_activity()

        emit_telemetry(:output_processed, %{
          adapter: adapter_name,
          category: category,
          entity_count: entity_count
        })

        {:reply, {:ok, entity_count}, new_state}

      {:error, reason} = error ->
        new_state =
          state
          |> update_metrics(:errors, 1)
          |> update_last_activity()

        emit_telemetry(:processing_error, %{
          adapter: adapter_name,
          category: category,
          reason: reason
        })

        {:reply, error, new_state}
    end
  end

  def handle_call(:metrics, _from, state) do
    metrics = %{
      state.metrics
      | adapters_processed: MapSet.size(state.processed_adapters)
    }

    {:reply, metrics, state}
  end

  def handle_call(:reset_metrics, _from, state) do
    new_state = %{
      state
      | metrics: initial_metrics(),
        processed_adapters: MapSet.new()
    }

    {:reply, :ok, new_state}
  end

  # -- Private Functions --

  @spec initial_metrics() :: metrics()
  defp initial_metrics do
    %{
      entities_emitted: 0,
      errors: 0,
      adapters_processed: 0,
      last_activity: nil,
      started_at: DateTime.utc_now()
    }
  end

  @spec update_metrics(state(), :entities_emitted, non_neg_integer()) :: state()
  defp update_metrics(state, :entities_emitted, count) do
    put_in(state, [:metrics, :entities_emitted], state.metrics.entities_emitted + count)
  end

  @spec update_metrics(state(), :errors, non_neg_integer()) :: state()
  defp update_metrics(state, :errors, count) do
    put_in(state, [:metrics, :errors], state.metrics.errors + count)
  end

  @spec update_metrics(state(), :adapters_processed, String.t()) :: state()
  defp update_metrics(state, :adapters_processed, adapter_name) do
    %{state | processed_adapters: MapSet.put(state.processed_adapters, adapter_name)}
  end

  @spec update_last_activity(state()) :: state()
  defp update_last_activity(state) do
    put_in(state, [:metrics, :last_activity], DateTime.utc_now())
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_hydra_nexus, :conductor, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end
