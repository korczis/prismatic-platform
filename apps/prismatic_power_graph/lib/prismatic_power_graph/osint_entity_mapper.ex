defmodule PrismaticPowerGraph.OsintEntityMapper do
  @moduledoc """
  Maps OSINT tool results to Power Graph entity and relationship structures.

  Transforms raw OSINT output (from any of the 127 registered tools) into
  canonical Entity and Relationship maps ready for graph ingestion. Handles
  entity type inference, identifier extraction, confidence scoring, and
  cross-entity relationship discovery.

  ## Supported Entity Types

  - Person: detected from names, biographical data, social profiles
  - Organization: companies, NGOs, government bodies
  - Domain: internet domains from web searches, DNS tools
  - IP: IP addresses from network intelligence tools
  - Email: email addresses from OSINT sources
  - Phone: phone numbers from contact intelligence

  ## Usage

      result = %{type: :completed, tool_slug: "czech-ares", data: [...]}
      {:ok, %{entities: [...], relationships: [...]}} = OsintEntityMapper.map(result)
  """

  alias PrismaticPowerGraph.{Entity, Relationship}

  require Logger

  @type osint_result :: %{
          tool_slug: String.t(),
          tool_category: atom(),
          query: String.t(),
          data: list() | map(),
          confidence: float(),
          retrieved_at: DateTime.t()
        }

  @type mapping_result :: %{
          entities: [Entity.entity()],
          relationships: [Relationship.relationship()],
          stats: map()
        }

  @doc """
  Maps an OSINT tool result to Power Graph entities and relationships.

  Infers entity types from the result structure and tool category,
  extracts identifiers, and discovers relationships between entities.
  """
  @spec map(osint_result()) :: {:ok, mapping_result()} | {:error, term()}
  def map(%{tool_slug: slug, data: data, query: query} = result) do
    retrieved_at = Map.get(result, :retrieved_at, DateTime.utc_now())
    confidence = Map.get(result, :confidence, 0.75)
    category = Map.get(result, :tool_category, infer_category(slug))

    start_time = System.monotonic_time(:microsecond)

    {raw_entities, raw_relationships} =
      data
      |> normalize_data()
      |> extract_entities_and_relationships(slug, category, query, confidence, retrieved_at)

    entities = Enum.reject(raw_entities, &match?({:error, _}, &1))
    relationships = Enum.reject(raw_relationships, &match?({:error, _}, &1))

    duration_us = System.monotonic_time(:microsecond) - start_time

    stats = %{
      source_tool: slug,
      entities_extracted: length(entities),
      relationships_extracted: length(relationships),
      duration_us: duration_us,
      confidence: confidence
    }

    Logger.debug(
      "OsintEntityMapper: #{slug} -> #{length(entities)} entities, #{length(relationships)} relationships in #{duration_us}us"
    )

    {:ok, %{entities: entities, relationships: relationships, stats: stats}}
  end

  def map(invalid), do: {:error, {:invalid_osint_result, invalid}}

  # --- Private Implementation ---

  defp normalize_data(data) when is_list(data), do: data

  defp normalize_data(data) when is_map(data) do
    # Flatten common result wrapper patterns
    cond do
      Map.has_key?(data, :items) -> Map.get(data, :items, [])
      Map.has_key?(data, :results) -> Map.get(data, :results, [])
      Map.has_key?(data, :data) -> Map.get(data, :data, [])
      Map.has_key?(data, :findings) -> Map.get(data, :findings, [])
      true -> [data]
    end
  end

  defp normalize_data(_), do: []

  defp extract_entities_and_relationships(
         records,
         slug,
         category,
         query,
         confidence,
         retrieved_at
       ) do
    evidence_ref = build_evidence_ref(slug, query, confidence, retrieved_at)

    {entities, relationships} =
      records
      |> Enum.reduce({[], []}, fn record, {ents, rels} ->
        new_ents = extract_entities_from_record(record, category, evidence_ref)
        new_rels = extract_relationships_from_record(record, new_ents, evidence_ref)
        {ents ++ new_ents, rels ++ new_rels}
      end)

    # Deduplicate by entity ID
    unique_entities = entities |> Enum.uniq_by(fn e -> e.id end)
    unique_relationships = relationships |> Enum.uniq_by(fn r -> r.id end)

    {unique_entities, unique_relationships}
  end

  defp extract_entities_from_record(record, category, evidence_ref) when is_map(record) do
    extractors = entity_extractors_for_category(category)
    Enum.flat_map(extractors, fn extractor -> extractor.(record, evidence_ref) end)
  end

  defp extract_entities_from_record(_, _, _), do: []

  defp extract_relationships_from_record(record, entities, evidence_ref)
       when is_map(record) and length(entities) > 1 do
    # Cross-reference entities found in same record
    entity_pairs = for e1 <- entities, e2 <- entities, e1.id < e2.id, do: {e1, e2}

    Enum.flat_map(entity_pairs, fn {e1, e2} ->
      rel_type = infer_relationship_type(e1.type, e2.type, record)

      case Relationship.new(rel_type, e1.id, e2.id,
             confidence: evidence_ref.confidence,
             strength: 0.6,
             evidence_ref: evidence_ref,
             metadata: %{"source_record" => true}
           ) do
        {:ok, rel} -> [rel]
        {:error, _} -> []
      end
    end)
  end

  defp extract_relationships_from_record(_, _, _), do: []

  # --- Category-Specific Entity Extractors ---

  defp entity_extractors_for_category(:czech) do
    [
      &extract_czech_company/2,
      &extract_czech_person/2,
      &extract_domain_entity/2,
      &extract_email_entity/2
    ]
  end

  defp entity_extractors_for_category(:global) do
    [
      &extract_organization_entity/2,
      &extract_person_entity/2,
      &extract_domain_entity/2,
      &extract_ip_entity/2,
      &extract_email_entity/2
    ]
  end

  defp entity_extractors_for_category(:sanctions) do
    [
      &extract_sanctions_entity/2
    ]
  end

  defp entity_extractors_for_category(_) do
    [
      &extract_generic_entity/2,
      &extract_domain_entity/2,
      &extract_ip_entity/2,
      &extract_email_entity/2
    ]
  end

  # Czech company extractor (ARES, Commercial Register, etc.)
  defp extract_czech_company(record, evidence_ref) do
    ico = get_field(record, ["ico", "ICO", "Ico", "ico_cislo"])
    nazev = get_field(record, ["nazev", "obchodni_firma", "name", "company_name", "nazevFirmy"])

    if ico && nazev do
      case Entity.new_czech_company(
             ico,
             %{
               "ico" => ico,
               "nazev" => nazev,
               "pravni_forma" => get_field(record, ["pravni_forma", "legal_form"]),
               "sidlo" => get_field(record, ["sidlo", "address", "adresa"]),
               "dic" => get_field(record, ["dic", "DIC"]),
               "stav" => get_field(record, ["stav", "status"])
             },
             evidence_ref: evidence_ref
           ) do
        {:ok, entity} -> [entity]
        {:error, _} -> []
      end
    else
      []
    end
  end

  # Czech person extractor (Parliament, Senate, etc.)
  defp extract_czech_person(record, evidence_ref) do
    jmeno = get_field(record, ["jmeno", "first_name", "krestni_jmeno"])
    prijmeni = get_field(record, ["prijmeni", "last_name", "surname"])
    full_name = get_field(record, ["full_name", "jmeno_prijmeni", "name"])

    name =
      cond do
        full_name -> full_name
        jmeno && prijmeni -> "#{jmeno} #{prijmeni}"
        true -> nil
      end

    if name do
      case Entity.new_czech_person(
             name,
             %{
               "jmeno" => jmeno || name,
               "prijmeni" => prijmeni,
               "titul_pred" => get_field(record, ["titul_pred", "title_before"]),
               "titul_za" => get_field(record, ["titul_za", "title_after"]),
               "politicka_strana" =>
                 get_field(record, ["politicka_strana", "party", "political_party"])
             },
             evidence_ref: evidence_ref
           ) do
        {:ok, entity} -> [entity]
        {:error, _} -> []
      end
    else
      []
    end
  end

  # Generic organization extractor (Shodan, VirusTotal owner info, etc.)
  defp extract_organization_entity(record, evidence_ref) do
    org_name = get_field(record, ["org", "organization", "company", "owner", "isp", "org_name"])
    country = get_field(record, ["country", "country_code", "cc"])

    if org_name && byte_size(org_name) > 2 do
      case Entity.new(
             :organization,
             org_name,
             id: "org-#{slug(org_name)}",
             evidence_ref: evidence_ref,
             metadata: %{
               "country" => country,
               "source_type" => "global_osint"
             }
           ) do
        {:ok, entity} -> [entity]
        {:error, _} -> []
      end
    else
      []
    end
  end

  # Generic person extractor
  defp extract_person_entity(record, evidence_ref) do
    name = get_field(record, ["name", "full_name", "person_name", "contact_name", "owner_name"])
    email = get_field(record, ["email", "contact_email"])

    if name && byte_size(name) > 3 && String.contains?(name, " ") do
      case Entity.new(
             :person,
             name,
             id: "person-#{slug(name)}",
             identifiers: %{"email" => email},
             evidence_ref: evidence_ref,
             metadata: %{"source_type" => "global_osint"}
           ) do
        {:ok, entity} -> [entity]
        {:error, _} -> []
      end
    else
      []
    end
  end

  # Domain entity extractor
  defp extract_domain_entity(record, evidence_ref) do
    domain = get_field(record, ["domain", "hostname", "host", "fqdn", "subdomain"])

    if domain && valid_domain?(domain) do
      case Entity.new(
             :organization,
             domain,
             id: "domain-#{slug(domain)}",
             identifiers: %{"domain" => domain},
             evidence_ref: evidence_ref,
             metadata: %{
               "entity_subtype" => "domain",
               "ip" => get_field(record, ["ip", "ip_str", "ip_address"]),
               "registrar" => get_field(record, ["registrar"]),
               "created_at" => get_field(record, ["creation_date", "created"])
             }
           ) do
        {:ok, entity} -> [entity]
        {:error, _} -> []
      end
    else
      []
    end
  end

  # IP entity extractor
  defp extract_ip_entity(record, evidence_ref) do
    ip = get_field(record, ["ip", "ip_str", "ip_address", "addr"])

    if ip && valid_ip?(ip) do
      case Entity.new(
             :organization,
             ip,
             id: "ip-#{slug(ip)}",
             identifiers: %{"ip" => ip},
             evidence_ref: evidence_ref,
             metadata: %{
               "entity_subtype" => "ip_address",
               "asn" => get_field(record, ["asn", "as_number"]),
               "isp" => get_field(record, ["isp", "org"]),
               "country" => get_field(record, ["country", "country_code"])
             }
           ) do
        {:ok, entity} -> [entity]
        {:error, _} -> []
      end
    else
      []
    end
  end

  # Email entity extractor
  defp extract_email_entity(record, evidence_ref) do
    email = get_field(record, ["email", "contact_email", "email_address"])

    if email && valid_email?(email) do
      case Entity.new(
             :person,
             email,
             id: "email-#{slug(email)}",
             identifiers: %{"email" => email},
             evidence_ref: evidence_ref,
             metadata: %{
               "entity_subtype" => "email_address",
               "deliverable" => get_field(record, ["deliverable", "is_valid"]),
               "domain" => email |> String.split("@") |> List.last()
             }
           ) do
        {:ok, entity} -> [entity]
        {:error, _} -> []
      end
    else
      []
    end
  end

  # Sanctions entity extractor (EU, OFAC, UN)
  defp extract_sanctions_entity(record, evidence_ref) do
    name = get_field(record, ["name", "entity_name", "individual_name", "alias"])
    program = get_field(record, ["program", "list_type", "regime"])

    if name do
      entity_type =
        case get_field(record, ["entity_type", "type"]) do
          "individual" ->
            :person

          "entity" ->
            :organization

          _ ->
            if String.contains?(name, " ") do
              :person
            else
              :organization
            end
        end

      case Entity.new(
             entity_type,
             name,
             id: "sanctions-#{slug(name)}",
             evidence_ref: evidence_ref,
             metadata: %{
               "entity_subtype" => "sanctions",
               "sanctions_program" => program,
               "nationality" => get_field(record, ["nationality", "country"]),
               "listed_on" => get_field(record, ["listed_on", "listing_date"])
             }
           ) do
        {:ok, entity} -> [entity]
        {:error, _} -> []
      end
    else
      []
    end
  end

  # Generic fallback extractor
  defp extract_generic_entity(record, evidence_ref) do
    name = get_field(record, ["name", "title", "label", "identifier"])

    if name && byte_size(name) > 2 do
      type =
        cond do
          get_field(record, ["ico"]) -> :company
          String.contains?(name, " ") -> :person
          true -> :organization
        end

      case Entity.new(
             type,
             name,
             id: "generic-#{slug(name)}",
             evidence_ref: evidence_ref,
             metadata: %{"source_type" => "generic"}
           ) do
        {:ok, entity} -> [entity]
        {:error, _} -> []
      end
    else
      []
    end
  end

  # --- Relationship Inference ---

  defp infer_relationship_type(:person, :company, _), do: :works_at
  defp infer_relationship_type(:person, :organization, _), do: :works_at
  defp infer_relationship_type(:company, :organization, _), do: :associated_with
  defp infer_relationship_type(:organization, :organization, _), do: :associated_with
  defp infer_relationship_type(:person, :person, _), do: :associated_with
  defp infer_relationship_type(_, :jurisdiction, _), do: :located_in
  defp infer_relationship_type(_, _, _), do: :associated_with

  # --- Utilities ---

  defp get_field(record, keys) when is_map(record) do
    Enum.find_value(keys, fn key ->
      case Map.get(record, key) do
        nil ->
          # Only try atom conversion if key is a string and atom exists
          if is_binary(key) do
            try do
              Map.get(record, String.to_existing_atom(key))
            catch
              :error, :badarg -> nil
            end
          else
            nil
          end

        value ->
          value
      end
    end)
  end

  defp get_field(_, _), do: nil

  defp build_evidence_ref(tool_slug, query, confidence, retrieved_at) do
    %{
      source_kind: "osint_tool",
      source_id: tool_slug,
      source_url: nil,
      retrieved_at: retrieved_at,
      confidence: confidence,
      ref: "osint/#{tool_slug}/#{slug(query)}"
    }
  end

  defp infer_category(slug) when is_binary(slug) do
    cond do
      String.starts_with?(slug, "czech-") -> :czech
      String.starts_with?(slug, "global-") -> :global
      String.starts_with?(slug, "sanctions-") -> :sanctions
      String.starts_with?(slug, "uk-") -> :uk
      String.starts_with?(slug, "us-") -> :us
      String.starts_with?(slug, "eu-") -> :eu
      true -> :universal
    end
  end

  defp infer_category(_), do: :universal

  defp valid_domain?(domain) when is_binary(domain) do
    Regex.match?(~r/^[a-zA-Z0-9]([a-zA-Z0-9\-]{0,61}[a-zA-Z0-9])?(\.[a-zA-Z]{2,})+$/, domain)
  end

  defp valid_domain?(_), do: false

  defp valid_ip?(ip) when is_binary(ip) do
    case :inet.parse_address(String.to_charlist(ip)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  defp valid_ip?(_), do: false

  defp valid_email?(email) when is_binary(email) do
    Regex.match?(~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/, email)
  end

  defp valid_email?(_), do: false

  defp slug(name) when is_binary(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\-]/, "-")
    |> String.replace(~r/-+/, "-")
    |> String.trim("-")
    |> String.slice(0, 64)
  end

  defp slug(_), do: "unknown"
end
