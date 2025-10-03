defmodule Prismatic.GeoNames.QueryTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.GeoNames.Query
  alias Prismatic.GeoNames.Schema

  describe "find_nearest/3" do
    setup do
      # Insert test data for Prague and Brno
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
      {:ok, [nearest | _]} = Query.find_nearest(50.08, 14.43, limit: 1)

      assert nearest.geoname_id == prague.geoname_id
      assert nearest.name == "Prague"
      assert nearest.distance_km < 5.0
    end

    test "returns multiple results ordered by distance" do
      {:ok, results} = Query.find_nearest(50.0, 15.0, limit: 10)

      assert length(results) >= 2
      # Results should be ordered by distance (ascending)
      distances = Enum.map(results, & &1.distance_km)
      assert distances == Enum.sort(distances)
    end

    test "respects max_distance_km filter" do
      # Far from any test cities with very small radius
      {:ok, results} = Query.find_nearest(0.0, 0.0, max_distance_km: 1.0)

      assert Enum.empty?(results)
    end

    test "filters by feature_class" do
      {:ok, results} = Query.find_nearest(50.08, 14.43, feature_class: "P", limit: 10)

      assert length(results) > 0
      assert Enum.all?(results, &(&1.feature_class == "P"))
    end

    test "filters by country_code" do
      {:ok, results} = Query.find_nearest(50.08, 14.43, country_code: "CZ", limit: 10)

      assert length(results) > 0
      assert Enum.all?(results, &(&1.country_code == "CZ"))
    end

    test "filters populated_only" do
      {:ok, results} = Query.find_nearest(50.08, 14.43, populated_only: true, limit: 10)

      assert length(results) > 0
      assert Enum.all?(results, &(&1.population > 0))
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
      {:ok, results} = Query.search_by_name("Prague")

      assert length(results) > 0
      assert Enum.any?(results, &(&1.name == "Prague"))
    end

    test "finds city by case-insensitive search" do
      {:ok, results} = Query.search_by_name("prague", case_sensitive: false)

      assert length(results) > 0
      assert Enum.any?(results, &(&1.name == "Prague"))
    end

    test "finds city by fuzzy match" do
      {:ok, results} = Query.search_by_name("Prag", fuzzy: true, min_similarity: 0.3)

      assert length(results) > 0
    end

    test "searches alternate names" do
      {:ok, results} = Query.search_by_name("Praha")

      assert length(results) > 0

      assert Enum.any?(results, fn r ->
               "Praha" in (r.alternate_names || [])
             end)
    end

    test "filters by country_code" do
      {:ok, results} = Query.search_by_name("Prague", country_code: "CZ")

      assert length(results) > 0
      assert Enum.all?(results, &(&1.country_code == "CZ"))
    end

    test "respects limit option" do
      {:ok, results} = Query.search_by_name("Prague", limit: 5)

      assert length(results) <= 5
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
      {:ok, results} = Query.within_radius(50.0755, 14.4378, 50.0)

      assert length(results) >= 2
      assert Enum.all?(results, &(&1.distance_km <= 50.0))
    end

    test "respects feature_class filter" do
      {:ok, results} =
        Query.within_radius(
          50.0755,
          14.4378,
          50.0,
          feature_class: "P"
        )

      assert Enum.all?(results, &(&1.feature_class == "P"))
    end

    test "includes distance in results" do
      {:ok, [result | _]} = Query.within_radius(50.0755, 14.4378, 50.0, limit: 1)

      assert is_float(result.distance_km)
      assert result.distance_km >= 0.0
    end
  end

  describe "calculate_distance/2" do
    test "calculates distance between Prague and Brno" do
      # Prague: 50.0755, 14.4378
      # Brno: 49.1951, 16.6068
      {:ok, distance} =
        Query.calculate_distance(
          {50.0755, 14.4378},
          {49.1951, 16.6068}
        )

      # Actual distance is approximately 193 km
      assert distance > 190
      assert distance < 200
    end

    test "distance from point to itself is zero" do
      {:ok, distance} =
        Query.calculate_distance(
          {50.0755, 14.4378},
          {50.0755, 14.4378}
        )

      assert distance < 0.01
    end

    test "handles invalid coordinates" do
      assert {:error, _} = Query.calculate_distance({1000, 1000}, {0, 0})
    end
  end

  describe "get_by_feature_code/2" do
    setup do
      insert_geoname(%{
        geoname_id: 3_067_696,
        name: "Prague",
        feature_class: "P",
        feature_code: "PPLC",
        country_code: "CZ",
        latitude: 50.0755,
        longitude: 14.4378
      })

      :ok
    end

    test "finds features by code" do
      {:ok, results} = Query.get_by_feature_code("PPLC")

      assert length(results) > 0
      assert Enum.all?(results, &(&1.feature_code == "PPLC"))
    end

    test "filters by country" do
      {:ok, results} = Query.get_by_feature_code("PPLC", country_code: "CZ")

      assert length(results) > 0
      assert Enum.all?(results, &(&1.country_code == "CZ"))
    end
  end

  # Helper function to insert test geonames
  defp insert_geoname(attrs) do
    {:ok, geoname} =
      %Schema{}
      |> Schema.changeset(attrs)
      |> Repo.insert()

    geoname
  end
end
