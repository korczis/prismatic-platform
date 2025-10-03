defmodule Prismatic.GeoNames.EnrichmentTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.GeoNames.Enrichment
  alias Prismatic.GeoNames.Schema

  describe "enrich_location/1" do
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
          admin1_code: "52",
          population: 1_165_581,
          elevation: 200,
          timezone: "Europe/Prague"
        })

      %{prague: prague}
    end

    test "enriches location with nearest city", %{prague: prague} do
      location = %{latitude: 50.08, longitude: 14.43}

      {:ok, enriched} = Enrichment.enrich_location(location)

      assert enriched.nearest_city == prague.name
      assert enriched.nearest_city_id == prague.geoname_id
      assert enriched.country_code == prague.country_code
      assert is_float(enriched.distance_km)
      assert enriched.distance_km < 5.0
    end

    test "includes timezone information" do
      location = %{latitude: 50.0755, longitude: 14.4378}

      {:ok, enriched} = Enrichment.enrich_location(location)

      assert enriched.timezone == "Europe/Prague"
    end

    test "includes administrative division" do
      location = %{latitude: 50.0755, longitude: 14.4378}

      {:ok, enriched} = Enrichment.enrich_location(location)

      assert enriched.admin1_code
    end

    test "handles location with no nearby cities" do
      location = %{latitude: 0.0, longitude: 0.0}

      {:ok, enriched} = Enrichment.enrich_location(location, max_distance_km: 1.0)

      assert enriched.nearest_city == nil
      assert enriched.distance_km == nil
    end
  end

  describe "enrich_address/1" do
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
        population: 1_165_581
      })

      :ok
    end

    test "enriches address with geocoded coordinates" do
      address = %{
        city: "Prague",
        country_code: "CZ"
      }

      {:ok, enriched} = Enrichment.enrich_address(address)

      assert enriched.latitude
      assert enriched.longitude
      assert enriched.geoname_id
      assert enriched.feature_code == "PPLC"
    end

    test "handles address with partial information" do
      address = %{
        city: "Prague"
      }

      {:ok, enriched} = Enrichment.enrich_address(address)

      assert enriched.latitude
      assert enriched.country_code == "CZ"
    end

    test "returns error for unknown address" do
      address = %{
        city: "UNKNOWN_CITY_12345",
        country_code: "ZZ"
      }

      assert {:error, :not_found} = Enrichment.enrich_address(address)
    end
  end

  describe "reverse_geocode/2" do
    setup do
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
          admin1_code: "52",
          population: 1_165_581
        })

      %{prague: prague}
    end

    test "reverse geocodes coordinates to address" do
      {:ok, address} = Enrichment.reverse_geocode(50.0755, 14.4378)

      assert address.city == "Prague"
      assert address.country_code == "CZ"
      assert address.feature_code == "PPLC"
    end

    test "includes administrative divisions" do
      {:ok, address} = Enrichment.reverse_geocode(50.0755, 14.4378)

      assert address.admin1_code
    end

    test "handles coordinates with no results" do
      {:ok, address} = Enrichment.reverse_geocode(0.0, 0.0, max_distance_km: 1.0)

      assert address == %{}
    end
  end

  describe "get_timezone/2" do
    setup do
      insert_geoname(%{
        geoname_id: 3_067_696,
        name: "Prague",
        latitude: 50.0755,
        longitude: 14.4378,
        feature_class: "P",
        feature_code: "PPLC",
        country_code: "CZ",
        timezone: "Europe/Prague"
      })

      :ok
    end

    test "gets timezone for coordinates" do
      {:ok, timezone} = Enrichment.get_timezone(50.0755, 14.4378)

      assert timezone == "Europe/Prague"
    end

    test "returns error when no timezone found" do
      assert {:error, :not_found} = Enrichment.get_timezone(0.0, 0.0, max_distance_km: 1.0)
    end
  end

  describe "batch_enrich/2" do
    setup do
      insert_geoname(%{
        geoname_id: 3_067_696,
        name: "Prague",
        latitude: 50.0755,
        longitude: 14.4378,
        feature_class: "P",
        feature_code: "PPLC",
        country_code: "CZ"
      })

      insert_geoname(%{
        geoname_id: 3_078_610,
        name: "Brno",
        latitude: 49.1951,
        longitude: 16.6068,
        feature_class: "P",
        feature_code: "PPLA",
        country_code: "CZ"
      })

      :ok
    end

    test "enriches multiple locations efficiently" do
      locations = [
        %{id: "loc1", latitude: 50.08, longitude: 14.43},
        %{id: "loc2", latitude: 49.20, longitude: 16.60}
      ]

      {:ok, enriched} = Enrichment.batch_enrich(locations)

      assert length(enriched) == 2
      assert Enum.all?(enriched, & &1.nearest_city)
      assert Enum.all?(enriched, & &1.country_code)
    end

    test "preserves original location data" do
      locations = [
        %{id: "loc1", latitude: 50.08, longitude: 14.43, custom: "data"}
      ]

      {:ok, [enriched | _]} = Enrichment.batch_enrich(locations)

      assert enriched.id == "loc1"
      assert enriched.custom == "data"
      assert enriched.nearest_city
    end

    test "handles empty list" do
      assert {:ok, []} = Enrichment.batch_enrich([])
    end
  end

  describe "get_feature_description/1" do
    test "returns description for feature code" do
      {:ok, desc} = Enrichment.get_feature_description("PPLC")

      assert desc =~ "capital"
    end

    test "handles unknown feature code" do
      assert {:error, :not_found} = Enrichment.get_feature_description("UNKNOWN")
    end
  end

  # Helper function
  defp insert_geoname(attrs) do
    {:ok, geoname} =
      %Schema{}
      |> Schema.changeset(attrs)
      |> Repo.insert()

    geoname
  end
end
