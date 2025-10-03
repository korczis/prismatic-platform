defmodule Prismatic.GeoNamesTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.GeoNames
  alias Prismatic.GeoNames.Schema

  describe "load_nga_data/2" do
    @tag :skip
    test "loads data from valid NGA file" do
      # This test requires actual NGA data file
      # Skip in CI, run manually with real data
      file_path = "test/fixtures/sample_geonames.txt"
      {:ok, stats} = GeoNames.load_nga_data(file_path, batch_size: 100)

      assert stats.total > 0
      assert stats.inserted > 0
      assert is_integer(stats.duration_ms)
    end
  end

  describe "find_nearest/2" do
    setup do
      # Insert test data
      prague =
        insert_geoname(%{
          geoname_id: 3_067_696,
          name: "Prague",
          ascii_name: "Prague",
          latitude: 50.0755,
          longitude: 14.4378,
          feature_class: "P",
          feature_code: "PPLC",
          country_code: "CZ",
          population: 1_165_581
        })

      brno =
        insert_geoname(%{
          geoname_id: 3_078_610,
          name: "Brno",
          ascii_name: "Brno",
          latitude: 49.1951,
          longitude: 16.6068,
          feature_class: "P",
          feature_code: "PPLA",
          country_code: "CZ",
          population: 369_559
        })

      %{prague: prague, brno: brno}
    end

    test "finds nearest city to coordinates", %{prague: prague} do
      # Coordinates very close to Prague
      {:ok, [nearest | _]} = GeoNames.find_nearest({50.08, 14.43}, limit: 1)

      assert nearest.geoname_id == prague.geoname_id
      assert nearest.name == "Prague"
    end

    test "respects distance limit" do
      # Far from any test cities
      {:ok, results} = GeoNames.find_nearest({0.0, 0.0}, max_distance_km: 1.0)

      assert Enum.empty?(results)
    end

    test "filters by feature class", %{prague: _prague} do
      {:ok, results} = GeoNames.find_nearest({50.08, 14.43}, feature_class: "P", limit: 10)

      assert length(results) > 0
      assert Enum.all?(results, &(&1.feature_class == "P"))
    end
  end

  describe "search_by_name/2" do
    setup do
      insert_geoname(%{
        geoname_id: 3_067_696,
        name: "Prague",
        ascii_name: "Prague",
        alternate_names: ["Praha", "Prag"],
        latitude: 50.0755,
        longitude: 14.4378,
        feature_class: "P",
        feature_code: "PPLC",
        country_code: "CZ"
      })

      :ok
    end

    test "finds city by exact name" do
      {:ok, results} = GeoNames.search_by_name("Prague")

      assert length(results) > 0
      assert Enum.any?(results, &(&1.name == "Prague"))
    end

    test "finds city by fuzzy match" do
      {:ok, results} = GeoNames.search_by_name("Prag", fuzzy: true, min_similarity: 0.3)

      assert length(results) > 0
    end

    test "filters by country code" do
      {:ok, results} = GeoNames.search_by_name("Prague", country_code: "CZ")

      assert length(results) > 0
      assert Enum.all?(results, &(&1.country_code == "CZ"))
    end
  end

  describe "calculate_distance/2" do
    test "calculates distance between Prague and Brno" do
      # Prague: 50.0755, 14.4378
      # Brno: 49.1951, 16.6068
      {:ok, distance} =
        GeoNames.calculate_distance(
          {50.0755, 14.4378},
          {49.1951, 16.6068}
        )

      # Actual distance is approximately 193 km
      assert distance > 190
      assert distance < 200
    end

    test "distance from point to itself is zero" do
      {:ok, distance} =
        GeoNames.calculate_distance(
          {50.0755, 14.4378},
          {50.0755, 14.4378}
        )

      assert distance < 0.01
    end
  end

  describe "within_radius/3" do
    setup do
      # Prague
      insert_geoname(%{
        geoname_id: 3_067_696,
        name: "Prague",
        ascii_name: "Prague",
        latitude: 50.0755,
        longitude: 14.4378,
        feature_class: "P",
        feature_code: "PPLC",
        country_code: "CZ"
      })

      # Beroun (45km from Prague)
      insert_geoname(%{
        geoname_id: 3_079_012,
        name: "Beroun",
        ascii_name: "Beroun",
        latitude: 49.9639,
        longitude: 14.0722,
        feature_class: "P",
        feature_code: "PPL",
        country_code: "CZ"
      })

      :ok
    end

    test "finds cities within radius" do
      {:ok, results} = GeoNames.within_radius({50.0755, 14.4378}, 50.0)

      assert length(results) >= 2
      assert Enum.all?(results, &(&1.distance_km <= 50.0))
    end

    test "respects feature class filter" do
      {:ok, results} =
        GeoNames.within_radius(
          {50.0755, 14.4378},
          50.0,
          feature_class: "P"
        )

      assert Enum.all?(results, &(&1.feature_class == "P"))
    end
  end

  describe "enrich_location/1" do
    setup do
      insert_geoname(%{
        geoname_id: 3_067_696,
        name: "Prague",
        ascii_name: "Prague",
        latitude: 50.0755,
        longitude: 14.4378,
        feature_class: "P",
        feature_code: "PPLC",
        country_code: "CZ",
        admin1_code: "52",
        population: 1_165_581,
        timezone: "Europe/Prague"
      })

      :ok
    end

    test "enriches location with coordinates" do
      {:ok, enriched} =
        GeoNames.enrich_location(%{
          coordinates: {50.08, 14.44}
        })

      assert enriched.name == "Prague"
      assert enriched.country_code == "CZ"
      assert enriched.timezone == "Europe/Prague"
      assert is_list(enriched.nearby_places)
    end

    test "enriches location with place name" do
      {:ok, enriched} =
        GeoNames.enrich_location(%{
          place_name: "Prague",
          country_code: "CZ"
        })

      assert enriched.name == "Prague"
      assert enriched.population == 1_165_581
    end
  end

  describe "statistics/0" do
    setup do
      insert_geoname(%{
        geoname_id: 3_067_696,
        name: "Prague",
        ascii_name: "Prague",
        latitude: 50.0755,
        longitude: 14.4378,
        feature_class: "P",
        feature_code: "PPLC",
        country_code: "CZ"
      })

      :ok
    end

    test "returns database statistics" do
      {:ok, stats} = GeoNames.statistics()

      assert stats.total_features > 0
      assert stats.countries > 0
      assert is_map(stats.feature_classes)
      assert Map.has_key?(stats.feature_classes, "P")
    end
  end

  # Helper functions

  defp insert_geoname(attrs) do
    %Schema{}
    |> Schema.import_changeset(attrs)
    |> Repo.insert!()
  end
end
