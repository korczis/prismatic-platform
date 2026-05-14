defmodule PrismaticWeb.DashboardThemeTest do
  @moduledoc """
  Unit coverage for `PrismaticWeb.DashboardTheme`.

  Every public getter must return a non-empty string that mirrors the
  matching CSS variable in `assets/css/dashboard-theme.css`. If a new
  token is added in one place, the matching entry must be added here —
  this test acts as the contract guard.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.DashboardTheme

  describe "color/1 — neon palette" do
    for key <- [:neon_cyan, :neon_purple, :neon_green, :neon_orange, :neon_red, :neon_yellow] do
      @key key

      test "returns hex string for #{@key}" do
        result = DashboardTheme.color(@key)
        assert is_binary(result)
        assert String.match?(result, ~r/^#[0-9A-Fa-f]{6}$/), "expected 6-char hex, got: #{result}"
      end
    end
  end

  describe "bg/1 — background spectrum" do
    test "returns three distinct dark backgrounds" do
      deep = DashboardTheme.bg(:deep)
      panel = DashboardTheme.bg(:panel)
      elevated = DashboardTheme.bg(:elevated)

      assert deep != panel
      assert panel != elevated
      assert deep != elevated

      for bg <- [deep, panel, elevated] do
        assert String.match?(bg, ~r/^#[0-9A-Fa-f]{6}$/)
      end
    end
  end

  describe "status_color/1 — semantic mapping" do
    test "healthy → neon_green" do
      assert DashboardTheme.status_color(:healthy) == DashboardTheme.color(:neon_green)
    end

    test "warning → neon_yellow" do
      assert DashboardTheme.status_color(:warning) == DashboardTheme.color(:neon_yellow)
    end

    test "critical → neon_red" do
      assert DashboardTheme.status_color(:critical) == DashboardTheme.color(:neon_red)
    end

    test "info → neon_cyan" do
      assert DashboardTheme.status_color(:info) == DashboardTheme.color(:neon_cyan)
    end

    test "neutral returns gray hex" do
      result = DashboardTheme.status_color(:neutral)
      assert String.match?(result, ~r/^#[0-9A-Fa-f]{6}$/)

      refute result in [
               DashboardTheme.color(:neon_cyan),
               DashboardTheme.color(:neon_green),
               DashboardTheme.color(:neon_red),
               DashboardTheme.color(:neon_yellow)
             ]
    end
  end

  describe "chart_palette/0" do
    test "returns 4 distinct hexes for base palette" do
      palette = DashboardTheme.chart_palette()
      assert length(palette) == 4
      assert Enum.uniq(palette) == palette

      for hex <- palette do
        assert String.match?(hex, ~r/^#[0-9A-Fa-f]{6}$/)
      end
    end

    test "extended palette adds 2 more distinct hues" do
      base = DashboardTheme.chart_palette()
      extended = DashboardTheme.chart_palette_extended()

      assert length(extended) == 6
      assert Enum.take(extended, 4) == base
      assert Enum.uniq(extended) == extended
    end
  end

  describe "chart_series_colors/1" do
    test "returns map with border/background/point keys" do
      colors = DashboardTheme.chart_series_colors(0)
      assert is_map(colors)
      assert Map.has_key?(colors, :border)
      assert Map.has_key?(colors, :background)
      assert Map.has_key?(colors, :point)
    end

    test "background uses rgba with 0.15 alpha" do
      %{background: bg} = DashboardTheme.chart_series_colors(0)
      assert String.starts_with?(bg, "rgba(")
      assert String.contains?(bg, "0.15")
    end

    test "wraps around past palette length" do
      first = DashboardTheme.chart_series_colors(0)
      wrapped = DashboardTheme.chart_series_colors(6)
      assert first == wrapped
    end
  end

  describe "spacing/1 and radius/1" do
    test "spacing tokens are rem values" do
      for key <- [:card_padding, :section_gap, :inline_gap, :grid_gap] do
        value = DashboardTheme.spacing(key)

        assert String.ends_with?(value, "rem"),
               "spacing(#{inspect(key)}) should be rem-based, got #{value}"
      end
    end

    test "radius tokens are rem or pill value" do
      for key <- [:card, :input, :modal] do
        value = DashboardTheme.radius(key)
        assert String.ends_with?(value, "rem")
      end

      assert DashboardTheme.radius(:pill) == "9999px"
    end
  end

  describe "to_map/0 — JSON serializer" do
    test "returns map suitable for JS hook payload" do
      map = DashboardTheme.to_map()

      for top_key <- [:colors, :bg, :status, :chart, :spacing, :radius] do
        assert Map.has_key?(map, top_key)
      end

      assert is_list(map.chart.palette)
      assert length(map.chart.palette) == 4
    end

    test "is JSON-encodable" do
      json = Jason.encode!(DashboardTheme.to_map())
      decoded = Jason.decode!(json)
      assert is_map(decoded)
      assert Map.has_key?(decoded, "chart")
    end
  end
end
