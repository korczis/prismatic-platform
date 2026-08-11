defmodule PrismaticWeb.Components.Visualizations.P5CanvasTest do
  @moduledoc """
  Component rendering tests for p5.js visualization component.

  Covers attribute rendering, loading/error states, accessibility, theme tokens,
  and hook binding — pattern mirrors chart_js_test.exs (Dashboard POC).
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.Component, only: [sigil_H: 2]
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Visualizations.P5Canvas

  describe "p5_canvas/1 attributes" do
    test "renders with required id attribute" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <P5Canvas.p5_canvas id="sketch-1" sketch_type="particles" />
        """)

      assert html =~ ~s(id="sketch-1")
    end

    test "renders with required sketch_type in data-config" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <P5Canvas.p5_canvas id="sketch-2" sketch_type="gas_flow" />
        """)

      config = extract_config(html)
      assert config["sketch_type"] == "gas_flow"
    end

    test "renders title in heading element" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <P5Canvas.p5_canvas id="sketch-3" sketch_type="topology" title="Network Flow" />
        """)

      assert html =~ "Network Flow"
    end

    test "passes sketch_config map opaquely through data-config" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <P5Canvas.p5_canvas
          id="sketch-4"
          sketch_type="particles"
          config={%{"particle_count" => 100, "force" => 0.5}}
        />
        """)

      config = extract_config(html)
      assert config["sketch_config"]["particle_count"] == 100
      assert config["sketch_config"]["force"] == 0.5
    end

    test "applies custom height class" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <P5Canvas.p5_canvas id="sketch-5" sketch_type="signal" height="h-screen" />
        """)

      assert html =~ "h-screen"
    end

    test "includes frame_rate in config" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <P5Canvas.p5_canvas id="sketch-6" sketch_type="network" frame_rate={30} />
        """)

      config = extract_config(html)
      assert config["frame_rate"] == 30
    end

    test "frame_rate defaults to 60 when omitted" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <P5Canvas.p5_canvas id="sketch-7" sketch_type="custom" />
        """)

      config = extract_config(html)
      assert config["frame_rate"] == 60
    end
  end

  describe "p5_canvas/1 loading state" do
    test "renders skeleton when loading is true" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <P5Canvas.p5_canvas id="sketch-9" sketch_type="particles" loading={true} />
        """)

      assert html =~ "animate-pulse"
      assert html =~ "Loading sketch..."
    end

    test "does not bind hook when loading" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <P5Canvas.p5_canvas id="sketch-10" sketch_type="particles" loading={true} />
        """)

      refute html =~ ~s(phx-hook="VisualizationP5")
    end
  end

  describe "p5_canvas/1 error state" do
    test "renders error message when error is set" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <P5Canvas.p5_canvas id="sketch-12" sketch_type="particles" error="Sketch unavailable" />
        """)

      assert html =~ "Sketch unavailable"
    end

    test "does not bind hook when error is set" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <P5Canvas.p5_canvas id="sketch-13" sketch_type="particles" error="Error" />
        """)

      refute html =~ ~s(phx-hook="VisualizationP5")
    end
  end

  describe "p5_canvas/1 accessibility" do
    test "wrapper has role=figure" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <P5Canvas.p5_canvas id="sketch-17" sketch_type="signal" title="Waveform" />
        """)

      assert html =~ ~s(role="figure")
    end

    test "wrapper has aria-label with title" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <P5Canvas.p5_canvas id="sketch-17b" sketch_type="gas_flow" title="Gas Flow Map" />
        """)

      assert html =~ ~s(aria-label="Gas Flow Map")
    end

    test "canvas has aria-hidden attribute" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <P5Canvas.p5_canvas id="sketch-16" sketch_type="topology" />
        """)

      assert html =~ ~s(aria-hidden="true")
    end
  end

  describe "p5_canvas/1 hook" do
    test "binds VisualizationP5 hook" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <P5Canvas.p5_canvas id="sketch-19" sketch_type="particles" />
        """)

      assert html =~ ~s(phx-hook="VisualizationP5")
    end

    test "includes phx-update=ignore" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <P5Canvas.p5_canvas id="sketch-20" sketch_type="signal" />
        """)

      assert html =~ ~s(phx-update="ignore")
    end

    test "includes data-config attribute" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <P5Canvas.p5_canvas id="sketch-21" sketch_type="network" />
        """)

      assert html =~ "data-config="
    end
  end

  describe "p5_canvas/1 theme" do
    test "dark theme config includes palette" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <P5Canvas.p5_canvas id="dark-1" sketch_type="particles" theme="dark" />
        """)

      config = extract_config(html)
      assert is_list(config["theme"]["palette"])
    end

    test "light theme config has different bg" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <P5Canvas.p5_canvas id="light-1" sketch_type="particles" theme="light" />
        """)

      config = extract_config(html)
      assert config["theme"]["bg"] == "#F9FAFB"
    end

    test "theme config includes text color" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <P5Canvas.p5_canvas id="theme-1" sketch_type="topology" theme="dark" />
        """)

      config = extract_config(html)
      assert String.contains?(config["theme"]["text"], "rgba")
    end
  end

  describe "build_config/1 unit" do
    test "sketch_config defaults to empty map" do
      assigns = %{sketch_type: "particles"}
      config = P5Canvas.build_config(assigns) |> Jason.decode!()
      assert config["sketch_config"] == %{}
    end

    test "sketch_config passes through unchanged" do
      assigns = %{
        sketch_type: "gas_flow",
        config: %{"nodes" => 50, "edges" => 120}
      }

      config = P5Canvas.build_config(assigns) |> Jason.decode!()
      assert config["sketch_config"]["nodes"] == 50
      assert config["sketch_config"]["edges"] == 120
    end

    test "output is JSON-encodable" do
      assigns = %{sketch_type: "topology", config: %{"key" => "value"}}
      encoded = P5Canvas.build_config(assigns)
      assert {:ok, _decoded} = Jason.decode(encoded)
    end
  end

  describe "build_config/1 ZERO hardening" do
    test "does not raise when sketch_config contains a PID" do
      # ZERO doctrine: PID has no Jason.Encoder — must not crash build_config.
      # safe_sketch_config/1 drops the non-serializable map to %{}.
      json = P5Canvas.build_config(%{sketch_type: "particles", config: %{"pid" => self()}})
      config = Jason.decode!(json)
      assert config["sketch_config"] == %{}
      assert config["sketch_type"] == "particles"
    end

    test "does not raise when sketch_config is a non-map term" do
      # ZERO doctrine: a caller passing a bare list (or string) as :config must
      # not raise FunctionClauseError — safe_sketch_config/1 coerces to %{}.
      json = P5Canvas.build_config(%{sketch_type: "signal", config: ["bad", "list"]})
      config = Jason.decode!(json)
      assert config["sketch_config"] == %{}
    end

    test "does not raise when sketch_config is a struct without a Jason encoder" do
      # ZERO doctrine: a map with __struct__ key but no Jason.Encoder protocol
      # implementation fails Jason.encode/1 — safe_sketch_config/1 drops it to %{}.
      bad_config = %{__struct__: P5CanvasTest.Unregistered, field: "value"}
      json = P5Canvas.build_config(%{sketch_type: "topology", config: bad_config})
      config = Jason.decode!(json)
      assert config["sketch_config"] == %{}
    end

    test "output is always a JSON-decodable string even after ZERO fallback" do
      # ZERO doctrine: even the deepest fallback (@static_empty_sketch) must be
      # valid JSON with the required top-level keys.
      json = P5Canvas.build_config(%{sketch_type: "network", config: %{"pid" => self()}})
      assert {:ok, decoded} = Jason.decode(json)
      assert is_map(decoded)
      assert Map.has_key?(decoded, "sketch_type")
      assert Map.has_key?(decoded, "sketch_config")
    end

    test "non-serializable config inside map is dropped silently" do
      # ZERO doctrine: sketch_config is serialized with safe_sketch_config/1
      # which uses Jason.encode as a probe — if it fails, returns %{}.
      config = %{
        sketch_type: "gas_flow",
        config: %{"outer" => "safe", "pid" => self()}
      }

      json = P5Canvas.build_config(config)
      assert {:ok, decoded} = Jason.decode(json)
      # Entire config dropped because of non-serializable PID
      assert decoded["sketch_config"] == %{}
    end

    test "normal serializable config passes through unchanged" do
      # ZERO doctrine: serializable config should work as before.
      config = %{
        sketch_type: "particles",
        config: %{"count" => 100, "force" => 0.5, "enabled" => true}
      }

      json = P5Canvas.build_config(config)
      assert {:ok, decoded} = Jason.decode(json)
      assert decoded["sketch_config"]["count"] == 100
      assert decoded["sketch_config"]["force"] == 0.5
      assert decoded["sketch_config"]["enabled"] == true
    end
  end

  defp extract_config(html) do
    case Regex.run(~r/data-config="([^"]*)"/, html) do
      [_, encoded] ->
        encoded
        |> String.replace("&quot;", "\"")
        |> String.replace("&amp;", "&")
        |> String.replace("&#39;", "'")
        |> Jason.decode!()

      _nil ->
        flunk("data-config attribute not found in HTML")
    end
  end
end
