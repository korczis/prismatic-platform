defmodule PrismaticAcademy.Exercises.CatalogTest do
  use ExUnit.Case, async: true

  alias PrismaticAcademy.Exercises.{Catalog, Exercise}

  describe "list_for_case/1" do
    test "returns exercises for osint-signal-synthesis" do
      exercises = Catalog.list_for_case("osint-signal-synthesis")
      assert length(exercises) == 4
      assert Enum.all?(exercises, fn ex -> ex.case_slug == "osint-signal-synthesis" end)
    end

    test "returns exercises for security-assessment-partial-data" do
      exercises = Catalog.list_for_case("security-assessment-partial-data")
      assert length(exercises) == 3
      assert Enum.all?(exercises, fn ex -> ex.case_slug == "security-assessment-partial-data" end)
    end

    test "returns exercises for quality-velocity-tradeoffs" do
      exercises = Catalog.list_for_case("quality-velocity-tradeoffs")
      assert length(exercises) == 2
      assert Enum.all?(exercises, fn ex -> ex.case_slug == "quality-velocity-tradeoffs" end)
    end

    test "returns empty list for unknown case" do
      assert Catalog.list_for_case("nonexistent-case") == []
    end

    test "exercises are sorted by order" do
      exercises = Catalog.list_for_case("osint-signal-synthesis")
      orders = Enum.map(exercises, & &1.order)
      assert orders == Enum.sort(orders)
    end

    test "all exercises have Exercise struct type" do
      exercises = Catalog.list_for_case("osint-signal-synthesis")

      assert Enum.all?(exercises, fn ex ->
               %Exercise{} = ex
               true
             end)
    end
  end

  describe "get/1" do
    test "returns exercise by id" do
      {:ok, exercise} = Catalog.get("osint-ex-1-whois")
      assert exercise.title == "WHOIS Domain Analysis"
      assert exercise.case_slug == "osint-signal-synthesis"
    end

    test "returns exercise for security case" do
      {:ok, exercise} = Catalog.get("security-ex-1-scanner-correlation")
      assert exercise.title == "Multi-Scanner Result Correlation"
    end

    test "returns exercise for quality case" do
      {:ok, exercise} = Catalog.get("quality-ex-1-debt-quantification")
      assert exercise.title == "Technical Debt Quantification"
    end

    test "returns error for unknown exercise" do
      assert {:error, :not_found} = Catalog.get("nonexistent-exercise")
    end
  end

  describe "all_exercises/0" do
    test "returns all exercises across all cases" do
      all = Catalog.all_exercises()
      assert length(all) == 9
    end

    test "all exercises have unique IDs" do
      all = Catalog.all_exercises()
      ids = Enum.map(all, & &1.id)
      assert length(ids) == length(Enum.uniq(ids))
    end

    test "all exercises have positive points" do
      all = Catalog.all_exercises()
      assert Enum.all?(all, fn ex -> ex.points > 0 end)
    end

    test "all exercises have non-empty titles" do
      all = Catalog.all_exercises()
      assert Enum.all?(all, fn ex -> String.length(ex.title) > 0 end)
    end

    test "all exercises have instructions" do
      all = Catalog.all_exercises()
      assert Enum.all?(all, fn ex -> String.length(ex.instructions) > 0 end)
    end

    test "all exercises have hints" do
      all = Catalog.all_exercises()
      assert Enum.all?(all, fn ex -> length(ex.hints) > 0 end)
    end

    test "all exercises have validation criteria" do
      all = Catalog.all_exercises()
      assert Enum.all?(all, fn ex -> map_size(ex.validation_criteria) > 0 end)
    end
  end

  describe "total_points/1" do
    test "returns 100 for osint case" do
      assert Catalog.total_points("osint-signal-synthesis") == 100
    end

    test "returns 80 for security case" do
      assert Catalog.total_points("security-assessment-partial-data") == 80
    end

    test "returns 60 for quality case" do
      assert Catalog.total_points("quality-velocity-tradeoffs") == 60
    end

    test "returns 0 for unknown case" do
      assert Catalog.total_points("nonexistent") == 0
    end
  end
end
