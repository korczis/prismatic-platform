defmodule Prismatic3NL.L2Learning.Core.ModelRegistry do
  @moduledoc """
  Registry for managing trained models and their versions.

  Provides model registration, versioning, hot-swapping, and lifecycle management.

  ## Features

  - Model registration and lookup
  - Version management with history
  - Hot-swapping for zero-downtime updates
  - Memory-efficient model caching
  - Persistence integration

  ## Usage

      # Register a new model
      {:ok, model_id} = ModelRegistry.register(model, params, opts)

      # Get model for inference
      {:ok, {model, params}} = ModelRegistry.get(model_id)

      # Hot-swap to new version
      :ok = ModelRegistry.hot_swap(model_id, new_params)

  """

  use GenServer

  alias Prismatic3NL.L2Learning.Core.Types

  require Logger

  @type state :: %{
          models: %{Types.model_id() => model_entry()},
          versions: %{Types.model_id() => [version_entry()]},
          active_versions: %{Types.model_id() => Types.model_version()},
          cache_config: cache_config()
        }

  @type model_entry :: %{
          model: term(),
          params: term(),
          version: Types.model_version(),
          type: Types.model_type(),
          created_at: DateTime.t(),
          last_accessed: DateTime.t(),
          access_count: non_neg_integer(),
          metadata: map()
        }

  @type version_entry :: %{
          version: Types.model_version(),
          params: term(),
          created_at: DateTime.t(),
          metrics: map() | nil
        }

  @type cache_config :: %{
          max_models: pos_integer(),
          eviction_policy: :lru | :lfu | :fifo,
          ttl: pos_integer() | nil
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the model registry.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Register a new model with its trained parameters.

  ## Options

  - `:model_id` - Custom model ID (auto-generated if not provided)
  - `:type` - Model type (default: :custom)
  - `:metadata` - Additional metadata
  - `:persist` - Persist to storage (default: false)

  ## Examples

      {:ok, model_id} = ModelRegistry.register(model, params,
        type: :classifier,
        metadata: %{dataset: "mnist"}
      )

  """
  @spec register(term(), term(), keyword()) :: {:ok, Types.model_id()} | {:error, term()}
  def register(model, params, opts \\ []) do
    GenServer.call(__MODULE__, {:register, model, params, opts}, 5_000)
  end

  @doc """
  Get a registered model and its parameters.

  ## Options

  - `:version` - Specific version to retrieve (default: active version)

  ## Examples

      {:ok, {model, params}} = ModelRegistry.get("classifier_123")

  """
  @spec get(Types.model_id(), keyword()) :: {:ok, {term(), term()}} | {:error, :not_found}
  def get(model_id, opts \\ []) do
    GenServer.call(__MODULE__, {:get, model_id, opts}, 5_000)
  end

  @doc """
  Get model version information.
  """
  @spec get_version(Types.model_id()) :: {:ok, Types.model_version()} | {:error, :not_found}
  def get_version(model_id) do
    GenServer.call(__MODULE__, {:get_version, model_id}, 5_000)
  end

  @doc """
  List all version history for a model.
  """
  @spec list_versions(Types.model_id()) :: {:ok, [version_entry()]} | {:error, :not_found}
  def list_versions(model_id) do
    GenServer.call(__MODULE__, {:list_versions, model_id}, 5_000)
  end

  @doc """
  Update model parameters with a new version.

  ## Options

  - `:metrics` - Training metrics for this version
  - `:activate` - Immediately activate this version (default: true)

  """
  @spec update(Types.model_id(), term(), keyword()) :: {:ok, Types.model_version()} | {:error, term()}
  def update(model_id, new_params, opts \\ []) do
    GenServer.call(__MODULE__, {:update, model_id, new_params, opts}, 5_000)
  end

  @doc """
  Hot-swap to a new model version with zero downtime.

  Atomically switches the active version while ensuring no in-flight
  predictions are affected.
  """
  @spec hot_swap(Types.model_id(), Types.model_id()) :: :ok | {:error, term()}
  def hot_swap(old_model_id, new_model_id) do
    GenServer.call(__MODULE__, {:hot_swap, old_model_id, new_model_id}, 5_000)
  end

  @doc """
  Activate a specific version of a model.
  """
  @spec activate_version(Types.model_id(), Types.model_version()) :: :ok | {:error, term()}
  def activate_version(model_id, version) do
    GenServer.call(__MODULE__, {:activate_version, model_id, version}, 5_000)
  end

  @doc """
  Unregister a model.
  """
  @spec unregister(Types.model_id()) :: :ok | {:error, :not_found}
  def unregister(model_id) do
    GenServer.call(__MODULE__, {:unregister, model_id}, 5_000)
  end

  @doc """
  List all registered models.

  ## Options

  - `:type` - Filter by model type
  - `:limit` - Maximum number of results

  """
  @spec list(keyword()) :: [map()]
  def list(opts \\ []) do
    GenServer.call(__MODULE__, {:list, opts}, 5_000)
  end

  @doc """
  Get registry statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  @doc """
  Clear all models from registry.
  """
  @spec clear() :: :ok
  def clear do
    GenServer.call(__MODULE__, :clear, 5_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    cache_config = %{
      max_models: Keyword.get(opts, :max_models, 100),
      eviction_policy: Keyword.get(opts, :eviction_policy, :lru),
      ttl: Keyword.get(opts, :ttl, nil)
    }

    state = %{
      models: %{},
      versions: %{},
      active_versions: %{},
      cache_config: cache_config
    }

    Logger.info("[ModelRegistry] Started with max_models=#{cache_config.max_models}")

    {:ok, state}
  end

  @impl true
  def handle_call({:register, model, params, opts}, _from, state) do
    model_type = Keyword.get(opts, :type, :custom)
    model_id = Keyword.get(opts, :model_id, Types.generate_model_id(model_type))
    metadata = Keyword.get(opts, :metadata, %{})
    version = Types.generate_version()
    now = DateTime.utc_now()

    if Map.has_key?(state.models, model_id) do
      {:reply, {:error, :model_already_exists}, state}
    else
      entry = %{
        model: model,
        params: params,
        version: version,
        type: model_type,
        created_at: now,
        last_accessed: now,
        access_count: 0,
        metadata: metadata
      }

      version_entry = %{
        version: version,
        params: params,
        created_at: now,
        metrics: Keyword.get(opts, :metrics)
      }

      new_state =
        state
        |> put_in([:models, model_id], entry)
        |> put_in([:versions, model_id], [version_entry])
        |> put_in([:active_versions, model_id], version)
        |> maybe_evict()

      emit_telemetry(:register, %{model_id: model_id, type: model_type})

      {:reply, {:ok, model_id}, new_state}
    end
  end

  @impl true
  def handle_call({:get, model_id, opts}, _from, state) do
    case Map.fetch(state.models, model_id) do
      {:ok, entry} ->
        version = Keyword.get(opts, :version, state.active_versions[model_id])
        params = get_params_for_version(state, model_id, version)

        # Update access tracking
        updated_entry = %{
          entry
          | last_accessed: DateTime.utc_now(),
            access_count: entry.access_count + 1
        }

        new_state = put_in(state, [:models, model_id], updated_entry)

        {:reply, {:ok, {entry.model, params}}, new_state}

      :error ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:get_version, model_id}, _from, state) do
    case Map.fetch(state.active_versions, model_id) do
      {:ok, version} -> {:reply, {:ok, version}, state}
      :error -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:list_versions, model_id}, _from, state) do
    case Map.fetch(state.versions, model_id) do
      {:ok, versions} -> {:reply, {:ok, versions}, state}
      :error -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:update, model_id, new_params, opts}, _from, state) do
    case Map.fetch(state.models, model_id) do
      {:ok, entry} ->
        version = Types.generate_version()
        now = DateTime.utc_now()
        activate = Keyword.get(opts, :activate, true)

        version_entry = %{
          version: version,
          params: new_params,
          created_at: now,
          metrics: Keyword.get(opts, :metrics)
        }

        new_versions = [version_entry | Map.get(state.versions, model_id, [])]

        new_state =
          state
          |> put_in([:versions, model_id], new_versions)
          |> then(fn s ->
            if activate do
              updated_entry = %{entry | params: new_params, version: version}

              s
              |> put_in([:models, model_id], updated_entry)
              |> put_in([:active_versions, model_id], version)
            else
              s
            end
          end)

        emit_telemetry(:update, %{model_id: model_id, version: version})

        {:reply, {:ok, version}, new_state}

      :error ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:hot_swap, old_model_id, new_model_id}, _from, state) do
    with {:ok, old_entry} <- Map.fetch(state.models, old_model_id),
         {:ok, new_entry} <- Map.fetch(state.models, new_model_id) do
      # Atomic swap - update the old model to point to new params
      swapped_entry = %{
        old_entry
        | params: new_entry.params,
          version: new_entry.version
      }

      new_state =
        state
        |> put_in([:models, old_model_id], swapped_entry)
        |> put_in([:active_versions, old_model_id], new_entry.version)

      emit_telemetry(:hot_swap, %{
        old_model_id: old_model_id,
        new_model_id: new_model_id
      })

      {:reply, :ok, new_state}
    else
      :error -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:activate_version, model_id, version}, _from, state) do
    with {:ok, versions} <- Map.fetch(state.versions, model_id),
         {:ok, version_entry} <- find_version(versions, version),
         {:ok, entry} <- Map.fetch(state.models, model_id) do
      updated_entry = %{entry | params: version_entry.params, version: version}

      new_state =
        state
        |> put_in([:models, model_id], updated_entry)
        |> put_in([:active_versions, model_id], version)

      {:reply, :ok, new_state}
    else
      :error -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:unregister, model_id}, _from, state) do
    if Map.has_key?(state.models, model_id) do
      new_state =
        state
        |> update_in([:models], &Map.delete(&1, model_id))
        |> update_in([:versions], &Map.delete(&1, model_id))
        |> update_in([:active_versions], &Map.delete(&1, model_id))

      emit_telemetry(:unregister, %{model_id: model_id})

      {:reply, :ok, new_state}
    else
      {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:list, opts}, _from, state) do
    type_filter = Keyword.get(opts, :type)
    limit = Keyword.get(opts, :limit, 100)

    models =
      state.models
      |> Enum.map(fn {id, entry} ->
        %{
          id: id,
          type: entry.type,
          version: entry.version,
          created_at: entry.created_at,
          last_accessed: entry.last_accessed,
          access_count: entry.access_count
        }
      end)
      |> then(fn models ->
        if type_filter do
          Enum.filter(models, &(&1.type == type_filter))
        else
          models
        end
      end)
      |> Enum.take(limit)

    {:reply, models, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      total_models: map_size(state.models),
      models_by_type:
        state.models
        |> Enum.group_by(fn {_, entry} -> entry.type end)
        |> Enum.map(fn {type, entries} -> {type, length(entries)} end)
        |> Map.new(),
      total_versions:
        state.versions
        |> Enum.map(fn {_, versions} -> length(versions) end)
        |> Enum.sum(),
      cache_config: state.cache_config
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:clear, _from, state) do
    new_state = %{state | models: %{}, versions: %{}, active_versions: %{}}
    {:reply, :ok, new_state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp get_params_for_version(state, model_id, version) do
    case Map.get(state.versions, model_id) do
      nil ->
        state.models[model_id].params

      versions ->
        case Enum.find(versions, &(&1.version == version)) do
          nil -> state.models[model_id].params
          entry -> entry.params
        end
    end
  end

  defp find_version(versions, version) do
    case Enum.find(versions, &(&1.version == version)) do
      nil -> :error
      entry -> {:ok, entry}
    end
  end

  defp maybe_evict(state) do
    max_models = state.cache_config.max_models

    if map_size(state.models) > max_models do
      evict_model(state)
    else
      state
    end
  end

  defp evict_model(state) do
    eviction_policy = state.cache_config.eviction_policy

    model_to_evict =
      case eviction_policy do
        :lru ->
          state.models
          |> Enum.min_by(fn {_, entry} -> entry.last_accessed end)
          |> elem(0)

        :lfu ->
          state.models
          |> Enum.min_by(fn {_, entry} -> entry.access_count end)
          |> elem(0)

        :fifo ->
          state.models
          |> Enum.min_by(fn {_, entry} -> entry.created_at end)
          |> elem(0)
      end

    Logger.info("[ModelRegistry] Evicting model #{model_to_evict} due to cache limit")

    state
    |> update_in([:models], &Map.delete(&1, model_to_evict))
    |> update_in([:versions], &Map.delete(&1, model_to_evict))
    |> update_in([:active_versions], &Map.delete(&1, model_to_evict))
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_3nl, :l2_learning, :model_registry, event],
      %{system_time: System.system_time(:millisecond)},
      metadata
    )
  end
end
