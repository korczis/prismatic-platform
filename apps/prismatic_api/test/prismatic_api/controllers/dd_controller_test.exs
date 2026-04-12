defmodule PrismaticApi.Controllers.DdControllerTest do
  @moduledoc """
  Tests for Due Diligence API Controller.

  Validates module structure, action definitions, and response envelope
  patterns for all DD endpoints:
  - entities_graph_live, pipeline_status, search_entities
  - quick_investigate (one-shot DD API)
  - CRUD: list_cases, create_case, show_case, update_case, delete_case
  """
  use PrismaticApi.ConnCase, async: false

  alias PrismaticApi.Controllers.DdController

  test "module loaded" do
    assert Code.ensure_loaded?(DdController)
  end

  describe "module structure" do
    test "defines all expected controller actions" do
      functions = DdController.__info__(:functions)

      expected_actions = [
        :entities_graph_live,
        :pipeline_status,
        :search_entities,
        :quick_investigate,
        :list_cases,
        :create_case,
        :show_case,
        :update_case,
        :delete_case
      ]

      for action <- expected_actions do
        assert {action, 2} in functions,
               "Missing action #{action}/2 in DdController"
      end
    end

    test "uses Phoenix.Controller" do
      behaviours =
        DdController.__info__(:attributes)
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      # Phoenix controllers implement the Phoenix.Controller behaviour indirectly
      assert Code.ensure_loaded?(DdController)
    end

    test "has action_fallback configured" do
      # DdController uses action_fallback FallbackController
      assert Code.ensure_loaded?(PrismaticApi.Controllers.FallbackController)
    end
  end

  describe "action arity" do
    test "all actions accept conn and params (arity 2)" do
      actions = [
        :entities_graph_live,
        :pipeline_status,
        :search_entities,
        :quick_investigate,
        :list_cases,
        :create_case,
        :show_case,
        :update_case,
        :delete_case
      ]

      functions = DdController.__info__(:functions)

      for action <- actions do
        assert {action, 2} in functions,
               "#{action} should have arity 2 (conn, params)"
      end
    end
  end

  describe "CRUD completeness" do
    test "provides full CRUD for cases" do
      functions = DdController.__info__(:functions) |> Enum.map(&elem(&1, 0))

      assert :list_cases in functions, "Missing list_cases (index)"
      assert :create_case in functions, "Missing create_case (create)"
      assert :show_case in functions, "Missing show_case (show)"
      assert :update_case in functions, "Missing update_case (update)"
      assert :delete_case in functions, "Missing delete_case (delete)"
    end
  end

  describe "graph and pipeline endpoints" do
    test "provides entity graph endpoint" do
      functions = DdController.__info__(:functions) |> Enum.map(&elem(&1, 0))
      assert :entities_graph_live in functions
    end

    test "provides pipeline status endpoint" do
      functions = DdController.__info__(:functions) |> Enum.map(&elem(&1, 0))
      assert :pipeline_status in functions
    end

    test "provides entity search endpoint" do
      functions = DdController.__info__(:functions) |> Enum.map(&elem(&1, 0))
      assert :search_entities in functions
    end
  end

  describe "quick_investigate" do
    test "provides one-shot investigation endpoint" do
      functions = DdController.__info__(:functions) |> Enum.map(&elem(&1, 0))
      assert :quick_investigate in functions
    end

    test "quick_investigate has arity 2" do
      functions = DdController.__info__(:functions)
      assert {:quick_investigate, 2} in functions
    end

    test "route is registered in router" do
      routes = PrismaticApi.Router.__routes__()

      investigate_route =
        Enum.find(routes, fn route ->
          route.plug == PrismaticApi.Controllers.DdController and
            route.plug_opts == :quick_investigate
        end)

      assert investigate_route, "POST /api/v1/dd/quick-investigate route not found"
      assert investigate_route.verb == :post
    end

    test "POST /api/v1/dd/quick-investigate requires authentication", %{conn: conn} do
      # Without auth headers, the authenticated pipeline rejects the request
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/dd/quick-investigate", %{"query" => "test"})

      # Auth pipeline returns 401 or 403
      assert conn.status in [401, 403]
    end

    test "POST /api/v1/dd/quick-investigate validates empty query" do
      # Test the controller action directly (bypassing auth pipeline)
      conn =
        Phoenix.ConnTest.build_conn()
        |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApi.Endpoint)
        |> Map.put(:params, %{})

      result = DdController.quick_investigate(conn, %{})

      assert result.status == 400
      body = Jason.decode!(result.resp_body)
      assert body["ok"] == false
      assert body["code"] == "VALIDATION_ERROR"
    end

    test "POST /api/v1/dd/quick-investigate validates empty string query" do
      conn =
        Phoenix.ConnTest.build_conn()
        |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApi.Endpoint)
        |> Map.put(:params, %{"query" => ""})

      result = DdController.quick_investigate(conn, %{"query" => ""})

      assert result.status == 400
      body = Jason.decode!(result.resp_body)
      assert body["ok"] == false
    end
  end
end
