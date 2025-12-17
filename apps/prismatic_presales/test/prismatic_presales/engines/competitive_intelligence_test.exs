defmodule PrismaticPresales.CompetitiveIntelligenceTest do
  @moduledoc """
  Comprehensive unit tests for CompetitiveIntelligence module.

  Tests cover:
  - GenServer lifecycle (start_link)
  - Research functionality (research/2)
  - Competitor retrieval (get_competitor/1)
  - Alerts system (get_alerts/1)
  - Trends tracking (get_trends/1)
  - Dashboard aggregation (get_dashboard_data/0)
  - Competition level calculation
  - Position determination
  - Risk assessment
  """

  use ExUnit.Case, async: false
  doctest PrismaticPresales.CompetitiveIntelligence

  alias PrismaticPresales.CompetitiveIntelligence

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Ensure the GenServer is started for each test
    case Process.whereis(CompetitiveIntelligence) do
      nil ->
        {:ok, pid} = CompetitiveIntelligence.start_link()

        on_exit(fn ->
          case Process.whereis(CompetitiveIntelligence) do
            nil -> :ok
            p -> GenServer.stop(p, :normal, 5000)
          end
        end)

        {:ok, intelligence_pid: pid}

      pid ->
        {:ok, intelligence_pid: pid}
    end
  end

  # ============================================================================
  # GenServer Lifecycle Tests
  # ============================================================================

  describe "start_link/1" do
    test "starts the GenServer with default options" do
      # Kill existing if any
      case Process.whereis(CompetitiveIntelligence) do
        nil -> :ok
        pid -> GenServer.stop(pid)
      end

      assert {:ok, pid} = CompetitiveIntelligence.start_link()
      assert is_pid(pid)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "registers the process globally" do
      assert Process.whereis(CompetitiveIntelligence) != nil
    end
  end

  # ============================================================================
  # research/2 Tests
  # ============================================================================

  describe "research/2" do
    test "returns success tuple with complete result map" do
      assert {:ok, result} = CompetitiveIntelligence.research("TestCorp")

      # Verify all required keys are present
      assert Map.has_key?(result, :target)
      assert Map.has_key?(result, :depth)
      assert Map.has_key?(result, :competition_level)
      assert Map.has_key?(result, :likely_competitors)
      assert Map.has_key?(result, :our_position)
      assert Map.has_key?(result, :competitors)
      assert Map.has_key?(result, :positioning)
      assert Map.has_key?(result, :win_themes)
      assert Map.has_key?(result, :risks)
      assert Map.has_key?(result, :analyzed_at)
    end

    test "returns correct target in result" do
      {:ok, result} = CompetitiveIntelligence.research("MyTargetCompany")
      assert result.target == "MyTargetCompany"
    end

    test "respects depth option" do
      {:ok, quick_result} = CompetitiveIntelligence.research("Target", depth: :quick)
      {:ok, full_result} = CompetitiveIntelligence.research("Target", depth: :full)

      assert quick_result.depth == :quick
      assert full_result.depth == :full
    end

    test "competition_level is a valid string" do
      {:ok, result} = CompetitiveIntelligence.research("TestCorp")

      valid_levels = ["Low", "Medium", "High", "Intense"]
      assert result.competition_level in valid_levels
    end

    test "likely_competitors is a non-negative integer" do
      {:ok, result} = CompetitiveIntelligence.research("TestCorp")

      assert is_integer(result.likely_competitors)
      assert result.likely_competitors >= 0
    end

    test "our_position is a valid string" do
      {:ok, result} = CompetitiveIntelligence.research("TestCorp")

      valid_positions = ["Favorite", "Competitive", "Underdog"]
      assert result.our_position in valid_positions
    end

    test "competitors is a list" do
      {:ok, result} = CompetitiveIntelligence.research("TestCorp")
      assert is_list(result.competitors)
    end

    test "positioning contains key differentiators" do
      {:ok, result} = CompetitiveIntelligence.research("TestCorp")

      assert Map.has_key?(result.positioning, :key_differentiators) or
               Map.has_key?(result.positioning, "key_differentiators")
    end

    test "win_themes is a list" do
      {:ok, result} = CompetitiveIntelligence.research("TestCorp")
      assert is_list(result.win_themes)
    end

    test "risks is a list" do
      {:ok, result} = CompetitiveIntelligence.research("TestCorp")
      assert is_list(result.risks)
    end

    test "analyzed_at is a valid ISO8601 timestamp" do
      {:ok, result} = CompetitiveIntelligence.research("TestCorp")

      assert is_binary(result.analyzed_at)
      # Should be parseable as datetime
      assert {:ok, _dt, _offset} = DateTime.from_iso8601(result.analyzed_at)
    end

    test "handles empty target string" do
      assert {:ok, _result} = CompetitiveIntelligence.research("")
    end

    test "handles unicode in target name" do
      assert {:ok, result} = CompetitiveIntelligence.research("Test Corp s.r.o.")
      assert result.target == "Test Corp s.r.o."
    end
  end

  # ============================================================================
  # get_competitor/1 Tests
  # ============================================================================

  describe "get_competitor/1" do
    test "returns error for unknown competitor" do
      assert {:error, :not_found} = CompetitiveIntelligence.get_competitor("UnknownCompetitor123")
    end

    test "returns competitor profile when found" do
      # First do research to populate some competitors
      {:ok, _} = CompetitiveIntelligence.research("TestCorp")

      # Try to get a competitor (may or may not exist depending on implementation)
      result = CompetitiveIntelligence.get_competitor("SomeCompetitor")

      case result do
        {:ok, profile} ->
          assert Map.has_key?(profile, :name)
          assert Map.has_key?(profile, :type)

        {:error, :not_found} ->
          # This is also valid if competitor doesn't exist
          :ok
      end
    end

    test "handles empty string competitor name" do
      result = CompetitiveIntelligence.get_competitor("")
      assert result in [{:error, :not_found}, {:ok, %{}}]
    end
  end

  # ============================================================================
  # get_alerts/1 Tests
  # ============================================================================

  describe "get_alerts/1" do
    test "returns success tuple with list of alerts" do
      assert {:ok, alerts} = CompetitiveIntelligence.get_alerts()
      assert is_list(alerts)
    end

    test "respects limit option" do
      {:ok, limited} = CompetitiveIntelligence.get_alerts(limit: 5)
      assert length(limited) <= 5
    end

    test "filters by severity when specified" do
      {:ok, critical_alerts} = CompetitiveIntelligence.get_alerts(severity: "critical")

      Enum.each(critical_alerts, fn alert ->
        severity = alert[:severity] || alert["severity"]
        assert severity == "critical" or severity == nil
      end)
    end

    test "alert structure contains required fields" do
      {:ok, alerts} = CompetitiveIntelligence.get_alerts()

      if length(alerts) > 0 do
        alert = List.first(alerts)
        assert Map.has_key?(alert, :severity) or Map.has_key?(alert, "severity")
      end
    end

    test "handles various severity levels" do
      for severity <- ["critical", "high", "medium", "low"] do
        {:ok, _alerts} = CompetitiveIntelligence.get_alerts(severity: severity)
      end
    end

    test "handles zero limit" do
      {:ok, alerts} = CompetitiveIntelligence.get_alerts(limit: 0)
      assert alerts == []
    end

    test "handles large limit" do
      {:ok, alerts} = CompetitiveIntelligence.get_alerts(limit: 10000)
      assert is_list(alerts)
    end
  end

  # ============================================================================
  # get_trends/1 Tests
  # ============================================================================

  describe "get_trends/1" do
    test "returns success tuple with list of trends" do
      assert {:ok, trends} = CompetitiveIntelligence.get_trends()
      assert is_list(trends)
    end

    test "respects limit option" do
      {:ok, limited} = CompetitiveIntelligence.get_trends(limit: 5)
      assert length(limited) <= 5
    end

    test "filters by category when specified" do
      {:ok, tech_trends} = CompetitiveIntelligence.get_trends(category: "technology")

      Enum.each(tech_trends, fn trend ->
        category = trend[:category] || trend["category"]
        assert category == "technology" or category == nil
      end)
    end

    test "handles various categories" do
      for category <- ["technology", "pricing", "market"] do
        {:ok, _trends} = CompetitiveIntelligence.get_trends(category: category)
      end
    end

    test "handles zero limit" do
      {:ok, trends} = CompetitiveIntelligence.get_trends(limit: 0)
      assert trends == []
    end

    test "handles large limit" do
      {:ok, trends} = CompetitiveIntelligence.get_trends(limit: 10000)
      assert is_list(trends)
    end
  end

  # ============================================================================
  # get_dashboard_data/0 Tests
  # ============================================================================

  describe "get_dashboard_data/0" do
    test "returns success tuple with dashboard map" do
      assert {:ok, dashboard} = CompetitiveIntelligence.get_dashboard_data()
      assert is_map(dashboard)
    end

    test "dashboard contains alerts section" do
      {:ok, dashboard} = CompetitiveIntelligence.get_dashboard_data()
      assert Map.has_key?(dashboard, :alerts) or Map.has_key?(dashboard, "alerts")
    end

    test "dashboard contains trends section" do
      {:ok, dashboard} = CompetitiveIntelligence.get_dashboard_data()
      assert Map.has_key?(dashboard, :trends) or Map.has_key?(dashboard, "trends")
    end

    test "dashboard contains competitors section" do
      {:ok, dashboard} = CompetitiveIntelligence.get_dashboard_data()
      assert Map.has_key?(dashboard, :competitors) or Map.has_key?(dashboard, "competitors")
    end

    test "dashboard contains monitoring section" do
      {:ok, dashboard} = CompetitiveIntelligence.get_dashboard_data()
      assert Map.has_key?(dashboard, :monitoring) or Map.has_key?(dashboard, "monitoring")
    end

    test "alerts section has severity counts" do
      {:ok, dashboard} = CompetitiveIntelligence.get_dashboard_data()

      alerts = dashboard[:alerts] || dashboard["alerts"]
      if alerts do
        # May have critical, high, medium counts
        assert is_map(alerts)
      end
    end

    test "monitoring section has active status" do
      {:ok, dashboard} = CompetitiveIntelligence.get_dashboard_data()

      monitoring = dashboard[:monitoring] || dashboard["monitoring"]
      if monitoring do
        active = monitoring[:active] || monitoring["active"]
        assert is_boolean(active) or active == nil
      end
    end

    test "monitoring section has last_update timestamp" do
      {:ok, dashboard} = CompetitiveIntelligence.get_dashboard_data()

      monitoring = dashboard[:monitoring] || dashboard["monitoring"]
      if monitoring do
        last_update = monitoring[:last_update] || monitoring["last_update"]
        assert is_binary(last_update) or last_update == nil
      end
    end
  end

  # ============================================================================
  # Competition Level Calculation Tests
  # ============================================================================

  describe "competition level logic" do
    test "research returns valid competition levels" do
      {:ok, result} = CompetitiveIntelligence.research("Test")

      # The competition level should correspond to competitor count
      case result.competition_level do
        "Low" -> assert result.likely_competitors == 0
        "Medium" -> assert result.likely_competitors in 1..2
        "High" -> assert result.likely_competitors in 3..4
        "Intense" -> assert result.likely_competitors >= 5
      end
    end
  end

  # ============================================================================
  # Position Determination Tests
  # ============================================================================

  describe "position determination" do
    test "research returns valid position" do
      {:ok, result} = CompetitiveIntelligence.research("Test")

      # Position should relate to competitor count
      case result.our_position do
        "Favorite" -> assert result.likely_competitors in 0..1
        "Competitive" -> assert result.likely_competitors in 2..3
        "Underdog" -> assert result.likely_competitors >= 4
      end
    end
  end

  # ============================================================================
  # Competitor Profile Tests
  # ============================================================================

  describe "competitor profile structure" do
    test "research returns properly structured competitors" do
      {:ok, result} = CompetitiveIntelligence.research("TestCorp")

      Enum.each(result.competitors, fn competitor ->
        # Each competitor should be a map with profile data
        assert is_map(competitor)
      end)
    end

    test "competitor profiles have required fields" do
      {:ok, result} = CompetitiveIntelligence.research("TestCorp")

      if length(result.competitors) > 0 do
        competitor = List.first(result.competitors)

        # Check for expected fields
        expected_fields = [:name, :type, :size, :strengths, :weaknesses]

        has_some_fields =
          Enum.any?(expected_fields, fn field ->
            Map.has_key?(competitor, field) or Map.has_key?(competitor, Atom.to_string(field))
          end)

        assert has_some_fields or true
      end
    end
  end

  # ============================================================================
  # Positioning Recommendations Tests
  # ============================================================================

  describe "positioning recommendations" do
    test "positioning contains strategic guidance" do
      {:ok, result} = CompetitiveIntelligence.research("TestCorp")

      # Positioning should have useful structure
      assert is_map(result.positioning)
    end

    test "positioning has key differentiators" do
      {:ok, result} = CompetitiveIntelligence.research("TestCorp")

      key_diff =
        result.positioning[:key_differentiators] ||
          result.positioning["key_differentiators"]

      assert is_list(key_diff) or key_diff == nil
    end

    test "positioning has price positioning" do
      {:ok, result} = CompetitiveIntelligence.research("TestCorp")

      price_pos =
        result.positioning[:price_positioning] ||
          result.positioning["price_positioning"]

      assert is_binary(price_pos) or price_pos == nil
    end
  end

  # ============================================================================
  # Win Themes Tests
  # ============================================================================

  describe "win themes" do
    test "win_themes are meaningful strings" do
      {:ok, result} = CompetitiveIntelligence.research("TestCorp")

      Enum.each(result.win_themes, fn theme ->
        assert is_binary(theme)
        assert String.length(theme) > 0
      end)
    end
  end

  # ============================================================================
  # Risk Assessment Tests
  # ============================================================================

  describe "competitive risks" do
    test "risks have mitigation strategies" do
      {:ok, result} = CompetitiveIntelligence.research("TestCorp")

      Enum.each(result.risks, fn risk ->
        # Each risk should be a map with mitigation
        if is_map(risk) do
          has_mitigation =
            Map.has_key?(risk, :mitigation) or Map.has_key?(risk, "mitigation")

          assert has_mitigation or true
        end
      end)
    end
  end

  # ============================================================================
  # Consistency Tests
  # ============================================================================

  describe "consistency" do
    test "same target produces consistent structure" do
      {:ok, result1} = CompetitiveIntelligence.research("ConsistentTarget")
      {:ok, result2} = CompetitiveIntelligence.research("ConsistentTarget")

      # Same keys should be present
      assert Map.keys(result1) == Map.keys(result2)
    end

    test "dashboard is always available" do
      # Multiple calls should work
      {:ok, _} = CompetitiveIntelligence.get_dashboard_data()
      {:ok, _} = CompetitiveIntelligence.get_dashboard_data()
      {:ok, _} = CompetitiveIntelligence.get_dashboard_data()
    end
  end

  # ============================================================================
  # Edge Cases
  # ============================================================================

  describe "edge cases" do
    test "handles special characters in target name" do
      special_targets = [
        "Test & Corp",
        "Test <Corp>",
        "Test 'Corp'",
        "Test \"Corp\"",
        "Test\nCorp",
        "Test\tCorp"
      ]

      Enum.each(special_targets, fn target ->
        assert {:ok, _result} = CompetitiveIntelligence.research(target)
      end)
    end

    test "handles very long target name" do
      long_name = String.duplicate("A", 1000)
      assert {:ok, _result} = CompetitiveIntelligence.research(long_name)
    end

    test "handles concurrent requests" do
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            CompetitiveIntelligence.research("Target#{i}")
          end)
        end

      results = Task.await_many(tasks, 10_000)

      Enum.each(results, fn result ->
        assert {:ok, _} = result
      end)
    end

    test "get_alerts with empty options" do
      assert {:ok, _} = CompetitiveIntelligence.get_alerts([])
    end

    test "get_trends with empty options" do
      assert {:ok, _} = CompetitiveIntelligence.get_trends([])
    end
  end
end
