defmodule PrismaticHydraNexus.Resolution.Dispatcher do
  @moduledoc """
  Routes Hydra change events to the entity resolution engine.

  The Dispatcher transforms raw Hydra change events into entity resolution
  requests. It handles:

  - Event-to-entity transformation
  - Batch accumulation for efficient processing
  - Resolution engine invocation
  - Result tracking and metrics
  - Error handling with retry logic

  ## Dispatch Flow

  ```
  Hydra Change Event
      |
      v
  Dispatcher.dispatch/1
      |
      v
  Transform to Canonical Entity
      |
      v
  Resolution Engine.resolve/1
      |
      v
  Track Result
  ```
  """

  use GenServer

  alias PrismaticHydraNexus.Coordination.EntityEmitter
  alias PrismaticNexus.Entity.Canonical
  alias PrismaticNexus.Entity.Evidence
  alias PrismaticNexus.Resolution.Engine

  @type dispatch_result :: :ok | {:error, term()}

  @type state :: %{
          dispatched: non_neg_integer(),
          resolved: non_neg_integer(),
          created: non_neg_integer(),
          merged: non_neg_integer(),
          errors: non_neg_integer(),
          started_at: DateTime.t()
        }

  # -- Public API --

  @doc """
  Starts the dispatcher GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Dispatches a Hydra change event for entity resolution.
  """
  @spec dispatch(map()) :: dispatch_result()
  def dispatch(event) when is_map(event) do
    GenServer.call(__MODULE__, {:dispatch, event})
  end

  @doc """
  Dispatches a batch of events.
  """
  @spec dispatch_batch([map()]) :: {:ok, non_neg_integer()}
  def dispatch_batch(events) when is_list(events) do
    GenServer.call(__MODULE__, {:dispatch_batch, events}, 60_000)
  end

  @doc """
  Returns dispatcher metrics.
  """
  @spec metrics() :: map()
  def metrics do
    GenServer.call(__MODULE__, :metrics)
  end

  @doc """
  Resets dispatcher metrics.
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
      dispatched: 0,
      resolved: 0,
      created: 0,
      merged: 0,
      errors: 0,
      started_at: DateTime.utc_now()
    }

    emit_telemetry(:dispatcher_started, %{})
    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), GenServer.from(), state()) :: {:reply, term(), state()}
  def handle_call({:dispatch, event}, _from, state) do
    case do_dispatch(event) do
      {:ok, result} ->
        new_state = track_result(state, result)
        {:reply, :ok, new_state}

      {:error, reason} ->
        new_state = %{state | errors: state.errors + 1}

        emit_telemetry(:dispatch_error, %{reason: reason})
        {:reply, {:error, reason}, new_state}
    end
  end

  def handle_call({:dispatch_batch, events}, _from, state) do
    {count, final_state} =
      Enum.reduce(events, {0, state}, fn event, {acc_count, acc_state} ->
        case do_dispatch(event) do
          {:ok, result} ->
            {acc_count + 1, track_result(acc_state, result)}

          {:error, _reason} ->
            {acc_count, %{acc_state | errors: acc_state.errors + 1}}
        end
      end)

    {:reply, {:ok, count}, final_state}
  end

  def handle_call(:metrics, _from, state) do
    metrics = %{
      dispatched: state.dispatched,
      resolved: state.resolved,
      created: state.created,
      merged: state.merged,
      errors: state.errors,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second)
    }

    {:reply, metrics, state}
  end

  def handle_call(:reset_metrics, _from, state) do
    new_state = %{
      state
      | dispatched: 0,
        resolved: 0,
        created: 0,
        merged: 0,
        errors: 0
    }

    {:reply, :ok, new_state}
  end

  # -- Private Functions --

  @spec do_dispatch(map()) :: {:ok, map()} | {:error, term()}
  defp do_dispatch(%{payload: payload, metadata: metadata} = _event) do
    adapter_key = Map.get(payload, :adapter_key) || Map.get(metadata, :adapter_key, "unknown")
    category = extract_category(adapter_key)
    data = Map.get(payload, :data, payload)

    # Transform event data into a canonical entity
    case build_entity_from_event(adapter_key, category, data) do
      {:ok, entity} ->
        # Route to resolution engine
        case Engine.resolve(entity) do
          {:ok, result} ->
            emit_telemetry(:event_resolved, %{
              entity_id: result.entity.id,
              action: result.action,
              adapter_key: adapter_key
            })

            {:ok, result}

          {:error, reason} ->
            {:error, {:resolution_failed, reason}}
        end

      {:error, reason} ->
        {:error, {:entity_build_failed, reason}}
    end
  end

  defp do_dispatch(_event) do
    {:error, :invalid_event_format}
  end

  @spec build_entity_from_event(String.t(), atom(), map()) ::
          {:ok, Canonical.t()} | {:error, term()}
  defp build_entity_from_event(adapter_key, category, data) do
    entity_type = detect_entity_type(category, data)
    name = extract_name(data)
    identifiers = extract_identifiers(category, data)

    evidence =
      Evidence.new(
        source_adapter: adapter_key,
        source_category: category,
        confidence: confidence_for_category(category),
        raw_data: data
      )

    Canonical.new(entity_type, name, identifiers, evidence: [evidence])
  end

  @spec detect_entity_type(atom(), map()) :: Canonical.entity_type()
  defp detect_entity_type(:czech, data) do
    cond do
      has_key?(data, :ico) -> :company
      has_key?(data, :jmeno) -> :person
      true -> :company
    end
  end

  defp detect_entity_type(:sanctions, _data), do: :person
  defp detect_entity_type(:eu, _data), do: :company
  defp detect_entity_type(:uk, _data), do: :company
  defp detect_entity_type(:us, _data), do: :company

  defp detect_entity_type(:global, data) do
    cond do
      has_key?(data, :domain) -> :domain
      has_key?(data, :ip) -> :ip_address
      has_key?(data, :email) -> :email
      true -> :organization
    end
  end

  defp detect_entity_type(_category, _data), do: :organization

  @spec extract_name(map()) :: String.t()
  defp extract_name(data) do
    name_keys = [:name, "name", :nazev, "nazev", :canonical_name, "canonical_name",
                 :jmeno, "jmeno", :domain, "domain", :email, "email", :ip, "ip"]

    Enum.find_value(name_keys, "Unknown Entity", fn key ->
      case Map.get(data, key) do
        nil -> nil
        "" -> nil
        value when is_binary(value) -> value
        _ -> nil
      end
    end)
  end

  @spec extract_identifiers(atom(), map()) :: map()
  defp extract_identifiers(:czech, data) do
    extract_keys(data, [:ico, "ico", :dic, "dic"])
  end

  defp extract_identifiers(_category, data) do
    extract_keys(data, [:id, "id", :domain, "domain", :ip, "ip", :email, "email",
                        :company_number, "company_number", :cik, "cik"])
  end

  @spec extract_keys(map(), [atom() | String.t()]) :: map()
  defp extract_keys(data, keys) do
    found =
      Enum.reduce(keys, %{}, fn key, acc ->
        case Map.get(data, key) do
          nil -> acc
          value -> Map.put(acc, normalize_key(key), value)
        end
      end)

    if map_size(found) == 0 do
      %{raw_hash: :erlang.phash2(data)}
    else
      found
    end
  end

  @spec has_key?(map(), atom()) :: boolean()
  defp has_key?(data, key) do
    Map.has_key?(data, key) or Map.has_key?(data, to_string(key))
  end

  @spec normalize_key(atom() | String.t()) :: atom()
  defp normalize_key(key) when is_atom(key), do: key
  defp normalize_key(key) when is_binary(key), do: String.to_atom(key)

  @spec confidence_for_category(atom()) :: float()
  defp confidence_for_category(:czech), do: 0.95
  defp confidence_for_category(:sanctions), do: 0.98
  defp confidence_for_category(:eu), do: 0.90
  defp confidence_for_category(:uk), do: 0.90
  defp confidence_for_category(:us), do: 0.90
  defp confidence_for_category(:global), do: 0.75
  defp confidence_for_category(:universal), do: 0.70
  defp confidence_for_category(_), do: 0.50

  @spec extract_category(String.t()) :: atom()
  defp extract_category(adapter_key) when is_binary(adapter_key) do
    case String.split(adapter_key, "_", parts: 2) do
      [category | _] -> String.to_atom(category)
      _ -> :unknown
    end
  rescue
    _ -> :unknown
  end

  @spec track_result(state(), map()) :: state()
  defp track_result(state, %{action: action}) do
    state
    |> Map.update!(:dispatched, &(&1 + 1))
    |> Map.update!(:resolved, &(&1 + 1))
    |> then(fn s ->
      case action do
        :created -> %{s | created: s.created + 1}
        :merged -> %{s | merged: s.merged + 1}
        :updated -> s
        _ -> s
      end
    end)
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_hydra_nexus, :dispatcher, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end
