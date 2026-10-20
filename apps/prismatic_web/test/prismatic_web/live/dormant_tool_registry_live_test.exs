defmodule PrismaticWeb.DormantToolRegistryLiveTest do
  @moduledoc """
  Regression tests for GitLab #2114: LiveViews that read the OSINT
  `PrismaticOsintCore.ToolRegistry` must survive a registry that is not running or
  exits mid-call, and show "OSINT tool catalogue unavailable" rather than a 500 or
  an empty tool list.

  Before the fix:
    * FusionLive and Osint.InvestigationLive exited in mount/3 (unguarded
      GenServer.call; the InvestigationLive rescue does not catch exits).
    * DecisionInfrastructureLive crashed on :load_data, from the exit or, with a
      running registry, from a BadMapError on the `{:ok, map}` answer.
    * DataAnalysisLive exited in mount/3, and with a running registry mapped over
      the `{:ok, list}` tuple, so it always showed an empty tool list.

  FusionLive and DecisionInfrastructureLive are mounted with `live_isolated/3`, which
  runs both the static and the connected mount. InvestigationLive and DataAnalysisLive
  define `handle_params/3`, which `live_isolated/3` refuses, so their callbacks are
  run directly: `mount/3` on a disconnected and a connected socket, `handle_params/3`,
  events, then `render/1`. A guard missing from either mount path fails the test.

  Every `refute` on `[data-tool-catalogue=unavailable]` has a positive control: the
  same page's unavailable test asserts that selector matches (GitLab #2133). Without
  it a renamed attribute, or a page that never renders it, would let the refutes pass
  whatever the page shows. DecisionInfrastructureLive does not render the notice; its
  OSINT count carries `data-tool-catalogue` ("loading", "available", "unavailable").

  DecisionInfrastructureLive also read `PrismaticPowerGraph.get_statistics/0`'s
  `{:ok, map}` answer as a bare map, so every `:load_data` raised BadMapError whatever
  the registry did; its tests cover that read too. The Coordinator's statistics carry
  no node or edge count, and the page showed the absent counts as "0 graph nodes".
  """

  # ToolRegistryStub swaps the globally registered ToolRegistry name.
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias PrismaticWeb.DecisionInfrastructureLive
  alias PrismaticWeb.Intelligence.FusionLive
  alias PrismaticWeb.Labs.DataAnalysisLive
  alias PrismaticWeb.Osint.InvestigationLive
  alias PrismaticWeb.ToolRegistryStub

  @unavailable "[data-tool-catalogue=unavailable]"

  @tool {__MODULE__, %{slug: "dormant-registry-test-tool", name: "Dormant registry test tool", category: :czech}}

  @other_tool {__MODULE__, %{slug: "dormant-registry-other-tool", name: "Other test tool", category: :global}}

  describe "Intelligence.FusionLive" do
    test "mounts with no ToolRegistry and shows the catalogue as unavailable", %{conn: conn} do
      ToolRegistryStub.without_registry(fn ->
        {:ok, view, html} = live_isolated(conn, FusionLive)

        assert html =~ "OSINT tool catalogue unavailable"
        assert view |> element("#fusion-tool-catalogue-unavailable") |> render() =~ "not running"
        # Positive control for the refutes of @unavailable below.
        assert has_element?(view, "#fusion-tool-catalogue-unavailable" <> @unavailable)
      end)
    end

    test "mounts when the ToolRegistry exits mid-call", %{conn: conn} do
      ToolRegistryStub.with_exiting_registry(fn ->
        {:ok, view, _html} = live_isolated(conn, FusionLive)

        assert view |> element("#fusion-tool-catalogue-unavailable") |> render() =~
                 "stopped while answering"
      end)
    end

    test "does not start a workflow while the catalogue is unavailable", %{conn: conn} do
      ToolRegistryStub.without_registry(fn ->
        {:ok, view, _html} = live_isolated(conn, FusionLive)

        view
        |> element("form[phx-submit=start_workflow]")
        |> render_submit(%{
          "entity" => %{"name" => "Acme", "domain" => "acme.cz", "registration_id" => "1234"}
        })

        # A workflow started with no tools would leave the input stage.
        assert has_element?(view, "form[phx-submit=start_workflow]")
        refute has_element?(view, "button[phx-click=pause_workflow]")
      end)
    end

    test "a submit after the registry starts reads the catalogue again", %{conn: conn} do
      ToolRegistryStub.without_registry(fn ->
        {:ok, view, _html} = live_isolated(conn, FusionLive)
        assert has_element?(view, "#fusion-tool-catalogue-unavailable")

        ToolRegistryStub.with_registry_listing([@tool], fn ->
          # An incomplete form: the submit re-reads the catalogue, then stops at validation.
          html =
            view
            |> element("form[phx-submit=start_workflow]")
            |> render_submit(%{"entity" => %{}})

          refute has_element?(view, "#fusion-tool-catalogue-unavailable")
          refute html =~ "OSINT tool catalogue unavailable"
        end)
      end)
    end

    test "shows no unavailable notice when the ToolRegistry answers", %{conn: conn} do
      ToolRegistryStub.with_registry_listing([@tool], fn ->
        {:ok, view, _html} = live_isolated(conn, FusionLive)

        refute has_element?(view, @unavailable)
      end)
    end
  end

  # Osint.InvestigationLive and Labs.DataAnalysisLive define handle_params/3, which
  # live_isolated/3 cannot drive, and the only route of the first needs a logged-in
  # user (a database). Both are driven through their callbacks instead: mount/3 on a
  # disconnected and on a connected socket, handle_params/3, events, then render/1.
  # (DataAnalysisLive's handle_params/3 broke the next render with KeyError
  # :rows_rendered until GitLab #2133; its tests used to stop after mount/3.)
  defp mount_callbacks(module) do
    {:ok, _static} = module.mount(%{}, %{}, new_socket(nil))
    {:ok, socket} = module.mount(%{}, %{}, new_socket(self()))
    {:noreply, socket} = module.handle_params(%{}, "http://localhost/", socket)
    socket
  end

  defp new_socket(transport_pid) do
    %Phoenix.LiveView.Socket{
      transport_pid: transport_pid,
      assigns: %{__changed__: %{}, flash: %{}, live_action: :index}
    }
  end

  defp event(module, socket, name, params) do
    {:noreply, socket} = module.handle_event(name, params, socket)
    socket
  end

  defp render_html(module, socket) do
    socket.assigns |> module.render() |> rendered_to_string() |> Floki.parse_fragment!()
  end

  defp text_of(document, selector), do: document |> Floki.find(selector) |> Floki.text()

  @power_graph PrismaticPowerGraph.VersionedStore.Coordinator

  # Runs `fun` with `replacement` (or no process, for nil) registered as the PowerGraph
  # Coordinator, then gives the name back to whatever held it before. The restore also
  # runs from on_exit/1: a crashing LiveView kills the test process before `after` runs,
  # and a Coordinator left unregistered would fail every later test.
  defp with_power_graph(replacement, fun) do
    original = Process.whereis(@power_graph)
    on_exit(fn -> restore_power_graph(original) end)

    if original, do: Process.unregister(@power_graph)
    if replacement, do: Process.register(replacement, @power_graph)

    try do
      fun.()
    after
      restore_power_graph(original)
    end
  end

  defp restore_power_graph(original) do
    current = Process.whereis(@power_graph)

    if current && current != original do
      Process.unregister(@power_graph)
      Process.exit(current, :kill)
    end

    if original && Process.alive?(original) && Process.whereis(@power_graph) == nil do
      Process.register(original, @power_graph)
    end
  end

  defp power_graph_answering(answer), do: spawn(fn -> answer_power_graph_calls(answer) end)

  defp answer_power_graph_calls(answer) do
    receive do
      {:"$gen_call", from, _request} -> GenServer.reply(from, answer)
    end

    answer_power_graph_calls(answer)
  end

  # Like ToolRegistryStub's exiting registry: hands the name to a successor, then exits,
  # so the static and the connected mount both meet a Coordinator that stops.
  defp power_graph_exiting, do: spawn(&exit_on_next_power_graph_call/0)

  defp exit_on_next_power_graph_call do
    receive do
      {:"$gen_call", _from, _request} ->
        successor = spawn(&exit_on_next_power_graph_call/0)
        Process.unregister(@power_graph)
        Process.register(successor, @power_graph)
        exit(:coordinator_stopped)
    end
  end

  describe "Osint.InvestigationLive" do
    test "mounts with no ToolRegistry and shows the catalogue as unavailable" do
      ToolRegistryStub.without_registry(fn ->
        socket = mount_callbacks(InvestigationLive)
        html = render_html(InvestigationLive, socket)

        assert socket.assigns.tool_catalogue_error == :tool_registry_not_running
        assert text_of(html, "#investigation-tool-catalogue-unavailable") =~ "not running"
        # Positive control for the refutes of @unavailable below.
        assert [_notice] = Floki.find(html, "#investigation-tool-catalogue-unavailable" <> @unavailable)
      end)
    end

    test "mounts when the ToolRegistry exits mid-call" do
      ToolRegistryStub.with_exiting_registry(fn ->
        socket = mount_callbacks(InvestigationLive)
        html = render_html(InvestigationLive, socket)

        assert {:tool_registry_exited, _reason} = socket.assigns.tool_catalogue_error

        assert text_of(html, "#investigation-tool-catalogue-unavailable") =~
                 "stopped while answering"
      end)
    end

    test "lists the registry's tools when it answers" do
      ToolRegistryStub.with_registry_listing([@tool, @other_tool], fn ->
        socket =
          InvestigationLive
          |> mount_callbacks()
          |> then(&event(InvestigationLive, &1, "switch_tab", %{"tab" => "providers"}))

        html = render_html(InvestigationLive, socket)

        assert Floki.find(html, @unavailable) == []
        assert Floki.text(html) =~ "Dormant registry test tool"
        assert Floki.text(html) =~ "Other test tool"
      end)
    end

    test "tells an empty running registry apart from an unavailable one" do
      ToolRegistryStub.with_registry_listing([], fn ->
        socket =
          InvestigationLive
          |> mount_callbacks()
          |> then(&event(InvestigationLive, &1, "switch_tab", %{"tab" => "providers"}))

        html = render_html(InvestigationLive, socket)

        assert Floki.find(html, @unavailable) == []
        assert Floki.find(html, "#investigation-tool-catalogue-empty") != []
      end)
    end

    test "analysing text after the registry stops reports the catalogue" do
      ToolRegistryStub.with_registry_listing([@tool], fn ->
        socket = mount_callbacks(InvestigationLive)
        assert socket.assigns.tool_catalogue_error == nil

        ToolRegistryStub.without_registry(fn ->
          socket =
            socket
            |> then(
              &event(InvestigationLive, &1, "update_freetext", %{
                "text" => "contact jan.novak@example.cz"
              })
            )
            |> then(&event(InvestigationLive, &1, "analyze_text", %{}))

          html = render_html(InvestigationLive, socket)

          assert socket.assigns.tool_catalogue_error == :tool_registry_not_running
          assert Phoenix.Flash.get(socket.assigns.flash, :error) =~ "catalogue unavailable"
          # The catalogue read at mount is no longer shown as current.
          assert socket.assigns.categories == []
          assert socket.assigns.tools_by_category == %{}
          assert Floki.find(html, "#investigation-tool-catalogue-unavailable") != []
        end)
      end)
    end
  end

  describe "Osint.InvestigationLive analyze_text" do
    test "loads the catalogue it missed at mount once the registry answers" do
      socket = ToolRegistryStub.without_registry(fn -> mount_callbacks(InvestigationLive) end)
      assert socket.assigns.tool_catalogue_error == :tool_registry_not_running

      ToolRegistryStub.with_registry_listing([@tool], fn ->
        socket =
          socket
          |> then(
            &event(InvestigationLive, &1, "update_freetext", %{
              "text" => "contact jan.novak@example.cz"
            })
          )
          |> then(&event(InvestigationLive, &1, "analyze_text", %{}))

        html = render_html(InvestigationLive, socket)

        assert socket.assigns.tool_catalogue_error == nil
        assert socket.assigns.categories == [:czech]
        assert Floki.find(html, "#investigation-tool-catalogue-unavailable") == []
      end)
    end
  end

  describe "DecisionInfrastructureLive" do
    test "shows the OSINT source count as unavailable with no ToolRegistry", %{conn: conn} do
      ToolRegistryStub.without_registry(fn ->
        {:ok, view, html} = live_isolated(conn, DecisionInfrastructureLive)

        # Before the first read the count is loading, not zero.
        assert html =~ "OSINT sources loading"
        assert html =~ ~s(data-tool-catalogue="loading")

        # render/1 runs after the deferred :load_data message.
        html = render(view)

        assert view |> element("#decision-infra-osint-sources") |> render() =~
                 "OSINT tool catalogue unavailable"

        # Positive control for the refutes of @unavailable below.
        assert has_element?(view, "#decision-infra-osint-sources" <> @unavailable)
        assert html =~ "catalogue unavailable: The OSINT tool registry is not running."
        refute html =~ "0 OSINT sources"
      end)
    end

    test "survives a ToolRegistry that exits mid-call", %{conn: conn} do
      ToolRegistryStub.with_exiting_registry(fn ->
        {:ok, view, _html} = live_isolated(conn, DecisionInfrastructureLive)

        assert render(view) =~ "catalogue unavailable: The OSINT tool registry stopped while"
      end)
    end

    test "unwraps the {:ok, stats} answer of a running ToolRegistry", %{conn: conn} do
      ToolRegistryStub.with_registry_listing([@tool, @other_tool], fn ->
        {:ok, view, _html} = live_isolated(conn, DecisionInfrastructureLive)
        html = render(view)

        assert view |> element("#decision-infra-osint-sources") |> render() =~ "2 OSINT sources"
        assert has_element?(view, "#decision-infra-osint-sources[data-tool-catalogue=available]")
        assert html =~ "2 adapters"
        refute has_element?(view, @unavailable)
      end)
    end

    # PrismaticPowerGraph.get_statistics/0 answers the Coordinator's statistics
    # (:coordinator, :storage, :memory, :calculated_at), which carry no node or edge
    # count. The page read the absent keys as 0 and showed the hard-coded sample graph
    # under "0 graph nodes".
    test "does not report an unmeasured graph size as zero", %{conn: conn} do
      coordinator_stats =
        {:ok,
         %{
           coordinator: %{active_stores: 0, registry_processes: 0, tracked_entities: 500},
           storage: %{},
           memory: %{total_processes: 0},
           calculated_at: "2026-10-20T00:00:00Z"
         }}

      ToolRegistryStub.with_registry_listing([@tool], fn ->
        with_power_graph(power_graph_answering(coordinator_stats), fn ->
          {:ok, view, html} = live_isolated(conn, DecisionInfrastructureLive)
          refute html =~ "0 graph nodes"

          label = view |> element("#decision-infra-graph-size") |> render()

          assert label =~ "graph size not measured (sample graph shown)"
          refute render(view) =~ "0 graph nodes"
        end)
      end)
    end

    test "shows a graph size the PowerGraph measured, without the sample label", %{conn: conn} do
      stats = {:ok, %{node_count: 3, edge_count: 2, entities: %{company: %{"Acme" => 1}}}}

      ToolRegistryStub.with_registry_listing([@tool], fn ->
        with_power_graph(power_graph_answering(stats), fn ->
          {:ok, view, _html} = live_isolated(conn, DecisionInfrastructureLive)
          render(view)

          label = view |> element("#decision-infra-graph-size") |> render()

          assert label =~ "3 graph nodes \u00B7 2 edges"
          refute label =~ "sample graph"
        end)
      end)
    end

    test "survives a PowerGraph that is not running, answers an error or exits", %{conn: conn} do
      stand_ins = [
        {"not running", fn -> nil end},
        {"error answer", fn -> power_graph_answering({:error, :store_unavailable}) end},
        {"unexpected answer", fn -> power_graph_answering(:not_a_statistics_reply) end},
        {"exits mid-call", &power_graph_exiting/0}
      ]

      ToolRegistryStub.with_registry_listing([@tool], fn ->
        for {name, stand_in} <- stand_ins do
          with_power_graph(stand_in.(), fn ->
            {:ok, view, _html} = live_isolated(conn, DecisionInfrastructureLive)

            # render/1 runs after :load_data; a crash there fails the render.
            html = render(view)

            assert view |> element("#decision-infra-graph-size") |> render() =~
                     "graph size not measured",
                   name

            assert html =~ "1 OSINT sources", name
          end)
        end
      end)
    end

    test "shows the Platform Truth counts PlatformTruth measured", %{conn: conn} do
      ToolRegistryStub.with_registry_listing([@tool], fn ->
        {:ok, view, _html} = live_isolated(conn, DecisionInfrastructureLive)
        render(view)

        # PlatformTruth answers %{apps: %{count: n}, ...}; the page read :umbrella_apps
        # (absent, so 0) and rendered the source_files map itself.
        for id <- ["#decision-infra-truth-apps", "#decision-infra-truth-source-files"] do
          text = view |> element(id) |> render() |> Floki.parse_fragment!() |> Floki.text()
          assert String.trim(text) =~ ~r/^[1-9][0-9]*$/, id
        end
      end)
    end
  end

  describe "Labs.DataAnalysisLive" do
    test "mounts with no ToolRegistry and shows the catalogue as unavailable" do
      ToolRegistryStub.without_registry(fn ->
        socket = mount_callbacks(DataAnalysisLive)
        html = render_html(DataAnalysisLive, socket)

        assert text_of(html, "#data-analysis-tool-catalogue-unavailable") =~ "not running"
        # Positive control for the refute of @unavailable below.
        assert [_notice] = Floki.find(html, "#data-analysis-tool-catalogue-unavailable" <> @unavailable)
        assert Floki.find(html, "#data-analysis-osint-tools") == []
        refute Floki.text(html) =~ "Direct integration with 0 OSINT tools"
      end)
    end

    test "mounts when the ToolRegistry exits mid-call" do
      ToolRegistryStub.with_exiting_registry(fn ->
        socket = mount_callbacks(DataAnalysisLive)
        html = render_html(DataAnalysisLive, socket)

        assert text_of(html, "#data-analysis-tool-catalogue-unavailable") =~
                 "stopped while answering"
      end)
    end

    test "lists the tools of a running ToolRegistry" do
      ToolRegistryStub.with_registry_listing([@tool], fn ->
        socket = mount_callbacks(DataAnalysisLive)
        html = render_html(DataAnalysisLive, socket)

        assert text_of(
                 html,
                 "#data-analysis-osint-tools option[value=dormant-registry-test-tool]"
               ) =~ "Dormant registry test tool"

        assert Floki.text(html) =~ "Direct integration with 1 OSINT tools"
        assert Floki.find(html, @unavailable) == []
      end)
    end
  end
end
