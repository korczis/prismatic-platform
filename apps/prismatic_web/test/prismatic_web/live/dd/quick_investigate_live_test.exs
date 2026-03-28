defmodule PrismaticWeb.DD.QuickInvestigateLiveTest do
  @moduledoc """
  Tests for PrismaticWeb.DD.QuickInvestigateLive.

  Covers module structure, type/status helpers, risk computation,
  source progress tracking, and time formatting.
  LiveView integration tests require full application context.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.DD.QuickInvestigateLive

  # -------------------------------------------------------------------
  # Module structure
  # -------------------------------------------------------------------

  describe "module structure" do
    test "module is properly defined" do
      Code.ensure_loaded!(QuickInvestigateLive)
      assert function_exported?(QuickInvestigateLive, :__info__, 1)
    end

    test "implements LiveView callbacks" do
      Code.ensure_loaded!(QuickInvestigateLive)
      assert function_exported?(QuickInvestigateLive, :mount, 3)
      assert function_exported?(QuickInvestigateLive, :handle_params, 3)
      assert function_exported?(QuickInvestigateLive, :handle_event, 3)
      assert function_exported?(QuickInvestigateLive, :handle_info, 2)
      assert function_exported?(QuickInvestigateLive, :render, 1)
    end

    test "exposes test helper functions" do
      Code.ensure_loaded!(QuickInvestigateLive)
      assert function_exported?(QuickInvestigateLive, :type_label_for_test, 1)
      assert function_exported?(QuickInvestigateLive, :type_badge_class_for_test, 1)
      assert function_exported?(QuickInvestigateLive, :risk_summary_for_test, 1)
      assert function_exported?(QuickInvestigateLive, :completed_count_for_test, 1)
      assert function_exported?(QuickInvestigateLive, :format_relative_time_for_test, 1)
    end
  end

  # -------------------------------------------------------------------
  # type_label/1
  # -------------------------------------------------------------------

  describe "type_label_for_test/1" do
    test "returns correct labels for known types" do
      assert QuickInvestigateLive.type_label_for_test(:company) == "Company"
      assert QuickInvestigateLive.type_label_for_test(:person) == "Person"
      assert QuickInvestigateLive.type_label_for_test(:domain) == "Domain"
      assert QuickInvestigateLive.type_label_for_test(:email) == "Email"
      assert QuickInvestigateLive.type_label_for_test(:ip) == "IP"
      assert QuickInvestigateLive.type_label_for_test(:query) == "Query"
    end

    test "returns Unknown for unrecognized types" do
      assert QuickInvestigateLive.type_label_for_test(:other) == "Unknown"
      assert QuickInvestigateLive.type_label_for_test(:foo) == "Unknown"
    end
  end

  # -------------------------------------------------------------------
  # type_badge_class/1
  # -------------------------------------------------------------------

  describe "type_badge_class_for_test/1" do
    test "returns distinct CSS classes for each known type" do
      assert QuickInvestigateLive.type_badge_class_for_test(:company) =~ "purple"
      assert QuickInvestigateLive.type_badge_class_for_test(:person) =~ "blue"
      assert QuickInvestigateLive.type_badge_class_for_test(:domain) =~ "green"
      assert QuickInvestigateLive.type_badge_class_for_test(:email) =~ "yellow"
      assert QuickInvestigateLive.type_badge_class_for_test(:ip) =~ "orange"
    end

    test "returns gray fallback for unknown types" do
      assert QuickInvestigateLive.type_badge_class_for_test(:unknown) =~ "gray"
    end
  end

  # -------------------------------------------------------------------
  # status_badge_class/1
  # -------------------------------------------------------------------

  describe "status_badge_class_for_test/1" do
    test "returns green for completed status" do
      assert QuickInvestigateLive.status_badge_class_for_test("completed") =~ "green"
    end

    test "returns blue for running status" do
      assert QuickInvestigateLive.status_badge_class_for_test("running") =~ "blue"
    end

    test "returns red for failed status" do
      assert QuickInvestigateLive.status_badge_class_for_test("failed") =~ "red"
    end

    test "returns gray for unknown status" do
      assert QuickInvestigateLive.status_badge_class_for_test("pending") =~ "gray"
      assert QuickInvestigateLive.status_badge_class_for_test("cancelled") =~ "gray"
    end
  end

  # -------------------------------------------------------------------
  # source_status_class/1 and source_status_label/1
  # -------------------------------------------------------------------

  describe "source_status_class_for_test/1" do
    test "pending source gets gray styling" do
      assert QuickInvestigateLive.source_status_class_for_test(:pending) =~ "gray"
    end

    test "running source gets blue styling with pulse" do
      class = QuickInvestigateLive.source_status_class_for_test(:running)
      assert class =~ "blue"
      assert class =~ "animate-pulse"
    end

    test "done source gets green styling" do
      assert QuickInvestigateLive.source_status_class_for_test(:done) =~ "green"
    end

    test "error source gets red styling" do
      assert QuickInvestigateLive.source_status_class_for_test({:error, :timeout}) =~ "red"
    end
  end

  describe "source_status_label_for_test/1" do
    test "returns human-readable labels" do
      assert QuickInvestigateLive.source_status_label_for_test(:pending) == "Pending"
      assert QuickInvestigateLive.source_status_label_for_test(:running) == "Running..."
      assert QuickInvestigateLive.source_status_label_for_test(:done) == "Done"
      assert QuickInvestigateLive.source_status_label_for_test({:error, :timeout}) == "Failed"
    end
  end

  # -------------------------------------------------------------------
  # completed_count/1
  # -------------------------------------------------------------------

  describe "completed_count_for_test/1" do
    test "counts :done sources" do
      progress = %{ModA: :done, ModB: :done, ModC: :running}
      assert QuickInvestigateLive.completed_count_for_test(progress) == 2
    end

    test "counts {:error, _} sources as completed" do
      progress = %{ModA: :done, ModB: {:error, :timeout}, ModC: :pending}
      assert QuickInvestigateLive.completed_count_for_test(progress) == 2
    end

    test "returns 0 when all pending or running" do
      progress = %{ModA: :pending, ModB: :running}
      assert QuickInvestigateLive.completed_count_for_test(progress) == 0
    end

    test "returns 0 for empty progress map" do
      assert QuickInvestigateLive.completed_count_for_test(%{}) == 0
    end

    test "handles all sources completed" do
      progress = %{ModA: :done, ModB: :done, ModC: {:error, :nxdomain}}
      assert QuickInvestigateLive.completed_count_for_test(progress) == 3
    end
  end

  # -------------------------------------------------------------------
  # risk_summary/1
  # -------------------------------------------------------------------

  describe "risk_summary_for_test/1" do
    test "groups findings by risk level with counts" do
      findings = [
        %{risk_level: :high},
        %{risk_level: :low},
        %{risk_level: :high},
        %{risk_level: :critical}
      ]

      summary = QuickInvestigateLive.risk_summary_for_test(findings)
      summary_map = Map.new(summary)

      assert summary_map[:high] == 2
      assert summary_map[:low] == 1
      assert summary_map[:critical] == 1
    end

    test "returns sorted by risk severity descending (critical first)" do
      findings = [
        %{risk_level: :low},
        %{risk_level: :critical},
        %{risk_level: :medium},
        %{risk_level: :high}
      ]

      summary = QuickInvestigateLive.risk_summary_for_test(findings)
      levels = Enum.map(summary, fn {level, _count} -> level end)

      assert hd(levels) == :critical
      assert List.last(levels) == :low
    end

    test "returns empty list for no findings" do
      assert QuickInvestigateLive.risk_summary_for_test([]) == []
    end

    test "handles single finding" do
      findings = [%{risk_level: :medium}]
      assert QuickInvestigateLive.risk_summary_for_test(findings) == [{:medium, 1}]
    end
  end

  # -------------------------------------------------------------------
  # worst_risk_label/1
  # -------------------------------------------------------------------

  describe "worst_risk_label_for_test/1" do
    test "returns None for empty findings" do
      assert QuickInvestigateLive.worst_risk_label_for_test([]) == "None"
    end

    test "returns capitalized worst risk level" do
      findings = [%{risk_level: :low}, %{risk_level: :high}, %{risk_level: :medium}]
      assert QuickInvestigateLive.worst_risk_label_for_test(findings) == "High"
    end

    test "returns Critical when critical finding exists" do
      findings = [%{risk_level: :low}, %{risk_level: :critical}]
      assert QuickInvestigateLive.worst_risk_label_for_test(findings) == "Critical"
    end

    test "returns Low when only low findings" do
      findings = [%{risk_level: :low}, %{risk_level: :low}]
      assert QuickInvestigateLive.worst_risk_label_for_test(findings) == "Low"
    end
  end

  # -------------------------------------------------------------------
  # worst_risk_color/1
  # -------------------------------------------------------------------

  describe "worst_risk_color_for_test/1" do
    test "returns gray for empty findings" do
      assert QuickInvestigateLive.worst_risk_color_for_test([]) =~ "gray"
    end

    test "returns red-tinted class for critical findings" do
      findings = [%{risk_level: :critical}]
      assert QuickInvestigateLive.worst_risk_color_for_test(findings) =~ "red"
    end

    test "returns orange-tinted class for high findings" do
      findings = [%{risk_level: :low}, %{risk_level: :high}]
      assert QuickInvestigateLive.worst_risk_color_for_test(findings) =~ "orange"
    end
  end

  # -------------------------------------------------------------------
  # finding_dot_class/1
  # -------------------------------------------------------------------

  describe "finding_dot_class_for_test/1" do
    test "returns correct dot color for each risk level" do
      assert QuickInvestigateLive.finding_dot_class_for_test(:critical) =~ "red"
      assert QuickInvestigateLive.finding_dot_class_for_test(:high) =~ "orange"
      assert QuickInvestigateLive.finding_dot_class_for_test(:medium) =~ "yellow"
      assert QuickInvestigateLive.finding_dot_class_for_test(:low) =~ "green"
    end

    test "returns gray for unknown risk level" do
      assert QuickInvestigateLive.finding_dot_class_for_test(:info) =~ "gray"
    end
  end

  # -------------------------------------------------------------------
  # risk_pill_class/1
  # -------------------------------------------------------------------

  describe "risk_pill_class_for_test/1" do
    test "returns correct pill styling for each risk level" do
      assert QuickInvestigateLive.risk_pill_class_for_test(:critical) =~ "red"
      assert QuickInvestigateLive.risk_pill_class_for_test(:high) =~ "orange"
      assert QuickInvestigateLive.risk_pill_class_for_test(:medium) =~ "yellow"
      assert QuickInvestigateLive.risk_pill_class_for_test(:low) =~ "green"
    end

    test "returns gray pill for unknown levels" do
      assert QuickInvestigateLive.risk_pill_class_for_test(:unknown) =~ "gray"
    end
  end

  # -------------------------------------------------------------------
  # risk_text_class/1
  # -------------------------------------------------------------------

  describe "risk_text_class_for_test/1" do
    test "returns correct text color for each risk level" do
      assert QuickInvestigateLive.risk_text_class_for_test(:critical) == "text-red-400"
      assert QuickInvestigateLive.risk_text_class_for_test(:high) == "text-orange-400"
      assert QuickInvestigateLive.risk_text_class_for_test(:medium) == "text-yellow-400"
      assert QuickInvestigateLive.risk_text_class_for_test(:low) == "text-green-400"
    end

    test "returns gray text for unknown levels" do
      assert QuickInvestigateLive.risk_text_class_for_test(:info) == "text-gray-400"
    end
  end

  # -------------------------------------------------------------------
  # risk_dot_for_level/1
  # -------------------------------------------------------------------

  describe "risk_dot_for_level_for_test/1" do
    test "returns correct dot class for each risk level" do
      assert QuickInvestigateLive.risk_dot_for_level_for_test(:critical) == "bg-red-500"
      assert QuickInvestigateLive.risk_dot_for_level_for_test(:high) == "bg-orange-500"
      assert QuickInvestigateLive.risk_dot_for_level_for_test(:medium) == "bg-yellow-500"
      assert QuickInvestigateLive.risk_dot_for_level_for_test(:low) == "bg-green-500"
    end

    test "returns gray for unknown risk" do
      assert QuickInvestigateLive.risk_dot_for_level_for_test(:none) == "bg-gray-500"
    end
  end

  # -------------------------------------------------------------------
  # source_short_name/1
  # -------------------------------------------------------------------

  describe "source_short_name_for_test/1" do
    test "extracts last segment of module name" do
      assert QuickInvestigateLive.source_short_name_for_test(Some.Deep.Module.AresTesla) ==
               "AresTesla"
    end

    test "works with single-segment module" do
      assert QuickInvestigateLive.source_short_name_for_test(MySource) == "MySource"
    end
  end

  # -------------------------------------------------------------------
  # calculate_worst_risk/1
  # -------------------------------------------------------------------

  describe "calculate_worst_risk_for_test/1" do
    test "returns :low for empty findings" do
      assert QuickInvestigateLive.calculate_worst_risk_for_test([]) == :low
    end

    test "returns the highest risk level from findings" do
      findings = [%{risk_level: :low}, %{risk_level: :high}, %{risk_level: :medium}]
      assert QuickInvestigateLive.calculate_worst_risk_for_test(findings) == :high
    end

    test "returns :critical when any critical finding exists" do
      findings = [%{risk_level: :low}, %{risk_level: :critical}, %{risk_level: :medium}]
      assert QuickInvestigateLive.calculate_worst_risk_for_test(findings) == :critical
    end

    test "returns :low when all findings are low" do
      findings = [%{risk_level: :low}, %{risk_level: :low}]
      assert QuickInvestigateLive.calculate_worst_risk_for_test(findings) == :low
    end

    test "handles single finding" do
      assert QuickInvestigateLive.calculate_worst_risk_for_test([%{risk_level: :medium}]) ==
               :medium
    end
  end

  # -------------------------------------------------------------------
  # format_relative_time/1
  # -------------------------------------------------------------------

  describe "format_relative_time_for_test/1" do
    test "returns empty string for nil" do
      assert QuickInvestigateLive.format_relative_time_for_test(nil) == ""
    end

    test "returns 'just now' for recent DateTime" do
      dt = DateTime.utc_now()
      assert QuickInvestigateLive.format_relative_time_for_test(dt) == "just now"
    end

    test "returns minutes ago for DateTime within the hour" do
      dt = DateTime.add(DateTime.utc_now(), -300, :second)
      result = QuickInvestigateLive.format_relative_time_for_test(dt)
      assert result =~ ~r/^\d+m ago$/
    end

    test "returns hours ago for DateTime within the day" do
      dt = DateTime.add(DateTime.utc_now(), -7200, :second)
      result = QuickInvestigateLive.format_relative_time_for_test(dt)
      assert result =~ ~r/^\d+h ago$/
    end

    test "returns days ago for DateTime older than a day" do
      dt = DateTime.add(DateTime.utc_now(), -172_800, :second)
      result = QuickInvestigateLive.format_relative_time_for_test(dt)
      assert result =~ ~r/^\d+d ago$/
    end

    test "handles NaiveDateTime by converting to UTC" do
      ndt = NaiveDateTime.utc_now()
      assert QuickInvestigateLive.format_relative_time_for_test(ndt) == "just now"
    end

    test "returns empty string for unrecognized input" do
      assert QuickInvestigateLive.format_relative_time_for_test("not a datetime") == ""
      assert QuickInvestigateLive.format_relative_time_for_test(42) == ""
    end
  end
end
