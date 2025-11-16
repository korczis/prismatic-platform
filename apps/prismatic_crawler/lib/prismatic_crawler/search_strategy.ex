defmodule PrismaticCrawler.SearchStrategy do
  @moduledoc """
  Intelligent search strategy analyzer for handling fuzzy and incomplete business queries.

  Demonstrates advanced query understanding and multiple search approach generation.
  """

  require Logger

  defstruct [
    :original_query,
    :components,
    :strategies,
    :confidence_level
  ]

  @doc """
  Analyze a query and generate multiple intelligent search strategies.

  Example: "John Smith, Company ABC, Prague" becomes:
  - Exact match: "John Smith Company ABC Prague"
  - Person + location: "John Smith Prague"
  - Business + location: "Company ABC Prague"
  - Individual components: "John Smith", "Company ABC", "Prague"
  - Fuzzy variations: "John Smith", "Company ABC" (with diacritics)
  """
  @spec analyze_query(term()) :: term()
  def analyze_query(query_string) do
    Logger.info("Analyzing query: #{query_string}")

    components = extract_components(query_string)
    strategies = generate_search_strategies(components, query_string)
    confidence = calculate_confidence_level(components)

    %__MODULE__{
      original_query: query_string,
      components: components,
      strategies: strategies,
      confidence_level: confidence
    }
  end

  ## Private Functions

  defp extract_components(query_string) do
    # Split by common delimiters
    raw_components =
      query_string
      |> String.split(~r/[,;|]+/)
      |> Enum.map(&String.trim/1)
      |> Enum.filter(&(&1 != ""))

    # Further split by spaces if we have fewer than 3 components
    all_components = if length(raw_components) < 3 do
      Enum.flat_map(raw_components, &String.split(&1, ~r/\s+/))
    else
      raw_components
    end

    # Classify each component
    components =
      all_components
      |> Enum.filter(&(String.length(&1) > 1))
      |> Enum.map(&classify_component/1)

    Logger.debug("Extracted components: #{inspect(components)}")
    components
  end

  defp classify_component(component) do
    %{
      text: component,
      type: determine_component_type(component),
      variations: generate_variations(component)
    }
  end

  defp determine_component_type(component) do
    cond do
      # Czech cities
      czech_city?(component) -> :location

      # Business indicators
      business_indicator?(component) -> :business

      # Person name patterns
      person_name?(component) -> :person

      # Fallback
      true -> :unknown
    end
  end

  defp czech_city?(component) do
    # Major Czech cities and regions
    major_cities = [
      "praha", "brno", "ostrava", "plzeň", "liberec", "olomouc",
      "ústí", "hradec", "králové", "pardubice", "zlín", "kladno",
      "most", "opava", "frýdek", "místek", "karviná", "jihlava",
      "teplice", "děčín", "karlovy", "vary", "jablonec", "mladá",
      "boleslav", "prostějov", "přerov", "česká", "lípa", "třinec",
      "tabor", "znojmo", "příbram", "cheb", "trutnov", "chomutov",
      "písek", "šumperk", "krnov", "nový", "jičín", "břeclav",
      "třebíč", "uherské", "hradiště", "valašské", "meziříčí"
    ]

    normalized = String.downcase(component)
    Enum.any?(major_cities, &String.contains?(normalized, &1))
  end

  defp business_indicator?(component) do
    business_terms = [
      "s.r.o", "sro", "a.s", "as", "spol", "společnost", "firma",
      "podnik", "obchod", "služby", "consulting", "studio", "group",
      "company", "corp", "inc", "ltd", "gmbh", "restaurant", "hotel",
      "bar", "kavárna", "pekárna", "řeznictví", "autoservis"
    ]

    normalized = String.downcase(component)
    Enum.any?(business_terms, &String.contains?(normalized, &1))
  end

  defp person_name?(component) do
    # Common Czech first and last names
    common_names = [
      "jan", "pavel", "petr", "tomáš", "jiří", "jaroslav", "josef",
      "martin", "miroslav", "františek", "milan", "zdeněk", "václav",
      "lukáš", "david", "jakub", "karel", "michal", "vladimír", "ondřej",
      "novák", "svoboda", "novotný", "dvořák", "černý", "REDACTED",
      "krejčí", "horáková", "veselý", "horák", "němec", "pokorný",
      "pospíšil", "hájek", "kratochvíl", "pavlik", "pavlík"
    ]

    normalized = String.downcase(component)
    Enum.any?(common_names, &String.contains?(normalized, &1))
  end

  defp generate_variations(component) do
    variations = [component]

    # Add diacritics variations for Czech text
    variations = variations ++ generate_diacritics_variations(component)

    # Add capitalization variations
    variations = variations ++ [
      String.downcase(component),
      String.upcase(component),
      String.capitalize(component)
    ]

    # Add common typos/alternatives
    variations = variations ++ generate_common_alternatives(component)

    variations
    |> Enum.uniq()
    |> Enum.filter(&(&1 != ""))
  end

  defp generate_diacritics_variations(component) do
    # Common Czech diacritics mappings
    mappings = [
      {"a", "á"}, {"e", "é"}, {"i", "í"}, {"o", "ó"}, {"u", "ú"},
      {"u", "ů"}, {"y", "ý"}, {"c", "č"}, {"d", "ď"}, {"n", "ň"},
      {"r", "ř"}, {"s", "š"}, {"t", "ť"}, {"z", "ž"}
    ]

    # Generate variations by applying diacritics
    Enum.reduce(mappings, [component], fn {from, to}, acc ->
      new_variations = Enum.map(acc, fn variation ->
        String.replace(variation, from, to)
      end)
      acc ++ new_variations
    end)
    |> Enum.uniq()
    |> Enum.filter(&(&1 != component))
  end

  defp generate_common_alternatives(component) do
    normalized = String.downcase(component)

    case normalized do
      "padeliky" -> ["pádělíky", "padelik", "pádělík"]
      "pavlik" -> ["pavlík", "pawlik"]
      "brno" -> ["brno-město", "brno město"]
      _ -> []
    end
  end

  defp generate_search_strategies(components, original_query) do
    # Strategy 1: Exact original query
    base_strategies = [%{
      query: original_query,
      type: :exact_match,
      relevance: 95,
      description: "Exact match of original query"
    }]

    # Strategy 2: All components joined
    all_text = Enum.map_join(components, " ", & &1.text)
    normalized_strategies =
      if all_text != original_query do
        [%{
          query: all_text,
          type: :normalized,
          relevance: 90,
          description: "Normalized component combination"
        }]
      else
        []
      end

    # Strategy 3: Person + Location
    person_components = Enum.filter(components, &(&1.type == :person))
    location_components = Enum.filter(components, &(&1.type == :location))

    person_location_strategies =
      if length(person_components) > 0 and length(location_components) > 0 do
        person_location_query =
          (Enum.map(person_components, & &1.text) ++ Enum.map(location_components, & &1.text))
          |> Enum.join(" ")

        [%{
          query: person_location_query,
          type: :person_location,
          relevance: 85,
          description: "Person name with location"
        }]
      else
        []
      end

    # Strategy 4: Business + Location
    business_components = Enum.filter(components, &(&1.type == :business))

    business_location_strategies =
      if length(business_components) > 0 and length(location_components) > 0 do
        business_location_query =
          (Enum.map(business_components, & &1.text) ++ Enum.map(location_components, & &1.text))
          |> Enum.join(" ")

        [%{
          query: business_location_query,
          type: :business_location,
          relevance: 88,
          description: "Business name with location"
        }]
      else
        []
      end

    # Strategy 5: Individual high-confidence components
    high_confidence_components = Enum.filter(components, &(&1.type in [:person, :location, :business]))

    individual_strategies = Enum.map(high_confidence_components, fn component ->
      %{
        query: component.text,
        type: :individual_component,
        relevance: 70,
        description: "Individual #{component.type} search"
      }
    end)

    # Combine all strategies so far
    combined_strategies =
      base_strategies ++ normalized_strategies ++ person_location_strategies ++
        business_location_strategies ++ individual_strategies

    # Strategy 6: Diacritics variations of top strategies
    diacritics_strategies =
      combined_strategies
      |> Enum.take(3)
      |> Enum.flat_map(fn strategy ->
        generate_diacritics_variations(strategy.query)
        |> Enum.map(fn variation ->
          %{
            query: variation,
            type: :diacritics_variation,
            relevance: strategy.relevance - 5,
            description: "Diacritics variation of #{strategy.type}"
          }
        end)
      end)

    # Final combine and process
    final_strategies = combined_strategies ++ diacritics_strategies

    # Remove duplicates and sort by relevance
    final_strategies
    |> Enum.uniq_by(& &1.query)
    |> Enum.sort_by(& &1.relevance, :desc)
    |> Enum.take(10) # Limit to top 10 strategies
  end

  defp calculate_confidence_level(components) do
    # Base confidence
    base_confidence = 50

    # Boost for recognized components
    recognized_count = Enum.count(components, &(&1.type != :unknown))
    recognized_boost = recognized_count * 15

    # Boost for location presence
    location_boost = if Enum.any?(components, &(&1.type == :location)), do: 20, else: 0

    # Boost for person names
    person_boost = if Enum.any?(components, &(&1.type == :person)), do: 15, else: 0

    # Boost for business indicators
    business_boost = if Enum.any?(components, &(&1.type == :business)), do: 10, else: 0

    # Calculate total and cap at 100
    total_confidence = base_confidence + recognized_boost + location_boost + person_boost + business_boost
    min(total_confidence, 100)
  end
end
