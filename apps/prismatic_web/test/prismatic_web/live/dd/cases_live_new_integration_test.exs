defmodule PrismaticWeb.DD.CasesLiveNewIntegrationTest do
  @moduledoc """
  Characterization tests for `PrismaticWeb.DD.CasesLiveNew` before refactor.

  Locks down externally observable behavior:
  - Module-level public surface (mount/3, handle_params/3, handle_event/3, render/1)
  - PrismaticDd public API contract that the LiveView depends on
  - Router registration

  ## Why no live() tests by default

  The global layout's `PrismaticWeb.Components.CommandPalette.glossary_items/0`
  historically triggered an Earmark infinite loop (now MDEx) on a malformed glossary file when
  rendering in test mode. The first `live()` call in a fresh test BEAM
  blows out the 60s timeout. This is a pre-existing platform bug
  unrelated to `PrismaticWeb.DD.CasesLiveNew`.

  Live-mount tests are tagged `:layout_glossary_bug` and excluded by
  default. Re-include them once the layout/command_palette glossary
  rendering is repaired:

      mix test --include layout_glossary_bug

  These tests still validate the public surface and the PrismaticDd
  contract that the LiveView relies on. The refactor cannot regress
  module exports, route registration, or context CRUD without these
  tests failing.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias PrismaticWeb.DD.CasesLiveNew

  setup do
    case Application.ensure_all_started(:prismatic_dd) do
      {:ok, _} -> :ok
      {:error, _} -> :ok
    end

    {:ok, case_data} =
      PrismaticDd.create_case("Refactor Characterization Case", %{
        description: "Locks down behavior for refactor",
        status: :draft,
        risk_level: :low,
        tags: ["refactor", "test"]
      })

    on_exit(fn ->
      try do
        PrismaticDd.delete_case(case_data.id)
      catch
        _, _ -> :ok
      end
    end)

    %{case_data: case_data}
  end

  describe "module public surface (locked-in API)" do
    test "module exists and exports the LiveView callbacks" do
      assert Code.ensure_loaded?(CasesLiveNew)
      assert function_exported?(CasesLiveNew, :mount, 3)
      assert function_exported?(CasesLiveNew, :handle_params, 3)
      assert function_exported?(CasesLiveNew, :handle_event, 3)
      assert function_exported?(CasesLiveNew, :render, 1)
    end

    test "is registered on the router under /hub/dd/cases routes" do
      for {path, action} <- [
            {"/hub/dd/cases", :index},
            {"/hub/dd/cases/new", :new},
            {"/hub/dd/cases/abc-123", :show}
          ] do
        info = Phoenix.Router.route_info(PrismaticWeb.Router, "GET", path, "localhost")
        assert info.plug == Phoenix.LiveView.Plug
        assert info.plug_opts == action
        assert {CasesLiveNew, ^action, _, _} = info.phoenix_live_view
      end
    end
  end

  describe "PrismaticDd context contract (used by LiveView)" do
    test "create_case returns {:ok, case} with parsed attrs" do
      name = "Programmatic Create #{System.unique_integer([:positive])}"
      attrs = %{description: "API test", status: :draft, risk_level: :low, tags: ["a", "b"]}

      assert {:ok, created} = PrismaticDd.create_case(name, attrs)
      assert created.name == name
      assert created.tags == ["a", "b"]
      assert created.status == :draft
      assert created.risk_level == :low

      try do
        PrismaticDd.delete_case(created.id)
      catch
        _, _ -> :ok
      end
    end

    test "get_case returns {:ok, case} for existing id", %{case_data: case_data} do
      assert {:ok, fetched} = PrismaticDd.get_case(case_data.id)
      assert fetched.id == case_data.id
      assert fetched.name == case_data.name
    end

    test "get_case returns {:error, _} for missing id" do
      missing_id = "nonexistent-#{System.unique_integer([:positive])}"
      assert {:error, _} = PrismaticDd.get_case(missing_id)
    end

    test "list_cases returns the seeded case", %{case_data: case_data} do
      cases = PrismaticDd.list_cases(nil)
      assert is_list(cases)
      assert Enum.any?(cases, &(&1.id == case_data.id))
    end

    test "set_case_status flips status atom", %{case_data: case_data} do
      assert {:ok, updated} = PrismaticDd.set_case_status(case_data.id, :active)
      assert updated.status == :active
    end

    test "set_case_risk flips risk_level atom", %{case_data: case_data} do
      assert {:ok, updated} = PrismaticDd.set_case_risk(case_data.id, :high)
      assert updated.risk_level == :high
    end

    test "delete_case removes the case", %{} do
      {:ok, throwaway} =
        PrismaticDd.create_case("Delete Test #{System.unique_integer([:positive])}", %{
          status: :draft
        })

      assert :ok = PrismaticDd.delete_case(throwaway.id)
      assert {:error, _} = PrismaticDd.get_case(throwaway.id)
    end

    test "case_entities returns {:ok, list} for case with no entities", %{case_data: case_data} do
      assert {:ok, entities} = PrismaticDd.case_entities(case_data.id)
      assert is_list(entities)
    end

    test "case_graph returns {:ok, list} for case with no relationships", %{case_data: case_data} do
      assert {:ok, graph} = PrismaticDd.case_graph(case_data.id)
      assert is_list(graph)
    end
  end

  describe "live mount (excluded by default — pre-existing layout glossary bug)" do
    @describetag :layout_glossary_bug

    test "GET /hub/dd/cases mounts list view and renders existing case", %{
      conn: conn,
      case_data: case_data
    } do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases")
      assert html =~ case_data.name
      assert html =~ "Cases"
    end

    test "GET /hub/dd/cases/new renders create form with all fields", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/new")

      assert html =~ "Create New Case"
      assert html =~ ~s(name="name")
      assert html =~ ~s(name="description")
      assert html =~ ~s(name="status")
      assert html =~ ~s(name="risk_level")
      assert html =~ ~s(name="tags")
      assert html =~ "Create Case"
    end

    test "GET /hub/dd/cases/:id renders case detail with breadcrumbs", %{
      conn: conn,
      case_data: case_data
    } do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")
      assert html =~ case_data.name
    end

    test "GET /hub/dd/cases/nonexistent-id redirects to list with flash", %{conn: conn} do
      assert {:error, {:live_redirect, %{to: "/hub/dd/cases", flash: flash}}} =
               live(
                 conn,
                 ~p"/hub/dd/cases/nonexistent-id-#{System.unique_integer([:positive])}"
               )

      assert flash["error"] =~ "not found" or flash["error"] =~ "unavailable"
    end
  end
end
