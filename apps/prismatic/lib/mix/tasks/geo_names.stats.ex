defmodule Mix.Tasks.GeoNames.Stats do
  @moduledoc """
  Display GeoNames database statistics.

  ## Usage

      mix geo_names.stats
      mix geo_names.stats --detailed
      mix geo_names.stats --country CZ

  ## Options

    * `--detailed` - Show detailed statistics by feature class
    * `--country CODE` - Show statistics for specific country
    * `--top N` - Show top N countries/features (default: 10)

  ## Examples

      # Basic statistics
      mix geo_names.stats

      # Detailed breakdown
      mix geo_names.stats --detailed

      # Czech Republic statistics
      mix geo_names.stats --country CZ --detailed
  """

  use Mix.Task
  require Logger
  import Ecto.Query

  @shortdoc "Display GeoNames database statistics"

  @impl Mix.Task
  def run(args) do
    # Parse arguments
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          detailed: :boolean,
          country: :string,
          top: :integer
        ]
      )

    # Ensure application is started
    Mix.Task.run("app.start")

    Mix.shell().info("GeoNames Database Statistics")
    Mix.shell().info("=" |> String.duplicate(50))

    # Get overall statistics
    case Prismatic.GeoNames.statistics() do
      {:ok, stats} ->
        display_overall_stats(stats)

        if opts[:detailed] do
          display_detailed_stats(stats)
        end

        if country_code = opts[:country] do
          display_country_stats(country_code)
        end

      {:error, reason} ->
        Mix.raise("Failed to get statistics: #{inspect(reason)}")
    end
  end

  defp display_overall_stats(stats) do
    Mix.shell().info("""

    Overall Statistics:
    ------------------
    Total Features:   #{format_number(stats.total_features)}
    Countries:        #{format_number(stats.countries)}
    Last Updated:     #{format_datetime(stats.last_updated)}

    """)
  end

  defp display_detailed_stats(stats) do
    Mix.shell().info("Feature Classes:")
    Mix.shell().info("---------------")

    stats.feature_classes
    |> Enum.sort_by(fn {_class, count} -> count end, :desc)
    |> Enum.each(fn {class, count} ->
      class_name = get_feature_class_name(class)
      Mix.shell().info("  #{class} (#{class_name}): #{format_number(count)}")
    end)

    Mix.shell().info("")
  end

  defp display_country_stats(country_code) do
    Mix.shell().info("\nCountry Statistics: #{country_code}")
    Mix.shell().info("=" |> String.duplicate(50))

    query =
      from g in Prismatic.GeoNames.Schema,
        where: g.country_code == ^country_code,
        group_by: g.feature_class,
        select: {g.feature_class, count(g.id)}

    results = Prismatic.Repo.all(query)

    total = Enum.reduce(results, 0, fn {_class, count}, acc -> acc + count end)

    Mix.shell().info("Total Features: #{format_number(total)}\n")
    Mix.shell().info("By Feature Class:")

    results
    |> Enum.sort_by(fn {_class, count} -> count end, :desc)
    |> Enum.each(fn {class, count} ->
      class_name = get_feature_class_name(class)
      pct = Float.round(count / total * 100, 1)
      Mix.shell().info("  #{class} (#{class_name}): #{format_number(count)} (#{pct}%)")
    end)

    # Show top cities
    Mix.shell().info("\nTop Cities by Population:")

    cities_query =
      from g in Prismatic.GeoNames.Schema,
        where: g.country_code == ^country_code and g.feature_class == "P" and not is_nil(g.population),
        order_by: [desc: g.population],
        limit: 10,
        select: %{name: g.name, population: g.population, feature_code: g.feature_code}

    cities = Prismatic.Repo.all(cities_query)

    cities
    |> Enum.each(fn city ->
      Mix.shell().info("  #{city.name}: #{format_number(city.population)} (#{city.feature_code})")
    end)

    Mix.shell().info("")
  end

  defp get_feature_class_name("A"), do: "Administrative"
  defp get_feature_class_name("P"), do: "Populated Places"
  defp get_feature_class_name("H"), do: "Hydrographic"
  defp get_feature_class_name("L"), do: "Landscape"
  defp get_feature_class_name("R"), do: "Roads/Railways"
  defp get_feature_class_name("S"), do: "Spots/Buildings"
  defp get_feature_class_name("T"), do: "Terrain"
  defp get_feature_class_name("U"), do: "Undersea"
  defp get_feature_class_name("V"), do: "Vegetation"
  defp get_feature_class_name(_), do: "Unknown"

  defp format_number(num) when is_integer(num) do
    num
    |> Integer.to_string()
    |> String.replace(~r/(\d)(?=(\d{3})+(?!\d))/, "\\1,")
  end

  defp format_number(_), do: "N/A"

  defp format_datetime(nil), do: "N/A"
  defp format_datetime(dt), do: Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S %Z")
end
