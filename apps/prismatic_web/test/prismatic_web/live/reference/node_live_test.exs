defmodule PrismaticWeb.Reference.NodeLiveTest do
  @moduledoc """
  Tests for PrismaticWeb.Reference.NodeLive — the operator detail page for
  the reference graph (ADR-035).

  Covers: rendering an existing node with outgoing/incoming edges, a clean
  not-found state for an unresolvable canonical_id, and drill-down
  navigation via the outgoing-reference link.
  """
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Prismatic.Evidence.Reference.{Edge, Node}

  # Unique per test-run prefix so repeated local runs (and any leaked rows
  # from a crashed prior run) never collide on the reference_nodes
  # (canonical_id) unique index.
  @prefix "nodelive-test-#{System.unique_integer([:positive])}"

  defp new_node!(suffix, attrs \\ %{}) do
    canonical_id = "#{@prefix}/#{suffix}"

    {:ok, node} =
      Node.upsert(
        Map.merge(
          %{
            canonical_id: canonical_id,
            kind: :document,
            title: "Title for #{suffix}",
            summary: "Summary for #{suffix}"
          },
          attrs
        )
      )

    node
  end

  # Matches PrismaticWeb.Reference.NodeLive's own encode_canonical_id/1 — the
  # canonical_ids used throughout this test contain "/" (via @prefix), and
  # plain URI.encode/1 does not escape "/" (it treats it as a structural
  # separator), which breaks single-segment route matching. See the
  # encode_canonical_id/1 doc comment in node_live.ex for the full story.
  defp encode_path(canonical_id), do: URI.encode(canonical_id, &URI.char_unreserved?/1)

  describe "module structure" do
    test "module loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Reference.NodeLive)
    end

    test "route is registered in router" do
      routes = PrismaticWeb.Router.__routes__()

      route =
        Enum.find(routes, fn route ->
          route.path =~ "reference/nodes"
        end)

      assert route, "Reference node route /hub/reference/nodes/:canonical_id not found"
    end
  end

  describe "render for an existing node with edges" do
    test "shows node fields, outgoing and incoming references", %{conn: conn} do
      %{conn: conn} = register_and_log_in_user(%{conn: conn})

      target = new_node!("target", %{kind: :module})
      root = new_node!("root")
      backlinker = new_node!("backlinker")

      {:ok, _} = Edge.create(%{source_id: root.id, target_id: target.id, edge_type: :references})
      {:ok, _} = Edge.create(%{source_id: backlinker.id, target_id: root.id, edge_type: :cites})

      path = "/hub/reference/nodes/#{encode_path(root.canonical_id)}"

      case live(conn, path) do
        {:ok, view, _html} ->
          html = render(view)

          assert html =~ root.title
          assert html =~ root.canonical_id
          assert html =~ "Outgoing References (1)"
          assert html =~ "Incoming References"
          assert html =~ target.title
          assert html =~ backlinker.title
          # Explicit answer to "what breaks if this node changes":
          assert html =~ "affected if this node changes"

        {:error, {:redirect, _}} ->
          flunk("expected authenticated LiveView mount to succeed, got redirect")
      end
    end

    test "shows an orphan node with zero outgoing/incoming as empty-state text", %{conn: conn} do
      %{conn: conn} = register_and_log_in_user(%{conn: conn})

      orphan = new_node!("orphan")
      path = "/hub/reference/nodes/#{encode_path(orphan.canonical_id)}"

      {:ok, view, _html} = live(conn, path)
      # The initial html from live/2 can still reflect the pre-load
      # skeleton, since {:load_node, ...} is delivered via `send(self(), ...)`
      # and processed asynchronously after connect; render/1 round-trips
      # through the (by-then idle) LiveView process, so it reliably observes
      # the post-load state.
      html = render(view)

      assert html =~ orphan.title
      assert html =~ "No outgoing references."
      assert html =~ "currently an orphan target"
    end
  end

  describe "not-found state" do
    test "renders a clean not-found message for an unresolvable canonical_id", %{conn: conn} do
      %{conn: conn} = register_and_log_in_user(%{conn: conn})

      path = "/hub/reference/nodes/#{encode_path("#{@prefix}/does-not-exist")}"

      {:ok, view, _html} = live(conn, path)
      html = render(view)

      assert html =~ "Reference node not found"
      refute html =~ "Outgoing References"
    end
  end

  describe "drill-down navigation" do
    test "clicking an outgoing reference navigates to the target node's own page", %{conn: conn} do
      %{conn: conn} = register_and_log_in_user(%{conn: conn})

      target = new_node!("drilldown-target")
      root = new_node!("drilldown-root")
      {:ok, _} = Edge.create(%{source_id: root.id, target_id: target.id, edge_type: :references})

      root_path = "/hub/reference/nodes/#{encode_path(root.canonical_id)}"
      target_path = "/hub/reference/nodes/#{encode_path(target.canonical_id)}"

      {:ok, view, _html} = live(conn, root_path)
      # Ensure the async {:load_node, ...} message has been processed (see
      # comment in the "orphan node" test above) before locating the link.
      render(view)

      # `.link navigate={...}` renders a plain `<a>` with `data-phx-link`;
      # LiveViewTest's render_click/1 recognizes that and reports the
      # resulting live redirect target instead of performing a phx-click.
      assert {:error, {:live_redirect, %{to: to}}} =
               view
               |> element("a", target.title)
               |> render_click()

      assert to == target_path

      # Follow the redirect to confirm the target page actually resolves.
      {:ok, target_view, _target_html} = live(conn, to)
      target_html = render(target_view)
      assert target_html =~ target.title
      assert target_html =~ target.canonical_id
    end
  end
end
