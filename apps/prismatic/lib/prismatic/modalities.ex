defmodule Prismatic.Modalities do
  @moduledoc """
  The Modalities context for managing dynamic state variables.

  Modalities represent dynamic state variables that change over time and
  affect entity behavior. Unlike traits, modalities are fluid and represent
  current cognitive, emotional, or operational states.

  ## Modality Types

  - **Scalar** - Single numeric values (0.0-1.0 or custom ranges)
  - **Vector** - Multi-dimensional arrays [x, y, z]
  - **Enum** - Discrete categorical values
  - **Boolean** - True/false states

  ## Common Modalities

  ### Agent Modalities
  - **focus** (scalar 0.0-1.0) - Current attention level
  - **energy** (scalar 0.0-1.0) - Available energy for tasks
  - **stress** (scalar 0.0-1.0) - Current stress level
  - **confidence** (scalar 0.0-1.0) - Confidence in abilities
  - **mood** (enum) - Current emotional state
  - **location** (vector) - Spatial coordinates

  ### Society Modalities
  - **coordination** (scalar 0.0-1.0) - Group coordination level
  - **efficiency** (scalar 0.0-1.0) - Operational efficiency
  - **morale** (scalar 0.0-1.0) - Collective morale
  - **workload** (scalar 0.0-1.0) - Current workload level

  ## Usage Examples

      # Read modality state
      {:ok, value} = Modalities.read_state(:agent, agent_id, :focus)

      # Set modality value
      {:ok, event} = Modalities.set_state(:agent, agent_id, :focus, 0.8, %{
        reason: "task_assignment",
        actor: "system"
      })

      # Subscribe to modality changes
      :ok = Modalities.subscribe(:agent, agent_id, [:focus, :stress])

  """

  import Ecto.Query, warn: false

  alias Prismatic.Repo

  # Modality schema (will be created)
  # INTEGRATION_SEAM: Create actual Ecto schema
  defmodule Modality do
    @moduledoc "Modality definition schema placeholder"
    defstruct [:id, :slug, :name, :dtype, :domain_spec, :metadata, :inserted_at, :updated_at]
  end

  defmodule EntityModality do
    @moduledoc "Entity modality state schema placeholder"
    defstruct [:id, :entity_type, :entity_id, :modality_id, :value, :metadata, :updated_at]
  end

  defmodule ModalityEvent do
    @moduledoc "Modality change event schema placeholder"
    defstruct [
      :id,
      :entity_type,
      :entity_id,
      :modality_id,
      :old_value,
      :new_value,
      :cause,
      :actor,
      :inserted_at
    ]
  end

  @type modality :: %Modality{}
  @type entity_modality :: %EntityModality{}
  @type modality_event :: %ModalityEvent{}
  @type entity_type :: :agent | :society
  @type entity_id :: binary() | String.t()
  @type modality_value :: number() | [number()] | String.t() | boolean()

  ## Modality Management

  @doc """
  Lists all available modalities.

  ## Options

  - `:dtype` - Filter by data type (:scalar, :vector, :enum, :boolean)
  - `:active_only` - Only return active modalities (default: true)
  - `:limit` - Maximum number of results

  """
  @spec list_modalities(keyword()) :: [modality()]
  def list_modalities(opts \\ []) do
    # INTEGRATION_SEAM: Implement with actual Ecto query
    mock_modalities = [
      %Modality{
        id: Ecto.UUID.generate(),
        slug: "focus",
        name: "Focus Level",
        dtype: :scalar,
        domain_spec: %{min: 0.0, max: 1.0, default: 0.5},
        metadata: %{category: "cognitive", unit: "percentage"}
      },
      %Modality{
        id: Ecto.UUID.generate(),
        slug: "energy",
        name: "Energy Level",
        dtype: :scalar,
        domain_spec: %{min: 0.0, max: 1.0, default: 0.8},
        metadata: %{category: "physical", unit: "percentage"}
      },
      %Modality{
        id: Ecto.UUID.generate(),
        slug: "stress",
        name: "Stress Level",
        dtype: :scalar,
        domain_spec: %{min: 0.0, max: 1.0, default: 0.2},
        metadata: %{category: "emotional", unit: "percentage"}
      },
      %Modality{
        id: Ecto.UUID.generate(),
        slug: "location",
        name: "Spatial Location",
        dtype: :vector,
        domain_spec: %{dimensions: 3, default: [0.0, 0.0, 0.0]},
        metadata: %{category: "spatial", unit: "coordinates"}
      },
      %Modality{
        id: Ecto.UUID.generate(),
        slug: "mood",
        name: "Emotional Mood",
        dtype: :enum,
        domain_spec: %{values: ["happy", "neutral", "sad", "excited", "calm"], default: "neutral"},
        metadata: %{category: "emotional"}
      }
    ]

    # Apply filters
    filtered =
      case Keyword.get(opts, :dtype) do
        nil -> mock_modalities
        dtype -> Enum.filter(mock_modalities, &(&1.dtype == dtype))
      end

    # Apply limit
    case Keyword.get(opts, :limit) do
      nil -> filtered
      limit -> Enum.take(filtered, limit)
    end
  end

  @doc """
  Gets a single modality by ID.
  """
  @spec get_modality!(binary()) :: modality()
  def get_modality!(id) do
    # INTEGRATION_SEAM: Implement with actual Ecto query
    case Enum.find(list_modalities(), &(&1.id == id)) do
      nil -> raise Ecto.NoResultsError, queryable: Modality
      modality -> modality
    end
  end

  @doc """
  Gets a modality by slug.
  """
  @spec get_modality_by_slug(String.t()) :: modality() | nil
  def get_modality_by_slug(slug) do
    # INTEGRATION_SEAM: Implement with actual Ecto query
    Enum.find(list_modalities(), &(&1.slug == slug))
  end

  @doc """
  Creates a new modality definition.

  ## Parameters

  - `attrs` - Modality attributes including:
    - `:slug` - Unique identifier (required)
    - `:name` - Display name (required)
    - `:dtype` - Data type (:scalar, :vector, :enum, :boolean)
    - `:domain_spec` - Domain specification (ranges, values, etc.)
    - `:metadata` - Additional metadata

  """
  @spec create_modality(map()) :: {:ok, modality()} | {:error, term()}
  def create_modality(attrs) do
    # Validate required fields and values
    with :ok <- validate_required_modality_fields(attrs),
         :ok <- validate_modality_values(attrs) do
      # INTEGRATION_SEAM: Implement with actual Ecto schema
      modality = %Modality{
        id: Ecto.UUID.generate(),
        slug: Map.get(attrs, :slug) || attrs["slug"],
        name: Map.get(attrs, :name) || attrs["name"],
        dtype: parse_dtype(Map.get(attrs, :dtype) || attrs["dtype"] || :scalar),
        domain_spec: Map.get(attrs, :domain_spec) || attrs["domain_spec"] || %{},
        metadata: Map.get(attrs, :metadata) || attrs["metadata"] || %{},
        inserted_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        updated_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }

      # Emit telemetry
      :telemetry.execute(
        [:prismatic, :modalities, :created],
        %{count: 1},
        %{modality_slug: modality.slug, dtype: modality.dtype}
      )

      {:ok, modality}
    end
  end

  defp validate_required_modality_fields(attrs) do
    required = [:name, "name"]
    has_name = Enum.any?(required, &Map.has_key?(attrs, &1))

    if has_name do
      :ok
    else
      {:error,
       %Ecto.Changeset{
         data: %{},
         errors: [name: {"can't be blank", [validation: :required]}],
         valid?: false
       }}
    end
  end

  defp validate_modality_values(attrs) do
    name = Map.get(attrs, :name) || attrs["name"]
    dtype = Map.get(attrs, :dtype) || attrs["dtype"]

    cond do
      is_nil(name) or String.trim(name) == "" ->
        {:error,
         %Ecto.Changeset{
           data: %{},
           errors: [name: {"can't be blank", [validation: :required]}],
           valid?: false
         }}

      String.length(name) < 2 ->
        {:error,
         %Ecto.Changeset{
           data: %{},
           errors: [
             name:
               {"should be at least %{count} character(s)",
                [count: 2, validation: :length, kind: :min, type: :string]}
           ],
           valid?: false
         }}

      dtype && !valid_dtype?(dtype) ->
        {:error, :invalid_dtype}

      true ->
        :ok
    end
  end

  defp valid_dtype?(dtype) when is_atom(dtype) do
    dtype in [:scalar, :vector, :enum, :boolean]
  end

  defp valid_dtype?(dtype) when is_binary(dtype) do
    dtype in ["scalar", "vector", "enum", "boolean"]
  end

  defp valid_dtype?(_), do: false

  defp parse_dtype(dtype) when is_atom(dtype), do: dtype

  defp parse_dtype(dtype) when is_binary(dtype) do
    case dtype do
      "scalar" -> :scalar
      "vector" -> :vector
      "enum" -> :enum
      "boolean" -> :boolean
      _ -> :scalar
    end
  end

  defp parse_dtype(_), do: :scalar

  ## Entity State Management

  @doc """
  Reads the current state of a modality for an entity.

  ## Parameters

  - `entity_type` - Type of entity (:agent, :society)
  - `entity_id` - Entity identifier
  - `modality` - Modality slug or ID

  ## Returns

  - `{:ok, value}` - Current modality value
  - `{:error, :not_found}` - Modality not set for entity
  - `{:error, :modality_not_found}` - Modality definition not found

  """
  @spec read_state(entity_type(), entity_id(), String.t() | atom()) ::
          {:ok, modality_value()} | {:error, term()}
  @spec read_state(term(), term(), term()) :: term()
  def read_state(entity_type, entity_id, modality) do
    modality_slug = to_string(modality)

    # INTEGRATION_SEAM: Query actual entity_modalities table
    # NOTE: find_entity_modality currently always returns nil (stub implementation)
    # When real implementation is added, restore pattern matching for entity_modality
    case find_entity_modality(entity_type, entity_id, modality_slug) do
      nil ->
        # Return default value if modality is defined but not set
        case get_modality_by_slug(modality_slug) do
          nil -> {:error, :modality_not_found}
          mod -> {:ok, get_default_value(mod)}
        end

        # Future: When find_entity_modality returns actual data:
        # %{value: value} = _entity_modality -> {:ok, value}
    end
  end

  @doc """
  Sets the state of a modality for an entity.

  Creates an audit event and propagates the change through the cognition system.

  ## Parameters

  - `entity_type` - Type of entity
  - `entity_id` - Entity identifier
  - `modality` - Modality slug or ID
  - `value` - New value to set
  - `meta` - Metadata including actor, reason, etc.

  ## Returns

  - `{:ok, event}` - State change successful with audit event
  - `{:error, reason}` - State change failed

  """
  @spec set_state(entity_type(), entity_id(), String.t() | atom(), modality_value(), map()) ::
          {:ok, modality_event()} | {:error, term()}
  @spec set_state(term(), term(), term(), term(), term()) :: term()
  def set_state(entity_type, entity_id, modality, value, meta \\ %{}) do
    modality_slug = to_string(modality)

    # Validate modality exists and value is valid
    case get_modality_by_slug(modality_slug) do
      nil ->
        {:error, :modality_not_found}

      modality_def ->
        case validate_value(modality_def, value) do
          :ok ->
            # Get current value for audit
            {:ok, old_value} = read_state(entity_type, entity_id, modality_slug)

            # INTEGRATION_SEAM: Update entity_modalities table
            _entity_modality = %EntityModality{
              id: Ecto.UUID.generate(),
              entity_type: entity_type,
              entity_id: entity_id,
              modality_id: modality_def.id,
              value: value,
              metadata: meta,
              updated_at:
                DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
            }

            # Create audit event
            event = %ModalityEvent{
              id: Ecto.UUID.generate(),
              entity_type: entity_type,
              entity_id: entity_id,
              modality_id: modality_def.id,
              old_value: old_value,
              new_value: value,
              cause: Map.get(meta, :reason) || "manual_update",
              actor: Map.get(meta, :actor) || "system",
              inserted_at:
                DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
            }

            # Emit telemetry
            :telemetry.execute(
              [:prismatic, :modalities, :state_changed],
              %{count: 1, value_delta: calculate_delta(old_value, value)},
              %{entity_type: entity_type, entity_id: entity_id, modality: modality_slug}
            )

            # Propagate change through cognition system
            Prismatic.Cognition.propagate({entity_type, entity_id}, %{
              type: :modality_changed,
              modality: modality_slug,
              old_value: old_value,
              new_value: value,
              metadata: meta
            })

            {:ok, event}

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  @doc """
  Subscribes to modality changes for an entity.

  ## Parameters

  - `entity_type` - Type of entity to monitor
  - `entity_id` - Entity identifier
  - `modalities` - List of modality slugs to monitor (or :all)

  ## Returns

  - `:ok` - Subscription successful

  The calling process will receive messages in the format:
  `{:modality_changed, entity_type, entity_id, modality, old_value, new_value, metadata}`

  """
  @spec subscribe(entity_type(), entity_id(), [String.t() | atom()] | :all) :: :ok
  def subscribe(entity_type, entity_id, modalities) do
    topic =
      case modalities do
        :all ->
          "modalities:#{entity_type}:#{entity_id}:*"

        list when is_list(list) ->
          modality_slugs = Enum.map(list, &to_string/1)
          "modalities:#{entity_type}:#{entity_id}:#{Enum.join(modality_slugs, ",")}"
      end

    Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
  end

  @doc """
  Gets the current state of all modalities for an entity.
  """
  @spec get_entity_state(entity_type(), entity_id()) :: map()
  def get_entity_state(entity_type, _entity_id) do
    # INTEGRATION_SEAM: Query all entity modalities
    case entity_type do
      :agent ->
        %{
          focus: 0.7,
          energy: 0.8,
          stress: 0.3,
          confidence: 0.9,
          mood: "focused",
          location: [0.0, 0.0, 0.0]
        }

      :society ->
        %{
          coordination: 0.8,
          efficiency: 0.7,
          morale: 0.9,
          workload: 0.6
        }

      _ ->
        %{}
    end
  end

  @doc """
  Gets the change history for a modality.

  Returns a timeline of all changes to a specific modality for an entity.
  """
  @spec get_modality_history(entity_type(), entity_id(), String.t() | atom(), keyword()) :: [
          modality_event()
        ]
  @spec get_modality_history(term(), term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def get_modality_history(entity_type, entity_id, modality, opts \\ []) do
    modality_slug = to_string(modality)
    limit = Keyword.get(opts, :limit, 100)

    # INTEGRATION_SEAM: Query modality_events table
    mock_events = [
      %ModalityEvent{
        id: Ecto.UUID.generate(),
        entity_type: entity_type,
        entity_id: entity_id,
        modality_id: modality_slug,
        old_value: 0.5,
        new_value: 0.7,
        cause: "task_assignment",
        actor: "system",
        inserted_at:
          DateTime.add(
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
            -3600,
            :second
          )
      },
      %ModalityEvent{
        id: Ecto.UUID.generate(),
        entity_type: entity_type,
        entity_id: entity_id,
        modality_id: modality_slug,
        old_value: 0.7,
        new_value: 0.8,
        cause: "performance_boost",
        actor: "coordinator",
        inserted_at:
          DateTime.add(
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
            -1800,
            :second
          )
      }
    ]

    Enum.take(mock_events, limit)
  end

  @doc """
  Gets aggregated statistics for entity modalities.
  """
  @spec get_entity_modality_stats(entity_type(), entity_id(), keyword()) :: map()
  def get_entity_modality_stats(entity_type, entity_id, opts \\ []) do
    timeframe = Keyword.get(opts, :timeframe, :day)
    current_state = get_entity_state(entity_type, entity_id)

    # Calculate statistics
    %{
      current_state: current_state,
      modality_count: map_size(current_state),
      avg_value: calculate_average_modality_value(current_state),
      volatility: calculate_modality_volatility(entity_type, entity_id, timeframe),
      last_changed: get_last_change_time(entity_type, entity_id),
      change_frequency: calculate_change_frequency(entity_type, entity_id, timeframe),
      stability_score: calculate_stability_score(entity_type, entity_id, timeframe)
    }
  end

  @doc """
  Creates a heatmap of modality changes over time.

  Returns data suitable for visualization showing how modalities change
  over time with configurable time binning.
  """
  @spec create_heatmap(entity_type(), entity_id(), keyword()) :: map()
  def create_heatmap(entity_type, entity_id, opts \\ []) do
    timeframe = Keyword.get(opts, :timeframe, :day)
    bin_size = Keyword.get(opts, :bin_size, :hour)
    modalities = Keyword.get(opts, :modalities, :all)

    # INTEGRATION_SEAM: Query modality events and bin by time
    time_bins = generate_time_bins(timeframe, bin_size)

    heatmap_data =
      case modalities do
        :all ->
          all_modalities = list_modalities()

          Enum.map(all_modalities, fn mod ->
            %{
              modality: mod.slug,
              name: mod.name,
              dtype: mod.dtype,
              bins: generate_modality_bins(entity_type, entity_id, mod.slug, time_bins)
            }
          end)

        modality_list when is_list(modality_list) ->
          Enum.map(modality_list, fn modality_slug ->
            modality = get_modality_by_slug(to_string(modality_slug))

            %{
              modality: modality_slug,
              name: modality.name,
              dtype: modality.dtype,
              bins: generate_modality_bins(entity_type, entity_id, modality_slug, time_bins)
            }
          end)
      end

    %{
      entity_type: entity_type,
      entity_id: entity_id,
      timeframe: timeframe,
      bin_size: bin_size,
      time_bins: time_bins,
      heatmap_data: heatmap_data,
      generated_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  ## Private Helpers

  defp find_entity_modality(_entity_type, _entity_id, _modality_slug) do
    # INTEGRATION_SEAM: Query entity_modalities table
    # For now, return nil to trigger default value
    nil
  end

  defp get_default_value(modality) do
    case modality.dtype do
      :scalar ->
        Map.get(modality.domain_spec, :default, 0.0)

      :vector ->
        Map.get(modality.domain_spec, :default, [0.0, 0.0, 0.0])

      :enum ->
        Map.get(modality.domain_spec, :default) ||
          List.first(Map.get(modality.domain_spec, :values, []))

      :boolean ->
        Map.get(modality.domain_spec, :default, false)
    end
  end

  defp validate_value(modality, value) do
    case modality.dtype do
      :scalar ->
        validate_scalar_value(value, modality.domain_spec)

      :vector ->
        validate_vector_value(value, modality.domain_spec)

      :enum ->
        validate_enum_value(value, modality.domain_spec)

      :boolean ->
        validate_boolean_value(value)
    end
  end

  defp validate_scalar_value(value, domain_spec) when is_number(value) do
    min = Map.get(domain_spec, :min, 0.0)
    max = Map.get(domain_spec, :max, 1.0)

    if value >= min and value <= max do
      :ok
    else
      {:error, :value_out_of_range}
    end
  end

  defp validate_scalar_value(_value, _domain_spec), do: {:error, :invalid_scalar_value}

  defp validate_vector_value(value, domain_spec) when is_list(value) do
    expected_dimensions = Map.get(domain_spec, :dimensions, 3)

    if length(value) == expected_dimensions and Enum.all?(value, &is_number/1) do
      :ok
    else
      {:error, :invalid_vector_dimensions}
    end
  end

  defp validate_vector_value(_value, _domain_spec), do: {:error, :invalid_vector_value}

  defp validate_enum_value(value, domain_spec) when is_binary(value) do
    valid_values = Map.get(domain_spec, :values) || []

    if value in valid_values do
      :ok
    else
      {:error, :invalid_enum_value}
    end
  end

  defp validate_enum_value(_value, _domain_spec), do: {:error, :invalid_enum_value}

  defp validate_boolean_value(value) when is_boolean(value), do: :ok
  defp validate_boolean_value(_value), do: {:error, :invalid_boolean_value}

  defp calculate_delta(old_value, new_value) when is_number(old_value) and is_number(new_value) do
    abs(new_value - old_value)
  end

  defp calculate_delta(old_value, new_value) when is_list(old_value) and is_list(new_value) do
    # Calculate Euclidean distance for vectors
    if length(old_value) == length(new_value) do
      Enum.zip(old_value, new_value)
      |> Enum.map(fn {old, new} -> (new - old) * (new - old) end)
      |> Enum.sum()
      |> :math.sqrt()
    else
      # Maximum change for dimension mismatch
      1.0
    end
  end

  # Maximum change for different types
  defp calculate_delta(_old_value, _new_value), do: 1.0

  defp calculate_average_modality_value(state) do
    scalar_values =
      state
      |> Enum.filter(fn {_key, value} -> is_number(value) end)
      |> Enum.map(fn {_key, value} -> value end)

    if Enum.empty?(scalar_values) do
      0.0
    else
      Enum.sum(scalar_values) / length(scalar_values)
    end
  end

  defp calculate_modality_volatility(entity_type, entity_id, timeframe) do
    # Calculate volatility as standard deviation of modality values over timeframe
    try do
      cutoff_time =
        DateTime.add(
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          -duration_to_seconds(timeframe),
          :second
        )

      # Query modality events for this entity
      events =
        from(me in Prismatic.Modalities.Schema.ModalityEvent,
          where:
            me.entity_type == ^entity_type and me.entity_id == ^entity_id and
              me.inserted_at >= ^cutoff_time,
          select: %{
            new_value: me.new_value,
            inserted_at: me.inserted_at
          },
          order_by: [asc: me.inserted_at]
        )
        |> Repo.all()

      if Enum.empty?(events) do
        # No events, return neutral volatility
        0.3
      else
        # Extract scalar values from events
        values =
          events
          |> Enum.map(fn event ->
            case event.new_value do
              %{"value" => val} when is_number(val) -> val
              %{value: val} when is_number(val) -> val
              _ -> nil
            end
          end)
          |> Enum.filter(&(&1 != nil))

        if length(values) < 2 do
          # Not enough data points for variance
          0.3
        else
          # Calculate standard deviation as volatility measure
          mean = Enum.sum(values) / length(values)

          variance =
            values
            |> Enum.map(fn v -> :math.pow(v - mean, 2) end)
            |> Enum.sum()
            |> Kernel./(length(values))

          volatility = :math.sqrt(variance)
          Float.round(volatility, 3)
        end
      end
    rescue
      _ ->
        # Fallback on error
        0.3
    end
  end

  defp get_last_change_time(entity_type, entity_id) do
    # Query ETS table from Modalities.Engine for the latest modality update timestamp
    try do
      case :ets.whereis(:modalities_state) do
        :undefined ->
          # Engine not started or ETS table doesn't exist
          # Return default (30 minutes ago)
          DateTime.add(
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
            -1800,
            :second
          )

        _table_ref ->
          # Lookup modalities for the entity
          key = {entity_type, entity_id}

          case :ets.lookup(:modalities_state, key) do
            [{^key, modalities}] when is_list(modalities) ->
              # Find the most recent updated_at timestamp across all modalities
              timestamps =
                modalities
                |> Enum.map(fn modality ->
                  Map.get(modality, :updated_at) || Map.get(modality, :last_updated)
                end)
                |> Enum.filter(&(&1 != nil))

              case timestamps do
                [] ->
                  # No timestamps found, return default
                  DateTime.add(
                    DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
                    -1800,
                    :second
                  )

                timestamps ->
                  # Return the most recent timestamp
                  Enum.max(timestamps, DateTime)
              end

            [] ->
              # Entity not found in ETS, return default
              DateTime.add(
                DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
                -1800,
                :second
              )
          end
      end
    rescue
      _error ->
        # Fallback on any error
        DateTime.add(
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          -1800,
          :second
        )
    end
  end

  defp calculate_change_frequency(entity_type, entity_id, timeframe) do
    # Calculate how many modality changes occurred per hour
    try do
      cutoff_time =
        DateTime.add(
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          -duration_to_seconds(timeframe),
          :second
        )

      # Count modality events for this entity in timeframe
      event_count =
        from(me in Prismatic.Modalities.Schema.ModalityEvent,
          where:
            me.entity_type == ^entity_type and me.entity_id == ^entity_id and
              me.inserted_at >= ^cutoff_time,
          select: count(me.id)
        )
        |> Repo.one()

      # Calculate changes per hour
      timeframe_seconds = duration_to_seconds(timeframe)
      timeframe_hours = timeframe_seconds / 3600.0

      if timeframe_hours > 0 do
        changes_per_hour = event_count / timeframe_hours
        Float.round(changes_per_hour, 1)
      else
        0.0
      end
    rescue
      _ ->
        # Fallback on error
        5.2
    end
  end

  defp calculate_stability_score(entity_type, entity_id, timeframe) do
    # Calculate stability as inverse of normalized volatility (1.0 = perfectly stable, 0.0 = highly volatile)
    try do
      volatility = calculate_modality_volatility(entity_type, entity_id, timeframe)

      # Normalize volatility to 0-1 range (assuming max volatility of 1.0 for modality values)
      # Stability = 1 - volatility (higher volatility = lower stability)
      stability = 1.0 - min(volatility, 1.0)

      Float.round(stability, 2)
    rescue
      _ ->
        # Fallback on error
        0.8
    end
  end

  defp generate_time_bins(timeframe, bin_size) do
    now = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    start_time = DateTime.add(now, -duration_to_seconds(timeframe), :second)
    bin_duration = duration_to_seconds(bin_size)

    # Generate time bins
    Stream.iterate(start_time, &DateTime.add(&1, bin_duration, :second))
    |> Stream.take_while(&(DateTime.compare(&1, now) != :gt))
    |> Enum.to_list()
  end

  defp generate_modality_bins(entity_type, entity_id, _modality_slug, time_bins) do
    # Query actual modality events and bin them by time
    try do
      if Enum.empty?(time_bins) do
        []
      else
        # Get time range
        start_time = List.first(time_bins)
        end_time = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

        # Query all events in the time range for this entity and modality
        events =
          from(me in Prismatic.Modalities.Schema.ModalityEvent,
            where:
              me.entity_type == ^entity_type and me.entity_id == ^entity_id and
                me.inserted_at >= ^start_time and me.inserted_at <= ^end_time,
            select: %{
              new_value: me.new_value,
              inserted_at: me.inserted_at,
              modality_id: me.modality_id
            },
            order_by: [asc: me.inserted_at]
          )
          |> Repo.all()

        # Note: Currently uses all events for the entity. When modality registry
        # is implemented, add filtering: |> where([me], me.modality_slug == ^modality_slug)
        # to enable per-modality event analysis.

        # Group events into time bins
        bin_duration_seconds =
          if length(time_bins) > 1 do
            DateTime.diff(Enum.at(time_bins, 1), Enum.at(time_bins, 0), :second)
          else
            3600
          end

        # Create bins with actual event data
        Enum.map(time_bins, fn bin_start ->
          bin_end = DateTime.add(bin_start, bin_duration_seconds, :second)

          # Find events in this bin
          bin_events =
            Enum.filter(events, fn event ->
              DateTime.compare(event.inserted_at, bin_start) in [:eq, :gt] and
                DateTime.compare(event.inserted_at, bin_end) == :lt
            end)

          # Calculate bin statistics
          if Enum.empty?(bin_events) do
            %{
              time: bin_start,
              value: nil,
              change_count: 0,
              avg_value: nil
            }
          else
            # Extract scalar values
            values =
              bin_events
              |> Enum.map(fn event ->
                case event.new_value do
                  %{"value" => val} when is_number(val) -> val
                  %{value: val} when is_number(val) -> val
                  _ -> nil
                end
              end)
              |> Enum.filter(&(&1 != nil))

            avg_value =
              if Enum.empty?(values) do
                nil
              else
                Enum.sum(values) / length(values)
              end

            last_value = List.last(values)

            %{
              time: bin_start,
              value: last_value,
              change_count: length(bin_events),
              avg_value: avg_value
            }
          end
        end)
      end
    rescue
      _ ->
        # Fallback to empty bins on error
        Enum.map(time_bins, fn bin_start ->
          %{
            time: bin_start,
            value: nil,
            change_count: 0,
            avg_value: nil
          }
        end)
    end
  end

  defp duration_to_seconds(:minute), do: 60
  defp duration_to_seconds(:hour), do: 3600
  defp duration_to_seconds(:day), do: 86400
  defp duration_to_seconds(:week), do: 604_800
  defp duration_to_seconds(seconds) when is_integer(seconds), do: seconds
end
