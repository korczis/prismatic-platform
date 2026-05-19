defmodule PrismaticWeb.Components.PrismaticUI.ProvenanceFooterTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import PrismaticWeb.Components.PrismaticUI.ProvenanceFooter

  alias Prismatic.PrismaticUI.Provenance

  test "renders DEMO FALLBACK label for demo provenance" do
    prov = Provenance.demo("missing adapter")
    html = render_component(&provenance_footer/1, %{provenance: prov})

    assert html =~ "DEMO FALLBACK"
    assert html =~ ~s(data-demo="true")
  end

  test "renders RUNTIME label for real runtime provenance" do
    prov = Provenance.real(:runtime, "BEAM stats", confidence: 1.0)
    html = render_component(&provenance_footer/1, %{provenance: prov})

    assert html =~ "RUNTIME"
    assert html =~ ~s(data-demo="false")
    assert html =~ "100%"
  end

  test "renders GRAPH label for real graph provenance" do
    prov = Provenance.real(:graph, "Prismatic.Graph", confidence: 0.85)
    html = render_component(&provenance_footer/1, %{provenance: prov})

    assert html =~ "GRAPH"
    assert html =~ "85%"
  end

  test "renders TELEMETRY label for telemetry provenance" do
    prov = Provenance.real(:telemetry, ":telemetry registry", confidence: 0.95)
    assert render_component(&provenance_footer/1, %{provenance: prov}) =~ "TELEMETRY"
  end

  test "renders UNKNOWN when provenance is nil" do
    assert render_component(&provenance_footer/1, %{provenance: nil}) =~ "UNKNOWN"
  end
end
