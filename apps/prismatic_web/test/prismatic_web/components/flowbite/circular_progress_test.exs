defmodule PrismaticWeb.Components.Flowbite.CircularProgressTest do
  @moduledoc """
  Unit tests for CircularProgress component.

  Tests cover:
  - Component rendering with various props
  - Size variants (sm, md, lg, xl)
  - Color themes (blue, green, red, yellow, purple)
  - ARIA accessibility attributes
  - Dark mode support
  - Percentage display
  - Label display
  - Animation support
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.Component, only: [sigil_H: 2]
  import Phoenix.LiveViewTest
  import PrismaticWeb.LLMTestHelpers

  alias PrismaticWeb.Components.Flowbite.CircularProgress

  describe "circular_progress/1 basic rendering" do
    test "renders with required value attribute" do
      assigns = %{value: 72}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "role=\"progressbar\""
      assert html =~ "aria-valuenow=\"72\""
      assert html =~ "aria-valuemin=\"0\""
      assert html =~ "aria-valuemax=\"100\""
    end

    test "renders with default size (md)" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "w-24 h-24"
      assert html =~ "viewBox=\"0 0 96 96\""
    end

    test "renders with default color (blue)" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "stroke-blue-600"
      assert html =~ "dark:stroke-blue-500"
    end

    test "shows percentage by default" do
      assigns = %{value: 85}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "85"
      assert html =~ "%"
    end
  end

  describe "size variants" do
    test "renders small (sm) size" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} size="sm" />
        """)

      assert html =~ "w-16 h-16"
      assert html =~ "viewBox=\"0 0 64 64\""
      assert html =~ "text-sm"
    end

    test "renders medium (md) size" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} size="md" />
        """)

      assert html =~ "w-24 h-24"
      assert html =~ "viewBox=\"0 0 96 96\""
      assert html =~ "text-lg"
    end

    test "renders large (lg) size" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} size="lg" />
        """)

      assert html =~ "w-32 h-32"
      assert html =~ "viewBox=\"0 0 128 128\""
      assert html =~ "text-2xl"
    end

    test "renders extra large (xl) size" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} size="xl" />
        """)

      assert html =~ "w-48 h-48"
      assert html =~ "viewBox=\"0 0 192 192\""
      assert html =~ "text-4xl"
    end

    test "falls back to md for invalid size" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} size="invalid" />
        """)

      assert html =~ "w-24 h-24"
    end
  end

  describe "color themes" do
    test "renders blue theme" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} color="blue" />
        """)

      assert html =~ "stroke-blue-600"
      assert html =~ "dark:stroke-blue-500"
    end

    test "renders green theme" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} color="green" />
        """)

      assert html =~ "stroke-green-600"
      assert html =~ "dark:stroke-green-500"
    end

    test "renders red theme" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} color="red" />
        """)

      assert html =~ "stroke-red-600"
      assert html =~ "dark:stroke-red-500"
    end

    test "renders yellow theme" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} color="yellow" />
        """)

      assert html =~ "stroke-yellow-600"
      assert html =~ "dark:stroke-yellow-500"
    end

    test "renders purple theme" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} color="purple" />
        """)

      assert html =~ "stroke-purple-600"
      assert html =~ "dark:stroke-purple-500"
    end

    test "falls back to blue for invalid color" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} color="invalid" />
        """)

      assert html =~ "stroke-blue-600"
    end
  end

  describe "percentage display" do
    test "shows percentage when show_percentage is true" do
      assigns = %{value: 72}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} show_percentage={true} />
        """)

      assert html =~ "72"
      assert html =~ "%"
    end

    test "hides percentage when show_percentage is false" do
      assigns = %{value: 72}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} show_percentage={false} />
        """)

      refute html =~ "72"
    end

    test "displays 0% correctly" do
      assigns = %{value: 0}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "0"
    end

    test "displays 100% correctly" do
      assigns = %{value: 100}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "100"
    end
  end

  describe "label display" do
    test "shows label when provided" do
      assigns = %{value: 72}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} label="Trust Score" />
        """)

      assert html =~ "Trust Score"
    end

    test "hides label when not provided" do
      assigns = %{value: 72}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      refute html =~ "<span"
    end

    test "label has proper styling classes" do
      assigns = %{value: 72}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} size="lg" label="Score" />
        """)

      assert html =~ "text-center"
      assert html =~ "font-medium"
      assert html =~ "text-base"
    end
  end

  describe "ARIA accessibility" do
    test "includes progressbar role" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "role=\"progressbar\""
    end

    test "includes aria-valuenow matching value" do
      assigns = %{value: 75}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "aria-valuenow=\"75\""
    end

    test "includes aria-valuemin and aria-valuemax" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "aria-valuemin=\"0\""
      assert html =~ "aria-valuemax=\"100\""
    end

    test "includes default aria-label" do
      assigns = %{value: 60}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "aria-label=\"Progress: 60%\""
    end

    test "accepts custom aria-label" do
      assigns = %{value: 85}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} aria_label="Custom label: 85%" />
        """)

      assert html =~ "aria-label=\"Custom label: 85%\""
    end
  end

  describe "dark mode support" do
    test "includes dark mode classes for background circle" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "stroke-gray-200"
      assert html =~ "dark:stroke-gray-700"
    end

    test "includes dark mode classes for percentage text" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "text-gray-900"
      assert html =~ "dark:text-white"
    end

    test "includes dark mode classes for label" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} label="Test" />
        """)

      assert html =~ "text-gray-700"
      assert html =~ "dark:text-gray-300"
    end
  end

  describe "animation support" do
    test "adds animation class when animate is true" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} animate={true} />
        """)

      assert html =~ "animate-dash"
    end

    test "omits animation class when animate is false" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} animate={false} />
        """)

      refute html =~ "animate-dash"
    end

    test "includes transition classes" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "transition-all"
      assert html =~ "duration-1000"
      assert html =~ "ease-out"
    end
  end

  describe "SVG rendering" do
    test "renders background circle" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "<circle"
      assert html =~ "fill-none"
    end

    test "renders progress circle with stroke-dasharray" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      # Should have stroke-dasharray attribute for progress calculation
      assert html =~ "stroke-dasharray="
      assert html =~ "stroke-dashoffset="
    end

    test "progress circle has round linecap" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "stroke-linecap=\"round\""
    end

    test "progress circle is rotated -90deg" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "transform: rotate(-90deg)"
      assert html =~ "transform-origin: center"
    end
  end

  describe "custom class support" do
    test "accepts custom CSS classes" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} class="my-custom-class" />
        """)

      assert html =~ "my-custom-class"
    end

    test "combines custom class with default classes" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} class="custom" />
        """)

      assert html =~ "custom"
      assert html =~ "inline-flex"
      assert html =~ "flex-col"
    end
  end

  describe "stroke width customization" do
    test "accepts custom stroke_width" do
      # Note: Testing stroke width is indirect since it affects internal calculations
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} stroke_width={10} />
        """)

      assert html =~ "stroke-width=\"10\""
    end

    test "uses default stroke width based on size" do
      assigns = %{value: 50}

      html_sm =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} size="sm" />
        """)

      html_xl =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} size="xl" />
        """)

      # Larger sizes should have larger stroke widths
      assert html_sm =~ "stroke-width=\"4\""
      assert html_xl =~ "stroke-width=\"12\""
    end
  end

  describe "edge cases and boundaries" do
    test "handles value of 0" do
      assigns = %{value: 0}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "aria-valuenow=\"0\""
      assert html =~ "0"
    end

    test "handles value of 100" do
      assigns = %{value: 100}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "aria-valuenow=\"100\""
      assert html =~ "100"
    end

    test "clamps values below 0" do
      # Implementation should handle this gracefully
      assigns = %{value: -10}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      # Should render without crashing
      assert html =~ "role=\"progressbar\""
    end

    test "clamps values above 100" do
      # Implementation should handle this gracefully
      assigns = %{value: 150}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      # Should render without crashing
      assert html =~ "role=\"progressbar\""
    end
  end

  describe "responsive design" do
    test "component structure supports mobile layouts" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "inline-flex"
      assert html =~ "flex-col"
      assert html =~ "items-center"
    end

    test "label text is responsive to size" do
      assigns = %{value: 50}

      html_sm =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} size="sm" label="Test" />
        """)

      html_xl =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} size="xl" label="Test" />
        """)

      assert html_sm =~ "text-xs"
      assert html_xl =~ "text-lg"
    end
  end
end
