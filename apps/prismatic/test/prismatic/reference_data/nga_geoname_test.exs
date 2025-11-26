defmodule Prismatic.ReferenceData.NgaGeonameTest do
  use Prismatic.DataCase, async: false
  import Ecto.Query

  alias Prismatic.Repo
  alias Prismatic.ReferenceData.NgaGeoname

  @moduletag :database

  describe "schema and changeset" do
    test "valid changeset with required fields" do
      attrs = %{
        feature_id: 3_067_696,
        name: "Prague",
        ascii_name: "Prague",
        latitude: Decimal.new("50.08804"),
        longitude: Decimal.new("14.42076"),
        country_code: "CZ",
        feature_class: :P,
        feature_code: "PPLC",
        population: 1_165_581
      }

      changeset = NgaGeoname.changeset(%NgaGeoname{}, attrs)

      assert changeset.valid?
      assert get_change(changeset, :name) == "Prague"
      assert get_change(changeset, :feature_class) == :P

      # Verify geometry is created from coordinates
      location = get_change(changeset, :location)
      assert location != nil
      assert location.srid == 4326
      assert location.coordinates == {14.42076, 50.08804}
    end

    test "validates required fields" do
      changeset = NgaGeoname.changeset(%NgaGeoname{}, %{})

      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).feature_id
      assert "can't be blank" in errors_on(changeset).name
      assert "can't be blank" in errors_on(changeset).latitude
      assert "can't be blank" in errors_on(changeset).longitude
    end

    test "validates coordinate ranges" do
      # Invalid latitude
      changeset =
        NgaGeoname.changeset(%NgaGeoname{}, %{
          feature_id: 1,
          name: "Test",
          latitude: Decimal.new("91.0"),
          longitude: Decimal.new("0.0"),
          country_code: "XX",
          feature_class: :P,
          feature_code: "PPL"
        })

      refute changeset.valid?
      assert "must be less than or equal to 90" in errors_on(changeset).latitude

      # Invalid longitude
      changeset =
        NgaGeoname.changeset(%NgaGeoname{}, %{
          feature_id: 1,
          name: "Test",
          latitude: Decimal.new("0.0"),
          longitude: Decimal.new("-181.0"),
          country_code: "XX",
          feature_class: :P,
          feature_code: "PPL"
        })

      refute changeset.valid?
      assert "must be greater than or equal to -180" in errors_on(changeset).longitude
    end

    test "validates population is non-negative" do
      changeset =
        NgaGeoname.changeset(%NgaGeoname{}, %{
          feature_id: 1,
          name: "Test",
          latitude: Decimal.new("0.0"),
          longitude: Decimal.new("0.0"),
          country_code: "XX",
          feature_class: :P,
          feature_code: "PPL",
          population: -1000
        })

      refute changeset.valid?
      assert "must be greater than or equal to 0" in errors_on(changeset).population
    end
  end

  describe "spatial queries - find_nearest/3" do
    setup do
      # Insert test data: Prague, Vienna, Berlin, Munich
      cities = [
        %{
          feature_id: 3_067_696,
          name: "Prague",
          ascii_name: "Prague",
          latitude: Decimal.new("50.08804"),
          longitude: Decimal.new("14.42076"),
          country_code: "CZ",
          country_name: "Czech Republic",
          feature_class: :P,
          feature_code: "PPLC",
          population: 1_165_581,
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          feature_id: 2_761_369,
          name: "Vienna",
          ascii_name: "Vienna",
          latitude: Decimal.new("48.20849"),
          longitude: Decimal.new("16.37208"),
          country_code: "AT",
          country_name: "Austria",
          feature_class: :P,
          feature_code: "PPLC",
          population: 1_691_468,
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          feature_id: 2_950_159,
          name: "Berlin",
          ascii_name: "Berlin",
          latitude: Decimal.new("52.52437"),
          longitude: Decimal.new("13.41053"),
          country_code: "DE",
          country_name: "Germany",
          feature_class: :P,
          feature_code: "PPLC",
          population: 3_426_354,
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          feature_id: 2_867_714,
          name: "Munich",
          ascii_name: "Munich",
          latitude: Decimal.new("48.13743"),
          longitude: Decimal.new("11.57549"),
          country_code: "DE",
          country_name: "Germany",
          feature_class: :P,
          feature_code: "PPLA",
          population: 1_260_391,
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      NgaGeoname.bulk_insert(cities, on_conflict: :nothing)

      :ok
    end

    test "finds nearest cities to Prague" do
      # Search from Prague center
      results = NgaGeoname.find_nearest(50.08804, 14.42076, limit: 3)

      assert length(results) == 3

      # First result should be Prague itself
      [prague | _rest] = results
      assert prague.name == "Prague"
      assert prague.distance_km == Decimal.new("0.0")
    end

    test "respects max distance constraint" do
      # Search with 100km radius from Prague
      results =
        NgaGeoname.find_nearest(50.08804, 14.42076,
          max_distance_km: 100,
          limit: 10
        )

      # Only Prague should be within 100km
      assert length(results) == 1
      assert hd(results).name == "Prague"
    end

    test "filters by feature class" do
      # Find only capitals (PPLC)
      results =
        NgaGeoname.find_nearest(50.08804, 14.42076,
          max_distance_km: 500,
          feature_class: :P,
          limit: 5
        )

      # Should find Prague, Vienna, Berlin (all capitals)
      assert length(results) >= 3
      city_names = Enum.map(results, & &1.name)
      assert "Prague" in city_names
    end

    test "filters by minimum population" do
      results =
        NgaGeoname.find_nearest(50.08804, 14.42076,
          max_distance_km: 500,
          min_population: 2_000_000,
          limit: 5
        )

      # Only Berlin has population > 2M
      assert length(results) >= 1
      assert Enum.any?(results, &(&1.name == "Berlin"))
    end
  end

  describe "spatial queries - in_bounding_box/5" do
    setup do
      # Insert test data covering Central Europe
      cities = [
        %{
          feature_id: 1,
          name: "Prague",
          latitude: Decimal.new("50.08804"),
          longitude: Decimal.new("14.42076"),
          country_code: "CZ",
          feature_class: :P,
          feature_code: "PPLC",
          population: 1_165_581,
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          feature_id: 2,
          name: "Brno",
          latitude: Decimal.new("49.19522"),
          longitude: Decimal.new("16.60796"),
          country_code: "CZ",
          feature_class: :P,
          feature_code: "PPLA",
          population: 369_559,
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          feature_id: 3,
          name: "Vienna",
          latitude: Decimal.new("48.20849"),
          longitude: Decimal.new("16.37208"),
          country_code: "AT",
          feature_class: :P,
          feature_code: "PPLC",
          population: 1_691_468,
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      NgaGeoname.bulk_insert(cities, on_conflict: :nothing)

      :ok
    end

    test "finds cities within Czech Republic bounding box" do
      # Approximate bounding box for Czech Republic
      results =
        NgaGeoname.in_bounding_box(
          48.5,
          12.0,
          51.1,
          18.9,
          feature_class: :P
        )

      assert length(results) >= 2

      city_names = Enum.map(results, & &1.name)
      assert "Prague" in city_names
      assert "Brno" in city_names

      # Vienna should not be included (outside bbox)
      refute "Vienna" in city_names
    end

    test "limits result count" do
      results =
        NgaGeoname.in_bounding_box(
          48.0,
          12.0,
          52.0,
          19.0,
          limit: 1
        )

      assert length(results) == 1
    end
  end

  describe "spatial queries - distance_between/2" do
    setup do
      prague =
        Repo.insert!(%NgaGeoname{
          feature_id: 1,
          name: "Prague",
          latitude: Decimal.new("50.08804"),
          longitude: Decimal.new("14.42076"),
          country_code: "CZ",
          feature_class: :P,
          feature_code: "PPLC"
        })

      vienna =
        Repo.insert!(%NgaGeoname{
          feature_id: 2,
          name: "Vienna",
          latitude: Decimal.new("48.20849"),
          longitude: Decimal.new("16.37208"),
          country_code: "AT",
          feature_class: :P,
          feature_code: "PPLC"
        })

      {:ok, prague: prague, vienna: vienna}
    end

    test "calculates distance between Prague and Vienna", %{prague: prague, vienna: vienna} do
      distance = NgaGeoname.distance_between(prague.id, vienna.id)

      # Approximate distance Prague-Vienna is 250-280 km
      assert_in_delta Decimal.to_float(distance), 265, 20
    end

    test "distance from city to itself is zero", %{prague: prague} do
      distance = NgaGeoname.distance_between(prague.id, prague.id)

      assert Decimal.to_float(distance) == 0.0
    end
  end

  describe "full-text search - search_by_name/2" do
    setup do
      cities = [
        %{
          feature_id: 1,
          name: "Prague",
          ascii_name: "Prague",
          latitude: Decimal.new("50.08804"),
          longitude: Decimal.new("14.42076"),
          country_code: "CZ",
          feature_class: :P,
          feature_code: "PPLC",
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          feature_id: 2,
          name: "Praha",
          ascii_name: "Praha",
          latitude: Decimal.new("50.08804"),
          longitude: Decimal.new("14.42076"),
          country_code: "CZ",
          feature_class: :P,
          feature_code: "PPLC",
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          feature_id: 3,
          name: "Praga",
          ascii_name: "Praga",
          latitude: Decimal.new("52.25738"),
          longitude: Decimal.new("21.04686"),
          country_code: "PL",
          feature_class: :P,
          feature_code: "PPLC",
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      NgaGeoname.bulk_insert(cities, on_conflict: :nothing)

      :ok
    end

    test "finds exact matches" do
      results = NgaGeoname.search_by_name("Prague", limit: 5)

      assert length(results) >= 1
      assert Enum.any?(results, &(&1.name == "Prague"))
    end

    test "handles typos with fuzzy matching" do
      # Typo: "Prage" instead of "Prague"
      results = NgaGeoname.search_by_name("Prage", min_similarity: 0.5, limit: 5)

      assert length(results) >= 1

      # Should still find Prague despite typo
      city_names = Enum.map(results, & &1.name)
      assert "Prague" in city_names or "Praha" in city_names
    end

    test "ranks by similarity score" do
      results = NgaGeoname.search_by_name("Prague", limit: 5)

      # Results should be ordered by similarity (descending)
      similarities = Enum.map(results, & &1.similarity)

      assert similarities == Enum.sort(similarities, :desc)
    end

    test "filters by country" do
      results = NgaGeoname.search_by_name("Prag", country_code: "CZ", limit: 5)

      assert length(results) >= 1
      assert Enum.all?(results, &(&1.country_code == "CZ"))
    end
  end

  describe "query builders" do
    setup do
      cities = [
        %{
          feature_id: 1,
          name: "Prague",
          latitude: Decimal.new("50.08804"),
          longitude: Decimal.new("14.42076"),
          country_code: "CZ",
          admin1_code: "10",
          feature_class: :P,
          feature_code: "PPLC",
          population: 1_165_581,
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          feature_id: 2,
          name: "Brno",
          latitude: Decimal.new("49.19522"),
          longitude: Decimal.new("16.60796"),
          country_code: "CZ",
          admin1_code: "78",
          feature_class: :P,
          feature_code: "PPLA",
          population: 369_559,
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          feature_id: 3,
          name: "Vienna",
          latitude: Decimal.new("48.20849"),
          longitude: Decimal.new("16.37208"),
          country_code: "AT",
          feature_class: :P,
          feature_code: "PPLC",
          population: 1_691_468,
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      NgaGeoname.bulk_insert(cities, on_conflict: :nothing)

      :ok
    end

    test "by_country/2 filters by country code" do
      results =
        NgaGeoname.base_query()
        |> NgaGeoname.by_country("CZ")
        |> Repo.all()

      assert length(results) == 2
      assert Enum.all?(results, &(&1.country_code == "CZ"))
    end

    test "by_feature_class/2 filters by feature class" do
      results =
        NgaGeoname.base_query()
        |> NgaGeoname.by_feature_class(:P)
        |> Repo.all()

      assert length(results) == 3
      assert Enum.all?(results, &(&1.feature_class == :P))
    end

    test "with_min_population/2 filters by population threshold" do
      results =
        NgaGeoname.base_query()
        |> NgaGeoname.with_min_population(500_000)
        |> Repo.all()

      assert length(results) == 2

      populations = Enum.map(results, & &1.population)
      assert Enum.all?(populations, &(&1 >= 500_000))
    end

    test "major_cities/1 finds cities with population > 100k" do
      results =
        NgaGeoname.base_query()
        |> NgaGeoname.major_cities()
        |> Repo.all()

      assert length(results) == 3
      assert Enum.all?(results, &(&1.population > 100_000))
    end

    test "order_by_population/1 sorts descending" do
      results =
        NgaGeoname.base_query()
        |> NgaGeoname.order_by_population()
        |> Repo.all()

      populations = Enum.map(results, & &1.population)

      assert populations == Enum.sort(populations, :desc)
    end

    test "by_admin_hierarchy/2 filters by administrative codes" do
      results =
        NgaGeoname.base_query()
        |> NgaGeoname.by_admin_hierarchy(country_code: "CZ", admin1_code: "10")
        |> Repo.all()

      assert length(results) == 1
      assert hd(results).name == "Prague"
    end
  end

  describe "bulk operations" do
    test "bulk_insert/2 inserts multiple records efficiently" do
      records = [
        %{
          feature_id: 100,
          name: "City1",
          latitude: Decimal.new("50.0"),
          longitude: Decimal.new("14.0"),
          country_code: "XX",
          feature_class: :P,
          feature_code: "PPL",
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          feature_id: 101,
          name: "City2",
          latitude: Decimal.new("51.0"),
          longitude: Decimal.new("15.0"),
          country_code: "XX",
          feature_class: :P,
          feature_code: "PPL",
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      {count, _} = NgaGeoname.bulk_insert(records)

      assert count == 2

      # Verify records exist
      assert Repo.get_by(NgaGeoname, feature_id: 100)
      assert Repo.get_by(NgaGeoname, feature_id: 101)
    end

    test "upsert/2 handles conflicts" do
      original = %{
        feature_id: 200,
        name: "Original",
        latitude: Decimal.new("50.0"),
        longitude: Decimal.new("14.0"),
        country_code: "XX",
        feature_class: :P,
        feature_code: "PPL",
        population: 1000,
        inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
        updated_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      # Initial insert
      NgaGeoname.bulk_insert([original])

      # Upsert with updated data
      updated = %{
        feature_id: 200,
        name: "Updated",
        latitude: Decimal.new("50.0"),
        longitude: Decimal.new("14.0"),
        country_code: "XX",
        feature_class: :P,
        feature_code: "PPL",
        population: 2000,
        inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
        updated_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      NgaGeoname.upsert([updated])

      # Verify update
      record = Repo.get_by(NgaGeoname, feature_id: 200)
      assert record.name == "Updated"
      assert record.population == 2000
    end
  end

  describe "maintenance operations" do
    test "analyze_table/0 updates statistics" do
      assert :ok == NgaGeoname.analyze_table()
    end

    test "refresh_statistics/0 refreshes materialized view" do
      # Insert test data
      cities = [
        %{
          feature_id: 1,
          name: "Test City",
          latitude: Decimal.new("50.0"),
          longitude: Decimal.new("14.0"),
          country_code: "CZ",
          country_name: "Czech Republic",
          feature_class: :P,
          feature_code: "PPL",
          population: 100_000,
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      NgaGeoname.bulk_insert(cities)

      # Refresh stats
      assert :ok == NgaGeoname.refresh_statistics()

      # Verify materialized view has data
      stats = NgaGeoname.country_statistics()
      assert is_list(stats)
    end

    test "country_statistics/0 returns aggregated data" do
      # Insert test data
      cities = [
        %{
          feature_id: 1,
          name: "City1",
          latitude: Decimal.new("50.0"),
          longitude: Decimal.new("14.0"),
          country_code: "CZ",
          country_name: "Czech Republic",
          feature_class: :P,
          feature_code: "PPL",
          population: 100_000,
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          feature_id: 2,
          name: "City2",
          latitude: Decimal.new("50.1"),
          longitude: Decimal.new("14.1"),
          country_code: "CZ",
          country_name: "Czech Republic",
          feature_class: :P,
          feature_code: "PPL",
          population: 200_000,
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      NgaGeoname.bulk_insert(cities)
      NgaGeoname.refresh_statistics()

      stats = NgaGeoname.country_statistics()

      # Should have statistics for CZ
      cz_stats = Enum.filter(stats, &(&1["country_code"] == "CZ"))
      assert length(cz_stats) > 0
    end
  end
end
