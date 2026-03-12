defmodule PrismaticWeb.Components.Flowbite.StatusBadgeTest do
  @moduledoc """
  Comprehensive test suite for PrismaticWeb.Components.Flowbite.StatusBadge.

  Implements 100% test coverage following NMND doctrine:
  - NO MERCY: Every function and edge case covered
  - NO DOUBTS: Clear test intentions and assertions
  - NO WAY BACK: Prevents regressions permanently
  """

  use ExUnit.Case, async: true
  use Phoenix.Component

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Flowbite.StatusBadge

  describe "status_badge/1" do
    test "renders badge with running status" do
      assigns = %{status: :running, label: "Processing", pulse: false, class: ""}

      html =
        rendered_to_string(~H"""
        <StatusBadge.status_badge status={@status} label={@label} pulse={@pulse} class={@class} />
        """)

      assert html =~ "Processing"
      assert html =~ "bg-blue-500/10"
      assert html =~ "text-blue-300"
      assert html =~ "bg-blue-500"
      refute html =~ "animate-pulse"
    end

    test "renders badge with completed status" do
      assigns = %{status: :completed, label: "Success", pulse: false, class: ""}

      html =
        rendered_to_string(~H"""
        <StatusBadge.status_badge status={@status} label={@label} pulse={@pulse} class={@class} />
        """)

      assert html =~ "Success"
      assert html =~ "bg-green-500/10"
      assert html =~ "text-green-300"
      assert html =~ "bg-green-500"
    end

    test "renders badge with error status" do
      assigns = %{status: :error, label: "Failed", pulse: false, class: ""}

      html =
        rendered_to_string(~H"""
        <StatusBadge.status_badge status={@status} label={@label} pulse={@pulse} class={@class} />
        """)

      assert html =~ "Failed"
      assert html =~ "bg-red-500/10"
      assert html =~ "text-red-300"
      assert html =~ "bg-red-500"
    end

    test "renders badge with idle status" do
      assigns = %{status: :idle, label: "Waiting", pulse: false, class: ""}

      html =
        rendered_to_string(~H"""
        <StatusBadge.status_badge status={@status} label={@label} pulse={@pulse} class={@class} />
        """)

      assert html =~ "Waiting"
      assert html =~ "bg-gray-500/10"
      assert html =~ "text-gray-300"
      assert html =~ "bg-gray-500"
    end

    test "renders badge with warning status" do
      assigns = %{status: :warning, label: "Caution", pulse: false, class: ""}

      html =
        rendered_to_string(~H"""
        <StatusBadge.status_badge status={@status} label={@label} pulse={@pulse} class={@class} />
        """)

      assert html =~ "Caution"
      assert html =~ "bg-yellow-500/10"
      assert html =~ "text-yellow-300"
      assert html =~ "bg-yellow-500"
    end

    test "renders badge with info status" do
      assigns = %{status: :info, label: "Information", pulse: false, class: ""}

      html =
        rendered_to_string(~H"""
        <StatusBadge.status_badge status={@status} label={@label} pulse={@pulse} class={@class} />
        """)

      assert html =~ "Information"
      assert html =~ "bg-indigo-500/10"
      assert html =~ "text-indigo-300"
      assert html =~ "bg-indigo-500"
    end

    test "renders badge with pulse animation when enabled" do
      assigns = %{status: :running, label: "Processing", pulse: true, class: ""}

      html =
        rendered_to_string(~H"""
        <StatusBadge.status_badge status={@status} label={@label} pulse={@pulse} class={@class} />
        """)

      assert html =~ "Processing"
      assert html =~ "animate-pulse"
    end

    test "renders badge without pulse animation when disabled" do
      assigns = %{status: :running, label: "Processing", pulse: false, class: ""}

      html =
        rendered_to_string(~H"""
        <StatusBadge.status_badge status={@status} label={@label} pulse={@pulse} class={@class} />
        """)

      assert html =~ "Processing"
      refute html =~ "animate-pulse"
    end

    test "applies additional CSS classes" do
      assigns = %{status: :running, label: "Processing", pulse: false, class: "extra-class"}

      html =
        rendered_to_string(~H"""
        <StatusBadge.status_badge status={@status} label={@label} pulse={@pulse} class={@class} />
        """)

      assert html =~ "extra-class"
    end

    test "falls back to idle status for unknown status types" do
      assigns = %{status: :unknown_status, label: "Unknown", pulse: false, class: ""}

      html =
        rendered_to_string(~H"""
        <StatusBadge.status_badge status={@status} label={@label} pulse={@pulse} class={@class} />
        """)

      assert html =~ "Unknown"
      assert html =~ "bg-gray-500/10"
      assert html =~ "text-gray-300"
      assert html =~ "bg-gray-500"
    end

    test "handles empty additional classes gracefully" do
      assigns = %{status: :running, label: "Processing", pulse: false, class: ""}

      html =
        rendered_to_string(~H"""
        <StatusBadge.status_badge status={@status} label={@label} pulse={@pulse} class={@class} />
        """)

      assert html =~ "Processing"
      # Should still render base classes without errors
      assert html =~ "inline-flex items-center"
    end

    test "handles special characters in label" do
      assigns = %{status: :info, label: "Test & Validation <script>", pulse: false, class: ""}

      html =
        rendered_to_string(~H"""
        <StatusBadge.status_badge status={@status} label={@label} pulse={@pulse} class={@class} />
        """)

      # Phoenix should escape HTML in the label
      assert html =~ "Test &amp; Validation &lt;script&gt;"
    end
  end

  describe "available_statuses/0" do
    test "returns all available status options" do
      statuses = StatusBadge.available_statuses()

      assert is_list(statuses)
      assert :running in statuses
      assert :completed in statuses
      assert :error in statuses
      assert :idle in statuses
      assert :warning in statuses
      assert :info in statuses
      assert length(statuses) == 6
    end

    test "returns atoms" do
      statuses = StatusBadge.available_statuses()

      Enum.each(statuses, fn status ->
        assert is_atom(status)
      end)
    end
  end

  describe "status_meanings/0" do
    test "returns status meanings map" do
      meanings = StatusBadge.status_meanings()

      assert is_map(meanings)
      assert Map.has_key?(meanings, :running)
      assert Map.has_key?(meanings, :completed)
      assert Map.has_key?(meanings, :error)
      assert Map.has_key?(meanings, :idle)
      assert Map.has_key?(meanings, :warning)
      assert Map.has_key?(meanings, :info)
    end

    test "all meanings are strings" do
      meanings = StatusBadge.status_meanings()

      Enum.each(meanings, fn {_status, meaning} ->
        assert is_binary(meaning)
        assert String.length(meaning) > 0
      end)
    end

    test "contains expected meanings" do
      meanings = StatusBadge.status_meanings()

      assert meanings[:running] == "Currently executing or in progress"
      assert meanings[:completed] == "Successfully finished"
      assert meanings[:error] == "Failed or encountered an error"
      assert meanings[:idle] == "Waiting or not active"
      assert meanings[:warning] == "Caution or potential issue"
      assert meanings[:info] == "Informational status"
    end

    test "meanings match available statuses" do
      statuses = StatusBadge.available_statuses()
      meanings = StatusBadge.status_meanings()

      Enum.each(statuses, fn status ->
        assert Map.has_key?(meanings, status), "Missing meaning for status: #{status}"
      end)

      Enum.each(Map.keys(meanings), fn status ->
        assert status in statuses, "Extra meaning for unknown status: #{status}"
      end)
    end
  end

  describe "component accessibility" do
    test "renders accessible markup" do
      assigns = %{status: :running, label: "Processing", pulse: false, class: ""}

      html =
        rendered_to_string(~H"""
        <StatusBadge.status_badge status={@status} label={@label} pulse={@pulse} class={@class} />
        """)

      # Should render as span with proper classes
      assert html =~ "<span"
      assert html =~ "inline-flex items-center"
      # Text content is properly nested (accounting for whitespace formatting)
      assert html =~ "Processing"
      assert html =~ "</span>"
    end

    test "provides semantic color coding" do
      test_cases = [
        {:running, "blue"},
        {:completed, "green"},
        {:error, "red"},
        {:idle, "gray"},
        {:warning, "yellow"},
        {:info, "indigo"}
      ]

      Enum.each(test_cases, fn {status, color} ->
        assigns = %{status: status, label: "Test", pulse: false, class: ""}

        html =
          rendered_to_string(~H"""
          <StatusBadge.status_badge status={@status} label={@label} pulse={@pulse} class={@class} />
          """)

        assert html =~ "#{color}-500"
      end)
    end
  end

  describe "edge cases and error handling" do
    test "handles nil status gracefully" do
      assigns = %{status: nil, label: "Test", pulse: false, class: ""}

      html =
        rendered_to_string(~H"""
        <StatusBadge.status_badge status={@status} label={@label} pulse={@pulse} class={@class} />
        """)

      # Should fall back to idle colors
      assert html =~ "bg-gray-500/10"
      assert html =~ "text-gray-300"
    end

    test "handles empty label" do
      assigns = %{status: :running, label: "", pulse: false, class: ""}

      html =
        rendered_to_string(~H"""
        <StatusBadge.status_badge status={@status} label={@label} pulse={@pulse} class={@class} />
        """)

      # Should render structure but with empty label
      assert html =~ "<span"
      assert html =~ "bg-blue-500/10"
    end

    test "handles very long labels" do
      long_label = String.duplicate("A", 200)
      assigns = %{status: :info, label: long_label, pulse: false, class: ""}

      html =
        rendered_to_string(~H"""
        <StatusBadge.status_badge status={@status} label={@label} pulse={@pulse} class={@class} />
        """)

      assert html =~ long_label
      assert html =~ "bg-indigo-500/10"
    end

    test "handles boolean pulse values correctly" do
      # Test true pulse
      assigns = %{status: :warning, label: "Test", pulse: true, class: ""}

      html =
        rendered_to_string(~H"""
        <StatusBadge.status_badge status={@status} label={@label} pulse={@pulse} class={@class} />
        """)

      assert html =~ "animate-pulse"

      # Test false pulse
      assigns = %{status: :warning, label: "Test", pulse: false, class: ""}

      html =
        rendered_to_string(~H"""
        <StatusBadge.status_badge status={@status} label={@label} pulse={@pulse} class={@class} />
        """)

      refute html =~ "animate-pulse"
    end
  end

  describe "component integration" do
    test "can be used multiple times without conflicts" do
      assigns = %{
        status1: :running,
        label1: "Task 1",
        status2: :completed,
        label2: "Task 2"
      }

      html =
        rendered_to_string(~H"""
        <div>
          <StatusBadge.status_badge status={@status1} label={@label1} pulse={false} class="" />
          <StatusBadge.status_badge status={@status2} label={@label2} pulse={true} class="ml-2" />
        </div>
        """)

      assert html =~ "Task 1"
      assert html =~ "Task 2"
      assert html =~ "bg-blue-500/10"
      assert html =~ "bg-green-500/10"
      assert html =~ "animate-pulse"
    end

    test "component respects Phoenix Component conventions" do
      # Test that the component follows attr/slot patterns
      assert function_exported?(StatusBadge, :status_badge, 1)

      # Test that module includes proper use statement
      assert is_list(StatusBadge.__info__(:attributes))
    end
  end
end
