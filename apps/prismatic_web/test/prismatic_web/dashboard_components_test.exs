defmodule PrismaticWeb.DashboardComponentsTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.DashboardComponents

  describe "sparkline/1 (delegated)" do
    test "renders canvas with id and data attributes" do
      html =
        render_component(&DashboardComponents.sparkline/1,
          id: "test-spark",
          data: [1, 2, 3, 4, 5],
          variant: :info
        )

      assert html =~ ~s|id="test-spark"|
      assert html =~ "phx-hook=\"DashboardSparkline\""
      assert html =~ "data-sparkline="
      assert html =~ "data-color=\"#"
    end
  end

  describe "pipeline_step/1 (delegated)" do
    test "renders step with label and status" do
      html =
        render_component(&DashboardComponents.pipeline_step/1,
          status: :success,
          label: "Deploy",
          metric: "1.2s"
        )

      assert html =~ "Deploy"
      assert html =~ "1.2s"
    end
  end

  describe "pipeline_flow/1 (delegated)" do
    test "renders flow container with id" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <DashboardComponents.pipeline_flow id="test-flow">
          <:step status={:success} label="Step 1" metric="100ms" />
          <:step status={:running} label="Step 2" metric="..." />
        </DashboardComponents.pipeline_flow>
        """)

      assert html =~ ~s|id="test-flow"|
      assert html =~ "Step 1"
      assert html =~ "Step 2"
    end
  end
end
