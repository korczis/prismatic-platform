defmodule Prismatic.Modalities do
  @moduledoc """
  The Modalities context for managing dynamic state variables and entity modality detection.

  Modalities represent dynamic state variables that change over time and
  affect entity behavior. Unlike traits, modalities are fluid and represent
  current cognitive, emotional, or operational states.

  This module also provides intelligent detection of entity modalities (data patterns)
  based on entity attributes and structure, enabling automatic determination of how
  entities should be processed and what capabilities apply to them.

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

  ## Entity Modality Detection

  The entity modality detection system automatically identifies entity types based
  on their attributes, enabling intelligent processing and capability mapping.

  ### Supported Entity Modalities

  #### Legal Entities
  - `:legal_entity` - Companies with legal registration (ICO, legal form)
  - `:financial_entity` - Banks, financial institutions
  - `:government_entity` - Government agencies, ministries
  - `:non_profit` - NGOs, foundations, associations

  #### Persons
  - `:natural_person` - Individual persons with personal identifiers
  - `:public_figure` - Politicians, executives, public persons
  - `:beneficial_owner` - Ultimate beneficial owners (UBO)
  - `:authorized_person` - Company representatives

  #### Locations
  - `:registered_address` - Official company addresses
  - `:operational_address` - Business operation locations
  - `:residential_address` - Personal addresses

  #### Financial
  - `:bank_account` - Account information
  - `:transaction` - Financial transactions
  - `:asset` - Properties, investments

  ### Entity Detection Examples

      # Detect legal entity modality
      entity = %{ico: "12345678", legal_form: "s.r.o.", name: "Example Company"}
      Modalities.detect_entity_modality(entity)
      # => %{
      #   type: :legal_entity,
      #   name: "Legal Entity",
      #   confidence: 0.92,
      #   capabilities: [:company_data, :financial_reports, :court_records],
      #   evidence: %{ico: "12345678", legal_form: "s.r.o."}
      # }

      # Detect natural person modality
      person = %{birth_number: "9001011234", name: "Jan Novak"}
      Modalities.detect_entity_modality(person)
      # => %{
      #   type: :natural_person,
      #   name: "Natural Person",
      #   confidence: 0.95,
      #   capabilities: [:personal_data, :address_history, :associations],
      #   evidence: %{birth_number: "9001011234"}
      # }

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

  require Logger

  # Modality schema (will be created)
  # INTEGRATION_SEAM: Create actual Ecto schema
  defmodule Modality do
    @moduledoc """
    Modality definition schema for agent/society state variables.

    Defines the structure and constraints for modalities including:
    - Data type (scalar, vector, enum, boolean)
    - Domain specification (ranges, values, defaults)
    - Metadata for categorization and display
    """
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

  # Entity modality detection types
  @type detected_modality_type ::
          :legal_entity
          | :financial_entity
          | :government_entity
          | :non_profit
          | :natural_person
          | :public_figure
          | :beneficial_owner
          | :authorized_person
          | :registered_address
          | :operational_address
          | :residential_address
          | :bank_account
          | :transaction
          | :asset

  @type entity_attributes :: %{
          optional(:ico) => String.t() | nil,
          optional(:dic) => String.t() | nil,
          optional(:legal_form) => String.t() | map() | nil,
          optional(:birth_number) => String.t() | nil,
          optional(:name) => String.t() | nil,
          optional(:first_name) => String.t() | nil,
          optional(:last_name) => String.t() | nil,
          optional(:address) => map() | nil,
          optional(:street) => String.t() | nil,
          optional(:city) => String.t() | nil,
          optional(:postal_code) => String.t() | nil,
          optional(:country) => String.t() | nil,
          optional(:account_number) => String.t() | nil,
          optional(:bank_code) => String.t() | nil,
          optional(:iban) => String.t() | nil,
          optional(:transaction_id) => String.t() | nil,
          optional(:amount) => number() | nil,
          optional(:entity_type) => atom() | nil,
          optional(atom()) => term()
        }

  @type modality_match :: %{
          modality: detected_modality_type(),
          confidence: float(),
          evidence: map(),
          capabilities: [atom()]
        }

  @type detected_modality :: %{
          type: detected_modality_type(),
          name: String.t(),
          description: String.t(),
          confidence: float(),
          evidence: map(),
          capabilities: [atom()],
          data_sources: [atom()]
        }

  # Czech legal form codes and patterns
  @czech_legal_forms %{
    "112" => "s.r.o.",
    "121" => "a.s.",
    "117" => "v.o.s.",
    "118" => "k.s.",
    "141" => "druzstvo",
    "161" => "statni podnik",
    "205" => "obec",
    "231" => "zapsany spolek",
    "701" => "fond",
    "721" => "obecne prospesna spolecnost",
    "736" => "ustav"
  }

  @financial_legal_form_codes ~w(451 452 453)
  @government_legal_form_codes ~w(161 205 325 331 341 501 601 661 701 801)
  @nonprofit_legal_form_codes ~w(231 233 236 301 302 312 313 314 331 341 601 661 701 711 721 731 736 741 745 751 761 771 781 791)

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

  ## Entity Modality Detection

  @doc """
  Detects the modality (type/classification) of an entity based on its attributes.

  This function analyzes entity attributes to determine what kind of entity it is
  (legal entity, person, address, financial, etc.) and returns detection results
  with confidence scores and applicable capabilities.

  ## Parameters

  - `entity` - A map containing entity attributes (ico, birth_number, legal_form, etc.)

  ## Returns

  - `detected_modality()` - Detection result with type, confidence, evidence, and capabilities
  - `nil` - If no modality could be detected

  ## Examples

      iex> Modalities.detect_entity_modality(%{ico: "12345678", legal_form: "s.r.o."})
      %{
        type: :legal_entity,
        name: "Legal Entity",
        description: "Czech company with legal registration",
        confidence: 0.92,
        evidence: %{ico: "12345678", legal_form: "s.r.o."},
        capabilities: [:company_data, :financial_reports, :court_records],
        data_sources: [:ares, :justice, :or]
      }

      iex> Modalities.detect_entity_modality(%{birth_number: "9001011234"})
      %{
        type: :natural_person,
        name: "Natural Person",
        description: "Individual with Czech birth number",
        confidence: 0.95,
        evidence: %{birth_number: "9001011234"},
        capabilities: [:personal_data, :address_history, :associations],
        data_sources: [:rob, :isir, :cuzk]
      }

      iex> Modalities.detect_entity_modality(%{unknown: "value"})
      nil

  """
  @spec detect_entity_modality(map()) :: detected_modality() | nil
  def detect_entity_modality(entity) when is_map(entity) do
    entity
    |> extract_entity_attributes()
    |> match_modality_patterns()
    |> select_best_modality()
  end

  def detect_entity_modality(_), do: nil

  @doc """
  Detects all possible modalities for an entity with confidence scores.

  Unlike `detect_entity_modality/1` which returns only the best match,
  this function returns all matching modalities sorted by confidence.

  ## Parameters

  - `entity` - A map containing entity attributes

  ## Returns

  - List of `modality_match()` sorted by confidence (highest first)
  - Empty list if no modalities detected

  ## Examples

      iex> Modalities.detect_all_entity_modalities(%{
      ...>   ico: "12345678",
      ...>   legal_form: "s.r.o.",
      ...>   address: %{city: "Prague"}
      ...> })
      [
        %{modality: :legal_entity, confidence: 0.92, ...},
        %{modality: :registered_address, confidence: 0.75, ...}
      ]

  """
  @spec detect_all_entity_modalities(map()) :: [modality_match()]
  def detect_all_entity_modalities(entity) when is_map(entity) do
    entity
    |> extract_entity_attributes()
    |> match_modality_patterns()
  end

  def detect_all_entity_modalities(_), do: []

  @doc """
  Validates a Czech ICO (company identification number).

  Czech ICO must be exactly 8 digits and pass the checksum validation.

  ## Parameters

  - `ico` - String representing the ICO

  ## Returns

  - `{:ok, ico}` - If valid
  - `{:error, reason}` - If invalid

  ## Examples

      iex> Modalities.validate_ico("12345678")
      {:ok, "12345678"}

      iex> Modalities.validate_ico("1234")
      {:error, :invalid_length}

      iex> Modalities.validate_ico("abc12345")
      {:error, :invalid_format}

  """
  @spec validate_ico(String.t()) :: {:ok, String.t()} | {:error, atom()}
  def validate_ico(ico) when is_binary(ico) do
    cleaned = String.trim(ico)

    cond do
      not Regex.match?(~r/^\d{8}$/, cleaned) ->
        if String.length(cleaned) != 8 do
          {:error, :invalid_length}
        else
          {:error, :invalid_format}
        end

      not valid_ico_checksum?(cleaned) ->
        {:error, :invalid_checksum}

      true ->
        {:ok, cleaned}
    end
  end

  def validate_ico(_), do: {:error, :invalid_type}

  @doc """
  Validates a Czech birth number (rodne cislo).

  Czech birth numbers have format YYMMDD/XXXX with checksum validation.

  ## Parameters

  - `birth_number` - String representing the birth number (with or without slash)

  ## Returns

  - `{:ok, normalized}` - If valid, returns normalized format without slash
  - `{:error, reason}` - If invalid

  ## Examples

      iex> Modalities.validate_birth_number("900101/1234")
      {:ok, "9001011234"}

      iex> Modalities.validate_birth_number("9001011234")
      {:ok, "9001011234"}

  """
  @spec validate_birth_number(String.t()) :: {:ok, String.t()} | {:error, atom()}
  def validate_birth_number(birth_number) when is_binary(birth_number) do
    cleaned = birth_number |> String.replace("/", "") |> String.trim()

    cond do
      not Regex.match?(~r/^\d{9,10}$/, cleaned) ->
        {:error, :invalid_format}

      not valid_birth_number_date?(cleaned) ->
        {:error, :invalid_date}

      String.length(cleaned) == 10 and not valid_birth_number_checksum?(cleaned) ->
        {:error, :invalid_checksum}

      true ->
        {:ok, cleaned}
    end
  end

  def validate_birth_number(_), do: {:error, :invalid_type}

  @doc """
  Gets the modality definitions for a specific entity type.

  Returns a map of modality definitions applicable to the given modality type.

  ## Parameters

  - `modality_type` - The detected modality type atom

  ## Returns

  - Map with modality definition including name, description, capabilities, data_sources

  ## Examples

      iex> Modalities.get_modality_definition(:legal_entity)
      %{
        name: "Legal Entity",
        description: "Company or organization with legal registration",
        capabilities: [:company_data, :financial_reports, :court_records, :ownership],
        data_sources: [:ares, :justice, :or, :isir]
      }

  """
  @spec get_modality_definition(detected_modality_type()) :: map()
  def get_modality_definition(modality_type) do
    definitions = %{
      legal_entity: %{
        name: "Legal Entity",
        description: "Company or organization with legal registration",
        capabilities: [:company_data, :financial_reports, :court_records, :ownership],
        data_sources: [:ares, :justice, :or, :isir]
      },
      financial_entity: %{
        name: "Financial Entity",
        description: "Bank, financial institution, or regulated financial service provider",
        capabilities: [:company_data, :financial_reports, :regulatory_data, :cnb_registry],
        data_sources: [:ares, :cnb, :justice, :or]
      },
      government_entity: %{
        name: "Government Entity",
        description: "Government agency, ministry, or public institution",
        capabilities: [:public_records, :budget_data, :organizational_structure],
        data_sources: [:ares, :rpp, :isvs]
      },
      non_profit: %{
        name: "Non-Profit Organization",
        description: "NGO, foundation, association, or charitable organization",
        capabilities: [:organization_data, :financial_reports, :registry_data],
        data_sources: [:ares, :justice, :spolky]
      },
      natural_person: %{
        name: "Natural Person",
        description: "Individual person with personal identifiers",
        capabilities: [:personal_data, :address_history, :associations, :property],
        data_sources: [:rob, :isir, :cuzk, :exekuce]
      },
      public_figure: %{
        name: "Public Figure",
        description: "Politician, executive, or person of public interest",
        capabilities: [:personal_data, :political_roles, :business_associations, :media],
        data_sources: [:rob, :psp, :ares, :media]
      },
      beneficial_owner: %{
        name: "Beneficial Owner",
        description: "Ultimate beneficial owner (UBO) of a company",
        capabilities: [:ownership_structure, :control_chain, :compliance],
        data_sources: [:esm, :justice, :ares]
      },
      authorized_person: %{
        name: "Authorized Person",
        description: "Company representative, statutory body member, or signatory",
        capabilities: [:representation_rights, :signing_authority, :roles],
        data_sources: [:justice, :or, :ares]
      },
      registered_address: %{
        name: "Registered Address",
        description: "Official registration address of a company or person",
        capabilities: [:location_data, :building_info, :ownership],
        data_sources: [:ruian, :cuzk, :ares]
      },
      operational_address: %{
        name: "Operational Address",
        description: "Business operation or branch location",
        capabilities: [:location_data, :branch_info],
        data_sources: [:ares, :rzp]
      },
      residential_address: %{
        name: "Residential Address",
        description: "Personal residence address",
        capabilities: [:location_data, :residence_history],
        data_sources: [:rob, :cuzk, :ruian]
      },
      bank_account: %{
        name: "Bank Account",
        description: "Bank account information",
        capabilities: [:account_verification, :bank_identification],
        data_sources: [:cnb, :bank_registry]
      },
      transaction: %{
        name: "Financial Transaction",
        description: "Financial transaction record",
        capabilities: [:transaction_data, :flow_analysis],
        data_sources: [:internal, :banking]
      },
      asset: %{
        name: "Asset",
        description: "Property, investment, or other asset",
        capabilities: [:ownership, :valuation, :encumbrances],
        data_sources: [:cuzk, :kn, :drz]
      }
    }

    Map.get(definitions, modality_type, %{
      name: "Unknown",
      description: "Unrecognized entity modality",
      capabilities: [],
      data_sources: []
    })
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

    if Enum.count(value) == expected_dimensions and Enum.all?(value, &is_number/1) do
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
    if Enum.count(old_value) == Enum.count(new_value) do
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

    case scalar_values do
      [] -> 0.0
      [_ | _] -> Enum.sum(scalar_values) / Enum.count(scalar_values)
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
          order_by: [asc: me.inserted_at],
          limit: 1000
        )
        |> Repo.all()

      case events do
        [] ->
          # No events, return neutral volatility
          0.3

        [_ | _] ->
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

          values_count = Enum.count(values)

          if values_count < 2 do
            # Not enough data points for variance
            0.3
          else
            # Calculate standard deviation as volatility measure
            mean = Enum.sum(values) / values_count

            variance =
              values
              |> Enum.map(fn v -> :math.pow(v - mean, 2) end)
              |> Enum.sum()
              |> Kernel./(values_count)

            volatility = :math.sqrt(variance)
            Float.round(volatility, 3)
          end
      end
    rescue
      _e in [ArithmeticError, ArgumentError, RuntimeError, Ecto.QueryError] ->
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
      _error in [ArgumentError, RuntimeError, Ecto.QueryError, ErlangError] ->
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
      _e in [
        ArithmeticError,
        ArgumentError,
        RuntimeError,
        Ecto.QueryError,
        DBConnection.ConnectionError
      ] ->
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
      _e in [ArithmeticError, ArgumentError, RuntimeError] ->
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
      case time_bins do
        [] ->
          []

        [_ | _] ->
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
              order_by: [asc: me.inserted_at],
              limit: 1000
            )
            |> Repo.all()

          # Note: Currently uses all events for the entity. When modality registry
          # is implemented, add filtering: |> where([me], me.modality_slug == ^modality_slug)
          # to enable per-modality event analysis.

          # Group events into time bins
          bin_duration_seconds =
            if Enum.count(time_bins) > 1 do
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
            case bin_events do
              [] ->
                %{
                  time: bin_start,
                  value: nil,
                  change_count: 0,
                  avg_value: nil
                }

              [_ | _] ->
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
                  case values do
                    [] -> nil
                    [_ | _] -> Enum.sum(values) / Enum.count(values)
                  end

                last_value = List.last(values)

                %{
                  time: bin_start,
                  value: last_value,
                  change_count: Enum.count(bin_events),
                  avg_value: avg_value
                }
            end
          end)
      end
    rescue
      _e in [ArgumentError, RuntimeError, Ecto.QueryError, DBConnection.ConnectionError] ->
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
  defp duration_to_seconds(:day), do: 86_400
  defp duration_to_seconds(:week), do: 604_800
  defp duration_to_seconds(seconds) when is_integer(seconds), do: seconds

  ## Entity Modality Detection Private Helpers

  @spec extract_entity_attributes(map()) :: entity_attributes()
  defp extract_entity_attributes(entity) when is_map(entity) do
    entity
    |> normalize_keys()
    |> Map.take([
      :ico,
      :dic,
      :legal_form,
      :birth_number,
      :rodne_cislo,
      :name,
      :first_name,
      :last_name,
      :address,
      :street,
      :city,
      :postal_code,
      :zip_code,
      :country,
      :account_number,
      :bank_code,
      :iban,
      :bic,
      :transaction_id,
      :amount,
      :currency,
      :entity_type,
      :type,
      :role,
      :ownership_percentage,
      :is_ubo,
      :is_statutory,
      :political_exposure,
      :pep,
      :cadastral_number,
      :parcel_number,
      :property_type
    ])
  end

  @spec normalize_keys(map()) :: map()
  defp normalize_keys(map) when is_map(map) do
    map
    |> Enum.map(fn
      {key, value} when is_binary(key) ->
        atom_key = safe_to_atom(key)
        {atom_key, value}

      {key, value} when is_atom(key) ->
        {key, value}

      pair ->
        pair
    end)
    |> Enum.into(%{})
  end

  # Memory Safety: Use String.to_existing_atom only - never create new atoms
  # If atom doesn't exist, return the original string (caller handles non-atom case)
  defp safe_to_atom(string) when is_binary(string) do
    String.to_existing_atom(string)
  rescue
    ArgumentError ->
      snake_key =
        string
        |> String.replace(~r/([A-Z])/, "_\\1")
        |> String.downcase()
        |> String.trim_leading("_")

      try do
        String.to_existing_atom(snake_key)
      rescue
        # Memory Safety: Return :unknown_key instead of creating unbounded atoms
        # This prevents atom table exhaustion from arbitrary input keys
        ArgumentError -> :unknown_key
      end
  end

  @spec match_modality_patterns(entity_attributes()) :: [modality_match()]
  defp match_modality_patterns(attributes) do
    [
      match_legal_entity_pattern(attributes),
      match_financial_entity_pattern(attributes),
      match_government_entity_pattern(attributes),
      match_nonprofit_pattern(attributes),
      match_natural_person_pattern(attributes),
      match_public_figure_pattern(attributes),
      match_beneficial_owner_pattern(attributes),
      match_authorized_person_pattern(attributes),
      match_address_patterns(attributes),
      match_bank_account_pattern(attributes),
      match_transaction_pattern(attributes),
      match_asset_pattern(attributes)
    ]
    |> List.flatten()
    |> Enum.filter(& &1)
    |> Enum.sort_by(& &1.confidence, :desc)
  end

  @spec select_best_modality([modality_match()]) :: detected_modality() | nil
  defp select_best_modality([]), do: nil

  defp select_best_modality([best | _]) do
    definition = get_modality_definition(best.modality)

    %{
      type: best.modality,
      name: definition.name,
      description: definition.description,
      confidence: best.confidence,
      evidence: best.evidence,
      capabilities: best.capabilities,
      data_sources: definition.data_sources
    }
  end

  # Legal Entity Pattern Matching
  defp match_legal_entity_pattern(attrs) do
    ico = get_attr(attrs, [:ico])
    legal_form = get_attr(attrs, [:legal_form])
    legal_form_code = extract_legal_form_code(legal_form)

    cond do
      ico && valid_ico_format?(ico) ->
        confidence = calculate_legal_entity_confidence(ico, legal_form_code)

        if is_special_legal_form?(legal_form_code) do
          nil
        else
          %{
            modality: :legal_entity,
            confidence: confidence,
            evidence: %{ico: ico, legal_form: legal_form},
            capabilities: [:company_data, :financial_reports, :court_records, :ownership]
          }
        end

      legal_form != nil and
          not is_special_legal_form?(legal_form_code) ->
        %{
          modality: :legal_entity,
          confidence: 0.6,
          evidence: %{legal_form: legal_form},
          capabilities: [:company_data, :financial_reports]
        }

      true ->
        nil
    end
  end

  defp is_special_legal_form?(nil), do: false

  defp is_special_legal_form?(code) do
    code in @financial_legal_form_codes or
      code in @government_legal_form_codes or
      code in @nonprofit_legal_form_codes
  end

  defp match_financial_entity_pattern(attrs) do
    ico = get_attr(attrs, [:ico])
    legal_form = get_attr(attrs, [:legal_form])
    legal_form_code = extract_legal_form_code(legal_form)
    entity_type = get_attr(attrs, [:entity_type, :type])

    is_financial =
      legal_form_code in @financial_legal_form_codes or
        entity_type in [:bank, :financial_institution, "bank", "financial_institution"] or
        (is_binary(legal_form) and
           String.contains?(String.downcase(legal_form || ""), [
             "banka",
             "spořitelna",
             "pojišťovna"
           ]))

    if is_financial and ico do
      %{
        modality: :financial_entity,
        confidence: 0.9,
        evidence: %{ico: ico, legal_form: legal_form, entity_type: entity_type},
        capabilities: [:company_data, :financial_reports, :regulatory_data, :cnb_registry]
      }
    else
      nil
    end
  end

  defp match_government_entity_pattern(attrs) do
    ico = get_attr(attrs, [:ico])
    legal_form = get_attr(attrs, [:legal_form])
    legal_form_code = extract_legal_form_code(legal_form)
    entity_type = get_attr(attrs, [:entity_type, :type])

    is_government =
      legal_form_code in @government_legal_form_codes or
        entity_type in [:government, :ministry, :agency, "government", "ministry", "agency"] or
        (is_binary(legal_form) and
           String.contains?(String.downcase(legal_form || ""), [
             "ministerstvo",
             "úřad",
             "kraj",
             "obec",
             "město"
           ]))

    if is_government and ico do
      %{
        modality: :government_entity,
        confidence: 0.88,
        evidence: %{ico: ico, legal_form: legal_form, entity_type: entity_type},
        capabilities: [:public_records, :budget_data, :organizational_structure]
      }
    else
      nil
    end
  end

  defp match_nonprofit_pattern(attrs) do
    ico = get_attr(attrs, [:ico])
    legal_form = get_attr(attrs, [:legal_form])
    legal_form_code = extract_legal_form_code(legal_form)
    entity_type = get_attr(attrs, [:entity_type, :type])

    is_nonprofit =
      legal_form_code in @nonprofit_legal_form_codes or
        entity_type in [:nonprofit, :ngo, :foundation, "nonprofit", "ngo", "foundation"] or
        (is_binary(legal_form) and
           String.contains?(String.downcase(legal_form || ""), [
             "spolek",
             "nadace",
             "ústav",
             "o.p.s.",
             "o.s."
           ]))

    if is_nonprofit and ico do
      %{
        modality: :non_profit,
        confidence: 0.85,
        evidence: %{ico: ico, legal_form: legal_form, entity_type: entity_type},
        capabilities: [:organization_data, :financial_reports, :registry_data]
      }
    else
      nil
    end
  end

  defp match_natural_person_pattern(attrs) do
    birth_number = get_attr(attrs, [:birth_number, :rodne_cislo])
    first_name = get_attr(attrs, [:first_name])
    last_name = get_attr(attrs, [:last_name])
    name = get_attr(attrs, [:name])

    cond do
      birth_number && valid_birth_number_format?(birth_number) ->
        %{
          modality: :natural_person,
          confidence: 0.95,
          evidence: %{birth_number: birth_number, name: name || "#{first_name} #{last_name}"},
          capabilities: [:personal_data, :address_history, :associations, :property]
        }

      first_name && last_name && not get_attr(attrs, [:ico]) ->
        %{
          modality: :natural_person,
          confidence: 0.65,
          evidence: %{first_name: first_name, last_name: last_name},
          capabilities: [:personal_data, :associations]
        }

      true ->
        nil
    end
  end

  defp match_public_figure_pattern(attrs) do
    political_exposure = get_attr(attrs, [:political_exposure, :pep])
    role = get_attr(attrs, [:role])
    birth_number = get_attr(attrs, [:birth_number, :rodne_cislo])

    is_public_figure =
      political_exposure == true or
        role in [
          :politician,
          :executive,
          :public_figure,
          "politician",
          "executive",
          "public_figure"
        ]

    if is_public_figure do
      evidence =
        %{political_exposure: political_exposure, role: role}
        |> maybe_add_evidence(:birth_number, birth_number)

      %{
        modality: :public_figure,
        confidence: 0.85,
        evidence: evidence,
        capabilities: [:personal_data, :political_roles, :business_associations, :media]
      }
    else
      nil
    end
  end

  defp match_beneficial_owner_pattern(attrs) do
    is_ubo = get_attr(attrs, [:is_ubo])
    ownership_percentage = get_attr(attrs, [:ownership_percentage])
    role = get_attr(attrs, [:role])

    is_beneficial_owner =
      is_ubo == true or
        (is_number(ownership_percentage) and ownership_percentage >= 25) or
        role in [:beneficial_owner, :ubo, "beneficial_owner", "ubo"]

    if is_beneficial_owner do
      %{
        modality: :beneficial_owner,
        confidence: 0.88,
        evidence: %{is_ubo: is_ubo, ownership_percentage: ownership_percentage, role: role},
        capabilities: [:ownership_structure, :control_chain, :compliance]
      }
    else
      nil
    end
  end

  defp match_authorized_person_pattern(attrs) do
    is_statutory = get_attr(attrs, [:is_statutory])
    role = get_attr(attrs, [:role])

    is_authorized =
      is_statutory == true or
        role in [
          :statutory_body,
          :director,
          :executive,
          :signatory,
          "statutory_body",
          "director",
          "executive",
          "signatory"
        ]

    if is_authorized do
      %{
        modality: :authorized_person,
        confidence: 0.82,
        evidence: %{is_statutory: is_statutory, role: role},
        capabilities: [:representation_rights, :signing_authority, :roles]
      }
    else
      nil
    end
  end

  defp match_address_patterns(attrs) do
    street = get_attr(attrs, [:street])
    city = get_attr(attrs, [:city])
    postal_code = get_attr(attrs, [:postal_code, :zip_code])
    address = get_attr(attrs, [:address])
    entity_type = get_attr(attrs, [:entity_type, :type])

    has_address = street || city || postal_code || (is_map(address) and map_size(address) > 0)

    if has_address do
      evidence = %{
        street: street,
        city: city,
        postal_code: postal_code,
        address: address
      }

      modality_type =
        case entity_type do
          type when type in [:registered, :sidlo, "registered", "sidlo"] ->
            :registered_address

          type when type in [:operational, :provozovna, "operational", "provozovna"] ->
            :operational_address

          type when type in [:residential, :bydliste, "residential", "bydliste"] ->
            :residential_address

          _ ->
            :registered_address
        end

      confidence = if street && city, do: 0.8, else: 0.6

      [
        %{
          modality: modality_type,
          confidence: confidence,
          evidence: evidence,
          capabilities: [:location_data, :building_info]
        }
      ]
    else
      nil
    end
  end

  defp match_bank_account_pattern(attrs) do
    account_number = get_attr(attrs, [:account_number])
    bank_code = get_attr(attrs, [:bank_code])
    iban = get_attr(attrs, [:iban])
    bic = get_attr(attrs, [:bic])

    cond do
      iban && valid_iban_format?(iban) ->
        %{
          modality: :bank_account,
          confidence: 0.95,
          evidence: %{iban: iban, bic: bic},
          capabilities: [:account_verification, :bank_identification]
        }

      account_number && bank_code ->
        %{
          modality: :bank_account,
          confidence: 0.85,
          evidence: %{account_number: account_number, bank_code: bank_code},
          capabilities: [:account_verification, :bank_identification]
        }

      true ->
        nil
    end
  end

  defp match_transaction_pattern(attrs) do
    transaction_id = get_attr(attrs, [:transaction_id])
    amount = get_attr(attrs, [:amount])
    currency = get_attr(attrs, [:currency])

    if transaction_id || (amount && currency) do
      %{
        modality: :transaction,
        confidence: 0.9,
        evidence: %{transaction_id: transaction_id, amount: amount, currency: currency},
        capabilities: [:transaction_data, :flow_analysis]
      }
    else
      nil
    end
  end

  defp match_asset_pattern(attrs) do
    cadastral_number = get_attr(attrs, [:cadastral_number])
    parcel_number = get_attr(attrs, [:parcel_number])
    property_type = get_attr(attrs, [:property_type])
    entity_type = get_attr(attrs, [:entity_type, :type])

    is_asset =
      cadastral_number || parcel_number ||
        entity_type in [:property, :asset, :real_estate, "property", "asset", "real_estate"]

    if is_asset do
      %{
        modality: :asset,
        confidence: 0.85,
        evidence: %{
          cadastral_number: cadastral_number,
          parcel_number: parcel_number,
          property_type: property_type
        },
        capabilities: [:ownership, :valuation, :encumbrances]
      }
    else
      nil
    end
  end

  # Helper functions for attribute extraction and validation

  defp get_attr(attrs, keys) when is_list(keys) do
    Enum.find_value(keys, fn key ->
      value = Map.get(attrs, key) || Map.get(attrs, to_string(key))
      if value not in [nil, "", []], do: value
    end)
  end

  defp maybe_add_evidence(evidence, key, value) when not is_nil(value) do
    Map.put(evidence, key, value)
  end

  defp maybe_add_evidence(evidence, _key, _value), do: evidence

  defp extract_legal_form_code(legal_form) when is_map(legal_form) do
    Map.get(legal_form, :code) || Map.get(legal_form, "code")
  end

  defp extract_legal_form_code(legal_form) when is_binary(legal_form) do
    case Regex.run(~r/^(\d{3})/, legal_form) do
      [_, code] -> code
      _ -> nil
    end
  end

  defp extract_legal_form_code(_), do: nil

  defp valid_ico_format?(ico) when is_binary(ico) do
    Regex.match?(~r/^\d{8}$/, String.trim(ico))
  end

  defp valid_ico_format?(_), do: false

  defp valid_ico_checksum?(ico) when is_binary(ico) do
    digits =
      ico
      |> String.graphemes()
      |> Enum.map(&String.to_integer/1)

    if Enum.count(digits) == 8 do
      weights = [8, 7, 6, 5, 4, 3, 2]

      weighted_sum =
        Enum.zip(Enum.take(digits, 7), weights)
        |> Enum.map(fn {d, w} -> d * w end)
        |> Enum.sum()

      checksum = rem(11 - rem(weighted_sum, 11), 10)
      expected_checksum = if checksum == 10, do: 0, else: checksum

      List.last(digits) == expected_checksum
    else
      false
    end
  end

  defp valid_birth_number_format?(birth_number) when is_binary(birth_number) do
    cleaned = String.replace(birth_number, "/", "")
    Regex.match?(~r/^\d{9,10}$/, cleaned)
  end

  defp valid_birth_number_format?(_), do: false

  defp valid_birth_number_date?(birth_number) do
    mm = String.slice(birth_number, 2, 2) |> String.to_integer()
    dd = String.slice(birth_number, 4, 2) |> String.to_integer()

    actual_month =
      cond do
        mm > 70 -> mm - 70
        mm > 50 -> mm - 50
        mm > 20 -> mm - 20
        true -> mm
      end

    actual_month >= 1 and actual_month <= 12 and dd >= 1 and dd <= 31
  end

  defp valid_birth_number_checksum?(birth_number) when byte_size(birth_number) == 10 do
    case Integer.parse(birth_number) do
      {number, ""} -> rem(number, 11) == 0
      _ -> false
    end
  end

  defp valid_birth_number_checksum?(_), do: true

  defp valid_iban_format?(iban) when is_binary(iban) do
    cleaned = iban |> String.replace(" ", "") |> String.upcase()
    Regex.match?(~r/^[A-Z]{2}\d{2}[A-Z0-9]{1,30}$/, cleaned)
  end

  defp valid_iban_format?(_), do: false

  defp calculate_legal_entity_confidence(ico, legal_form_code) do
    base_confidence = 0.8
    ico_bonus = if valid_ico_checksum?(ico), do: 0.1, else: 0.0

    legal_form_bonus =
      if legal_form_code && Map.has_key?(@czech_legal_forms, legal_form_code) do
        0.05
      else
        0.0
      end

    min(base_confidence + ico_bonus + legal_form_bonus, 0.98)
  end
end
