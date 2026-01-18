defmodule Prismatic.Traits do
  @moduledoc """
  The Traits context for managing behavioral characteristics and capabilities.

  Traits represent static behavioral characteristics that define how entities
  (agents, societies) behave and interact. Unlike modalities, traits are
  relatively stable and represent inherent capabilities or tendencies.

  ## Trait Categories

  - **Cognitive** - Analytical, creative, logical, intuitive
  - **Social** - Collaborative, leadership, empathetic, assertive
  - **Operational** - Persistent, efficient, adaptable, reliable
  - **Risk** - Conservative, aggressive, cautious, bold

  ## Usage Examples

      # Create a new trait
      {:ok, trait} = Traits.create_trait(%{
        slug: "analytical",
        name: "Analytical Thinking",
        category: "cognitive",
        description: "Ability to break down complex problems systematically"
      })

      # Attach trait to an agent
      {:ok, attachment} = Traits.attach_trait(:agent, agent_id, trait.id, %{
        strength: 0.8,
        confidence: 0.9
      })

      # List entity traits
      traits = Traits.list_entity_traits(:agent, agent_id)

  """

  import Ecto.Query, warn: false

  # Trait schema (will be created)
  # INTEGRATION_SEAM: Create actual Ecto schema
  defmodule Trait do
    @moduledoc "Trait schema placeholder"
    defstruct [
      :id,
      :slug,
      :name,
      :category,
      :description,
      :metadata,
      :version,
      :active,
      :inserted_at,
      :updated_at
    ]
  end

  defmodule EntityTrait do
    @moduledoc "Entity-trait attachment schema placeholder"
    defstruct [
      :id,
      :entity_type,
      :entity_id,
      :trait_id,
      :params,
      :strength,
      :confidence,
      :inserted_at
    ]
  end

  @type trait :: %Trait{}
  @type entity_trait :: %EntityTrait{}
  @type entity_type :: :agent | :society
  @type entity_id :: binary() | String.t()

  ## Trait Management

  @doc """
  Lists all available traits.

  ## Options

  - `:category` - Filter by trait category
  - `:active_only` - Only return active traits (default: true)
  - `:limit` - Maximum number of results

  """
  @spec list_traits(keyword()) :: [trait()]
  def list_traits(opts \\ []) do
    # INTEGRATION_SEAM: Implement with actual Ecto query
    mock_traits = [
      %Trait{
        id: Ecto.UUID.generate(),
        slug: "analytical",
        name: "Analytical Thinking",
        category: "cognitive",
        description: "Systematic problem-solving approach",
        metadata: %{},
        version: "1.0",
        active: true,
        inserted_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        updated_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      },
      %Trait{
        id: Ecto.UUID.generate(),
        slug: "collaborative",
        name: "Collaborative",
        category: "social",
        description: "Works effectively with others",
        metadata: %{},
        version: "1.0",
        active: true,
        inserted_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        updated_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      },
      %Trait{
        id: Ecto.UUID.generate(),
        slug: "persistent",
        name: "Persistent",
        category: "operational",
        description: "Continues working despite obstacles",
        metadata: %{},
        version: "1.0",
        active: true,
        inserted_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        updated_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }
    ]

    # Apply filters
    filtered =
      case Keyword.get(opts, :category) do
        nil -> mock_traits
        category -> Enum.filter(mock_traits, &(&1.category == category))
      end

    # Apply limit
    case Keyword.get(opts, :limit) do
      nil -> filtered
      limit -> Enum.take(filtered, limit)
    end
  end

  @doc """
  Gets a single trait by ID.

  Raises `Ecto.NoResultsError` if the trait does not exist.
  """
  @spec get_trait!(binary()) :: trait()
  def get_trait!(id) do
    # INTEGRATION_SEAM: Implement with actual Ecto query
    case Enum.find(list_traits(), &(&1.id == id)) do
      nil -> raise Ecto.NoResultsError, queryable: Trait
      trait -> trait
    end
  end

  @doc """
  Gets a trait by slug.
  """
  @spec get_trait_by_slug(String.t()) :: trait() | nil
  def get_trait_by_slug(slug) do
    # INTEGRATION_SEAM: Implement with actual Ecto query
    Enum.find(list_traits(), &(&1.slug == slug))
  end

  @doc """
  Creates a new trait.

  ## Parameters

  - `attrs` - Trait attributes including:
    - `:slug` - Unique identifier (required)
    - `:name` - Display name (required)
    - `:category` - Trait category (required)
    - `:description` - Trait description
    - `:metadata` - Additional metadata

  """
  @spec create_trait(map()) :: {:ok, trait()} | {:error, term()}
  def create_trait(attrs) do
    # Validate required fields
    with :ok <- validate_required_trait_fields(attrs),
         :ok <- validate_trait_values(attrs) do
      # INTEGRATION_SEAM: Implement with actual Ecto schema
      trait = %Trait{
        id: Ecto.UUID.generate(),
        slug: Map.get(attrs, :slug) || attrs["slug"],
        name: Map.get(attrs, :name) || attrs["name"],
        category: Map.get(attrs, :category) || attrs["category"],
        description: Map.get(attrs, :description) || attrs["description"],
        metadata: Map.get(attrs, :metadata) || attrs["metadata"] || %{},
        version: Map.get(attrs, :version) || attrs["version"] || "1.0",
        active: Map.get(attrs, :active, Map.get(attrs, "active", true)),
        inserted_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        updated_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }

      # Emit telemetry
      :telemetry.execute(
        [:prismatic, :traits, :created],
        %{count: 1},
        %{trait_slug: trait.slug, category: trait.category}
      )

      {:ok, trait}
    end
  end

  defp validate_required_trait_fields(attrs) do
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

  defp validate_trait_values(attrs) do
    name = Map.get(attrs, :name) || attrs["name"]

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

      true ->
        :ok
    end
  end

  @doc """
  Updates a trait.
  """
  @spec update_trait(trait(), map()) :: {:ok, trait()} | {:error, term()}
  def update_trait(trait, attrs) do
    # INTEGRATION_SEAM: Implement with actual Ecto update
    updated_trait = %{
      trait
      | name: Map.get(attrs, :name) || trait.name,
        description: Map.get(attrs, :description) || trait.description,
        metadata: Map.merge(trait.metadata, Map.get(attrs, :metadata) || %{}),
        updated_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :traits, :updated],
      %{count: 1},
      %{trait_id: trait.id}
    )

    {:ok, updated_trait}
  end

  @doc """
  Deletes a trait.
  """
  @spec delete_trait(trait()) :: {:ok, trait()} | {:error, term()}
  def delete_trait(trait) do
    # INTEGRATION_SEAM: Implement with actual Ecto delete
    # Also remove all entity attachments

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :traits, :deleted],
      %{count: 1},
      %{trait_id: trait.id}
    )

    {:ok, trait}
  end

  ## Entity-Trait Attachments

  @doc """
  Attaches a trait to an entity.

  ## Parameters

  - `entity_type` - Type of entity (:agent, :society)
  - `entity_id` - Entity identifier
  - `trait_id` - Trait identifier
  - `params` - Attachment parameters:
    - `:strength` - Trait strength (0.0-1.0)
    - `:confidence` - Confidence in attachment (0.0-1.0)
    - `:metadata` - Additional metadata

  """
  @spec attach_trait(entity_type(), entity_id(), binary(), map()) ::
          {:ok, entity_trait()} | {:error, term()}
  @spec attach_trait(term(), term(), term(), term()) :: term()
  def attach_trait(entity_type, entity_id, trait_id, params \\ %{}) do
    # Validate trait exists
    trait = get_trait!(trait_id)

    # Check for conflicts with existing traits
    case check_trait_conflicts(entity_type, entity_id, trait) do
      :ok ->
        # INTEGRATION_SEAM: Create actual entity_trait record
        attachment = %EntityTrait{
          id: Ecto.UUID.generate(),
          entity_type: entity_type,
          entity_id: entity_id,
          trait_id: trait_id,
          params: params,
          strength: Map.get(params, :strength, 1.0),
          confidence: Map.get(params, :confidence, 1.0),
          inserted_at:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :traits, :attached],
          %{count: 1},
          %{entity_type: entity_type, entity_id: entity_id, trait_slug: trait.slug}
        )

        # Propagate change through cognition system
        Prismatic.Cognition.propagate({entity_type, entity_id}, %{
          type: :trait_attached,
          trait: trait,
          params: params
        })

        {:ok, attachment}

      {:error, conflicts} ->
        {:error, {:trait_conflicts, conflicts}}
    end
  end

  @doc """
  Detaches a trait from an entity.
  """
  @spec detach_trait(entity_type(), entity_id(), binary()) ::
          {:ok, entity_trait()} | {:error, term()}
  @spec detach_trait(term(), term(), term()) :: term()
  def detach_trait(entity_type, entity_id, trait_id) do
    # INTEGRATION_SEAM: Find and delete actual entity_trait record
    case find_entity_trait(entity_type, entity_id, trait_id) do
      attachment ->
        trait = get_trait!(trait_id)

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :traits, :detached],
          %{count: 1},
          %{entity_type: entity_type, entity_id: entity_id, trait_slug: trait.slug}
        )

        # Propagate change through cognition system
        Prismatic.Cognition.propagate({entity_type, entity_id}, %{
          type: :trait_detached,
          trait: trait
        })

        {:ok, attachment}
    end
  end

  @doc """
  Lists all traits attached to an entity.
  """
  @spec list_entity_traits(entity_type(), entity_id()) :: [map()]
  def list_entity_traits(_entity_type, _entity_id) do
    # INTEGRATION_SEAM: Query actual entity_traits table
    mock_attachments = [
      %{
        trait: get_trait_by_slug("analytical"),
        strength: 0.8,
        confidence: 0.9,
        attached_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      },
      %{
        trait: get_trait_by_slug("persistent"),
        strength: 0.9,
        confidence: 0.8,
        attached_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }
    ]

    mock_attachments
  end

  @doc """
  Gets trait statistics for an entity.
  """
  @spec get_entity_trait_stats(entity_type(), entity_id()) :: map()
  def get_entity_trait_stats(entity_type, entity_id) do
    traits = list_entity_traits(entity_type, entity_id)

    %{
      total_traits: Enum.count(traits),
      avg_strength: calculate_average_strength(traits),
      avg_confidence: calculate_average_confidence(traits),
      categories: group_traits_by_category(traits),
      strongest_trait: find_strongest_trait(traits),
      weakest_trait: find_weakest_trait(traits)
    }
  end

  ## Private Helpers

  defp check_trait_conflicts(entity_type, entity_id, new_trait) do
    existing_traits = list_entity_traits(entity_type, entity_id)

    # Check for incompatible traits
    conflicts =
      Enum.filter(existing_traits, fn existing ->
        traits_incompatible?(existing.trait, new_trait)
      end)

    case conflicts do
      [] -> :ok
      conflicts -> {:error, conflicts}
    end
  end

  defp traits_incompatible?(trait1, trait2) do
    # Define incompatible trait pairs
    incompatible_pairs = [
      {"aggressive", "cautious"},
      {"impulsive", "analytical"},
      {"independent", "collaborative"}
    ]

    Enum.any?(incompatible_pairs, fn {t1, t2} ->
      (trait1.slug == t1 and trait2.slug == t2) or
        (trait1.slug == t2 and trait2.slug == t1)
    end)
  end

  defp find_entity_trait(entity_type, entity_id, trait_id) do
    # INTEGRATION_SEAM: Query actual entity_traits table
    # For now, return mock data
    %EntityTrait{
      id: Ecto.UUID.generate(),
      entity_type: entity_type,
      entity_id: entity_id,
      trait_id: trait_id,
      params: %{},
      strength: 0.8,
      confidence: 0.9,
      inserted_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  defp calculate_average_strength(traits) do
    case traits do
      [] -> 0.0
      [_ | _] -> Enum.map(traits, & &1.strength) |> Enum.sum() |> Kernel./(Enum.count(traits))
    end
  end

  defp calculate_average_confidence(traits) do
    case traits do
      [] -> 0.0
      [_ | _] -> Enum.map(traits, & &1.confidence) |> Enum.sum() |> Kernel./(Enum.count(traits))
    end
  end

  defp group_traits_by_category(traits) do
    traits
    |> Enum.group_by(& &1.trait.category)
    |> Enum.map(fn {category, category_traits} ->
      {category, Enum.count(category_traits)}
    end)
    |> Map.new()
  end

  defp find_strongest_trait(traits) do
    Enum.max_by(traits, & &1.strength, fn -> nil end)
  end

  defp find_weakest_trait(traits) do
    Enum.min_by(traits, & &1.strength, fn -> nil end)
  end
end
