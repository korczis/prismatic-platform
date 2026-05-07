defmodule Prismatic.Evidence.Ingestors.AresIngestor do
  @moduledoc """
  Evidence Ingestor for Czech ARES (Administrativní registr ekonomických subjektů).

  Transforms ARES business registry data into Evidence Graph nodes and relations.

  ## Supported Entity Types
  - `:company` - Business entities with ICO, name, legal form
  - `:person` - Statutory representatives (jednatel, prokurista, etc.)
  - `:address` - Registered addresses (sídlo)

  ## Relation Types Produced
  - `:represents` - Person represents company (statutory role)
  - `:located_at` - Company located at address

  ## Example

      # Raw ARES data
      raw_data = %{
        "ico" => "21893641",
        "nazev" => "Navigara AI s.r.o.",
        "sidlo" => %{
          "ulice" => "Václavské náměstí",
          "cisloDomovni" => "1",
          "obec" => "Praha"
        },
        "statutarniOrgany" => [
          %{"jmeno" => "Jan", "prijmeni" => "Novák", "funkce" => "jednatel"}
        ]
      }

      # Transform to Evidence
      {:ok, nodes, relations} = AresIngestor.to_evidence_nodes(raw_data, %{
        tenant_id: "acme_corp",
        investigation_id: "inv_123"
      })

  ## Phase 2.2 - 7 Architectural Pillars Integration
  """

  @behaviour Prismatic.Evidence.Ingestor

  alias Prismatic.Evidence.{Ingestor, Node, Relation}

  require Logger

  @source_type :ares
  @entity_types [:company, :person, :address]
  @base_confidence Ingestor.get_source_confidence(:ares)

  # ============================================================================
  # BEHAVIOUR IMPLEMENTATION
  # ============================================================================

  @impl Ingestor
  @spec to_evidence_nodes(any(), map()) :: {:ok, [Node.t()], [Relation.t()]} | {:error, any()}
  def to_evidence_nodes(raw_data, metadata) do
    tenant_id = Map.fetch!(metadata, :tenant_id)
    investigation_id = Map.get(metadata, :investigation_id)

    try do
      nodes = []
      relations = []

      # Create company node
      {company_node, nodes, relations} =
        create_company_node(raw_data, tenant_id, investigation_id, nodes, relations)

      # Create address node and relation
      {nodes, relations} =
        create_address_node(raw_data, company_node, tenant_id, investigation_id, nodes, relations)

      # Create statutory organ nodes and relations
      {nodes, relations} =
        create_statutory_organ_nodes(
          raw_data,
          company_node,
          tenant_id,
          investigation_id,
          nodes,
          relations
        )

      Logger.debug(
        "[AresIngestor] Created #{length(nodes)} nodes, #{length(relations)} relations " <>
          "for ICO #{get_ico(raw_data)}"
      )

      {:ok, Enum.reverse(nodes), Enum.reverse(relations)}
    rescue
      e ->
        Logger.error("[AresIngestor] Transform failed: #{inspect(e)}")
        {:error, {:transform_failed, e}}
    end
  end

  @impl Ingestor
  def get_source_type, do: @source_type

  @impl Ingestor
  def get_entity_types, do: @entity_types

  # ============================================================================
  # NODE CREATION
  # ============================================================================

  defp create_company_node(raw_data, tenant_id, investigation_id, nodes, relations) do
    ico = get_ico(raw_data)
    name = get_name(raw_data)
    legal_form = get_legal_form(raw_data)

    company_id = generate_node_id("company", ico)

    node =
      Node.new(%{
        id: company_id,
        tenant_id: tenant_id,
        type: :company,
        source: @source_type,
        attributes: %{
          ico: ico,
          name: name,
          legal_form: legal_form,
          registration_date: get_registration_date(raw_data),
          status: get_status(raw_data),
          vat_id: get_vat_id(raw_data),
          raw_data: sanitize_raw_data(raw_data)
        },
        confidence: @base_confidence,
        investigation_id: investigation_id
      })

    {node, [node | nodes], relations}
  end

  defp create_address_node(raw_data, company_node, tenant_id, investigation_id, nodes, relations) do
    case get_address(raw_data) do
      nil ->
        {nodes, relations}

      address_data ->
        address_id = generate_node_id("address", "#{company_node.id}:sidlo")
        full_address = format_address(address_data)

        address_node =
          Node.new(%{
            id: address_id,
            tenant_id: tenant_id,
            type: :address,
            source: @source_type,
            attributes: %{
              full_address: full_address,
              street: Map.get(address_data, "ulice"),
              building_number: Map.get(address_data, "cisloDomovni"),
              city: Map.get(address_data, "obec"),
              postal_code: Map.get(address_data, "psc"),
              country: "CZ"
            },
            confidence: @base_confidence * 0.90,
            investigation_id: investigation_id
          })

        # Company located_at address
        located_at_relation =
          Relation.new(%{
            edge_type: :located_at,
            source_node_id: company_node.id,
            target_node_id: address_id,
            confidence: @base_confidence * 0.90,
            metadata: %{
              relation_type: "sídlo"
            }
          })

        {[address_node | nodes], [located_at_relation | relations]}
    end
  end

  defp create_statutory_organ_nodes(
         raw_data,
         company_node,
         tenant_id,
         investigation_id,
         nodes,
         relations
       ) do
    statutory_organs = get_statutory_organs(raw_data)

    Enum.reduce(statutory_organs, {nodes, relations}, fn organ, {acc_nodes, acc_relations} ->
      person_name = format_person_name(organ)
      role = Map.get(organ, "funkce") || Map.get(organ, "role") || "statutory_organ"

      person_id = generate_node_id("person", "#{company_node.id}:#{person_name}:#{role}")

      person_node =
        Node.new(%{
          id: person_id,
          tenant_id: tenant_id,
          type: :person,
          source: @source_type,
          attributes: %{
            name: person_name,
            first_name: Map.get(organ, "jmeno"),
            last_name: Map.get(organ, "prijmeni"),
            role: role,
            date_from: Map.get(organ, "datumVzniku"),
            date_to: Map.get(organ, "datumZaniku")
          },
          confidence: @base_confidence * 0.85,
          investigation_id: investigation_id
        })

      # Person represents company
      # Note: source_node_id is stored in metadata as the Relation struct
      # only has target_node_id (source is the containing node)
      represents_relation =
        Relation.new(%{
          edge_type: :represents,
          target_node_id: company_node.id,
          confidence: @base_confidence * 0.85,
          metadata: %{
            role: role,
            relation_type: "statutory_representation",
            source_node_id: person_id
          }
        })

      {[person_node | acc_nodes], [represents_relation | acc_relations]}
    end)
  end

  # ============================================================================
  # DATA EXTRACTION HELPERS
  # ============================================================================

  defp get_ico(data) do
    data["ico"] || data["ICO"] || Map.get(data, :ico)
  end

  defp get_name(data) do
    data["nazev"] || data["nazevObchodnihoJmena"] || data["obchodniJmeno"] ||
      data["name"] || Map.get(data, :nazev, "Unknown")
  end

  defp get_legal_form(data) do
    data["pravniForma"] ||
      data["kodPravniFormy"] ||
      data["legal_form"] ||
      data[:pravniForma]
  end

  defp get_registration_date(data) do
    data["datumVzniku"] ||
      data["datumZapisu"] ||
      data["registration_date"] ||
      data[:datumVzniku]
  end

  defp get_status(data) do
    cond do
      data["datumZaniku"] || data["datumVymazu"] -> "inactive"
      true -> "active"
    end
  end

  defp get_vat_id(data) do
    data["dic"] || data["DIC"] || Map.get(data, :dic)
  end

  defp get_address(data) do
    data["sidlo"] ||
      data["adresaSidla"] ||
      data["address"] ||
      Map.get(data, :sidlo)
  end

  defp get_statutory_organs(data) do
    organs = data["statutarniOrgany"] || data["organy"] || data["representatives"] || []

    # Handle nested structure
    cond do
      is_list(organs) -> organs
      is_map(organs) && Map.has_key?(organs, "clen") -> List.wrap(organs["clen"])
      is_map(organs) -> [organs]
      true -> []
    end
  end

  # ============================================================================
  # FORMATTING HELPERS
  # ============================================================================

  defp format_address(address_data) when is_map(address_data) do
    parts =
      [
        Map.get(address_data, "ulice"),
        Map.get(address_data, "cisloDomovni"),
        Map.get(address_data, "obec"),
        Map.get(address_data, "psc")
      ]
      |> Enum.filter(&(&1 != nil))

    Enum.join(parts, ", ")
  end

  defp format_address(_), do: nil

  defp format_person_name(organ) do
    first_name = Map.get(organ, "jmeno") || Map.get(organ, "firstName") || ""
    last_name = Map.get(organ, "prijmeni") || Map.get(organ, "lastName") || ""

    case {first_name, last_name} do
      {"", ""} -> Map.get(organ, "name") || "Unknown"
      {first, last} -> "#{first} #{last}" |> String.trim()
    end
  end

  defp sanitize_raw_data(data) when is_map(data) do
    # Keep essential fields, remove large nested structures for storage efficiency
    data
    |> Map.take(["ico", "nazev", "pravniForma", "datumVzniku", "datumZaniku", "dic", "sidlo"])
  end

  defp sanitize_raw_data(_), do: %{}

  # ============================================================================
  # ID GENERATION
  # ============================================================================

  defp generate_node_id(type, key) do
    hash = :crypto.hash(:sha256, "#{type}:#{key}") |> Base.encode16(case: :lower)
    "#{type}_#{String.slice(hash, 0, 24)}"
  end

  # ARCHER SUPREME: Relation.new/1 now generates its own ID automatically
  # Keep function for potential future use but suppress unused warning
  @doc false
  def _generate_relation_id(source_id, target_id, edge_type) do
    hash =
      :crypto.hash(:sha256, "#{source_id}:#{target_id}:#{edge_type}")
      |> Base.encode16(case: :lower)

    "rel_#{String.slice(hash, 0, 24)}"
  end
end
