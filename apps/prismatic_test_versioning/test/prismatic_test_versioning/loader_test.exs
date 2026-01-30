defmodule PrismaticTestVersioning.LoaderTest do
  use ExUnit.Case, async: false

  alias PrismaticTestVersioning.{Loader, Cache}

  setup do
    # Clear cache before each test
    Cache.clear_all()
    :ok
  end

  describe "list_versions/0" do
    test "returns available versions" do
      {:ok, versions} = Loader.list_versions()

      assert is_list(versions)
      assert "v1" in versions
    end

    test "versions are sorted" do
      {:ok, versions} = Loader.list_versions()

      # Verify ascending order
      sorted = Enum.sort_by(versions, fn v ->
        case Regex.run(~r/v(\d+)/, v) do
          [_, num] -> String.to_integer(num)
          _ -> 0
        end
      end)

      assert versions == sorted
    end
  end

  describe "load_version/1" do
    test "loads v1 fixtures successfully" do
      {:ok, fixtures} = Loader.load_version("v1")

      assert is_map(fixtures)
      assert Map.has_key?(fixtures, :manifest)
      assert Map.has_key?(fixtures, :queries)
      assert Map.has_key?(fixtures, :responses)
      assert Map.has_key?(fixtures, :scenarios)
    end

    test "loads queries from v1" do
      {:ok, fixtures} = Loader.load_version("v1")

      queries = fixtures[:queries]
      assert is_list(queries)
      assert length(queries) > 0

      # Verify structure of first query
      first_query = List.first(queries)
      assert Map.has_key?(first_query, "id")
      assert Map.has_key?(first_query, "name")
    end

    test "loads responses from v1" do
      {:ok, fixtures} = Loader.load_version("v1")

      responses = fixtures[:responses]
      assert is_list(responses)
      assert length(responses) > 0

      # Verify structure
      first_response = List.first(responses)
      assert Map.has_key?(first_response, "id")
      assert Map.has_key?(first_response, "fixture_id")
    end

    test "loads scenarios from v1" do
      {:ok, fixtures} = Loader.load_version("v1")

      scenarios = fixtures[:scenarios]
      assert is_list(scenarios)
      assert length(scenarios) > 0

      # Verify scenario structure
      first_scenario = List.first(scenarios)
      assert Map.has_key?(first_scenario, "id")
      assert Map.has_key?(first_scenario, "name")
      assert Map.has_key?(first_scenario, "steps")
    end

    test "returns error for non-existent version" do
      result = Loader.load_version("v999")

      assert {:error, {:version_not_found, "v999"}} = result
    end

    test "caches loaded fixtures" do
      # First load
      {:ok, _} = Loader.load_version("v1")

      # Verify cache populated
      {:ok, manifest} = Cache.get_manifest("v1")
      assert is_map(manifest)

      # Verify fixtures cached
      fixtures = Cache.list("v1", :queries)
      assert length(fixtures) > 0
    end
  end

  describe "get_fixture/3" do
    test "returns specific query fixture" do
      {:ok, _} = Loader.load_version("v1")
      {:ok, fixture} = Loader.get_fixture("v1", :queries, "osint-ares-001")

      assert fixture["id"] == "osint-ares-001"
      assert fixture["name"] == "Basic ARES company lookup by ICO"
      assert is_map(fixture["input"])
      assert is_map(fixture["expected_output"])
    end

    test "returns specific response fixture" do
      {:ok, _} = Loader.load_version("v1")
      {:ok, fixture} = Loader.get_fixture("v1", :responses, "response-ares-001")

      assert fixture["id"] == "response-ares-001"
      assert fixture["fixture_id"] == "osint-ares-001"
    end

    test "returns specific scenario fixture" do
      {:ok, _} = Loader.load_version("v1")
      {:ok, fixture} = Loader.get_fixture("v1", :scenarios, "scenario-due-diligence-001")

      assert fixture["id"] == "scenario-due-diligence-001"
      assert is_list(fixture["steps"])
    end

    test "returns error for non-existent fixture" do
      {:ok, _} = Loader.load_version("v1")
      result = Loader.get_fixture("v1", :queries, "non-existent-id")

      assert {:error, :not_found} = result
    end

    test "auto-loads version if not cached" do
      # Don't explicitly load - let get_fixture do it
      Cache.clear_all()
      {:ok, fixture} = Loader.get_fixture("v1", :queries, "osint-ares-001")

      assert fixture["id"] == "osint-ares-001"
    end
  end

  describe "list_fixtures/2" do
    test "lists all queries" do
      {:ok, queries} = Loader.list_fixtures("v1", :queries)

      assert is_list(queries)
      assert length(queries) > 0

      # All should have IDs
      assert Enum.all?(queries, &Map.has_key?(&1, "id"))
    end

    test "lists all responses" do
      {:ok, responses} = Loader.list_fixtures("v1", :responses)

      assert is_list(responses)
      assert length(responses) > 0
    end

    test "lists all scenarios" do
      {:ok, scenarios} = Loader.list_fixtures("v1", :scenarios)

      assert is_list(scenarios)
      assert length(scenarios) > 0
    end
  end

  describe "fixture content validation" do
    test "OSINT queries have required fields" do
      {:ok, _} = Loader.load_version("v1")
      {:ok, queries} = Loader.list_fixtures("v1", :queries)

      osint_queries = Enum.filter(queries, fn q ->
        "osint" in (q["tags"] || [])
      end)

      assert length(osint_queries) > 0

      for query <- osint_queries do
        assert Map.has_key?(query, "id"), "Query missing id"
        assert Map.has_key?(query, "name"), "Query missing name"
        assert Map.has_key?(query, "input"), "Query #{query["id"]} missing input"
        assert Map.has_key?(query, "expected_output"), "Query #{query["id"]} missing expected_output"
      end
    end

    test "sanctions queries have required fields" do
      {:ok, _} = Loader.load_version("v1")
      {:ok, queries} = Loader.list_fixtures("v1", :queries)

      sanctions_queries = Enum.filter(queries, fn q ->
        "sanctions" in (q["tags"] || [])
      end)

      assert length(sanctions_queries) > 0

      for query <- sanctions_queries do
        assert query["input"]["query_type"] == "sanctions"
        assert Map.has_key?(query["input"], "list")
      end
    end

    test "scenarios have valid step structure" do
      {:ok, _} = Loader.load_version("v1")
      {:ok, scenarios} = Loader.list_fixtures("v1", :scenarios)

      for scenario <- scenarios do
        assert is_list(scenario["steps"]), "Scenario #{scenario["id"]} missing steps"
        assert length(scenario["steps"]) > 0, "Scenario #{scenario["id"]} has no steps"

        for step <- scenario["steps"] do
          assert Map.has_key?(step, "action"), "Step missing action"
          assert Map.has_key?(step, "expected"), "Step missing expected"
        end
      end
    end
  end
end
