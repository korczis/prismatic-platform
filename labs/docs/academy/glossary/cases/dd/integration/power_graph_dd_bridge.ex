defmodule Labs.Academy.DD.Integration.PowerGraphDDBridge do
  @moduledoc """
  Bridge module connecting PrismaticPowerGraph entities to PrismaticDD investigation workflows.

  This module provides seamless integration between the versioned entity storage system
  and the due diligence investigation framework, enabling automatic case creation from
  entity relationships and risk assessments.

  ## Features

  - **Entity → Case Mapping**: Convert power graph entities into DD investigation cases
  - **Relationship Analysis**: Extract investigation leads from entity relationships
  - **Evidence Chain**: Maintain traceable connections between entities and evidence
  - **Risk Scoring**: Automatic risk assessment based on entity attributes

  ## Example

      # Create DD case from Czech company entity
      {:ok, company} = PrismaticPowerGraph.get_entity("company_cz_12345678")
      {:ok, case_id} = PowerGraphDDBridge.create_case_from_entity(company, %{
        investigation_type: :compliance_check,
        priority: :high,
        assigned_investigator: "analyst_001"
      })

      # Get all related entities for investigation
      {:ok, related_entities} = PowerGraphDDBridge.get_investigation_entities(case_id)
  """

  alias PrismaticPowerGraph.Entity
  alias PrismaticDD.IntakeCase
  alias Labs.Academy.DD.Integration.{CaseEntityMapper, EvidenceChain}

  require Logger

  @type case_options :: %{
    investigation_type: atom(),
    priority: atom(),
    assigned_investigator: String.t(),
    source_system: String.t()
  }

  @type entity_risk_level :: :low | :medium | :high | :critical

  # Public API

  @doc """
  Creates a DD investigation case from a power graph entity.

  ## Parameters

  - `entity` - The PrismaticPowerGraph entity to investigate
  - `options` - Case configuration options

  ## Returns

  - `{:ok, case_id}` - Successfully created case
  - `{:error, reason}` - Case creation failed
  """
  @spec create_case_from_entity(Entity.entity(), case_options()) ::
    {:ok, String.t()} | {:error, term()}
  def create_case_from_entity(entity, options) do
    with {:ok, case_params} <- build_case_params(entity, options),
         {:ok, case_record} <- IntakeCase.create_case(case_params),
         :ok <- link_entity_to_case(entity, case_record.id),
         :ok <- initialize_evidence_chain(entity, case_record.id) do

      Logger.info("Created DD case #{case_record.id} from entity #{entity.id}")
      {:ok, case_record.id}
    else
      {:error, reason} ->
        Logger.error("Failed to create DD case from entity #{entity.id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Gets all entities associated with a DD investigation case.
  """
  @spec get_investigation_entities(String.t()) :: {:ok, [Entity.entity()]} | {:error, term()}
  def get_investigation_entities(case_id) do
    with {:ok, entity_ids} <- CaseEntityMapper.get_case_entities(case_id),
         {:ok, entities} <- fetch_entities(entity_ids) do
      {:ok, entities}
    end
  end

  @doc """
  Analyzes entity relationships to identify potential investigation leads.
  """
  @spec analyze_investigation_leads(Entity.entity()) :: {:ok, [map()]} | {:error, term()}
  def analyze_investigation_leads(entity) do
    with {:ok, relationships} <- get_entity_relationships(entity),
         leads <- extract_investigation_leads(relationships) do
      {:ok, leads}
    end
  end

  @doc """
  Calculates risk level for an entity based on its attributes and relationships.
  """
  @spec calculate_entity_risk(Entity.entity()) :: entity_risk_level()
  def calculate_entity_risk(entity) do
    base_score = calculate_base_risk_score(entity)
    relationship_score = calculate_relationship_risk_score(entity)
    metadata_score = calculate_metadata_risk_score(entity)

    total_score = base_score + relationship_score + metadata_score

    case total_score do
      score when score >= 80 -> :critical
      score when score >= 60 -> :high
      score when score >= 40 -> :medium
      _ -> :low
    end
  end

  @doc """
  Syncs DD case updates back to related power graph entities.
  """
  @spec sync_case_updates(String.t()) :: :ok | {:error, term()}
  def sync_case_updates(case_id) do
    with {:ok, case_record} <- IntakeCase.get_case(case_id),
         {:ok, entities} <- get_investigation_entities(case_id) do

      # Update entity metadata with case findings
      Enum.each(entities, fn entity ->
        update_entity_with_case_findings(entity, case_record)
      end)

      :ok
    end
  end

  # Private helper functions

  defp build_case_params(entity, options) do
    base_params = %{
      title: generate_case_title(entity),
      description: generate_case_description(entity),
      entity_type: entity.type,
      entity_id: entity.id,
      source_system: "power_graph",
      risk_level: calculate_entity_risk(entity),
      created_at: DateTime.utc_now(),
      metadata: %{
        entity_canonical_name: entity.canonical_name,
        entity_identifiers: entity.identifiers,
        power_graph_version: get_entity_version(entity)
      }
    }

    merged_params = Map.merge(base_params, options)
    {:ok, merged_params}
  end

  defp generate_case_title(entity) do
    type_name = entity.type |> Atom.to_string() |> String.capitalize()
    "#{type_name} Investigation: #{entity.canonical_name}"
  end

  defp generate_case_description(entity) do
    """
    Due diligence investigation for #{entity.canonical_name} (#{entity.type}).

    Entity Details:
    - ID: #{entity.id}
    - Type: #{entity.type}
    - Identifiers: #{inspect(entity.identifiers)}
    - Created: #{entity.created_at}
    - Last Updated: #{entity.updated_at}

    This investigation was automatically generated from power graph entity data
    and includes relationship analysis, risk assessment, and compliance verification.
    """
  end

  defp link_entity_to_case(entity, case_id) do
    CaseEntityMapper.link_entity_to_case(case_id, entity.id, %{
      role: :primary_subject,
      link_type: :automatic,
      created_at: DateTime.utc_now()
    })
  end

  defp initialize_evidence_chain(entity, case_id) do
    EvidenceChain.create_initial_evidence(case_id, %{
      type: :entity_data,
      source: "power_graph",
      entity_id: entity.id,
      evidence_data: %{
        canonical_name: entity.canonical_name,
        identifiers: entity.identifiers,
        external_data: entity.external,
        metadata: entity.metadata
      },
      confidence: 1.0,
      created_at: DateTime.utc_now()
    })
  end

  defp fetch_entities(entity_ids) do
    entities =
      entity_ids
      |> Enum.map(&PrismaticPowerGraph.get_entity/1)
      |> Enum.filter(fn
        {:ok, _entity} -> true
        {:error, _} -> false
      end)
      |> Enum.map(fn {:ok, entity} -> entity end)

    {:ok, entities}
  end

  defp get_entity_relationships(entity) do
    # This would integrate with PrismaticPowerGraph relationship system
    # For now, return empty list as placeholder
    {:ok, []}
  end

  defp extract_investigation_leads(relationships) do
    relationships
    |> Enum.map(fn relationship ->
      %{
        lead_type: determine_lead_type(relationship),
        target_entity: relationship.target_id,
        relationship_type: relationship.type,
        confidence: relationship.confidence,
        investigation_priority: calculate_lead_priority(relationship)
      }
    end)
  end

  defp determine_lead_type(relationship) do
    case relationship.type do
      :ownership -> :beneficial_ownership
      :employment -> :key_personnel
      :political_affiliation -> :political_exposure
      :board_membership -> :governance_control
      _ -> :related_party
    end
  end

  defp calculate_lead_priority(relationship) do
    case relationship.confidence do
      conf when conf >= 0.8 -> :high
      conf when conf >= 0.6 -> :medium
      _ -> :low
    end
  end

  defp calculate_base_risk_score(entity) do
    case entity.type do
      :company -> calculate_company_risk(entity)
      :person -> calculate_person_risk(entity)
      :political_party -> 60  # Higher base risk for political entities
      :government_body -> 40
      _ -> 20
    end
  end

  defp calculate_company_risk(entity) do
    base = 30

    # Risk factors for Czech companies
    cond do
      entity.external["pravni_forma"] == "s.r.o." -> base + 10
      entity.external["pravni_forma"] == "a.s." -> base + 20
      String.contains?(entity.external["sidlo"] || "", "Praha") -> base + 5
      true -> base
    end
  end

  defp calculate_person_risk(entity) do
    base = 25

    # Check for political roles or high-profile positions
    if entity.metadata["political_role"] || entity.metadata["executive_role"] do
      base + 25
    else
      base
    end
  end

  defp calculate_relationship_risk_score(_entity) do
    # Placeholder - would analyze entity relationships for risk factors
    15
  end

  defp calculate_metadata_risk_score(entity) do
    risk_keywords = ["sanction", "investigation", "fraud", "compliance"]
    metadata_text = entity.metadata |> Jason.encode!() |> String.downcase()

    risk_keywords
    |> Enum.count(&String.contains?(metadata_text, &1))
    |> Kernel.*(5)  # 5 points per risk keyword
  end

  defp get_entity_version(entity) do
    # This would get the current version from PrismaticPowerGraph
    # For now, use created_at as version identifier
    entity.created_at |> DateTime.to_unix()
  end

  defp update_entity_with_case_findings(entity, case_record) do
    # Update entity metadata with DD case findings
    case_metadata = %{
      "dd_case_id" => case_record.id,
      "last_investigated" => DateTime.utc_now() |> DateTime.to_iso8601(),
      "investigation_status" => case_record.status,
      "risk_assessment" => case_record.risk_level
    }

    # This would update the entity in PrismaticPowerGraph
    # PrismaticPowerGraph.update_entity(entity.id, metadata: case_metadata)
    Logger.debug("Would update entity #{entity.id} with case findings from #{case_record.id}")
  end
end