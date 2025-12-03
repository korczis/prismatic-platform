defmodule Prismatic.Social.Loaders.TraitsLoader do
  @moduledoc """
  GenServer that loads traits from `TraitsRegistry` into PostgreSQL on application startup.

  ## Features

  - **Idempotent UPSERT**: Safe to run multiple times, only updates changed traits
  - **Version tracking**: Increments version when trait definition changes
  - **Telemetry**: Emits `[:prismatic, :traits_loader, :start|:stop|:exception]` events
  - **Drift detection**: Warns when DB contains traits not in registry
  - **Atomic transactions**: All-or-nothing loading, rolls back on failure

  ## Startup Behavior

  Automatically loads all traits on GenServer initialization. Logs progress and metrics.

  ## Example

      # Automatic startup via supervision tree
      {:ok, _pid} = TraitsLoader.start_link([])

      # Manual reload (admin operation)
      TraitsLoader.reload_traits()

  """
  use GenServer
  require Logger
  import Ecto.Query

  alias Prismatic.Repo
  alias Prismatic.Social.{Trait, TraitsRegistry}

  @telemetry_prefix [:prismatic, :traits_loader]

  # Client API

  @doc """
  Starts the traits loader GenServer.

  Options:
  - `:name` - GenServer name (default: __MODULE__)
  - `:load_on_start` - Load traits immediately (default: true)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Manually trigger traits reload.

  This is an admin operation that forces a full sync from registry to database.
  Returns `{:ok, stats}` with counts of inserted/updated/skipped traits.

  ## Example

      iex> TraitsLoader.reload_traits()
      {:ok, %{inserted: 5, updated: 2, skipped: 263, orphaned: 0, duration_ms: 245}}

  """
  @spec reload_traits(term()) :: term()
  def reload_traits(server \\ __MODULE__) do
    GenServer.call(server, :reload_traits, :timer.seconds(30))
  end

  @doc """
  Get loader statistics.

  Returns current state including last load time, counts, and errors.

  ## Example

      iex> TraitsLoader.stats()
      %{
        loaded_at: ~U[2025-10-09 19:30:00Z],
        registry_hash: "abc123...",
        total_traits: 270,
        last_result: {:ok, %{inserted: 270, ...}}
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
      total_traits: 0,
      last_result: nil
    }

    load_on_start = Keyword.get(opts, :load_on_start, true)

    if load_on_start do
      send(self(), :load_traits)
    end

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:reload_traits, _from, state) do
    result = load_traits_from_registry()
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
  def handle_info(:load_traits, state) do
    result = load_traits_from_registry()
    new_state = update_state_from_result(state, result)

    case result do
      {:ok, stats} ->
        Logger.info(
          "[TraitsLoader] Loaded #{stats.inserted + stats.updated + stats.skipped} traits",
          stats: stats
        )

      {:error, reason} ->
        Logger.error("[TraitsLoader] Failed to load traits: #{inspect(reason)}")
    end

    {:noreply, new_state}
  end

  # Private Helpers

  defp load_traits_from_registry do
    start_time = System.monotonic_time(:millisecond)
    registry_hash = TraitsRegistry.registry_hash()

    :telemetry.execute(@telemetry_prefix ++ [:start], %{system_time: System.system_time()}, %{
      registry_hash: registry_hash
    })

    try do
      result =
        Repo.transaction(fn ->
          traits_from_registry = TraitsRegistry.all_traits()
          trait_list = flatten_traits(traits_from_registry)

          stats = %{inserted: 0, updated: 0, skipped: 0, orphaned: 0}

          stats =
            Enum.reduce(trait_list, stats, fn trait_data, acc ->
              upsert_trait(trait_data, acc)
            end)

          # Detect orphaned traits (in DB but not in registry)
          registry_code_ids = MapSet.new(trait_list, & &1.code_id)

          # Optimized: Query only code_id column instead of loading full records
          db_code_ids =
            Trait
            |> select([t], t.code_id)
            |> Repo.all()
            |> MapSet.new()

          orphaned_code_ids = MapSet.difference(db_code_ids, registry_code_ids)

          if MapSet.size(orphaned_code_ids) > 0 do
            Logger.warning(
              "[TraitsLoader] Found #{MapSet.size(orphaned_code_ids)} orphaned traits in DB",
              orphaned: MapSet.to_list(orphaned_code_ids)
            )

            # Mark orphaned traits in metadata
            Enum.each(orphaned_code_ids, fn code_id ->
              trait = Repo.get_by(Trait, code_id: code_id)

              if trait do
                trait
                |> Ecto.Changeset.change(
                  metadata: Map.put(trait.metadata || %{}, "orphaned", true)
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

  # Flatten nested traits map into list with code_id
  defp flatten_traits(traits_map) when is_map(traits_map) do
    Enum.flat_map(traits_map, fn
      {_category, category_traits} when is_map(category_traits) ->
        Enum.map(category_traits, fn {trait_key, trait_data} ->
          trait_data
          |> Map.put(:code_id, Atom.to_string(trait_key))
          |> Map.update(:category, nil, &category_to_string/1)
          |> Map.update(:interactions, [], &interactions_to_strings/1)
        end)

      _ ->
        []
    end)
  end

  defp category_to_string(cat) when is_atom(cat), do: Atom.to_string(cat)
  defp category_to_string(cat), do: cat

  defp interactions_to_strings(interactions) when is_list(interactions) do
    Enum.map(interactions, fn
      i when is_atom(i) -> Atom.to_string(i)
      i -> i
    end)
  end

  defp upsert_trait(trait_data, stats) do
    code_id = trait_data.code_id

    # Get the latest version of this trait (if any)
    existing_trait =
      from(t in Trait,
        where: t.code_id == ^code_id,
        order_by: [desc: t.version],
        limit: 1
      )
      |> Repo.one()

    # Convert tuple range to list for JSON serialization
    range_value =
      case Map.get(trait_data, :range) do
        {min, max} -> [min, max]
        other -> other
      end

    # Build specification map with string keys (Ecto returns JSONB as string-keyed maps)
    # Exclude nil values for accurate comparison
    specification =
      %{
        "range" => range_value,
        "scale" => Map.get(trait_data, :scale),
        "impact_score" => Map.get(trait_data, :impact_score)
      }
      |> Enum.reject(fn {_k, v} -> is_nil(v) end)
      |> Map.new()

    attrs = %{
      code_id: code_id,
      name: trait_data.name,
      category: trait_data.category,
      description: trait_data.description,
      specification: specification,
      interactions: Map.get(trait_data, :interactions) || [],
      use_cases: Map.get(trait_data, :use_cases) || [],
      metadata: %{
        registry_version: TraitsRegistry.registry_version()
      },
      changed_by: "registry"
    }

    # Check if content actually changed (excludes metadata, timestamps)
    content_changed = existing_trait && content_changed?(existing_trait, attrs)

    changeset =
      if existing_trait do
        # CRITICAL: Pass existing_trait as base struct for UPDATE, not empty %Trait{}
        Trait.upsert_changeset(existing_trait, attrs, existing_trait)
      else
        Trait.create_changeset(%Trait{}, attrs)
      end

    cond do
      # New trait - insert
      is_nil(existing_trait) ->
        case Repo.insert(changeset) do
          {:ok, trait} ->
            Phoenix.PubSub.broadcast(
              Prismatic.PubSub,
              "traits:updates",
              {:trait_created, trait.id}
            )

            %{stats | inserted: stats.inserted + 1}

          {:error, changeset_error} ->
            Logger.error("[TraitsLoader] Failed to insert trait #{code_id}",
              error: inspect(changeset_error)
            )

            stats
        end

      # Existing trait with content changes - update
      content_changed ->
        case Repo.update(changeset) do
          {:ok, trait} ->
            Phoenix.PubSub.broadcast(
              Prismatic.PubSub,
              "traits:updates",
              {:trait_updated, trait.id}
            )

            %{stats | updated: stats.updated + 1}

          {:error, changeset_error} ->
            Logger.error("[TraitsLoader] Failed to update trait #{code_id}",
              error: inspect(changeset_error)
            )

            stats
        end

      # Existing trait without content changes - skip
      true ->
        %{stats | skipped: stats.skipped + 1}
    end
  end

  # Private helper to detect content changes (excludes version, timestamps, metadata)
  defp content_changed?(existing, attrs) do
    fields_to_compare = [
      :name,
      :category,
      :description,
      :specification,
      :interactions,
      :use_cases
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
            registry_hash: TraitsRegistry.registry_hash(),
            total_traits: stats.inserted + stats.updated + stats.skipped,
            last_result: {:ok, stats}
        }

      {:error, reason} ->
        %{state | last_result: {:error, reason}}
    end
  end
end
