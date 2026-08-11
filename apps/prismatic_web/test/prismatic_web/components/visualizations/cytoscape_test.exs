defmodule PrismaticWeb.Components.Visualizations.CytoscapeTest do
  @moduledoc """
  Component rendering tests for the Cytoscape visualization component.

  Covers attribute rendering, loading/error states, accessibility, theme
  tokens, element serialization, and hook binding — pattern mirrors
  chart_js_test.exs (Dashboard POC).
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.Component, only: [sigil_H: 2]
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Visualizations.Cytoscape
  alias PrismaticWeb.DashboardTheme

  describe "cytoscape/1 attributes" do
    test "renders with required id attribute" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape id="graph-1" />
        """)

      assert html =~ ~s(id="graph-1")
    end

    test "renders title in heading element" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape id="graph-2" title="Entity Network" />
        """)

      assert html =~ "Entity Network"
    end

    test "applies custom height class" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape id="graph-3" height="h-screen" />
        """)

      assert html =~ "h-screen"
    end

    test "serializes nodes into data-config elements" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape
          id="graph-4"
          nodes={[%{id: "a", label: "Alpha"}, %{id: "b", label: "Beta"}]}
        />
        """)

      config = extract_config(html)
      ids = Enum.map(config["elements"]["nodes"], & &1["data"]["id"])
      assert "a" in ids
      assert "b" in ids
    end

    test "node label defaults to id when omitted" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape id="graph-5" nodes={[%{id: "solo"}]} />
        """)

      config = extract_config(html)
      [node] = config["elements"]["nodes"]
      assert node["data"]["label"] == "solo"
    end

    test "node without id or name gets a non-empty index-derived id" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape id="graph-5b" nodes={[%{label: "Orphan"}, %{label: "Second"}]} />
        """)

      config = extract_config(html)
      ids = Enum.map(config["elements"]["nodes"], & &1["data"]["id"])
      assert ids == ["node-0", "node-1"]
      refute Enum.any?(ids, &(&1 == ""))
    end

    test "build_config does not raise on a non-serializable node value" do
      # ZERO doctrine: a PID (no Jason.Encoder) must not crash the render.
      json = Cytoscape.build_config(%{nodes: [%{id: "a", bad: self()}]})
      config = Jason.decode!(json)
      # Falls back to a valid empty graph rather than raising.
      assert config["elements"]["nodes"] == []
    end

    test "build_config drops non-map node entries instead of raising" do
      # ZERO doctrine: a bare non-map element must not raise FunctionClauseError.
      json = Cytoscape.build_config(%{nodes: [%{id: "ok"}, "not-a-map", 42]})
      config = Jason.decode!(json)
      ids = Enum.map(config["elements"]["nodes"], & &1["data"]["id"])
      assert ids == ["ok"]
    end

    test "build_config drops non-map edge entries instead of raising" do
      json =
        Cytoscape.build_config(%{
          nodes: [%{id: "a"}, %{id: "b"}],
          edges: [%{source: "a", target: "b"}, "bad-edge"]
        })

      config = Jason.decode!(json)
      assert length(config["elements"]["edges"]) == 1
    end

    test "build_config drops edges with a missing endpoint" do
      json =
        Cytoscape.build_config(%{
          nodes: [%{id: "a"}],
          edges: [%{source: "a"}, %{target: "a"}, %{source: "a", target: ""}]
        })

      config = Jason.decode!(json)
      assert config["elements"]["edges"] == []
    end

    test "build_config does not raise when a value needs to_string but is a map" do
      # ZERO doctrine: to_string/1 raises Protocol.UndefinedError for maps —
      # safe_to_string must inspect/1 instead so the render never crashes.
      json =
        Cytoscape.build_config(%{
          nodes: [%{id: "a", label: %{nested: "thing"}}],
          edges: [%{source: %{ref: 1}, target: "a"}]
        })

      config = Jason.decode!(json)
      [node] = config["elements"]["nodes"]
      assert node["data"]["id"] == "a"
      # The map label is inspected, not crashed on.
      assert is_binary(node["data"]["label"])
    end

    test "serializes edges with source and target" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape
          id="graph-6"
          nodes={[%{id: "a"}, %{id: "b"}]}
          edges={[%{source: "a", target: "b"}]}
        />
        """)

      config = extract_config(html)
      [edge] = config["elements"]["edges"]
      assert edge["data"]["source"] == "a"
      assert edge["data"]["target"] == "b"
    end

    test "derives an edge id when none is supplied" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape
          id="graph-7"
          edges={[%{source: "a", target: "b"}]}
        />
        """)

      config = extract_config(html)
      [edge] = config["elements"]["edges"]
      assert edge["data"]["id"] == "e0-a-b"
    end
  end

  describe "cytoscape/1 loading state" do
    test "renders skeleton when loading is true" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape id="graph-9" loading={true} />
        """)

      assert html =~ "animate-pulse"
      assert html =~ "Loading graph..."
    end

    test "does not bind the hook when loading" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape id="graph-10" loading={true} />
        """)

      refute html =~ ~s(phx-hook="VisualizationCytoscape")
    end
  end

  describe "cytoscape/1 error state" do
    test "renders error message when error is set" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape id="graph-12" error="Graph unavailable" />
        """)

      assert html =~ "Graph unavailable"
    end

    test "does not bind the hook when error is set" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape id="graph-13" error="Network error" />
        """)

      refute html =~ ~s(phx-hook="VisualizationCytoscape")
    end
  end

  describe "cytoscape/1 accessibility" do
    test "wrapper has role=figure" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape id="graph-17" title="My Graph" />
        """)

      assert html =~ ~s(role="figure")
    end

    test "wrapper has aria-label with title" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape id="graph-17b" title="Relationship Map" />
        """)

      assert html =~ ~s(aria-label="Relationship Map")
    end

    test "aria-label falls back to id when no title" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape id="graph-18" />
        """)

      assert html =~ ~s(aria-label="Graph graph-18")
    end
  end

  describe "cytoscape/1 hook" do
    test "binds VisualizationCytoscape hook" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape id="graph-19" />
        """)

      assert html =~ ~s(phx-hook="VisualizationCytoscape")
    end

    test "includes data-config attribute" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape id="graph-20" />
        """)

      assert html =~ "data-config="
    end

    test "uses phx-update=ignore so LiveView does not clobber the canvas" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape id="graph-21" />
        """)

      assert html =~ ~s(phx-update="ignore")
    end
  end

  describe "cytoscape/1 layout" do
    test "valid layout passes through to config" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape id="layout-1" layout="dagre" />
        """)

      config = extract_config(html)
      assert config["layout"] == "dagre"
    end

    test "invalid layout falls back to cose" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape id="layout-2" layout="not-a-layout" />
        """)

      config = extract_config(html)
      assert config["layout"] == "cose"
    end
  end

  describe "cytoscape/1 theme" do
    test "dark theme config includes edge grid token" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape id="dark-1" theme="dark" />
        """)

      config = extract_config(html)
      assert config["theme"]["edge"] == DashboardTheme.chart_grid_color()
    end

    test "light theme config has a different edge color" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape id="light-1" theme="light" />
        """)

      config = extract_config(html)
      assert config["theme"]["edge"] == "rgba(0, 0, 0, 0.12)"
    end

    test "theme config includes a palette array" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <Cytoscape.cytoscape id="palette-1" theme="dark" />
        """)

      config = extract_config(html)
      assert is_list(config["theme"]["palette"])
    end
  end

  describe "normalize_layout/1" do
    test "returns valid layouts unchanged" do
      assert Cytoscape.normalize_layout("fcose") == "fcose"
      assert Cytoscape.normalize_layout("grid") == "grid"
    end

    test "coerces unknown layouts to cose" do
      assert Cytoscape.normalize_layout("bogus") == "cose"
      assert Cytoscape.normalize_layout("") == "cose"
    end
  end

  defp extract_config(html) do
    case Regex.run(~r/data-config="([^"]*)"/, html) do
      [_, encoded] ->
        encoded
        |> String.replace("&quot;", "\"")
        |> String.replace("&lt;", "<")
        |> String.replace("&gt;", ">")
        |> String.replace("&#39;", "'")
        |> String.replace("&amp;", "&")
        |> Jason.decode!()

      _nil ->
        flunk("data-config attribute not found in HTML")
    end
  end
end
