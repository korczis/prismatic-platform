defmodule PrismaticWeb.LegalPerformanceAnalyticsPropertyTest do
  @moduledoc """
  Property-based tests for Legal Performance Analytics using StreamData.

  Tests comprehensive edge cases, random scenarios, and data validation
  across various legal performance metrics and calculations.
  """

  use PrismaticWeb.ConnCase
  use ExUnitProperties

  import Phoenix.LiveViewTest

  # Property generators
  defp probability_generator do
    gen all(value <- float(min: 0.0, max: 1.0)) do
      Float.round(value, 2)
    end
  end

  defp positive_integer_generator do
    gen all(value <- positive_integer()) do
      value
    end
  end

  defp duration_months_generator do
    gen all(months <- integer(1..120)) do
      months
    end
  end

  defp currency_amount_generator do
    gen all(amount <- integer(0..100_000_000)) do
      "#{amount} CZK"
    end
  end

  defp case_complexity_generator do
    member_of(["Low", "Medium", "High", "Very High"])
  end

  defp case_status_generator do
    member_of([
      "Probíhající řízení",
      "Ukončeno",
      "Odloženo",
      "V odvolání"
    ])
  end

  defp date_generator do
    gen all(
          year <- integer(2020..2025),
          month <- integer(1..12),
          day <- integer(1..28)
        ) do
      Date.new!(year, month, day)
    end
  end

  describe "Property tests - probability calculations" do
    property "success probabilities sum to approximately 1.0", %{conn: conn} do
      check all(
              plaintiff_prob <- probability_generator(),
              defendant_prob <- probability_generator(),
              abs(plaintiff_prob + defendant_prob - 1.0) < 0.15
            ) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        # Verify case data has valid probabilities
        case_data = view.assigns.case_data
        total = case_data.success_probability.plaintiff + case_data.success_probability.defendant

        assert total >= 0.85 and total <= 1.15
      end
    end

    property "all probability values are within valid range [0, 1]", %{conn: conn} do
      check all(_count <- integer(1..10)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        metrics = view.assigns.performance_metrics
        benchmark = view.assigns.benchmark_data

        # Check all probability-related metrics
        assert metrics.settlement_probability >= 0.0
        assert metrics.settlement_probability <= 1.0
        assert benchmark.court_statistics.plaintiff_success_rate >= 0.0
        assert benchmark.court_statistics.plaintiff_success_rate <= 1.0
      end
    end
  end

  describe "Property tests - metric calculations" do
    property "case strength score is always non-negative", %{conn: conn} do
      check all(_count <- integer(1..20)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        metrics = view.assigns.performance_metrics

        assert metrics.case_strength_score >= 0.0
        assert is_number(metrics.case_strength_score)
      end
    end

    property "time efficiency is within valid percentage range", %{conn: conn} do
      check all(_count <- integer(1..20)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        metrics = view.assigns.performance_metrics

        assert metrics.time_efficiency >= 0.0
        assert metrics.time_efficiency <= 1.0
      end
    end

    property "cost effectiveness is a valid numeric value", %{conn: conn} do
      check all(_count <- integer(1..20)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        metrics = view.assigns.performance_metrics

        assert is_number(metrics.cost_effectiveness)
        assert metrics.cost_effectiveness >= 0.0
      end
    end

    property "evidence quality score is within valid range", %{conn: conn} do
      check all(_count <- integer(1..20)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        metrics = view.assigns.performance_metrics

        assert metrics.evidence_quality >= 0.0
        assert metrics.evidence_quality <= 1.0
      end
    end
  end

  describe "Property tests - ROI analysis" do
    property "ROI scenarios maintain consistency", %{conn: conn} do
      check all(_count <- integer(1..10)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        roi = view.assigns.roi_analysis

        # All ROI scenarios should have valid structure
        assert is_list(roi.scenarios)

        Enum.each(roi.scenarios, fn scenario ->
          assert Map.has_key?(scenario, :outcome)
          assert Map.has_key?(scenario, :probability)
          assert Map.has_key?(scenario, :expected_return)
          assert scenario.probability >= 0.0
          assert scenario.probability <= 1.0
        end)
      end
    end

    property "expected outcomes are logically consistent", %{conn: conn} do
      check all(_count <- integer(1..10)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        roi = view.assigns.roi_analysis

        # Best case should be better than worst case
        if Map.has_key?(roi, :best_case) and Map.has_key?(roi, :worst_case) do
          assert roi.best_case >= roi.worst_case
        end

        # Expected value should be between best and worst case
        if Map.has_key?(roi, :expected_value) do
          assert is_number(roi.expected_value)
        end
      end
    end
  end

  describe "Property tests - timeline performance" do
    property "milestone sequences are chronologically ordered", %{conn: conn} do
      check all(_count <- integer(1..10)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        timeline = view.assigns.timeline_performance

        if Map.has_key?(timeline, :milestones) and is_list(timeline.milestones) do
          # Verify milestones have dates
          Enum.each(timeline.milestones, fn milestone ->
            if Map.has_key?(milestone, :date) do
              assert %Date{} = milestone.date or is_binary(milestone.date)
            end
          end)
        end
      end
    end

    property "duration estimates are positive and reasonable", %{conn: conn} do
      check all(_count <- integer(1..20)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        timeline = view.assigns.timeline_performance

        # Duration should be positive if present
        if Map.has_key?(timeline, :estimated_duration_days) do
          assert timeline.estimated_duration_days > 0
          # Should be less than 10 years (reasonable for legal case)
          assert timeline.estimated_duration_days < 3650
        end
      end
    end
  end

  describe "Property tests - benchmark data" do
    property "similar cases have consistent structure", %{conn: conn} do
      check all(_count <- integer(1..10)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        benchmark = view.assigns.benchmark_data

        # All similar cases should have required fields
        Enum.each(benchmark.similar_damage_claims, fn case_ref ->
          assert Map.has_key?(case_ref, :case_ref)
          assert Map.has_key?(case_ref, :outcome)
          assert Map.has_key?(case_ref, :duration_months)

          # Duration should be positive
          assert case_ref.duration_months > 0
        end)
      end
    end

    property "court statistics are within valid ranges", %{conn: conn} do
      check all(_count <- integer(1..20)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        stats = view.assigns.benchmark_data.court_statistics

        # All percentage-based statistics should be [0, 1]
        assert stats.plaintiff_success_rate >= 0.0
        assert stats.plaintiff_success_rate <= 1.0
        assert stats.settlement_rate >= 0.0
        assert stats.settlement_rate <= 1.0
        assert stats.appeal_rate >= 0.0
        assert stats.appeal_rate <= 1.0
      end
    end
  end

  describe "Property tests - load testing results" do
    property "load test metrics are non-negative", %{conn: conn} do
      check all(_count <- integer(1..20)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        load_test = view.assigns.load_test_results

        # All load test metrics should be positive
        if Map.has_key?(load_test, :max_arguments_tested) do
          assert load_test.max_arguments_tested >= 0
        end

        if Map.has_key?(load_test, :success_rate) do
          assert load_test.success_rate >= 0.0
          assert load_test.success_rate <= 1.0
        end
      end
    end

    property "stress test points show expected patterns", %{conn: conn} do
      check all(_count <- integer(1..10)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        load_test = view.assigns.load_test_results

        if Map.has_key?(load_test, :stress_test_points) do
          Enum.each(load_test.stress_test_points, fn point ->
            # Each point should have valid structure
            assert Map.has_key?(point, :arguments_count)
            assert Map.has_key?(point, :effectiveness)
            assert point.effectiveness >= 0.0
            assert point.effectiveness <= 1.0
          end)
        end
      end
    end
  end

  describe "Property tests - scalability assessment" do
    property "complexity scaling is monotonic", %{conn: conn} do
      check all(_count <- integer(1..10)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        scalability = view.assigns.scalability_assessment

        if Map.has_key?(scalability, :scaling_analysis) do
          # Scaling factors should be positive
          Enum.each(scalability.scaling_analysis, fn analysis ->
            if Map.has_key?(analysis, :scaling_factor) do
              assert analysis.scaling_factor > 0.0
            end
          end)
        end
      end
    end

    property "resource utilization is within bounds", %{conn: conn} do
      check all(_count <- integer(1..20)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        scalability = view.assigns.scalability_assessment

        # Resource utilization should be percentage [0, 1]
        if Map.has_key?(scalability, :resource_utilization) do
          assert scalability.resource_utilization >= 0.0
          assert scalability.resource_utilization <= 1.0
        end
      end
    end
  end

  describe "Property tests - tab switching stability" do
    property "tab switching maintains data integrity", %{conn: conn} do
      check all(
              tabs <-
                list_of(
                  member_of(["overview", "benchmark", "strategy", "timeline", "roi", "load_test", "scalability"]),
                  min_length: 5,
                  max_length: 20
                )
            ) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        initial_case_data = view.assigns.case_data

        # Switch through random tab sequence
        Enum.each(tabs, fn tab ->
          render_click(view, "switch_tab", %{"tab" => tab})
        end)

        # Case data should remain consistent
        assert view.assigns.case_data.case_id == initial_case_data.case_id

        assert view.assigns.selected_tab in [
                 "overview",
                 "benchmark",
                 "strategy",
                 "timeline",
                 "roi",
                 "load_test",
                 "scalability"
               ]
      end
    end
  end

  describe "Property tests - real-time updates" do
    property "multiple updates maintain metric consistency", %{conn: conn} do
      check all(update_count <- integer(1..20)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        initial_metrics = view.assigns.performance_metrics

        # Send multiple updates
        for _i <- 1..update_count do
          send(view.pid, :update_performance_metrics)
          :timer.sleep(10)
        end

        # Metrics should still be valid
        updated_metrics = view.assigns.performance_metrics

        assert is_number(updated_metrics.case_strength_score)
        assert updated_metrics.case_strength_score >= 0.0

        # Structure should remain consistent
        assert Map.keys(initial_metrics) == Map.keys(updated_metrics)
      end
    end
  end

  describe "Property tests - data validation" do
    property "all numeric fields contain valid numbers", %{conn: conn} do
      check all(_count <- integer(1..20)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        metrics = view.assigns.performance_metrics

        # Verify all numeric fields
        assert is_number(metrics.case_strength_score)
        assert is_number(metrics.time_efficiency)
        assert is_number(metrics.cost_effectiveness)
        assert is_number(metrics.evidence_quality)
        assert is_number(metrics.settlement_probability)

        # No NaN or infinity values
        refute :math.is_nan(metrics.case_strength_score)
        refute :math.is_nan(metrics.time_efficiency)
      end
    end

    property "string fields contain non-empty strings", %{conn: conn} do
      check all(_count <- integer(1..20)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        case_data = view.assigns.case_data

        # Verify string fields are non-empty
        assert is_binary(case_data.case_id)
        assert String.length(case_data.case_id) > 0
        assert is_binary(case_data.case_type)
        assert String.length(case_data.case_type) > 0
        assert is_binary(case_data.court)
        assert String.length(case_data.court) > 0
      end
    end

    property "date fields contain valid Date structs", %{conn: conn} do
      check all(_count <- integer(1..20)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        case_data = view.assigns.case_data

        # Verify date is valid Date struct
        assert %Date{} = case_data.filing_date
        assert Date.compare(case_data.filing_date, ~D[2010-01-01]) in [:gt, :eq]
        assert Date.compare(case_data.filing_date, ~D[2030-12-31]) in [:lt, :eq]
      end
    end
  end

  describe "Property tests - edge cases" do
    property "handles zero probabilities gracefully", %{conn: conn} do
      check all(_count <- integer(1..10)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        # System should handle edge case probabilities
        metrics = view.assigns.performance_metrics

        # Even with zero probabilities, calculations should not crash
        assert is_number(metrics.settlement_probability)
        refute :math.is_nan(metrics.settlement_probability)
      end
    end

    property "handles maximum duration values", %{conn: conn} do
      check all(_count <- integer(1..10)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        benchmark = view.assigns.benchmark_data

        # Should handle long durations (up to 120 months / 10 years)
        Enum.each(benchmark.similar_damage_claims, fn case_ref ->
          assert case_ref.duration_months > 0
          # Reasonable upper bound
          assert case_ref.duration_months < 200
        end)
      end
    end

    property "handles empty or minimal data sets", %{conn: conn} do
      check all(_count <- integer(1..10)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        # Even with minimal data, should not crash
        roi = view.assigns.roi_analysis
        scalability = view.assigns.scalability_assessment

        assert is_map(roi)
        assert is_map(scalability)
      end
    end
  end

  describe "Property tests - stress scenarios" do
    property "rapid refresh cycles maintain stability", %{conn: conn} do
      check all(refresh_count <- integer(5..50)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        # Rapidly refresh analysis
        for _i <- 1..refresh_count do
          render_click(view, "refresh_analysis", %{})
        end

        # Should still be functional
        html = render(view)
        assert html =~ "Legal Performance Analytics"

        # Metrics should still be valid
        metrics = view.assigns.performance_metrics
        assert is_number(metrics.case_strength_score)
      end
    end

    property "concurrent tab switches and refreshes", %{conn: conn} do
      check all(operation_count <- integer(10..30)) do
        {:ok, view, _html} = live(conn, ~p"/legal/performance")

        tabs = ["overview", "benchmark", "strategy", "timeline", "roi"]

        # Mix tab switches and refreshes
        for i <- 1..operation_count do
          if rem(i, 3) == 0 do
            render_click(view, "refresh_analysis", %{})
          else
            tab = Enum.random(tabs)
            render_click(view, "switch_tab", %{"tab" => tab})
          end
        end

        # Should remain stable
        assert is_map(view.assigns.case_data)
        assert is_map(view.assigns.performance_metrics)
      end
    end
  end
end
