# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintNetwork.Correlation do
  @moduledoc """
  Correlation Module - Cross-source entity correlation and deduplication.

  Links related network entities across multiple data sources.

  ## Features

  - **Entity Resolution** - Deduplicate domains, IPs, certificates
  - **Relationship Discovery** - Find hidden connections
  - **Confidence Scoring** - Rate correlation strength
  - **Temporal Analysis** - Track changes over time

  ## Usage

      {:ok, correlated} = Correlation.correlate_entities([entity1, entity2])
      {:ok, related} = Correlation.find_related("example.com") # REAL:DOCTEST_OK - documentation/test example
  """

  require Logger

  @type entity :: %{
          id: String.t(),
          type: :domain | :ip | :certificate | :asn,
          attributes: map(),
          source: atom()
        }

  @type correlation :: %{
          entities: [entity()],
          relationship_type: atom(),
          confidence: float(),
          evidence: [String.t()]
        }

  @doc """
  Correlate multiple entities across sources.

  Identifies duplicates and related entities.

  ## Examples

      iex> entities = [
      ...>   %{id: "example.com", type: :domain, source: :dns}, # REAL:DOCTEST_OK - documentation/test example
      ...>   %{id: "example.com", type: :domain, source: :certificate} # REAL:DOCTEST_OK - documentation/test example
      ...> ]
      iex> Correlation.correlate_entities(entities)
      {:ok, [
        %{
          canonical_id: "example.com", # REAL:DOCTEST_OK - documentation/test example
          type: :domain,
          sources: [:dns, :certificate],
          confidence: 1.0
        }
      ]}
  """
  @spec correlate_entities([entity()]) :: {:ok, [map()]}
  def correlate_entities(entities) when is_list(entities) do
    # Group by type and ID
    grouped =
      entities
      |> Enum.group_by(fn e -> {e.type, e.id} end)

    # Merge entities with same ID
    correlated =
      grouped
      |> Enum.map(fn {{type, id}, entity_list} ->
        merge_entities(type, id, entity_list)
      end)

    {:ok, correlated}
  end

  @doc """
  Find entities related to target.

  ## Examples

      iex> Correlation.find_related("example.com")
      {:ok, [
        %{entity: "93.184.216.34", relationship: :resolves_to, confidence: 0.95},
        %{entity: "www.example.com", relationship: :subdomain, confidence: 1.0}
      ]}
  """
  @spec find_related(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def find_related(target, opts \\ []) when is_binary(target) do
    max_results = Keyword.get(opts, :max_results, 50)

    # Use NetworkGraph to discover relationships
    case PrismaticOsintNetwork.NetworkGraph.build(target, depth: 1, max_nodes: max_results) do
      {:ok, graph} ->
        related =
          graph.edges
          |> Enum.filter(fn edge ->
            edge.source == target or edge.target == target
          end)
          |> Enum.map(fn edge ->
            related_entity = if edge.source == target, do: edge.target, else: edge.source

            %{
              entity: related_entity,
              relationship: edge.relationship,
              confidence: edge.weight
            }
          end)

        {:ok, related}
    end
  end

  @doc """
  Calculate correlation confidence between two entities.

  ## Examples

      iex> entity1 = %{id: "example.com", type: :domain, attributes: %{ip: "1.2.3.4"}}
      iex> entity2 = %{id: "www.example.com", type: :domain, attributes: %{ip: "1.2.3.4"}}
      iex> Correlation.calculate_confidence(entity1, entity2)
      {:ok, 0.85}
  """
  @spec calculate_confidence(entity(), entity()) :: {:ok, float()}
  def calculate_confidence(entity1, entity2) do
    confidence =
      cond do
        # Same ID and type - perfect match
        entity1.id == entity2.id and entity1.type == entity2.type ->
          1.0

        # Different types but related
        entity1.type != entity2.type ->
          calculate_cross_type_confidence(entity1, entity2)

        # Same type, different ID
        true ->
          calculate_same_type_confidence(entity1, entity2)
      end

    {:ok, confidence}
  end

  # ===== PRIVATE FUNCTIONS =====

  defp merge_entities(type, id, entity_list) do
    sources = Enum.map(entity_list, & &1.source) |> Enum.uniq()

    merged_attributes =
      entity_list
      |> Enum.map(& &1.attributes)
      |> Enum.reduce(%{}, &Map.merge(&2, &1))

    %{
      canonical_id: id,
      type: type,
      sources: sources,
      source_count: length(sources),
      attributes: merged_attributes,
      confidence: calculate_merge_confidence(sources)
    }
  end

  defp calculate_merge_confidence(sources) do
    # More sources = higher confidence
    base = 0.6
    bonus = min(length(sources) * 0.1, 0.4)
    base + bonus
  end

  defp calculate_cross_type_confidence(entity1, entity2) do
    # Check for attribute overlap
    shared_attrs = count_shared_attributes(entity1.attributes, entity2.attributes)

    case {entity1.type, entity2.type} do
      {:domain, :ip} -> if shared_attrs > 0, do: 0.75, else: 0.5
      {:ip, :domain} -> if shared_attrs > 0, do: 0.75, else: 0.5
      {:domain, :certificate} -> if shared_attrs > 0, do: 0.80, else: 0.4
      {:certificate, :domain} -> if shared_attrs > 0, do: 0.80, else: 0.4
      _ -> 0.3
    end
  end

  defp calculate_same_type_confidence(entity1, entity2) do
    case entity1.type do
      :domain -> domain_similarity(entity1.id, entity2.id)
      :ip -> ip_similarity(entity1.id, entity2.id)
      :certificate -> cert_similarity(entity1, entity2)
      _ -> 0.0
    end
  end

  defp count_shared_attributes(attrs1, attrs2) do
    keys1 = MapSet.new(Map.keys(attrs1))
    keys2 = MapSet.new(Map.keys(attrs2))

    shared_keys = MapSet.intersection(keys1, keys2)

    Enum.count(shared_keys, fn key ->
      Map.get(attrs1, key) == Map.get(attrs2, key)
    end)
  end

  defp domain_similarity(domain1, domain2) do
    cond do
      domain1 == domain2 ->
        1.0

      String.ends_with?(domain1, ".#{domain2}") or String.ends_with?(domain2, ".#{domain1}") ->
        0.85

      same_parent_domain?(domain1, domain2) ->
        0.70

      true ->
        0.0
    end
  end

  defp same_parent_domain?(domain1, domain2) do
    parts1 = String.split(domain1, ".")
    parts2 = String.split(domain2, ".")

    if length(parts1) >= 2 and length(parts2) >= 2 do
      parent1 = Enum.take(parts1, -2) |> Enum.join(".")
      parent2 = Enum.take(parts2, -2) |> Enum.join(".")
      parent1 == parent2
    else
      false
    end
  end

  defp ip_similarity(ip1, ip2) do
    cond do
      ip1 == ip2 ->
        1.0

      same_subnet?(ip1, ip2, 24) ->
        0.60

      same_subnet?(ip1, ip2, 16) ->
        0.40

      true ->
        0.0
    end
  end

  defp same_subnet?(ip1, ip2, prefix_len) do
    with {:ok, addr1} <- :inet.parse_address(String.to_charlist(ip1)),
         {:ok, addr2} <- :inet.parse_address(String.to_charlist(ip2)) do
      subnet_match?(addr1, addr2, prefix_len)
    else
      _ -> false
    end
  end

  defp subnet_match?({a1, b1, c1, _d1}, {a2, b2, c2, _d2}, 24) do
    a1 == a2 and b1 == b2 and c1 == c2
  end

  defp subnet_match?({a1, b1, _c1, _d1}, {a2, b2, _c2, _d2}, 16) do
    a1 == a2 and b1 == b2
  end

  defp subnet_match?(_, _, _), do: false

  defp cert_similarity(entity1, entity2) do
    # Compare certificate attributes
    attrs1 = entity1.attributes
    attrs2 = entity2.attributes

    cond do
      Map.get(attrs1, :fingerprint) == Map.get(attrs2, :fingerprint) ->
        1.0

      Map.get(attrs1, :issuer) == Map.get(attrs2, :issuer) and
          overlapping_sans?(
            Map.get(attrs1, :san, []),
            Map.get(attrs2, :san, [])
          ) ->
        0.75

      Map.get(attrs1, :issuer) == Map.get(attrs2, :issuer) ->
        0.50

      true ->
        0.0
    end
  end

  defp overlapping_sans?(san1, san2) when is_list(san1) and is_list(san2) do
    set1 = MapSet.new(san1)
    set2 = MapSet.new(san2)
    intersection = MapSet.intersection(set1, set2)

    MapSet.size(intersection) > 0
  end

  defp overlapping_sans?(_, _), do: false
end
