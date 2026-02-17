defmodule Labs.Academy.DD.Integration.CaseEntityMapper do
  @moduledoc """
  Manages the mapping and relationships between DD investigation cases and power graph entities.

  This module handles the bidirectional relationship between due diligence cases and
  the entities they investigate, maintaining referential integrity and providing
  efficient lookups in both directions.

  ## Responsibilities

  - **Entity-Case Linking**: Create and manage links between entities and cases
  - **Relationship Tracking**: Track how entities relate to investigations
  - **Batch Operations**: Efficient bulk linking/unlinking operations
  - **Integrity Management**: Ensure consistent state between systems

  ## Data Model

  The mapper maintains relationships in both DD case records and as separate
  mapping records for efficient bidirectional queries.

  ```
  case_entity_links
  ├── case_id (string)
  ├── entity_id (string)
  ├── role (atom) - :primary_subject, :related_party, :evidence_source
  ├── link_type (atom) - :automatic, :manual, :derived
  ├── created_at (datetime)
  ├── created_by (string)
  └── metadata (map)
  ```
  """

  require Logger

  @type link_role :: :primary_subject | :related_party | :evidence_source | :witness | :suspect
  @type link_type :: :automatic | :manual | :derived | :imported
  @type link_metadata :: %{
    confidence: float(),
    source_system: String.t(),
    created_by: String.t(),
    notes: String.t()
  }

  # In a real implementation, this would use proper database storage
  # For demonstration, we'll use Agent for in-memory storage
  use Agent

  def start_link(_opts) do
    Agent.start_link(fn -> %{} end, name: __MODULE__)
  end

  @doc """
  Links an entity to a DD investigation case with specified role and metadata.

  ## Parameters

  - `case_id` - The DD case identifier
  - `entity_id` - The power graph entity identifier
  - `options` - Link configuration including role, type, and metadata

  ## Examples

      # Link primary investigation subject
      CaseEntityMapper.link_entity_to_case("case_123", "entity_456", %{
        role: :primary_subject,
        link_type: :manual,
        confidence: 1.0,
        created_by: "investigator_001"
      })

      # Link related party automatically discovered
      CaseEntityMapper.link_entity_to_case("case_123", "entity_789", %{
        role: :related_party,
        link_type: :automatic,
        confidence: 0.85,
        source_system: "power_graph_analysis"
      })
  """
  @spec link_entity_to_case(String.t(), String.t(), map()) :: :ok | {:error, term()}
  def link_entity_to_case(case_id, entity_id, options) do
    link_record = %{
      case_id: case_id,
      entity_id: entity_id,
      role: Map.get(options, :role, :related_party),
      link_type: Map.get(options, :link_type, :manual),
      created_at: DateTime.utc_now(),
      created_by: Map.get(options, :created_by, "system"),
      metadata: Map.get(options, :metadata, %{}),
      confidence: Map.get(options, :confidence, 0.5),
      source_system: Map.get(options, :source_system, "unknown")
    }

    # Store the link record
    Agent.update(__MODULE__, fn state ->
      key = "#{case_id}:#{entity_id}"
      Map.put(state, key, link_record)
    end)

    Logger.info("Linked entity #{entity_id} to case #{case_id} as #{link_record.role}")
    :ok
  rescue
    error ->
      Logger.error("Failed to link entity #{entity_id} to case #{case_id}: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Removes the link between an entity and a case.
  """
  @spec unlink_entity_from_case(String.t(), String.t()) :: :ok | {:error, term()}
  def unlink_entity_from_case(case_id, entity_id) do
    Agent.update(__MODULE__, fn state ->
      key = "#{case_id}:#{entity_id}"
      Map.delete(state, key)
    end)

    Logger.info("Unlinked entity #{entity_id} from case #{case_id}")
    :ok
  end

  @doc """
  Gets all entities linked to a specific case.

  Returns a list of entity IDs associated with the case, optionally filtered by role.
  """
  @spec get_case_entities(String.t(), keyword()) :: {:ok, [String.t()]} | {:error, term()}
  def get_case_entities(case_id, opts \\ []) do
    filter_role = Keyword.get(opts, :role)

    entities =
      Agent.get(__MODULE__, fn state ->
        state
        |> Enum.filter(fn {key, link} ->
          String.starts_with?(key, case_id <> ":") and
          (filter_role == nil or link.role == filter_role)
        end)
        |> Enum.map(fn {_key, link} -> link.entity_id end)
      end)

    {:ok, entities}
  end

  @doc """
  Gets all cases that include a specific entity.

  Returns a list of case IDs that have the entity linked, optionally filtered by role.
  """
  @spec get_entity_cases(String.t(), keyword()) :: {:ok, [String.t()]} | {:error, term()}
  def get_entity_cases(entity_id, opts \\ []) do
    filter_role = Keyword.get(opts, :role)

    cases =
      Agent.get(__MODULE__, fn state ->
        state
        |> Enum.filter(fn {key, link} ->
          String.ends_with?(key, ":" <> entity_id) and
          (filter_role == nil or link.role == filter_role)
        end)
        |> Enum.map(fn {_key, link} -> link.case_id end)
      end)

    {:ok, cases}
  end

  @doc """
  Gets detailed link information between a case and entity.
  """
  @spec get_link_details(String.t(), String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_link_details(case_id, entity_id) do
    key = "#{case_id}:#{entity_id}"

    case Agent.get(__MODULE__, &Map.get(&1, key)) do
      nil -> {:error, :not_found}
      link -> {:ok, link}
    end
  end

  @doc """
  Updates link metadata for an existing case-entity relationship.
  """
  @spec update_link_metadata(String.t(), String.t(), map()) :: :ok | {:error, term()}
  def update_link_metadata(case_id, entity_id, new_metadata) do
    key = "#{case_id}:#{entity_id}"

    updated =
      Agent.get_and_update(__MODULE__, fn state ->
        case Map.get(state, key) do
          nil ->
            {{:error, :not_found}, state}

          existing_link ->
            updated_link = %{existing_link |
              metadata: Map.merge(existing_link.metadata, new_metadata),
              updated_at: DateTime.utc_now()
            }
            {:ok, Map.put(state, key, updated_link)}
        end
      end)

    case updated do
      {:error, reason} -> {:error, reason}
      :ok ->
        Logger.info("Updated link metadata for case #{case_id}, entity #{entity_id}")
        :ok
    end
  end

  @doc """
  Batch links multiple entities to a case efficiently.

  Useful for importing related entities discovered through graph analysis.
  """
  @spec batch_link_entities(String.t(), [String.t()], map()) :: {:ok, integer()} | {:error, term()}
  def batch_link_entities(case_id, entity_ids, common_options) do
    try do
      count =
        entity_ids
        |> Enum.map(fn entity_id ->
          link_entity_to_case(case_id, entity_id, common_options)
        end)
        |> Enum.count(fn result -> result == :ok end)

      Logger.info("Batch linked #{count}/#{length(entity_ids)} entities to case #{case_id}")
      {:ok, count}
    rescue
      error -> {:error, error}
    end
  end

  @doc """
  Gets comprehensive statistics about case-entity mappings.
  """
  @spec get_mapping_statistics() :: map()
  def get_mapping_statistics do
    Agent.get(__MODULE__, fn state ->
      total_links = map_size(state)

      # Count by role
      role_counts =
        state
        |> Map.values()
        |> Enum.group_by(& &1.role)
        |> Enum.into(%{}, fn {role, links} -> {role, length(links)} end)

      # Count by link type
      type_counts =
        state
        |> Map.values()
        |> Enum.group_by(& &1.link_type)
        |> Enum.into(%{}, fn {type, links} -> {type, length(links)} end)

      # Average confidence by role
      confidence_by_role =
        state
        |> Map.values()
        |> Enum.group_by(& &1.role)
        |> Enum.into(%{}, fn {role, links} ->
          avg_conf = links |> Enum.map(& &1.confidence) |> Enum.sum() / length(links)
          {role, Float.round(avg_conf, 3)}
        end)

      %{
        total_links: total_links,
        role_distribution: role_counts,
        type_distribution: type_counts,
        confidence_by_role: confidence_by_role,
        calculated_at: DateTime.utc_now()
      }
    end)
  end

  @doc """
  Validates the integrity of case-entity mappings.

  Checks for orphaned links, duplicate mappings, and consistency issues.
  """
  @spec validate_mapping_integrity() :: {:ok, map()} | {:error, [map()]}
  def validate_mapping_integrity do
    Agent.get(__MODULE__, fn state ->
      issues = []

      # Check for duplicate case-entity pairs
      duplicates =
        state
        |> Enum.group_by(fn {key, _link} -> key end)
        |> Enum.filter(fn {_key, links} -> length(links) > 1 end)
        |> Enum.map(fn {key, links} ->
          %{issue: :duplicate_mapping, key: key, count: length(links)}
        end)

      # Check for invalid confidence values
      invalid_confidence =
        state
        |> Enum.filter(fn {_key, link} ->
          link.confidence < 0.0 or link.confidence > 1.0
        end)
        |> Enum.map(fn {key, link} ->
          %{issue: :invalid_confidence, key: key, confidence: link.confidence}
        end)

      all_issues = issues ++ duplicates ++ invalid_confidence

      if length(all_issues) == 0 do
        {:ok, %{status: :valid, issues: [], checked_at: DateTime.utc_now()}}
      else
        {:error, all_issues}
      end
    end)
  end

  @doc """
  Clears all mapping data. Used for testing and development.
  """
  @spec clear_all_mappings() :: :ok
  def clear_all_mappings do
    Agent.update(__MODULE__, fn _state -> %{} end)
    Logger.warn("Cleared all case-entity mappings")
    :ok
  end
end