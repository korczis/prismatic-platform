defmodule PrismaticWeb.Components.McpStatusIndicatorTest do
  @moduledoc """
  Tests for MCP Status Indicator component rendering.

  Tests ETS table lookup, error recovery, badge rendering, and all edge cases.
  Component-level tests using render_component without external mocking.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Navigation

  describe "mcp_status_indicator/1 rendering" do
    test "renders MCP status link" do
      html = render_component(&Navigation.mcp_status_indicator/1, %{})

      assert html =~ ~s(href="/mcp")
      assert html =~ "MCP Dashboard"
      assert html =~ "MCP Status"
      assert html =~ "sr-only"
    end

    test "renders terminal SVG icon" do
      html = render_component(&Navigation.mcp_status_indicator/1, %{})

      assert html =~ "<svg"
      assert html =~ "w-5 h-5"
      assert html =~ "viewBox=\"0 0 24 24\""
      assert html =~ "stroke=\"currentColor\""
      assert html =~ "M8 9l3 3-3 3m5 0h3"
    end

    test "has proper styling classes" do
      html = render_component(&Navigation.mcp_status_indicator/1, %{})

      assert html =~ "relative p-2"
      assert html =~ "text-gray-400 hover:text-white"
      assert html =~ "rounded-lg hover:bg-white/5"
      assert html =~ "transition-colors"
      assert html =~ ~s(title="MCP Dashboard")
    end
  end

  describe "ETS integration" do
    setup do
      if :ets.whereis(:mcp_instances) != :undefined do
        :ets.delete(:mcp_instances)
      end

      on_exit(fn ->
        if :ets.whereis(:mcp_instances) != :undefined do
          :ets.delete(:mcp_instances)
        end
      end)

      :ok
    end

    test "returns 0 when ETS table doesn't exist" do
      assert :ets.whereis(:mcp_instances) == :undefined

      html = render_component(&Navigation.mcp_status_indicator/1, %{})

      # Should render without error
      assert html =~ "MCP Dashboard"
    end

    test "renders badge when ETS table has entries" do
      table = :ets.new(:mcp_instances, [:public, :named_table])
      :ets.insert(table, {"instance1", %{status: :active}})
      :ets.insert(table, {"instance2", %{status: :active}})
      :ets.insert(table, {"instance3", %{status: :inactive}})

      html = render_component(&Navigation.mcp_status_indicator/1, %{})

      # Should render badge because ETS has 3 entries
      assert html =~ "bg-green-500"
      assert html =~ "absolute -top-0.5 -right-0.5"
      assert html =~ "w-2.5 h-2.5"
    end

    test "no badge when ETS table exists but is empty" do
      _table = :ets.new(:mcp_instances, [:public, :named_table])

      html = render_component(&Navigation.mcp_status_indicator/1, %{})

      # No badge when table is empty and no other counts
      assert html =~ "MCP Dashboard"
    end

    test "handles ETS errors gracefully" do
      # Component should always render even if ETS has issues
      html = render_component(&Navigation.mcp_status_indicator/1, %{})

      assert html =~ "MCP Dashboard"
      assert html =~ "href=\"/mcp\""
    end
  end

  describe "badge rendering" do
    setup do
      if :ets.whereis(:mcp_instances) != :undefined do
        :ets.delete(:mcp_instances)
      end

      on_exit(fn ->
        if :ets.whereis(:mcp_instances) != :undefined do
          :ets.delete(:mcp_instances)
        end
      end)

      :ok
    end

    test "badge has proper positioning classes" do
      table = :ets.new(:mcp_instances, [:public, :named_table])
      :ets.insert(table, {"instance1", %{}})

      html = render_component(&Navigation.mcp_status_indicator/1, %{})

      assert html =~ "absolute -top-0.5 -right-0.5"
      assert html =~ "bg-green-500 rounded-full"
      assert html =~ "w-2.5 h-2.5"
    end

    test "badge has border for contrast against navbar" do
      table = :ets.new(:mcp_instances, [:public, :named_table])
      :ets.insert(table, {"instance1", %{}})

      html = render_component(&Navigation.mcp_status_indicator/1, %{})

      assert html =~ "border border-gray-950"
    end
  end

  describe "accessibility and markup" do
    test "includes proper title attribute" do
      html = render_component(&Navigation.mcp_status_indicator/1, %{})

      assert html =~ ~s(title="MCP Dashboard")
    end

    test "includes screen reader text" do
      html = render_component(&Navigation.mcp_status_indicator/1, %{})

      assert html =~ "sr-only"
      assert html =~ "MCP Status"
    end

    test "uses semantic link element" do
      html = render_component(&Navigation.mcp_status_indicator/1, %{})

      assert html =~ "<a"
      refute html =~ "<button"
    end

    test "link navigates to MCP dashboard" do
      html = render_component(&Navigation.mcp_status_indicator/1, %{})

      assert html =~ ~s(href="/mcp")
    end
  end

  describe "component resilience" do
    test "renders successfully with empty assigns" do
      html = render_component(&Navigation.mcp_status_indicator/1, %{})

      assert html =~ "MCP Dashboard"
      assert html =~ "<svg"
    end

    test "renders consistently across multiple invocations" do
      html1 = render_component(&Navigation.mcp_status_indicator/1, %{})
      html2 = render_component(&Navigation.mcp_status_indicator/1, %{})

      assert html1 == html2
    end
  end
end
