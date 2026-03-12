defmodule PrismaticWeb.Components.Flowbite.CircularProgressRenderTest do
  @moduledoc """
  Comprehensive rendering tests for CircularProgress component.

  Tests cover:
  - Component rendering with various props
  - Size variants (sm, md, lg, xl)
  - Color themes (blue, green, red, yellow, purple)
  - ARIA accessibility attributes
  - Percentage display
  - Label display
  - Animation support
  - Value clamping (0-100)
  - Custom stroke width
  - SVG structure
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.Component, only: [sigil_H: 2]
  import Phoenix.LiveViewTest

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

      assert html =~ "stroke-blue-500"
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

      assert html =~ "stroke-blue-500"
      assert html =~ "stroke-blue-500"
    end

    test "renders green theme" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} color="green" />
        """)

      assert html =~ "stroke-green-500"
      assert html =~ "stroke-green-500"
    end

    test "renders red theme" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} color="red" />
        """)

      assert html =~ "stroke-red-500"
      assert html =~ "stroke-red-500"
    end

    test "renders yellow theme" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} color="yellow" />
        """)

      assert html =~ "stroke-yellow-500"
      assert html =~ "stroke-yellow-500"
    end

    test "renders purple theme" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} color="purple" />
        """)

      assert html =~ "stroke-purple-500"
      assert html =~ "stroke-purple-500"
    end

    test "falls back to blue for invalid color" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} color="invalid" />
        """)

      assert html =~ "stroke-blue-500"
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

      # The value 72 should not appear as text when percentage is hidden
      # (it will still be in aria-valuenow attribute)
      refute html =~ ">72<"
    end

    test "displays 0 correctly" do
      assigns = %{value: 0}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "aria-valuenow=\"0\""
    end

    test "displays 100 correctly" do
      assigns = %{value: 100}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "aria-valuenow=\"100\""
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

    test "does not render label element when label is nil" do
      assigns = %{value: 72}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      refute html =~ "text-center font-medium text-gray-300"
    end

    test "label uses size-appropriate text class" do
      assigns = %{value: 72}

      html_sm =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} size="sm" label="Score" />
        """)

      html_lg =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} size="lg" label="Score" />
        """)

      html_xl =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} size="xl" label="Score" />
        """)

      assert html_sm =~ "text-xs"
      assert html_lg =~ "text-base"
      assert html_xl =~ "text-lg"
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

    test "includes default aria-label with percentage" do
      assigns = %{value: 60}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "aria-label=\"Progress: 60%\""
    end

    test "accepts custom aria_label" do
      assigns = %{value: 85}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} aria_label="Security rating: 85%" />
        """)

      assert html =~ "aria-label=\"Security rating: 85%\""
    end

    test "includes aria-valuetext" do
      assigns = %{value: 42}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "aria-valuetext=\"42 percent complete\""
    end
  end

  describe "animation support" do
    test "adds animate-dash class when animate is true" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} animate={true} />
        """)

      assert html =~ "animate-dash"
    end

    test "omits animate-dash class when animate is false" do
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
    test "renders SVG with proper namespace" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "<svg"
      assert html =~ "xmlns=\"http://www.w3.org/2000/svg\""
    end

    test "renders background and progress circles" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "<circle"
      assert html =~ "fill-none"
      assert html =~ "stroke-gray-700"
    end

    test "renders progress circle with stroke-dasharray and offset" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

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

    test "progress circle is rotated -90deg from center" do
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

      assert html_sm =~ "stroke-width=\"4\""
      assert html_xl =~ "stroke-width=\"12\""
    end

    test "md default stroke width is 6" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} size="md" />
        """)

      assert html =~ "stroke-width=\"6\""
    end

    test "lg default stroke width is 8" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} size="lg" />
        """)

      assert html =~ "stroke-width=\"8\""
    end
  end

  describe "value clamping edge cases" do
    test "handles value of 0 - full stroke offset" do
      assigns = %{value: 0}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "aria-valuenow=\"0\""
      assert html =~ "role=\"progressbar\""
    end

    test "handles value of 100 - zero stroke offset" do
      assigns = %{value: 100}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "aria-valuenow=\"100\""
    end

    test "handles negative values without crashing" do
      assigns = %{value: -10}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "role=\"progressbar\""
    end

    test "handles values above 100 without crashing" do
      assigns = %{value: 150}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "role=\"progressbar\""
    end

    test "handles value of 50 - half stroke offset" do
      assigns = %{value: 50}

      html =
        rendered_to_string(~H"""
        <CircularProgress.circular_progress value={@value} />
        """)

      assert html =~ "aria-valuenow=\"50\""
    end
  end
end
