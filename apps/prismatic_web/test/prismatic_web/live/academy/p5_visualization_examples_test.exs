defmodule PrismaticWeb.Academy.P5VisualizationExamplesTest do
  @moduledoc """
  Behaviour tests for the Academy P5.js visualization function components.

  Every assertion renders a component and inspects the produced markup: the
  hook/container wiring the JS side binds to, the values derived from assigns,
  and the conditional branches. No assertion counts components or checks that a
  function merely exists.
  """

  use ExUnit.Case, async: true

  import Phoenix.Component, only: [sigil_H: 2]
  import Phoenix.LiveViewTest, only: [render_component: 2, rendered_to_string: 1]

  alias PrismaticWeb.Academy.P5VisualizationExamples, as: Examples

  @moduletag :unit

  describe "signal_synthesis_visualization/1" do
    test "wires the canvas div to the signal synthesis hook and tags the controls" do
      html = render_component(&Examples.signal_synthesis_visualization/1, %{topic_slug: "osint-101"})

      assert html =~ ~s(id="signal-synthesis-p5")
      assert html =~ ~s(phx-hook="AcademySignalSynthesisHook")
      assert html =~ ~s(data-visualization-id="signal-synthesis-p5")
      assert html =~ ~s(data-visualization-type="signal-synthesis")
      assert html =~ ~s(x-data="p5AcademyBridge")
    end

    test "publishes the topic slug on the container for the Alpine bridge" do
      html =
        render_component(&Examples.signal_synthesis_visualization/1, %{
          topic_slug: "signal-correlation"
        })

      assert html =~ ~s(data-topic-slug="signal-correlation")
    end

    test "appends the caller class to the container class without dropping the base class" do
      html =
        render_component(&Examples.signal_synthesis_visualization/1, %{
          topic_slug: "osint-101",
          class: "academy-demo"
        })

      assert html =~ ~s(class="p5-visualization-container academy-demo")
    end

    test "escapes a topic slug that carries markup instead of emitting it raw" do
      html =
        render_component(&Examples.signal_synthesis_visualization/1, %{
          topic_slug: "evil\"><script>alert-one</script>"
        })

      refute html =~ "<script>"
      assert html =~ "&lt;script&gt;"
      assert html =~ "&quot;"
    end
  end

  describe "network_analysis_visualization/1" do
    test "renders its own canvas id, hook and control type, not the signal synthesis ones" do
      html = render_component(&Examples.network_analysis_visualization/1, %{topic_slug: "threats"})

      assert html =~ ~s(id="network-analysis-p5")
      assert html =~ ~s(phx-hook="AcademyNetworkAnalysisHook")
      assert html =~ ~s(data-visualization-type="network-analysis")
      refute html =~ "AcademySignalSynthesisHook"
      refute html =~ ~s(data-visualization-type="signal-synthesis")
    end

    test "emits the view commands the controls dispatch to the sketch" do
      html = render_component(&Examples.network_analysis_visualization/1, %{topic_slug: "threats"})

      assert html =~ "sendToVisualization('zoom_in', {})"
      assert html =~ "sendToVisualization('zoom_out', {})"
      assert html =~ "sendToVisualization('reset_view', {})"
      assert html =~ "sendToVisualization('center_on_threats', {})"
    end
  end

  describe "learning_progress_visualization/1" do
    test "renders the progress percentage as label text and as the bar width" do
      html =
        render_component(&Examples.learning_progress_visualization/1, %{
          topic_slug: "tradecraft",
          progress_percentage: 45
        })

      assert html =~ "45%"
      assert html =~ ~s(style="width: 45%")
    end

    test "counts the knowledge points and milestones it was given" do
      html =
        render_component(&Examples.learning_progress_visualization/1, %{
          topic_slug: "tradecraft",
          progress_percentage: 20,
          knowledge_points: [%{id: 1}, %{id: 2}, %{id: 3}],
          milestones: [%{id: :first}]
        })

      assert html =~ ~s(<div class="text-2xl font-bold text-blue-400">3</div>)
      assert html =~ ~s(<div class="text-2xl font-bold text-purple-400">1</div>)
    end

    test "derives learning velocity as a float tenth of the progress percentage" do
      assert rendered_velocity(45) == "4.5"
      assert rendered_velocity(40) == "4.0"
      assert rendered_velocity(7) == "0.7"
    end

    test "falls back to the integer zero velocity when there is no progress yet" do
      html =
        render_component(&Examples.learning_progress_visualization/1, %{
          topic_slug: "tradecraft",
          progress_percentage: 0
        })

      assert html =~ ~s(style="width: 0%")
      assert rendered_velocity(0) == "0"
    end

    test "defaults to zero progress and empty counts when only the slug is given" do
      html = render_component(&Examples.learning_progress_visualization/1, %{topic_slug: "intro"})

      assert html =~ ~s(style="width: 0%")
      assert html =~ ~s(<div class="text-2xl font-bold text-blue-400">0</div>)
      assert html =~ ~s(<div class="text-2xl font-bold text-purple-400">0</div>)
    end
  end

  describe "data_flow_visualization/1 flow state" do
    test "offers the start action and a dormant indicator while the flow is inactive" do
      html =
        render_component(&Examples.data_flow_visualization/1, %{
          topic_slug: "pipeline",
          flow_active: false
        })

      assert html =~ ~s(phx-click="start_flow")
      refute html =~ ~s(phx-click="stop_flow")
      assert html =~ "Inactive"
      assert html =~ "bg-gray-500"
      refute html =~ "animate-pulse"
    end

    test "offers the stop action and a pulsing indicator while the flow is active" do
      html =
        render_component(&Examples.data_flow_visualization/1, %{
          topic_slug: "pipeline",
          flow_active: true
        })

      assert html =~ ~s(phx-click="stop_flow")
      refute html =~ ~s(phx-click="start_flow")
      assert html =~ "bg-green-500 animate-pulse"
    end

    test "always offers the pipeline reset action regardless of flow state" do
      for active <- [true, false] do
        html =
          render_component(&Examples.data_flow_visualization/1, %{
            topic_slug: "pipeline",
            flow_active: active
          })

        assert html =~ ~s(phx-click="reset_pipeline")
      end
    end
  end

  describe "data_flow_visualization/1 stage panel" do
    test "omits the stage panel entirely when no stages are supplied" do
      html = render_component(&Examples.data_flow_visualization/1, %{topic_slug: "pipeline"})

      refute html =~ "Pipeline Stages"
    end

    test "renders one badge per stage with its name and status" do
      html =
        render_component(&Examples.data_flow_visualization/1, %{
          topic_slug: "pipeline",
          stages: [
            %{name: "Collect", status: "completed"},
            %{name: "Enrich", status: "active"}
          ]
        })

      assert html =~ "Pipeline Stages"
      assert html =~ ">Collect</div>"
      assert html =~ ">Enrich</div>"
      assert html =~ ">completed</div>"
      assert html =~ ">active</div>"
    end

    test "maps each stage status onto its own badge palette" do
      colour_for = fn status ->
        html =
          render_component(&Examples.data_flow_visualization/1, %{
            topic_slug: "pipeline",
            stages: [%{name: "Stage", status: status}]
          })

        Regex.run(~r/p-2 rounded text-center text-xs ([a-z0-9\- ]+)"/, html) |> List.last()
      end

      assert colour_for.("active") == "bg-blue-600 text-white"
      assert colour_for.("completed") == "bg-green-600 text-white"
      assert colour_for.("error") == "bg-red-600 text-white"
      assert colour_for.("queued") == "bg-gray-600 text-gray-300"
      assert colour_for.("") == "bg-gray-600 text-gray-300"
    end
  end

  describe "p5_visualization_manager/1" do
    test "renders the slot content inside the manager container" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Examples.p5_visualization_manager class="academy-manager">
          <span data-test="slot-child">Knowledge canvas</span>
        </Examples.p5_visualization_manager>
        """)

      assert html =~ ~s(id="p5-visualization-manager")
      assert html =~ ~s(phx-hook="AcademyP5ManagerHook")
      assert html =~ ~s(class="p5-visualization-manager academy-manager")
      assert html =~ ~s(<span data-test="slot-child">Knowledge canvas</span>)
    end

    test "renders every entry of a multi-entry slot in order" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Examples.p5_visualization_manager>
          <span>first-child</span>
          <span>second-child</span>
        </Examples.p5_visualization_manager>
        """)

      first = :binary.match(html, "first-child") |> elem(0)
      second = :binary.match(html, "second-child") |> elem(0)

      assert first < second
    end
  end

  # Reads the value of the "Learning Velocity" statistic out of the rendered markup so the
  # assertion pins that single number rather than matching it anywhere on the page.
  defp rendered_velocity(progress_percentage) do
    html =
      render_component(&Examples.learning_progress_visualization/1, %{
        topic_slug: "tradecraft",
        progress_percentage: progress_percentage
      })

    [_, velocity] =
      Regex.run(~r{text-2xl font-bold text-green-400">\s*([^<\s]+)\s*</div>}, html)

    velocity
  end
end
