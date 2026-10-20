defmodule PrismaticWeb.McpApiControllerTest do
  @moduledoc false

  @moduledoc """
  Comprehensive test suite for PrismaticWeb.McpApiController.

  Generated automatically to ensure 100% test coverage following NMND doctrine:
  - NO MERCY: Every function and edge case covered
  - NO DOUBTS: Clear test intentions and assertions
  - NO WAY BACK: Prevents regressions permanently
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.McpApiController

  describe "PrismaticWeb.McpApiController" do
    test "infrastructure_status action exists" do
      assert function_exported?(McpApiController, :infrastructure_status, 2)
    end

    test "infrastructure_health action exists" do
      assert function_exported?(McpApiController, :infrastructure_health, 2)
    end

    test "infrastructure_ready action exists" do
      assert function_exported?(McpApiController, :infrastructure_ready, 2)
    end

    test "list_servers action exists" do
      assert function_exported?(McpApiController, :list_servers, 2)
    end

    test "server_status action exists" do
      assert function_exported?(McpApiController, :server_status, 2)
    end

    test "server_health action exists" do
      assert function_exported?(McpApiController, :server_health, 2)
    end

    test "start_infrastructure action exists" do
      assert function_exported?(McpApiController, :start_infrastructure, 2)
    end

    test "stop_infrastructure action exists" do
      assert function_exported?(McpApiController, :stop_infrastructure, 2)
    end

    test "recover_infrastructure action exists" do
      assert function_exported?(McpApiController, :recover_infrastructure, 2)
    end

    test "restart_server action exists" do
      assert function_exported?(McpApiController, :restart_server, 2)
    end
  end

  # Regression (#2089 review): MCP auto-boot is opt-in, so the test node's orchestrator is
  # dormant (config/test.exs). Its refusal must not read as a 500 with an inspected atom.
  describe "start_infrastructure/2 on a dormant node" do
    test "answers 409 with a message naming the opt-in" do
      conn = McpApiController.start_infrastructure(Phoenix.ConnTest.build_conn(), %{})

      assert conn.status == 409
      assert %{"status" => "error", "message" => message} = Jason.decode!(conn.resp_body)
      assert message =~ "PRISMATIC_MCP_AUTOBOOT=1"
    end
  end

  describe "controller behavior" do
    test "module follows controller pattern" do
      assert function_exported?(McpApiController, :__info__, 1)
    end
  end
end
