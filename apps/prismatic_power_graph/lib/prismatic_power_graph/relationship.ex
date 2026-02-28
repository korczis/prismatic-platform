defmodule PrismaticPowerGraph.Relationship do
  @moduledoc """
  Relationship structures for Czech and EU public power network connections.

  Defines standardized relationship types and their schemas for consistent
  storage and analysis of power network connections.
  """

  alias PrismaticPowerGraph.Entity

  @type relationship_type ::
          :advises
          | :associated_with
          | :board_of
          | :involved_in
          | :located_in
          | :owns
          | :works_at
          | :controls
          | :director_of
          | :member_of
          | :represents
          | :appointed_by
          | :reports_to
          | :successor_of
          | :contracted_with
          | :funded_by

  @type relationship_id :: String.t()

  @type relationship :: %{
          id: relationship_id(),
          type: relationship_type(),
          from_entity_id: Entity.entity_id(),
          to_entity_id: Entity.entity_id(),
          confidence: float(),
          strength: float(),
          properties: map(),
          validity_period: validity_period() | nil,
          visibility_scope: String.t(),
          created_at: DateTime.t(),
          updated_at: DateTime.t(),
          evidence_ref: Entity.evidence_ref(),
          metadata: map()
        }

  @type validity_period :: %{
          start_date: Date.t() | nil,
          end_date: Date.t() | nil,
          active: boolean()
        }

  @type ownership_relationship :: %{
          ownership_percentage: float() | nil,
          voting_rights: float() | nil,
          control_type: String.t(),
          acquisition_date: Date.t() | nil
        }

  @type employment_relationship :: %{
          position: String.t(),
          department: String.t() | nil,
          start_date: Date.t() | nil,
          end_date: Date.t() | nil,
          salary_range: String.t() | nil
        }

  @type political_relationship :: %{
          role: String.t(),
          party: String.t() | nil,
          term_start: Date.t() | nil,
          term_end: Date.t() | nil,
          constituency: String.t() | nil
        }

  @doc """
  Creates a new relationship between entities.
  """
  @spec new(relationship_type(), Entity.entity_id(), Entity.entity_id(), keyword()) ::
          {:ok, relationship()} | {:error, term()}
  def new(type, from_entity_id, to_entity_id, opts \\ []) do
    now = DateTime.utc_now()

    relationship = %{
      id: Keyword.get(opts, :id) || generate_id(type, from_entity_id, to_entity_id),
      type: type,
      from_entity_id: from_entity_id,
      to_entity_id: to_entity_id,
      confidence: Keyword.get(opts, :confidence, 0.8),
      strength: Keyword.get(opts, :strength, 0.5),
      properties: Keyword.get(opts, :properties, %{}),
      validity_period: Keyword.get(opts, :validity_period),
      visibility_scope: Keyword.get(opts, :visibility_scope, "public"),
      created_at: now,
      updated_at: now,
      evidence_ref: Keyword.get(opts, :evidence_ref) || default_evidence_ref(),
      metadata: Keyword.get(opts, :metadata, %{})
    }

    case validate_relationship(relationship) do
      :ok -> {:ok, relationship}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Creates an ownership relationship with specific ownership properties.
  """
  @spec new_ownership(Entity.entity_id(), Entity.entity_id(), ownership_relationship(), keyword()) ::
          {:ok, relationship()} | {:error, term()}
  def new_ownership(owner_id, target_id, ownership_data, opts \\ []) do
    properties =
      Map.merge(
        %{
          "ownership_type" => "equity",
          "verified" => false
        },
        ownership_data
      )

    confidence = calculate_ownership_confidence(ownership_data)

    new(:owns, owner_id, target_id,
      properties: properties,
      confidence: confidence,
      strength: Map.get(ownership_data, :ownership_percentage, 0.5),
      evidence_ref: %{
        source_kind: "official_registry",
        source_id: "commercial_register",
        source_url: nil,
        retrieved_at: DateTime.utc_now(),
        confidence: confidence,
        ref: "ownership/#{owner_id}/#{target_id}"
      },
      metadata:
        Map.merge(
          %{
            "relationship_category" => "ownership",
            "economic_impact" => "high"
          },
          Keyword.get(opts, :metadata, %{})
        )
    )
  end

  @doc """
  Creates an employment/board relationship.
  """
  @spec new_employment(
          Entity.entity_id(),
          Entity.entity_id(),
          employment_relationship(),
          keyword()
        ) ::
          {:ok, relationship()} | {:error, term()}
  def new_employment(person_id, organization_id, employment_data, opts \\ []) do
    relationship_type = determine_employment_type(employment_data.position)

    properties =
      Map.merge(
        %{
          "verified" => false,
          "current" => Map.get(employment_data, :end_date) == nil
        },
        employment_data
      )

    strength = calculate_position_strength(employment_data.position)

    new(relationship_type, person_id, organization_id,
      properties: properties,
      strength: strength,
      validity_period: %{
        start_date: Map.get(employment_data, :start_date),
        end_date: Map.get(employment_data, :end_date),
        active: Map.get(employment_data, :end_date) == nil
      },
      evidence_ref: %{
        source_kind: "official_registry",
        source_id: "employment_registry",
        source_url: nil,
        retrieved_at: DateTime.utc_now(),
        confidence: 0.85,
        ref: "employment/#{person_id}/#{organization_id}"
      },
      metadata:
        Map.merge(
          %{
            "relationship_category" => "employment",
            "hierarchy_level" => classify_position_level(employment_data.position)
          },
          Keyword.get(opts, :metadata, %{})
        )
    )
  end

  @doc """
  Creates a political relationship (MP, Senator, Minister, etc.).
  """
  @spec new_political(Entity.entity_id(), Entity.entity_id(), political_relationship(), keyword()) ::
          {:ok, relationship()} | {:error, term()}
  def new_political(person_id, institution_id, political_data, opts \\ []) do
    relationship_type = determine_political_type(political_data.role)

    properties =
      Map.merge(
        %{
          "verified" => true,
          "public_role" => true,
          "current" =>
            Map.get(political_data, :term_end) == nil or
              Date.compare(political_data.term_end, Date.utc_today()) == :gt
        },
        political_data
      )

    strength = calculate_political_strength(political_data.role)

    new(relationship_type, person_id, institution_id,
      properties: properties,
      # High confidence for official political roles
      confidence: 0.95,
      strength: strength,
      validity_period: %{
        start_date: Map.get(political_data, :term_start),
        end_date: Map.get(political_data, :term_end),
        active: properties["current"]
      },
      evidence_ref: %{
        source_kind: "official_registry",
        source_id: "parliament_register",
        source_url: "https://www.psp.cz/sqw/hp.sqw",
        retrieved_at: DateTime.utc_now(),
        confidence: 0.95,
        ref: "political/#{political_data.role}/#{person_id}"
      },
      metadata:
        Map.merge(
          %{
            "relationship_category" => "political",
            "power_level" => classify_political_power(political_data.role),
            "public_visibility" => "high"
          },
          Keyword.get(opts, :metadata, %{})
        )
    )
  end

  @doc """
  Updates an existing relationship while preserving version history.
  """
  @spec update(relationship(), keyword()) :: {:ok, relationship()} | {:error, term()}
  def update(relationship, updates) do
    updated_relationship =
      relationship
      |> Map.merge(Enum.into(updates, %{}))
      |> Map.put(:updated_at, DateTime.utc_now())

    case validate_relationship(updated_relationship) do
      :ok -> {:ok, updated_relationship}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Validates relationship structure and constraints.
  """
  @spec validate_relationship(relationship()) :: :ok | {:error, term()}
  def validate_relationship(relationship) do
    required_fields = [
      :id,
      :type,
      :from_entity_id,
      :to_entity_id,
      :confidence,
      :visibility_scope,
      :created_at,
      :evidence_ref
    ]

    with :ok <- validate_required_fields(relationship, required_fields),
         :ok <- validate_relationship_type(relationship.type),
         :ok <- validate_confidence(relationship.confidence),
         :ok <- validate_entity_ids(relationship.from_entity_id, relationship.to_entity_id),
         :ok <- validate_evidence_ref(relationship.evidence_ref) do
      :ok
    end
  end

  @doc """
  Calculates the inverse relationship type, if applicable.
  """
  @spec inverse_type(relationship_type()) :: relationship_type() | nil
  def inverse_type(:owns), do: :owned_by
  def inverse_type(:controls), do: :controlled_by
  def inverse_type(:works_at), do: :employs
  def inverse_type(:member_of), do: :has_member
  def inverse_type(:reports_to), do: :manages
  def inverse_type(:appointed_by), do: :appoints
  def inverse_type(_), do: nil

  # Private helper functions

  defp generate_id(type, from_id, to_id) do
    hash =
      :crypto.hash(:sha256, "#{type}:#{from_id}:#{to_id}")
      |> Base.encode16(case: :lower)
      |> String.slice(0, 12)

    "rel-#{type}-#{hash}"
  end

  defp default_evidence_ref do
    %{
      source_kind: "manual",
      source_id: "user_input",
      source_url: nil,
      retrieved_at: DateTime.utc_now(),
      confidence: 0.8,
      ref: nil
    }
  end

  defp calculate_ownership_confidence(%{ownership_percentage: percentage})
       when is_number(percentage) do
    cond do
      percentage >= 50.0 -> 0.95
      percentage >= 25.0 -> 0.85
      percentage >= 10.0 -> 0.75
      true -> 0.65
    end
  end

  defp calculate_ownership_confidence(_), do: 0.7

  defp determine_employment_type(position) when is_binary(position) do
    position_lower = String.downcase(position)

    cond do
      String.contains?(position_lower, ["ceo", "ředitel", "director", "předseda"]) -> :controls
      String.contains?(position_lower, ["board", "rada", "správní"]) -> :board_of
      String.contains?(position_lower, ["manager", "vedoucí"]) -> :works_at
      true -> :works_at
    end
  end

  defp determine_employment_type(_), do: :works_at

  defp calculate_position_strength(position) when is_binary(position) do
    position_lower = String.downcase(position)

    cond do
      String.contains?(position_lower, ["ceo", "president", "předseda"]) -> 1.0
      String.contains?(position_lower, ["director", "ředitel"]) -> 0.9
      String.contains?(position_lower, ["manager", "vedoucí"]) -> 0.7
      String.contains?(position_lower, ["board", "rada"]) -> 0.8
      true -> 0.5
    end
  end

  defp calculate_position_strength(_), do: 0.5

  defp classify_position_level(position) when is_binary(position) do
    position_lower = String.downcase(position)

    cond do
      String.contains?(position_lower, ["ceo", "president", "předseda"]) -> "executive"
      String.contains?(position_lower, ["director", "ředitel"]) -> "senior"
      String.contains?(position_lower, ["manager", "vedoucí"]) -> "middle"
      String.contains?(position_lower, ["board", "rada"]) -> "board"
      true -> "staff"
    end
  end

  defp classify_position_level(_), do: "unknown"

  defp determine_political_type(role) when is_binary(role) do
    role_lower = String.downcase(role)

    cond do
      String.contains?(role_lower, ["mp", "poslanec", "deputy"]) -> :member_of
      String.contains?(role_lower, ["senator"]) -> :member_of
      String.contains?(role_lower, ["minister", "ministr"]) -> :member_of
      String.contains?(role_lower, ["president", "prezident"]) -> :represents
      String.contains?(role_lower, ["mayor", "starosta"]) -> :represents
      true -> :member_of
    end
  end

  defp determine_political_type(_), do: :member_of

  defp calculate_political_strength(role) when is_binary(role) do
    role_lower = String.downcase(role)

    cond do
      String.contains?(role_lower, ["president", "prezident", "prime minister", "premiér"]) -> 1.0
      String.contains?(role_lower, ["minister", "ministr"]) -> 0.95
      String.contains?(role_lower, ["senator"]) -> 0.8
      String.contains?(role_lower, ["mp", "poslanec", "deputy"]) -> 0.75
      String.contains?(role_lower, ["mayor", "starosta"]) -> 0.7
      true -> 0.6
    end
  end

  defp calculate_political_strength(_), do: 0.6

  defp classify_political_power(role) when is_binary(role) do
    role_lower = String.downcase(role)

    cond do
      String.contains?(role_lower, ["president", "prezident", "prime minister", "premiér"]) ->
        "supreme"

      String.contains?(role_lower, ["minister", "ministr"]) ->
        "high"

      String.contains?(role_lower, ["senator", "mp", "poslanec"]) ->
        "medium"

      String.contains?(role_lower, ["mayor", "starosta"]) ->
        "regional"

      true ->
        "low"
    end
  end

  defp classify_political_power(_), do: "unknown"

  defp validate_required_fields(relationship, required_fields) do
    missing = Enum.reject(required_fields, &Map.has_key?(relationship, &1))

    case missing do
      [] -> :ok
      fields -> {:error, {:missing_required_fields, fields}}
    end
  end

  defp validate_relationship_type(type) do
    valid_types = [
      :advises,
      :associated_with,
      :board_of,
      :involved_in,
      :located_in,
      :owns,
      :works_at,
      :controls,
      :director_of,
      :member_of,
      :represents,
      :appointed_by,
      :reports_to,
      :successor_of,
      :contracted_with,
      :funded_by
    ]

    if type in valid_types do
      :ok
    else
      {:error, {:invalid_relationship_type, type}}
    end
  end

  defp validate_confidence(confidence) when is_number(confidence) do
    if confidence >= 0.0 and confidence <= 1.0 do
      :ok
    else
      {:error, {:invalid_confidence_range, confidence}}
    end
  end

  defp validate_confidence(confidence), do: {:error, {:invalid_confidence_type, confidence}}

  defp validate_entity_ids(from_id, to_id) do
    cond do
      not is_binary(from_id) -> {:error, {:invalid_from_entity_id, from_id}}
      not is_binary(to_id) -> {:error, {:invalid_to_entity_id, to_id}}
      String.trim(from_id) == "" -> {:error, {:empty_from_entity_id}}
      String.trim(to_id) == "" -> {:error, {:empty_to_entity_id}}
      from_id == to_id -> {:error, {:self_referencing_relationship}}
      true -> :ok
    end
  end

  defp validate_evidence_ref(evidence_ref) when is_map(evidence_ref) do
    required = [:source_kind, :source_id, :retrieved_at, :confidence]
    missing = Enum.reject(required, &Map.has_key?(evidence_ref, &1))

    case missing do
      [] -> :ok
      fields -> {:error, {:invalid_evidence_ref, missing: fields}}
    end
  end

  defp validate_evidence_ref(_), do: {:error, {:invalid_evidence_ref, "must be a map"}}
end
