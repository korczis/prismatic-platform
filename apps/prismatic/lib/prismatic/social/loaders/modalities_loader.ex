defmodule Prismatic.Social.Loaders.ModalitiesLoader do
  @moduledoc """
  GenServer that loads modalities from `ModalitiesRegistry` into PostgreSQL on application startup.

  ## Features

  - **Idempotent UPSERT**: Safe to run multiple times, only updates changed modalities
  - **Version tracking**: Increments version when modality definition changes
  - **Telemetry**: Emits `[:prismatic, :modalities_loader, :start|:stop|:exception]` events
  - **Drift detection**: Warns when DB contains modalities not in registry
  - **Atomic transactions**: All-or-nothing loading, rolls back on failure

  ## Startup Behavior

  Automatically loads all modalities on GenServer initialization. Logs progress and metrics.

  ## Example

      # Automatic startup via supervision tree
      {:ok, _pid} = ModalitiesLoader.start_link([])

      # Manual reload (admin operation)
      ModalitiesLoader.reload_modalities()

  """
  use GenServer
  require Logger
  import Ecto.Query

  alias Prismatic.Repo
  alias Prismatic.Social.{Modality, ModalitiesRegistry}

  @telemetry_prefix [:prismatic, :modalities_loader]

  # Client API

  @doc """
  Starts the modalities loader GenServer.

  Options:
  - `:name` - GenServer name (default: __MODULE__)
  - `:load_on_start` - Load modalities immediately (default: true)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Manually trigger modalities reload.

  This is an admin operation that forces a full sync from registry to database.
  Returns `{:ok, stats}` with counts of inserted/updated/skipped modalities.

  ## Example

      iex> ModalitiesLoader.reload_modalities()
      {:ok, %{inserted: 10, updated: 5, skipped: 185, orphaned: 0, duration_ms: 180}}

  """
  @spec reload_modalities(term()) :: term()
  def reload_modalities(server \\ __MODULE__) do
    GenServer.call(server, :reload_modalities, :timer.seconds(30))
  end

  @doc """
  Get loader statistics.

  Returns current state including last load time, counts, and errors.

  ## Example

      iex> ModalitiesLoader.stats()
      %{
        loaded_at: ~U[2025-10-09 19:30:00Z],
        registry_hash: "def456...",
        total_modalities: 200,
        last_result: {:ok, %{inserted: 200, ...}}
      }

  """
  @spec stats(term()) :: term()
  def stats(server \\ __MODULE__) do
    GenServer.call(server, :stats, 30_000)
  end

  # Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(opts) do
    state = %{
      loaded_at: nil,
      registry_hash: nil,
      total_modalities: 0,
      last_result: nil
    }

    load_on_start = Keyword.get(opts, :load_on_start, true)

    if load_on_start do
      send(self(), :load_modalities)
    end

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:reload_modalities, _from, state) do
    result = load_modalities_from_registry()
    new_state = update_state_from_result(state, result)
    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    {:reply, state, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:load_modalities, state) do
    result = load_modalities_from_registry()
    new_state = update_state_from_result(state, result)

    case result do
      {:ok, stats} ->
        Logger.info(
          "[ModalitiesLoader] Loaded #{stats.inserted + stats.updated + stats.skipped} modalities",
          stats: stats
        )

      {:error, reason} ->
        Logger.error("[ModalitiesLoader] Failed to load modalities: #{inspect(reason)}")
    end

    {:noreply, new_state}
  end

  # Private Helpers

  defp load_modalities_from_registry do
    start_time = System.monotonic_time(:millisecond)
    registry_hash = ModalitiesRegistry.registry_hash()

    :telemetry.execute(@telemetry_prefix ++ [:start], %{system_time: System.system_time()}, %{
      registry_hash: registry_hash
    })

    try do
      result =
        Repo.transaction(fn ->
          modalities_from_registry = ModalitiesRegistry.all_modalities()
          modality_list = flatten_modalities(modalities_from_registry)

          stats = %{inserted: 0, updated: 0, skipped: 0, orphaned: 0}

          stats =
            Enum.reduce(modality_list, stats, fn modality_data, acc ->
              upsert_modality(modality_data, acc)
            end)

          # Detect orphaned modalities (in DB but not in registry)
          registry_code_ids = MapSet.new(modality_list, & &1.code_id)

          # Optimized: Query only code_id column instead of loading full records
          db_code_ids =
            Modality
            |> select([m], m.code_id)
            |> Repo.all()
            |> MapSet.new()

          orphaned_code_ids = MapSet.difference(db_code_ids, registry_code_ids)

          if MapSet.size(orphaned_code_ids) > 0 do
            Logger.warning(
              "[ModalitiesLoader] Found #{MapSet.size(orphaned_code_ids)} orphaned modalities in DB",
              orphaned: MapSet.to_list(orphaned_code_ids)
            )

            # Mark orphaned modalities in metadata
            Enum.each(orphaned_code_ids, fn code_id ->
              modality = Repo.get_by(Modality, code_id: code_id)

              if modality do
                modality
                |> Ecto.Changeset.change(
                  metadata: Map.put(modality.metadata || %{}, "orphaned", true)
                )
                |> Repo.update()
              end
            end)
          end

          stats = %{stats | orphaned: MapSet.size(orphaned_code_ids)}
          stats
        end)

      duration_ms = System.monotonic_time(:millisecond) - start_time

      case result do
        {:ok, stats} ->
          final_stats = Map.put(stats, :duration_ms, duration_ms)

          :telemetry.execute(
            @telemetry_prefix ++ [:stop],
            %{duration: duration_ms * 1_000_000},
            %{stats: final_stats, registry_hash: registry_hash}
          )

          {:ok, final_stats}

        {:error, reason} ->
          :telemetry.execute(
            @telemetry_prefix ++ [:exception],
            %{duration: duration_ms * 1_000_000},
            %{reason: reason}
          )

          {:error, reason}
      end
    rescue
      e ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          @telemetry_prefix ++ [:exception],
          %{duration: duration_ms * 1_000_000},
          %{error: Exception.format(:error, e, __STACKTRACE__)}
        )

        {:error, e}
    end
  end

  # Flatten nested modalities map into list with code_id
  defp flatten_modalities(modalities_map) when is_map(modalities_map) do
    Enum.flat_map(modalities_map, fn
      {_dimension, dimension_modalities} when is_map(dimension_modalities) ->
        Enum.map(dimension_modalities, fn {modality_key, modality_data} ->
          modality_data
          |> Map.put(:code_id, Atom.to_string(modality_key))
          |> Map.update(:dimension, nil, &dimension_to_string/1)
          |> Map.update(:sub_dimension, nil, &sub_dimension_to_string/1)
          |> Map.update(:related_modalities, [], &related_to_strings/1)
        end)

      _ ->
        []
    end)
  end

  defp dimension_to_string(dim) when is_atom(dim), do: Atom.to_string(dim)
  defp dimension_to_string(dim), do: dim

  defp sub_dimension_to_string(nil), do: nil
  defp sub_dimension_to_string(sub) when is_atom(sub), do: Atom.to_string(sub)
  defp sub_dimension_to_string(sub), do: sub

  defp related_to_strings(related) when is_list(related) do
    Enum.map(related, fn
      r when is_atom(r) -> Atom.to_string(r)
      r -> r
    end)
  end

  defp upsert_modality(modality_data, stats) do
    code_id = modality_data.code_id

    # Get the latest version of this modality (if any)
    existing_modality =
      from(m in Modality,
        where: m.code_id == ^code_id,
        order_by: [desc: m.version],
        limit: 1
      )
      |> Repo.one()

    attrs = %{
      code_id: code_id,
      name: modality_data.name,
      dimension: modality_data.dimension,
      sub_dimension: Map.get(modality_data, :sub_dimension),
      description: modality_data.description,
      use_cases: Map.get(modality_data, :use_cases) || [],
      related_modalities: Map.get(modality_data, :related_modalities) || [],
      metadata: %{
        registry_version: ModalitiesRegistry.registry_version()
      },
      changed_by: "registry"
    }

    # Check if content actually changed (excludes metadata, timestamps)
    content_changed = existing_modality && content_changed?(existing_modality, attrs)

    changeset =
      if existing_modality do
        # CRITICAL: Pass existing_modality as base struct for UPDATE, not empty %Modality{}
        Modality.upsert_changeset(existing_modality, attrs, existing_modality)
      else
        Modality.create_changeset(%Modality{}, attrs)
      end

    cond do
      # New modality - insert
      is_nil(existing_modality) ->
        case Repo.insert(changeset) do
          {:ok, modality} ->
            Phoenix.PubSub.broadcast(
              Prismatic.PubSub,
              "modalities:updates",
              {:modality_created, modality.id}
            )

            %{stats | inserted: stats.inserted + 1}

          {:error, changeset_error} ->
            Logger.error("[ModalitiesLoader] CRITICAL: Failed to insert modality #{code_id}",
              error: inspect(changeset_error),
              changeset: inspect(changeset_error, pretty: true),
              attrs: inspect(attrs, pretty: true)
            )

            # Abort transaction immediately on first error
            Repo.rollback({:upsert_error, code_id, changeset_error})
        end

      # Existing modality with content changes - update
      content_changed ->
        case Repo.update(changeset) do
          {:ok, modality} ->
            Phoenix.PubSub.broadcast(
              Prismatic.PubSub,
              "modalities:updates",
              {:modality_updated, modality.id}
            )

            %{stats | updated: stats.updated + 1}

          {:error, changeset_error} ->
            Logger.error("[ModalitiesLoader] CRITICAL: Failed to update modality #{code_id}",
              error: inspect(changeset_error),
              changeset: inspect(changeset_error, pretty: true),
              attrs: inspect(attrs, pretty: true)
            )

            # Abort transaction immediately on first error
            Repo.rollback({:upsert_error, code_id, changeset_error})
        end

      # Existing modality without content changes - skip
      true ->
        %{stats | skipped: stats.skipped + 1}
    end
  end

  # Private helper to detect content changes (excludes version, timestamps, metadata)
  defp content_changed?(existing, attrs) do
    fields_to_compare = [
      :name,
      :dimension,
      :sub_dimension,
      :description,
      :use_cases,
      :related_modalities
    ]

    Enum.any?(fields_to_compare, fn field ->
      Map.get(attrs, field) != Map.get(existing, field)
    end)
  end

  defp update_state_from_result(state, result) do
    case result do
      {:ok, stats} ->
        %{
          state
          | loaded_at: DateTime.utc_now() |> DateTime.truncate(:second),
            registry_hash: ModalitiesRegistry.registry_hash(),
            total_modalities: stats.inserted + stats.updated + stats.skipped,
            last_result: {:ok, stats}
        }

      {:error, reason} ->
        %{state | last_result: {:error, reason}}
    end
  end
end
