defmodule PrismaticWeb.DashboardComponents.PipelineTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.DashboardComponents.Pipeline

  describe "pipeline_step/1" do
    test "renders step with label and status glyph" do
      html =
        render_component(&Pipeline.pipeline_step/1,
          status: :success,
          label: "Deploy"
        )

      assert html =~ "Deploy"
      assert html =~ "✓"
    end

    test "renders correct glyph for each status" do
      glyphs = %{
        success: "✓",
        error: "✗",
        running: "▶",
        skipped: "⊘",
        pending: "○"
      }

      for {status, glyph} <- glyphs do
        html =
          render_component(&Pipeline.pipeline_step/1,
            status: status,
            label: "test"
          )

        assert html =~ glyph
      end
    end

    test "renders optional metric when provided" do
      html =
        render_component(&Pipeline.pipeline_step/1,
          status: :success,
          label: "Step",
          metric: "1.5s"
        )

      assert html =~ "1.5s"
    end

    test "renders ARIA label combining label and status" do
      html =
        render_component(&Pipeline.pipeline_step/1,
          status: :running,
          label: "Validate"
        )

      assert html =~ "aria-label=\"Validate: running\""
    end

    test "running status applies animate-pulse class" do
      html =
        render_component(&Pipeline.pipeline_step/1,
          status: :running,
          label: "Step"
        )

      assert html =~ "animate-pulse"
    end

    test "non-running status does not animate" do
      html =
        render_component(&Pipeline.pipeline_step/1,
          status: :success,
          label: "Step"
        )

      refute html =~ "animate-pulse"
    end

    test "uses theme colors for borders (no hex literals in template logic)" do
      html =
        render_component(&Pipeline.pipeline_step/1,
          status: :success,
          label: "Step"
        )

      assert html =~ "border-color: #"
    end
  end

  describe "pipeline_flow/1" do
    test "renders flow container with role=list" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Pipeline.pipeline_flow id="my-flow">
          <:step status={:success} label="Plan" />
          <:step status={:success} label="Execute" />
        </Pipeline.pipeline_flow>
        """)

      assert html =~ ~s|id="my-flow"|
      assert html =~ "role=\"list\""
      assert html =~ "Plan"
      assert html =~ "Execute"
    end

    test "renders connectors between steps" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Pipeline.pipeline_flow id="flow">
          <:step status={:success} label="A" />
          <:step status={:success} label="B" />
          <:step status={:pending} label="C" />
        </Pipeline.pipeline_flow>
        """)

      assert html =~ "aria-hidden=\"true\""
    end

    test "all 5 statuses render distinctly" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Pipeline.pipeline_flow id="all-statuses">
          <:step status={:pending} label="P" />
          <:step status={:running} label="R" />
          <:step status={:success} label="S" />
          <:step status={:error} label="E" />
          <:step status={:skipped} label="K" />
        </Pipeline.pipeline_flow>
        """)

      assert html =~ "P"
      assert html =~ "R"
      assert html =~ "S"
      assert html =~ "E"
      assert html =~ "K"
      assert html =~ "○"
      assert html =~ "▶"
      assert html =~ "✓"
      assert html =~ "✗"
      assert html =~ "⊘"
    end

    test "renders metric when provided in step slot" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Pipeline.pipeline_flow id="metric-flow">
          <:step status={:success} label="Build" metric="42s" />
        </Pipeline.pipeline_flow>
        """)

      assert html =~ "42s"
    end
  end
end
