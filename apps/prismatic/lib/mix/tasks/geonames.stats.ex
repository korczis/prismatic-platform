defmodule Mix.Tasks.GeoNames.Stats do
  @moduledoc """
  Display NGA GeoNames database statistics.

  ## Usage

      mix geonames.stats [OPTIONS]

  ## Options

  - `--country CODE` - Show stats for specific country (e.g., CZ, US)
  - `--feature-class CLASS` - Filter by feature class (P, A, H, etc.)
  - `--detailed` - Show detailed statistics

  ## Examples

      # Overall statistics
      mix geonames.stats

      # Country-specific statistics
      mix geonames.stats --country CZ

      # Populated places only
      mix geonames.stats --feature-class P

      # Detailed analysis
      mix geonames.stats --detailed
  """

  use Mix.Task
  require Logger

  alias Prismatic.{NGAGeoname, Repo}
  import Ecto.Query

  @shortdoc "Display NGA GeoNames statistics"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          country: :string,
          feature_class: :string,
          detailed: :boolean
        ]
      )

    country_code = Keyword.get(opts, :country)

    feature_class =
      case Keyword.get(opts, :feature_class) do
        nil -> nil
        "A" -> :A
        "H" -> :H
        "L" -> :L
        "P" -> :P
        "R" -> :R
        "S" -> :S
        "T" -> :T
        "U" -> :U
        "V" -> :V
        _ -> nil
      end

    detailed = Keyword.get(opts, :detailed, false)

    display_stats(country_code, feature_class, detailed)
  end

  defp display_stats(country_code, feature_class, detailed) do
    Mix.shell().info("=== NGA GeoNames Statistics ===")
    Mix.shell().info("")

    # Overall statistics
    stats = NGAGeoname.statistics()

    Mix.shell().info("Total features: #{format_number(stats.total_features)}")
    Mix.shell().info("Populated places: #{format_number(stats.populated_places)}")
    Mix.shell().info("Countries: #{stats.countries}")

    if stats.largest_city do
      Mix.shell().info(
        "Largest city: #{stats.largest_city.name}, #{stats.largest_city.country} " <>
          "(#{format_number(stats.largest_city.population)})"
      )
    end

    Mix.shell().info("")

    # Country-specific stats
    if country_code do
      display_country_stats(country_code)
    end

    # Feature class stats
    if feature_class do
      display_feature_class_stats(feature_class)
    end

    # Detailed stats
    if detailed do
      display_detailed_stats()
    else
      # Top countries
      display_top_countries()
    end

    # Database size
    display_database_size()
  end

  defp display_country_stats(country_code) do
    stats =
      from(g in NGAGeoname,
        where: g.country_code == ^country_code,
        select: %{
          total: count(g.id),
          populated_places: filter(count(g.id), g.feature_class == :P),
          total_population: sum(g.population),
          avg_population: avg(g.population)
        }
      )
      |> Repo.one()

    Mix.shell().info("=== Country: #{country_code} ===")
    Mix.shell().info("Total features: #{format_number(stats.total)}")
    Mix.shell().info("Populated places: #{format_number(stats.populated_places)}")

    if stats.total_population do
      Mix.shell().info(
        "Total population: #{format_number(Decimal.to_integer(stats.total_population))}"
      )
    end

    Mix.shell().info("")
  end

  defp display_feature_class_stats(feature_class) do
    stats =
      from(g in NGAGeoname,
        where: g.feature_class == ^feature_class,
        select: %{
          total: count(g.id),
          countries: fragment("COUNT(DISTINCT ?)", g.country_code)
        }
      )
      |> Repo.one()

    Mix.shell().info("=== Feature Class: #{feature_class} ===")
    Mix.shell().info("Total features: #{format_number(stats.total)}")
    Mix.shell().info("Countries: #{stats.countries}")
    Mix.shell().info("")
  end

  defp display_top_countries do
    Mix.shell().info("=== Top 10 Countries by Feature Count ===")

    countries = NGAGeoname.list_countries() |> Enum.take(10)

    Enum.each(countries, fn country ->
      Mix.shell().info(
        "#{String.pad_trailing(country.code, 4)} #{String.pad_trailing(country.name || "Unknown", 30)} " <>
          "#{String.pad_leading(format_number(country.city_count), 8)} cities"
      )
    end)

    Mix.shell().info("")
  end

  defp display_detailed_stats do
    Mix.shell().info("=== Detailed Statistics ===")

    # Feature class breakdown
    feature_stats =
      from(g in NGAGeoname,
        group_by: g.feature_class,
        select: %{
          class: g.feature_class,
          count: count(g.id)
        },
        order_by: [desc: count(g.id)]
      )
      |> Repo.all()

    Mix.shell().info("Feature Class Breakdown:")

    Enum.each(feature_stats, fn stat ->
      class_name = feature_class_name(stat.class)

      Mix.shell().info(
        "  #{stat.class} - #{String.pad_trailing(class_name, 30)} #{format_number(stat.count)}"
      )
    end)

    Mix.shell().info("")

    # Population distribution
    pop_stats =
      from(g in NGAGeoname,
        where: g.feature_class == :P and not is_nil(g.population),
        select: %{
          over_1m: filter(count(g.id), g.population > 1_000_000),
          over_100k: filter(count(g.id), g.population > 100_000),
          over_10k: filter(count(g.id), g.population > 10_000),
          under_10k: filter(count(g.id), g.population <= 10_000)
        }
      )
      |> Repo.one()

    Mix.shell().info("Population Distribution (Cities):")
    Mix.shell().info("  Over 1M: #{format_number(pop_stats.over_1m)}")
    Mix.shell().info("  100K - 1M: #{format_number(pop_stats.over_100k - pop_stats.over_1m)}")
    Mix.shell().info("  10K - 100K: #{format_number(pop_stats.over_10k - pop_stats.over_100k)}")
    Mix.shell().info("  Under 10K: #{format_number(pop_stats.under_10k)}")
    Mix.shell().info("")
  end

  defp display_database_size do
    # Query PostgreSQL for table sizes
    query = """
    SELECT
      pg_size_pretty(pg_total_relation_size('nga_geonames')) as total_size,
      pg_size_pretty(pg_relation_size('nga_geonames')) as table_size,
      pg_size_pretty(pg_total_relation_size('nga_geonames') - pg_relation_size('nga_geonames')) as index_size
    """

    case Repo.query(query) do
      {:ok, %{rows: [[total_size, table_size, index_size]]}} ->
        Mix.shell().info("=== Database Size ===")
        Mix.shell().info("Total size: #{total_size}")
        Mix.shell().info("Table size: #{table_size}")
        Mix.shell().info("Index size: #{index_size}")

      _ ->
        :ok
    end
  end

  defp format_number(num) when is_integer(num) do
    num
    |> Integer.to_string()
    |> String.reverse()
    |> String.split("", trim: true)
    |> Enum.chunk_every(3)
    |> Enum.join(",")
    |> String.reverse()
  end

  defp format_number(num), do: to_string(num)

  defp feature_class_name(:A), do: "Administrative boundary"
  defp feature_class_name(:H), do: "Hydrographic feature"
  defp feature_class_name(:L), do: "Area"
  defp feature_class_name(:P), do: "Populated place"
  defp feature_class_name(:R), do: "Road/Railroad"
  defp feature_class_name(:S), do: "Spot/Building"
  defp feature_class_name(:T), do: "Hypsographic feature"
  defp feature_class_name(:U), do: "Undersea feature"
  defp feature_class_name(:V), do: "Vegetation"
  defp feature_class_name(_), do: "Unknown"
end
