defmodule PrismaticWeb.Components.Flowbite.LoadingSkeletonRenderTest do
  @moduledoc """
  Comprehensive rendering tests for LoadingSkeleton components.

  Tests cover:
  - table_skeleton/1 rendering with row/column variants
  - card_skeleton/1 rendering with count variants
  - chart_skeleton/1 rendering with type variants
  - list_skeleton/1 rendering with avatar support
  - connection_status/1 rendering with all status types
  - spinner/1 rendering with size and color variants
  - shimmer/1 rendering with inner block content
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.Component, only: [sigil_H: 2]
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Flowbite.LoadingSkeleton

  # ── table_skeleton/1 ───────────────────────────────────────────────────

  describe "table_skeleton/1" do
    test "renders with default rows and columns" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.table_skeleton />
        """)

      assert html =~ "animate-pulse"
      # Default 4 columns in header
      assert html =~ "bg-white/5"
      assert html =~ "rounded-t-lg"
    end

    test "renders custom number of rows" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.table_skeleton rows={3} columns={2} />
        """)

      assert html =~ "animate-pulse"
      assert html =~ "bg-white/10"
    end

    test "accepts custom CSS classes" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.table_skeleton class="my-custom-table" />
        """)

      assert html =~ "my-custom-table"
      assert html =~ "animate-pulse"
    end

    test "renders header row with column placeholders" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.table_skeleton columns={3} />
        """)

      assert html =~ "flex space-x-4 mb-4 p-4"
      assert html =~ "flex-1 h-4 bg-white/10 rounded"
    end

    test "renders data rows with border separators" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.table_skeleton rows={2} columns={2} />
        """)

      assert html =~ "border-b border-white/5"
    end
  end

  # ── card_skeleton/1 ────────────────────────────────────────────────────

  describe "card_skeleton/1" do
    test "renders with default count of 1" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.card_skeleton />
        """)

      assert html =~ "animate-pulse"
      assert html =~ "rounded-lg shadow-lg"
    end

    test "renders multiple cards" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.card_skeleton count={3} />
        """)

      assert html =~ "grid"
      assert html =~ "lg:grid-cols-3"
    end

    test "renders card header with icon placeholder" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.card_skeleton />
        """)

      assert html =~ "rounded-full"
      assert html =~ "h-8 w-8"
    end

    test "renders card content placeholders" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.card_skeleton />
        """)

      assert html =~ "space-y-3"
      assert html =~ "bg-white/10"
    end

    test "renders card footer" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.card_skeleton />
        """)

      assert html =~ "mt-6"
    end

    test "accepts custom CSS classes" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.card_skeleton class="custom-cards" />
        """)

      assert html =~ "custom-cards"
    end
  end

  # ── chart_skeleton/1 ───────────────────────────────────────────────────

  describe "chart_skeleton/1" do
    test "renders with default line type" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.chart_skeleton />
        """)

      assert html =~ "animate-pulse"
      assert html =~ "<svg"
      assert html =~ "<polyline"
    end

    test "renders bar chart skeleton" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.chart_skeleton type="bar" />
        """)

      assert html =~ "flex items-end justify-around"
      assert html =~ "rounded-t"
    end

    test "renders pie chart skeleton" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.chart_skeleton type="pie" />
        """)

      assert html =~ "rounded-full"
      assert html =~ "border-8"
    end

    test "renders default skeleton for unknown type" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.chart_skeleton type="unknown" />
        """)

      assert html =~ "animate-pulse"
      assert html =~ "<svg"
    end

    test "renders chart title placeholder" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.chart_skeleton />
        """)

      assert html =~ "h-6 bg-white/10 rounded w-1/3"
    end

    test "renders chart legend placeholders" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.chart_skeleton />
        """)

      assert html =~ "flex items-center justify-center space-x-6"
      assert html =~ "w-4 h-4 bg-white/10 rounded"
    end

    test "accepts custom height" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.chart_skeleton height="h-96" />
        """)

      assert html =~ "h-96"
    end

    test "accepts custom CSS classes" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.chart_skeleton class="custom-chart" />
        """)

      assert html =~ "custom-chart"
    end
  end

  # ── list_skeleton/1 ────────────────────────────────────────────────────

  describe "list_skeleton/1" do
    test "renders with default 5 items" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.list_skeleton />
        """)

      assert html =~ "animate-pulse"
      assert html =~ "space-y-3"
    end

    test "renders custom number of items" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.list_skeleton items={3} />
        """)

      assert html =~ "animate-pulse"
    end

    test "renders without avatar by default" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.list_skeleton />
        """)

      refute html =~ "rounded-full bg-white/10 h-12 w-12"
    end

    test "renders with avatar when enabled" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.list_skeleton avatar={true} />
        """)

      assert html =~ "rounded-full bg-white/10 h-12 w-12"
    end

    test "renders content placeholders per item" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.list_skeleton />
        """)

      assert html =~ "h-4 bg-white/10 rounded w-3/4"
      assert html =~ "h-3 bg-white/10 rounded w-1/2"
    end

    test "renders action placeholder per item" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.list_skeleton />
        """)

      assert html =~ "h-8 w-20 bg-white/10 rounded"
    end

    test "accepts custom CSS classes" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.list_skeleton class="custom-list" />
        """)

      assert html =~ "custom-list"
    end
  end

  # ── connection_status/1 ────────────────────────────────────────────────

  describe "connection_status/1" do
    test "renders connected status with green indicator" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.connection_status status={:connected} />
        """)

      assert html =~ "bg-emerald-500"
      assert html =~ "Connected"
    end

    test "renders connecting status with amber indicator and ping" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.connection_status status={:connecting} />
        """)

      assert html =~ "bg-amber-500"
      assert html =~ "animate-ping"
      assert html =~ "Connecting..."
    end

    test "renders disconnected status with gray indicator" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.connection_status status={:disconnected} />
        """)

      assert html =~ "bg-gray-400"
      assert html =~ "Disconnected"
    end

    test "renders error status with red indicator" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.connection_status status={:error} />
        """)

      assert html =~ "bg-red-500"
      assert html =~ "Error"
    end

    test "renders unknown status with gray fallback" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.connection_status status={:unknown_state} />
        """)

      assert html =~ "bg-gray-400"
      assert html =~ "Unknown"
    end

    test "accepts custom label override" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.connection_status status={:connected} label="Online" />
        """)

      assert html =~ "Online"
    end

    test "hides label when show_label is false" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.connection_status status={:connected} show_label={false} />
        """)

      refute html =~ "Connected"
    end

    test "accepts custom CSS classes" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.connection_status status={:connected} class="custom-status" />
        """)

      assert html =~ "custom-status"
    end

    test "no ping animation for non-connecting states" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.connection_status status={:connected} />
        """)

      refute html =~ "animate-ping"
    end
  end

  # ── spinner/1 ──────────────────────────────────────────────────────────

  describe "spinner/1" do
    test "renders with default medium size" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.spinner />
        """)

      assert html =~ "animate-spin"
      assert html =~ "h-8 w-8"
    end

    test "renders small size" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.spinner size="small" />
        """)

      assert html =~ "h-4 w-4"
    end

    test "renders large size" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.spinner size="large" />
        """)

      assert html =~ "h-12 w-12"
    end

    test "renders SVG with proper structure" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.spinner />
        """)

      assert html =~ "<svg"
      assert html =~ "<circle"
      assert html =~ "opacity-25"
      assert html =~ "opacity-75"
    end

    test "accepts custom CSS classes" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.spinner class="custom-spinner" />
        """)

      assert html =~ "custom-spinner"
    end

    test "falls back to medium for unknown size" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.spinner size="invalid" />
        """)

      assert html =~ "h-8 w-8"
    end
  end

  # ── shimmer/1 ──────────────────────────────────────────────────────────

  describe "shimmer/1" do
    test "renders with inner block content" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.shimmer>
          <div class="inner-content">Loading...</div>
        </LoadingSkeleton.shimmer>
        """)

      assert html =~ "inner-content"
      assert html =~ "Loading..."
    end

    test "renders shimmer gradient overlay" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.shimmer>
          <span>Content</span>
        </LoadingSkeleton.shimmer>
        """)

      assert html =~ "animate-shimmer"
      assert html =~ "bg-gradient-to-r"
    end

    test "wraps content with overflow hidden" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.shimmer>
          <span>Content</span>
        </LoadingSkeleton.shimmer>
        """)

      assert html =~ "relative overflow-hidden"
    end

    test "accepts custom CSS classes" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <LoadingSkeleton.shimmer class="custom-shimmer">
          <span>Content</span>
        </LoadingSkeleton.shimmer>
        """)

      assert html =~ "custom-shimmer"
    end
  end
end
