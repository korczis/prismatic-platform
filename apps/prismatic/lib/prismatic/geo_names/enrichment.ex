defmodule Prismatic.GeoNames.Enrichment do
  @moduledoc """
  Geographic enrichment functions for OSINT investigations.

  Integrates GeoNames data with OSINT workflows to add geographic context:

  - **Location resolution** - Convert addresses to coordinates
  - **Reverse geocoding** - Find places near coordinates
  - **Context enrichment** - Add administrative hierarchy
  - **Proximity analysis** - Find nearby features of interest

  ## OSINT Integration

  Enriches investigation data with:

  - Administrative divisions (country, region, district)
  - Nearby populated places and infrastructure
  - Geographic context and timezone information
  - Distance calculations to points of interest

  ## Examples

      # Enrich with coordinates
      {:ok, enriched} = Enrichment.enrich(%{
        coordinates: {50.0755, 14.4378}
      })

      # Enrich with address
      {:ok, enriched} = Enrichment.enrich(%{
        address: "Nové Město, Prague",
        country_code: "CZ"
      })

      # Enrich Czech legal entity with location
      {:ok, enriched} = Enrichment.enrich_czech_entity(%{
        name: "Company s.r.o.",
        address: "Václavské náměstí 1, Praha 1",
        ico: "12345678"
      })
  """

  require Logger
  alias Prismatic.GeoNames.Query
  alias Prismatic.GeoNames.Schema

  @type location_input :: %{
          optional(:coordinates) => {float(), float()},
          optional(:address) => String.t(),
          optional(:place_name) => String.t(),
          optional(:country_code) => String.t(),
          optional(:postal_code) => String.t()
        }

  @type enriched_location :: %{
          name: String.t(),
          ascii_name: String.t(),
          feature_class: String.t(),
          feature_code: String.t(),
          country_code: String.t(),
          coordinates: {float(), float()},
          population: integer() | nil,
          elevation: integer() | nil,
          timezone: String.t() | nil,
          admin1_code: String.t() | nil,
          admin2_code: String.t() | nil,
          nearby_places: [map()],
          context: map()
        }

  @doc """
  Enrich location data with GeoNames information.

  Accepts various input formats and returns comprehensive geographic data.

  ## Input Formats

  1. Coordinates: `%{coordinates: {lat, lon}}`
  2. Address: `%{address: "...", country_code: "CZ"}`
  3. Place name: `%{place_name: "Prague", country_code: "CZ"}`

  ## Examples

      {:ok, enriched} = Enrichment.enrich(%{
        coordinates: {50.0755, 14.4378}
      })

      {:ok, enriched} = Enrichment.enrich(%{
        address: "Václavské náměstí, Praha",
        country_code: "CZ"
      })
  """
  @spec enrich(location_input()) :: {:ok, enriched_location()} | {:error, term()}
  def enrich(%{coordinates: {lat, lon}} = _input) do
    with {:ok, nearest} <- Query.find_nearest(lat, lon, limit: 1),
         [primary | _] <- nearest do
      enrich_from_feature(primary, {lat, lon})
    else
      [] -> {:error, :no_features_found}
      error -> error
    end
  end

  @spec enrich(term()) :: term()
  def enrich(%{place_name: name} = input) do
    opts =
      input
      |> Map.take([:country_code, :feature_class])
      |> Enum.to_list()
      |> Keyword.put(:limit, 1)

    with {:ok, results} <- Query.search_by_name(name, opts),
         [feature | _] <- results do
      coords = Schema.extract_coordinates(feature)
      enrich_from_feature(feature, coords)
    else
      [] -> {:error, :place_not_found}
      error -> error
    end
  end

  @spec enrich(term()) :: term()
  def enrich(%{address: address} = input) do
    # For address enrichment, we would integrate with geocoding service
    # For now, extract place name and search
    place_name = extract_place_name(address)

    enrich(
      input
      |> Map.put(:place_name, place_name)
      |> Map.delete(:address)
    )
  end

  @spec enrich(term()) :: term()
  def enrich(_input) do
    {:error, :invalid_input}
  end

  @doc """
  Enrich Czech legal entity with geographic information.

  Specialized enrichment for Czech OSINT investigations combining
  entity data with geographic context.

  ## Examples

      {:ok, enriched} = Enrichment.enrich_czech_entity(%{
        name: "Company s.r.o.",
        address: "Václavské náměstí 1, Praha 1",
        ico: "12345678"
      })
  """
  @spec enrich_czech_entity(map()) :: {:ok, map()} | {:error, term()}
  def enrich_czech_entity(%{address: address} = entity) do
    with {:ok, geo_data} <- enrich(%{address: address, country_code: "CZ"}) do
      enriched =
        entity
        |> Map.put(:geo_data, geo_data)
        |> Map.put(:coordinates, geo_data.coordinates)
        |> Map.put(:district, geo_data.admin2_code)
        |> Map.put(:region, geo_data.admin1_code)

      {:ok, enriched}
    end
  end

  @spec enrich_czech_entity(term()) :: term()
  def enrich_czech_entity(_entity) do
    {:error, :missing_address}
  end

  @doc """
  Find nearby points of interest for investigation context.

  Returns places of interest within specified radius that may be
  relevant for OSINT analysis.

  ## Categories

  - Government buildings (ADM*)
  - Transportation (AIRP, RSTN, PORT)
  - Populated places (PPL*)
  - Commercial areas (AREA)

  ## Examples

      {:ok, poi} = Enrichment.find_nearby_poi({50.0755, 14.4378}, 5.0)
  """
  @spec find_nearby_poi({float(), float()}, float()) :: {:ok, [map()]} | {:error, term()}
  def find_nearby_poi({lat, lon}, radius_km) do
    # Find various categories of interest
    tasks = [
      Task.async(fn ->
        Query.within_radius(lat, lon, radius_km,
          feature_class: "A",
          limit: 10
        )
      end),
      Task.async(fn ->
        Query.within_radius(lat, lon, radius_km,
          feature_class: "S",
          limit: 10
        )
      end),
      Task.async(fn ->
        Query.within_radius(lat, lon, radius_km,
          feature_class: "P",
          limit: 10
        )
      end)
    ]

    results =
      tasks
      |> Task.await_many(30_000)
      |> Enum.flat_map(fn
        {:ok, features} -> features
        _ -> []
      end)
      |> Enum.map(&feature_to_poi/1)
      |> Enum.sort_by(& &1.distance_km)

    {:ok, results}
  end

  @doc """
  Calculate investigation radius statistics.

  For a given location and radius, returns statistics about
  geographic features that may be relevant for investigations.

  ## Examples

      {:ok, stats} = Enrichment.investigation_stats({50.0755, 14.4378}, 10.0)
  """
  @spec investigation_stats({float(), float()}, float()) :: {:ok, map()} | {:error, term()}
  def investigation_stats({lat, lon}, radius_km) do
    with {:ok, all_features} <- Query.within_radius(lat, lon, radius_km) do
      stats = %{
        total_features: length(all_features),
        by_class: count_by_class(all_features),
        populated_places: count_feature_class(all_features, "P"),
        administrative: count_feature_class(all_features, "A"),
        infrastructure: count_feature_class(all_features, "S"),
        largest_city: find_largest_city(all_features),
        average_distance_km: calculate_average_distance(all_features)
      }

      {:ok, stats}
    end
  end

  # Private helpers

  defp enrich_from_feature(feature, coordinates) do
    with {:ok, nearby} <- Query.within_radius(elem(coordinates, 0), elem(coordinates, 1), 25.0) do
      enriched = %{
        name: feature.name,
        ascii_name: feature.ascii_name,
        feature_class: feature.feature_class,
        feature_code: feature.feature_code,
        country_code: feature.country_code,
        coordinates: coordinates,
        population: feature.population,
        elevation: feature.elevation,
        timezone: feature.timezone,
        admin1_code: feature.admin1_code,
        admin2_code: feature.admin2_code,
        nearby_places: Enum.take(nearby, 10) |> Enum.map(&feature_to_map/1),
        context: build_context(feature, nearby)
      }

      {:ok, enriched}
    end
  end

  defp extract_place_name(address) do
    # Simple extraction - take last significant part
    # In production, use proper address parser
    address
    |> String.split(",")
    |> List.last()
    |> String.trim()
  end

  defp feature_to_poi(feature) do
    %{
      name: feature.name,
      feature_class: feature.feature_class,
      feature_code: feature.feature_code,
      coordinates: Schema.extract_coordinates(feature),
      distance_km: Map.get(feature, :distance_km),
      category: categorize_feature(feature)
    }
  end

  defp feature_to_map(feature) do
    %{
      name: feature.name,
      feature_class: feature.feature_class,
      feature_code: feature.feature_code,
      population: feature.population,
      distance_km: Map.get(feature, :distance_km)
    }
  end

  defp build_context(primary, nearby) do
    %{
      administrative_level: determine_admin_level(primary),
      urban_density: calculate_urban_density(nearby),
      infrastructure_score: calculate_infrastructure_score(nearby)
    }
  end

  defp determine_admin_level(%{feature_code: code}) do
    cond do
      String.starts_with?(code, "PPLC") -> :capital
      String.starts_with?(code, "PPLA") -> :regional_capital
      String.starts_with?(code, "PPL") -> :populated_place
      true -> :other
    end
  end

  defp calculate_urban_density(nearby) do
    populated = Enum.filter(nearby, &(&1.feature_class == "P"))
    total_population = Enum.reduce(populated, 0, fn f, acc -> (f.population || 0) + acc end)

    cond do
      total_population > 1_000_000 -> :high
      total_population > 100_000 -> :medium
      true -> :low
    end
  end

  defp calculate_infrastructure_score(nearby) do
    infrastructure = Enum.filter(nearby, &(&1.feature_class in ["S", "R", "L"]))
    length(infrastructure)
  end

  defp categorize_feature(%{feature_class: "A"}), do: :administrative
  defp categorize_feature(%{feature_class: "P"}), do: :populated_place
  defp categorize_feature(%{feature_class: "S"}), do: :infrastructure
  defp categorize_feature(%{feature_class: "R"}), do: :transportation
  defp categorize_feature(_), do: :other

  defp count_by_class(features) do
    features
    |> Enum.group_by(& &1.feature_class)
    |> Enum.map(fn {class, items} -> {class, length(items)} end)
    |> Map.new()
  end

  defp count_feature_class(features, class) do
    features
    |> Enum.filter(&(&1.feature_class == class))
    |> length()
  end

  defp find_largest_city(features) do
    features
    |> Enum.filter(&(&1.feature_class == "P"))
    |> Enum.max_by(&(&1.population || 0), fn -> nil end)
    |> case do
      nil -> nil
      city -> %{name: city.name, population: city.population}
    end
  end

  defp calculate_average_distance(features) do
    distances = Enum.map(features, &Map.get(&1, :distance_km, 0))

    if Enum.empty?(distances) do
      0.0
    else
      Enum.sum(distances) / length(distances)
    end
  end
end
