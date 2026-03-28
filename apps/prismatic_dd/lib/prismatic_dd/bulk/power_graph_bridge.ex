defmodule PrismaticDd.Bulk.PowerGraphBridge do
  @moduledoc """
  Bridge between PrismaticDd entities and PrismaticPowerGraph entities.

  Creates and maintains bidirectional references between the DD investigation
  system and the versioned PowerGraph storage. Maps OSINT investigation results
  into graph relationships for influence analysis.

  ## Entity Mapping

      DD Entity (person)  --> PowerGraph Entity (czech_person)
      DD Entity (company) --> PowerGraph Entity (czech_company)

  ## Relationship Extraction

  OSINT results are parsed to create PowerGraph relationships:
  - Ownership data -> :owns relationships
  - Board memberships -> :director_of / :board_of relationships
  - Employment -> :works_at relationships
  - Political roles -> :member_of / :represents relationships

  ## Usage

      # Bridge a single DD entity to PowerGraph
      {:ok, ref} = PowerGraphBridge.bridge_entity(:forbes, dd_entity, seed_data)

      # Extract relationships from investigation results
      rel_maps = PowerGraphBridge.extract_relationships(dd_entity)

      # Create PowerGraph relationships from extracted maps
      {:ok, count} = PowerGraphBridge.create_relationships(rel_maps)

      # Batch bridge an entire group
      {:ok, summary} = PowerGraphBridge.bridge_group_entities(:parliament, entity_pairs)
  """

  require Logger

  alias PrismaticDd.Entity, as: DdEntity
  alias PrismaticPowerGraph.Relationship, as: PgRelationship

  @type bridge_ref :: %{
          dd_entity_id: String.t(),
          power_graph_entity_id: String.t(),
          version_id: String.t()
        }

  @type relationship_map :: %{
          from_id: String.t(),
          to_id: String.t(),
          type: atom(),
          properties: map(),
          confidence: float()
        }

  @type bridge_summary :: %{
          bridged: non_neg_integer(),
          failed: non_neg_integer(),
          relationships_created: non_neg_integer()
        }

  @person_groups [:forbes, :parliament, :senate, :local_gov, :pep, :sanctions, :isir, :court_parties]
  @company_groups [:top_firms, :ares_sweep]

  # -- Public API --

  @doc """
  Bridges a single DD entity to a PowerGraph entity.

  Maps the DD entity to the appropriate PowerGraph entity type based on group,
  creates it in the versioned store, and stores cross-reference metadata on both
  the DD entity and the PowerGraph entity for bidirectional lookup.

  ## Parameters

  - `group` - The bulk group this entity belongs to (e.g., `:forbes`, `:parliament`)
  - `dd_entity` - The DD entity struct to bridge
  - `seed_data` - Original seed data used to create the DD entity

  ## Returns

  - `{:ok, %{dd_entity_id: ..., power_graph_entity_id: ..., version_id: ...}}`
  - `{:error, reason}` if the PowerGraph entity creation fails
  """
  @spec bridge_entity(atom(), DdEntity.t(), map()) :: {:ok, bridge_ref()} | {:error, term()}
  def bridge_entity(group, %DdEntity{} = dd_entity, seed_data) do
    dd_type = dd_entity.type
    pg_type = power_graph_entity_type(group, dd_type)

    case dd_type do
      :company ->
        bridge_company(group, dd_entity, seed_data, pg_type)

      :person ->
        bridge_person(group, dd_entity, seed_data, pg_type)

      unsupported ->
        {:error, {:unsupported_entity_type, unsupported}}
    end
  end

  @doc """
  Extracts relationship maps from a DD entity's analysis and investigation results.

  Parses the entity's `analysis` map for OSINT findings that indicate relationships
  such as ownership, directorships, employment, and political roles. Each relationship
  is returned as a map suitable for passing to `create_relationships/1`.

  ## Returns

  A list of relationship maps, each containing:
  - `:from_id` - Source entity PowerGraph ID
  - `:to_id` - Target entity PowerGraph ID
  - `:type` - Relationship type atom (e.g., `:owns`, `:director_of`)
  - `:properties` - Additional relationship properties
  - `:confidence` - Confidence score (0.0 to 1.0)
  """
  @spec extract_relationships(DdEntity.t()) :: [relationship_map()]
  def extract_relationships(%DdEntity{} = dd_entity) do
    analysis = dd_entity.analysis || %{}

    ownership_rels = extract_ownership_relationships(dd_entity, analysis)
    board_rels = extract_board_relationships(dd_entity, analysis)
    employment_rels = extract_employment_relationships(dd_entity, analysis)
    political_rels = extract_political_relationships(dd_entity, analysis)

    ownership_rels ++ board_rels ++ employment_rels ++ political_rels
  end

  @doc """
  Creates PowerGraph relationships from a list of extracted relationship maps.

  Uses the appropriate `PrismaticPowerGraph.Relationship` constructor based on the
  relationship type. Ownership relationships use `new_ownership/4`, employment uses
  `new_employment/4`, political uses `new_political/4`, and all others use `new/4`.

  ## Parameters

  - `relationship_maps` - List of relationship maps from `extract_relationships/1`

  ## Returns

  - `{:ok, count}` with the number of successfully created relationships
  - `{:error, reason}` if a critical failure prevents any relationship creation
  """
  @spec create_relationships([relationship_map()]) :: {:ok, non_neg_integer()} | {:error, term()}
  def create_relationships(relationship_maps) when is_list(relationship_maps) do
    results =
      Enum.map(relationship_maps, fn rel_map ->
        create_single_relationship(rel_map)
      end)

    successful = Enum.count(results, &match?({:ok, _}, &1))
    failed = Enum.count(results, &match?({:error, _}, &1))

    if failed > 0 do
      Logger.warning(
        "[PowerGraphBridge] Created #{successful} relationships, #{failed} failed"
      )
    end

    {:ok, successful}
  end

  @doc """
  Batch bridges a list of DD entities with their seed data for a given group.

  Iterates through each entity-seed pair, bridges the entity to PowerGraph,
  extracts relationships, and creates them. Returns a summary of operations.

  ## Parameters

  - `group` - The bulk group name
  - `entity_pairs` - List of `{dd_entity, seed_data}` tuples

  ## Returns

  - `{:ok, %{bridged: N, failed: N, relationships_created: N}}`
  - `{:error, reason}` if a critical failure prevents the batch operation
  """
  @spec bridge_group_entities(atom(), [{DdEntity.t(), map()}]) ::
          {:ok, bridge_summary()} | {:error, term()}
  def bridge_group_entities(group, entity_pairs) when is_atom(group) and is_list(entity_pairs) do
    {bridged, failed, total_rels} =
      Enum.reduce(entity_pairs, {0, 0, 0}, fn {dd_entity, seed_data}, {ok_count, fail_count, rel_count} ->
        case bridge_entity(group, dd_entity, seed_data) do
          {:ok, _ref} ->
            rel_maps = extract_relationships(dd_entity)

            {:ok, rels_created} = create_relationships(rel_maps)

            {ok_count + 1, fail_count, rel_count + rels_created}

          {:error, reason} ->
            Logger.warning(
              "[PowerGraphBridge] Failed to bridge entity #{dd_entity.id} in group #{group}: #{inspect(reason)}"
            )

            {ok_count, fail_count + 1, rel_count}
        end
      end)

    {:ok, %{bridged: bridged, failed: failed, relationships_created: total_rels}}
  end

  @doc """
  Maps a bulk group to its primary entity type.

  Person-centric groups (e.g., `:forbes`, `:parliament`) return `:person`.
  Company-centric groups (e.g., `:top_firms`, `:ares_sweep`) return `:company`.
  Mixed groups default to `:person` as the primary type.

  ## Examples

      iex> PowerGraphBridge.entity_type_for_group(:forbes)
      :person

      iex> PowerGraphBridge.entity_type_for_group(:top_firms)
      :company
  """
  @spec entity_type_for_group(atom()) :: :person | :company
  def entity_type_for_group(group) when group in @person_groups, do: :person
  def entity_type_for_group(group) when group in @company_groups, do: :company
  def entity_type_for_group(_group), do: :person

  @doc """
  Maps a group and DD entity type to a specific PowerGraph entity type.

  Combines the bulk group context with the DD entity type to determine the most
  specific PowerGraph entity type. For example, a `:person` in the `:parliament`
  group becomes a `:parliament_member` in PowerGraph.

  ## Examples

      iex> PowerGraphBridge.power_graph_entity_type(:parliament, :person)
      :parliament_member

      iex> PowerGraphBridge.power_graph_entity_type(:top_firms, :company)
      :company
  """
  @spec power_graph_entity_type(atom(), atom()) :: atom()
  def power_graph_entity_type(:parliament, :person), do: :parliament_member
  def power_graph_entity_type(:senate, :person), do: :senator
  def power_graph_entity_type(:local_gov, :person), do: :person
  def power_graph_entity_type(:forbes, :person), do: :person
  def power_graph_entity_type(:pep, :person), do: :person
  def power_graph_entity_type(:sanctions, :person), do: :person
  def power_graph_entity_type(:isir, :person), do: :person
  def power_graph_entity_type(:court_parties, :person), do: :person
  def power_graph_entity_type(:top_firms, :company), do: :company
  def power_graph_entity_type(:ares_sweep, :company), do: :company
  def power_graph_entity_type(_group, dd_type), do: dd_type

  # -- Private: Entity Bridging --

  @spec bridge_company(atom(), DdEntity.t(), map(), atom()) ::
          {:ok, bridge_ref()} | {:error, term()}
  defp bridge_company(group, %DdEntity{} = dd_entity, seed_data, pg_type) do
    ico = DdEntity.get_ico(dd_entity) || extract_ico_from_seed(seed_data)

    case ico do
      nil ->
        {:error, {:missing_ico, dd_entity.id}}

      ico_value ->
        company_data = build_company_data(dd_entity, seed_data, ico_value)

        metadata =
          build_bridge_metadata(group, dd_entity, pg_type)

        case PrismaticPowerGraph.create_czech_company(ico_value, company_data, metadata: metadata) do
          {:ok, {version_id, pg_entity}} ->
            store_cross_reference(dd_entity, pg_entity.id, version_id)

            {:ok, %{
              dd_entity_id: dd_entity.id,
              power_graph_entity_id: pg_entity.id,
              version_id: version_id
            }}

          {:error, reason} ->
            {:error, {:power_graph_creation_failed, reason}}
        end
    end
  end

  @spec bridge_person(atom(), DdEntity.t(), map(), atom()) ::
          {:ok, bridge_ref()} | {:error, term()}
  defp bridge_person(group, %DdEntity{} = dd_entity, seed_data, pg_type) do
    person_data = build_person_data(dd_entity, seed_data)

    metadata =
      build_bridge_metadata(group, dd_entity, pg_type)

    case PrismaticPowerGraph.create_czech_person(dd_entity.name, person_data, metadata: metadata) do
      {:ok, {version_id, pg_entity}} ->
        store_cross_reference(dd_entity, pg_entity.id, version_id)

        {:ok, %{
          dd_entity_id: dd_entity.id,
          power_graph_entity_id: pg_entity.id,
          version_id: version_id
        }}

      {:error, reason} ->
        {:error, {:power_graph_creation_failed, reason}}
    end
  end

  @spec build_company_data(DdEntity.t(), map(), String.t()) :: map()
  defp build_company_data(%DdEntity{} = dd_entity, seed_data, ico) do
    attrs = dd_entity.attributes

    %{
      ico: ico,
      dic: Map.get(attrs, "dic") || Map.get(attrs, :dic),
      nazev: dd_entity.name,
      pravni_forma: Map.get(attrs, "pravni_forma") || Map.get(attrs, :pravni_forma),
      datum_vzniku: parse_date(Map.get(attrs, "datum_vzniku") || Map.get(attrs, :datum_vzniku)),
      sidlo: Map.get(attrs, "sidlo") || Map.get(attrs, :sidlo) || Map.get(seed_data, "sidlo"),
      stav: Map.get(attrs, "stav") || Map.get(attrs, :stav)
    }
  end

  @spec build_person_data(DdEntity.t(), map()) :: map()
  defp build_person_data(%DdEntity{} = dd_entity, seed_data) do
    attrs = dd_entity.attributes
    identifiers = dd_entity.identifiers

    {jmeno, prijmeni} = split_name(dd_entity.name)

    %{
      jmeno: Map.get(identifiers, "jmeno") || Map.get(attrs, "jmeno") || jmeno,
      prijmeni: Map.get(identifiers, "prijmeni") || Map.get(attrs, "prijmeni") || prijmeni,
      datum_narozeni:
        parse_date(
          Map.get(attrs, "datum_narozeni") ||
            Map.get(attrs, :datum_narozeni) ||
            Map.get(seed_data, "datum_narozeni")
        ),
      titul_pred: Map.get(attrs, "titul_pred") || Map.get(attrs, :titul_pred),
      titul_za: Map.get(attrs, "titul_za") || Map.get(attrs, :titul_za),
      politicka_strana:
        Map.get(attrs, "politicka_strana") ||
          Map.get(attrs, :politicka_strana) ||
          Map.get(seed_data, "party")
    }
  end

  @spec build_bridge_metadata(atom(), DdEntity.t(), atom()) :: map()
  defp build_bridge_metadata(group, %DdEntity{} = dd_entity, pg_type) do
    %{
      "dd_entity_id" => dd_entity.id,
      "dd_group" => Atom.to_string(group),
      "pg_entity_type" => Atom.to_string(pg_type),
      "bridged_at" => DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  @spec store_cross_reference(DdEntity.t(), String.t(), String.t()) :: :ok
  defp store_cross_reference(%DdEntity{} = dd_entity, pg_entity_id, version_id) do
    cross_ref = %{
      "power_graph_entity_id" => pg_entity_id,
      "power_graph_version_id" => version_id,
      "bridged_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    PrismaticDd.add_analysis(dd_entity.id, "power_graph_bridge", %{results: cross_ref})
    :ok
  rescue
    error in [RuntimeError, ArgumentError, MatchError, KeyError, Ecto.QueryError] ->
      Logger.warning(
        "[PowerGraphBridge] Failed to store cross-reference for #{dd_entity.id}: #{inspect(error)}"
      )

      :ok
  end

  # -- Private: Relationship Extraction --

  @spec extract_ownership_relationships(DdEntity.t(), map()) :: [relationship_map()]
  defp extract_ownership_relationships(%DdEntity{} = dd_entity, analysis) do
    ownership_data = get_analysis_findings(analysis, "osint_ownership")

    Enum.flat_map(ownership_data, fn finding ->
      case extract_ownership_from_finding(dd_entity, finding) do
        {:ok, rel_map} -> [rel_map]
        :skip -> []
      end
    end)
  end

  @spec extract_board_relationships(DdEntity.t(), map()) :: [relationship_map()]
  defp extract_board_relationships(%DdEntity{} = dd_entity, analysis) do
    board_data = get_analysis_findings(analysis, "osint_board") ++
                 get_analysis_findings(analysis, "osint_directors")

    Enum.flat_map(board_data, fn finding ->
      case extract_board_from_finding(dd_entity, finding) do
        {:ok, rel_map} -> [rel_map]
        :skip -> []
      end
    end)
  end

  @spec extract_employment_relationships(DdEntity.t(), map()) :: [relationship_map()]
  defp extract_employment_relationships(%DdEntity{} = dd_entity, analysis) do
    employment_data = get_analysis_findings(analysis, "osint_employment")

    Enum.flat_map(employment_data, fn finding ->
      case extract_employment_from_finding(dd_entity, finding) do
        {:ok, rel_map} -> [rel_map]
        :skip -> []
      end
    end)
  end

  @spec extract_political_relationships(DdEntity.t(), map()) :: [relationship_map()]
  defp extract_political_relationships(%DdEntity{} = dd_entity, analysis) do
    political_data = get_analysis_findings(analysis, "osint_political") ++
                     get_analysis_findings(analysis, "osint_parliament")

    Enum.flat_map(political_data, fn finding ->
      case extract_political_from_finding(dd_entity, finding) do
        {:ok, rel_map} -> [rel_map]
        :skip -> []
      end
    end)
  end

  @spec get_analysis_findings(map(), String.t()) :: [map()]
  defp get_analysis_findings(analysis, category) do
    case Map.get(analysis, category) do
      %{results: %{findings: findings}} when is_list(findings) -> findings
      %{"results" => %{"findings" => findings}} when is_list(findings) -> findings
      _ -> []
    end
  end

  @spec extract_ownership_from_finding(DdEntity.t(), map()) :: {:ok, relationship_map()} | :skip
  defp extract_ownership_from_finding(%DdEntity{} = dd_entity, finding) do
    target_id = get_finding_field(finding, "target_entity_id")
    percentage = get_finding_field(finding, "ownership_percentage")

    if target_id do
      {:ok,
       %{
         from_id: dd_entity.id,
         to_id: target_id,
         type: :owns,
         properties: %{
           ownership_percentage: percentage,
           acquisition_date: parse_date(get_finding_field(finding, "acquisition_date"))
         },
         confidence: get_finding_confidence(finding)
       }}
    else
      :skip
    end
  end

  @spec extract_board_from_finding(DdEntity.t(), map()) :: {:ok, relationship_map()} | :skip
  defp extract_board_from_finding(%DdEntity{} = dd_entity, finding) do
    target_id = get_finding_field(finding, "target_entity_id")
    position = get_finding_field(finding, "position") || get_finding_field(finding, "role")

    if target_id do
      rel_type = determine_board_relationship_type(position)

      {:ok,
       %{
         from_id: dd_entity.id,
         to_id: target_id,
         type: rel_type,
         properties: %{
           position: position,
           start_date: parse_date(get_finding_field(finding, "start_date"))
         },
         confidence: get_finding_confidence(finding)
       }}
    else
      :skip
    end
  end

  @spec extract_employment_from_finding(DdEntity.t(), map()) :: {:ok, relationship_map()} | :skip
  defp extract_employment_from_finding(%DdEntity{} = dd_entity, finding) do
    target_id = get_finding_field(finding, "target_entity_id")
    position = get_finding_field(finding, "position")

    if target_id do
      {:ok,
       %{
         from_id: dd_entity.id,
         to_id: target_id,
         type: :works_at,
         properties: %{
           position: position,
           department: get_finding_field(finding, "department"),
           start_date: parse_date(get_finding_field(finding, "start_date")),
           end_date: parse_date(get_finding_field(finding, "end_date"))
         },
         confidence: get_finding_confidence(finding)
       }}
    else
      :skip
    end
  end

  @spec extract_political_from_finding(DdEntity.t(), map()) :: {:ok, relationship_map()} | :skip
  defp extract_political_from_finding(%DdEntity{} = dd_entity, finding) do
    target_id = get_finding_field(finding, "target_entity_id")
    role = get_finding_field(finding, "role") || get_finding_field(finding, "position")

    if target_id do
      rel_type = determine_political_relationship_type(role)

      {:ok,
       %{
         from_id: dd_entity.id,
         to_id: target_id,
         type: rel_type,
         properties: %{
           role: role,
           party: get_finding_field(finding, "party"),
           term_start: parse_date(get_finding_field(finding, "term_start")),
           term_end: parse_date(get_finding_field(finding, "term_end")),
           constituency: get_finding_field(finding, "constituency")
         },
         confidence: get_finding_confidence(finding)
       }}
    else
      :skip
    end
  end

  # -- Private: Relationship Creation --

  @spec create_single_relationship(relationship_map()) ::
          {:ok, PgRelationship.relationship()} | {:error, term()}
  defp create_single_relationship(%{type: type} = rel_map) when type == :owns do
    ownership_data = %{
      ownership_percentage: get_in(rel_map, [:properties, :ownership_percentage]),
      acquisition_date: get_in(rel_map, [:properties, :acquisition_date])
    }

    PgRelationship.new_ownership(
      rel_map.from_id,
      rel_map.to_id,
      ownership_data,
      confidence: rel_map.confidence
    )
  end

  defp create_single_relationship(%{type: type} = rel_map) when type == :works_at do
    employment_data = %{
      position: get_in(rel_map, [:properties, :position]) || "unknown",
      department: get_in(rel_map, [:properties, :department]),
      start_date: get_in(rel_map, [:properties, :start_date]),
      end_date: get_in(rel_map, [:properties, :end_date])
    }

    PgRelationship.new_employment(
      rel_map.from_id,
      rel_map.to_id,
      employment_data,
      confidence: rel_map.confidence
    )
  end

  defp create_single_relationship(%{type: type} = rel_map)
       when type in [:member_of, :represents] do
    political_data = %{
      role: get_in(rel_map, [:properties, :role]) || "member",
      party: get_in(rel_map, [:properties, :party]),
      term_start: get_in(rel_map, [:properties, :term_start]),
      term_end: get_in(rel_map, [:properties, :term_end]),
      constituency: get_in(rel_map, [:properties, :constituency])
    }

    PgRelationship.new_political(
      rel_map.from_id,
      rel_map.to_id,
      political_data,
      confidence: rel_map.confidence
    )
  end

  defp create_single_relationship(rel_map) do
    PgRelationship.new(
      rel_map.type,
      rel_map.from_id,
      rel_map.to_id,
      properties: rel_map.properties,
      confidence: rel_map.confidence
    )
  end

  # -- Private: Helpers --

  @spec determine_board_relationship_type(String.t() | nil) :: atom()
  defp determine_board_relationship_type(nil), do: :board_of

  defp determine_board_relationship_type(position) when is_binary(position) do
    position_lower = String.downcase(position)

    cond do
      String.contains?(position_lower, ["board", "rada", "správní", "spravni", "dozorčí", "dozorci"]) ->
        :board_of

      String.contains?(position_lower, ["ceo", "ředitel", "reditel", "director", "předseda", "predseda"]) ->
        :director_of

      true ->
        :board_of
    end
  end

  @spec determine_political_relationship_type(String.t() | nil) :: atom()
  defp determine_political_relationship_type(nil), do: :member_of

  defp determine_political_relationship_type(role) when is_binary(role) do
    role_lower = String.downcase(role)

    cond do
      String.contains?(role_lower, ["president", "prezident", "mayor", "starosta", "hejtman"]) ->
        :represents

      true ->
        :member_of
    end
  end

  @spec get_finding_field(map(), String.t()) :: term()
  defp get_finding_field(finding, key) when is_binary(key) do
    case Map.get(finding, key) do
      nil ->
        # Try atom key only if the atom already exists in the VM
        try do
          atom_key = String.to_existing_atom(key)
          Map.get(finding, atom_key)
        rescue
          ArgumentError -> nil
        end

      value ->
        value
    end
  end

  @spec get_finding_confidence(map()) :: float()
  defp get_finding_confidence(finding) do
    case Map.get(finding, "confidence") || Map.get(finding, :confidence) do
      val when is_number(val) and val >= 0.0 and val <= 1.0 -> val
      _ -> 0.7
    end
  end

  @spec extract_ico_from_seed(map()) :: String.t() | nil
  defp extract_ico_from_seed(seed_data) do
    Map.get(seed_data, "ico") ||
      Map.get(seed_data, :ico) ||
      Map.get(seed_data, "IČO") ||
      Map.get(seed_data, "ic")
  end

  @spec split_name(String.t()) :: {String.t(), String.t() | nil}
  defp split_name(full_name) when is_binary(full_name) do
    parts = String.split(full_name, " ", trim: true)

    case parts do
      [single] -> {single, nil}
      [first | rest] -> {first, Enum.join(rest, " ")}
      [] -> {full_name, nil}
    end
  end

  @spec parse_date(term()) :: Date.t() | nil
  defp parse_date(nil), do: nil
  defp parse_date(%Date{} = date), do: date

  defp parse_date(str) when is_binary(str) do
    case Date.from_iso8601(str) do
      {:ok, date} -> date
      {:error, _} -> nil
    end
  end

  defp parse_date(_), do: nil
end
