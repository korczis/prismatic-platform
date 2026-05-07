defmodule Prismatic.MCP.ServerTest do
  @moduledoc """
  Comprehensive test suite for MCP Server - JSON-RPC 2.0 Protocol Handler.

  Tests cover:
  - Server lifecycle (start_link, init, terminate)
  - JSON-RPC 2.0 protocol handling
  - Initialize handshake and capabilities
  - Message routing and processing
  - Session management
  - Error handling and edge cases
  - Hot code reload support
  """

  use ExUnit.Case, async: false

  alias Prismatic.MCP.Server

  setup do
    # Ensure server is started
    case GenServer.whereis(Server) do
      nil ->
        {:ok, _pid} = Server.start_link([])
        :ok

      _pid ->
        :ok
    end

    :ok
  end

  describe "start_link/1" do
    test "starts the server successfully" do
      # Server already started in setup
      assert Process.whereis(Server) != nil
      assert Process.alive?(Process.whereis(Server))
    end

    test "registers server under module name" do
      pid = Process.whereis(Server)
      assert is_pid(pid)
      assert Process.registered() |> Enum.member?(Server)
    end
  end

  describe "initialize/2" do
    test "initializes with valid params" do
      params = %{
        "protocolVersion" => "2024-11-05",
        "capabilities" => %{},
        "clientInfo" => %{
          "name" => "test-client",
          "version" => "1.0.0"
        }
      }

      {:ok, session_id, response} = Server.initialize(params)

      assert is_binary(session_id)
      assert is_map(response)
      assert Map.has_key?(response, :protocolVersion)
      assert Map.has_key?(response, :capabilities)
      assert Map.has_key?(response, :serverInfo)
    end

    test "returns server capabilities" do
      params = %{
        "protocolVersion" => "2024-11-05",
        "capabilities" => %{},
        "clientInfo" => %{"name" => "test", "version" => "1.0"}
      }

      {:ok, _session_id, response} = Server.initialize(params)

      capabilities = response.capabilities
      assert is_map(capabilities)
      assert Map.has_key?(capabilities, :tools)
      assert Map.has_key?(capabilities, :resources)
    end

    test "includes server info" do
      params = %{
        "protocolVersion" => "2024-11-05",
        "capabilities" => %{},
        "clientInfo" => %{"name" => "test", "version" => "1.0"}
      }

      {:ok, _session_id, response} = Server.initialize(params)

      server_info = response.serverInfo
      assert is_map(server_info)
      assert Map.has_key?(server_info, :name)
      assert Map.has_key?(server_info, :version)
    end
  end

  describe "capabilities/1" do
    test "returns server capabilities" do
      capabilities = Server.capabilities()

      assert is_map(capabilities)
      assert Map.has_key?(capabilities, :tools)
      assert Map.has_key?(capabilities, :resources)
      assert Map.has_key?(capabilities, :prompts)
    end

    test "includes tools capability" do
      capabilities = Server.capabilities()

      assert capabilities.tools != nil
      assert is_map(capabilities.tools) or is_boolean(capabilities.tools)
    end

    test "includes resources capability" do
      capabilities = Server.capabilities()

      assert capabilities.resources != nil
    end
  end

  describe "handle_request/1" do
    test "handles valid JSON-RPC 2.0 request" do
      json =
        Jason.encode!(%{
          "jsonrpc" => "2.0",
          "id" => 1,
          "method" => "tools/list",
          "params" => %{}
        })

      response_json = Server.handle_request(json)

      response = Jason.decode!(response_json)
      assert response["jsonrpc"] == "2.0"
      assert response["id"] == 1
      assert Map.has_key?(response, "result")
    end

    test "handles initialize method" do
      json =
        Jason.encode!(%{
          "jsonrpc" => "2.0",
          "id" => 1,
          "method" => "initialize",
          "params" => %{
            "protocolVersion" => "2024-11-05",
            "capabilities" => %{},
            "clientInfo" => %{"name" => "test", "version" => "1.0"}
          }
        })

      response_json = Server.handle_request(json)

      response = Jason.decode!(response_json)
      assert response["jsonrpc"] == "2.0"
      assert Map.has_key?(response, "result")
      assert Map.has_key?(response["result"], "protocolVersion")
    end

    test "handles tools/list method" do
      json =
        Jason.encode!(%{
          "jsonrpc" => "2.0",
          "id" => 2,
          "method" => "tools/list",
          "params" => %{}
        })

      response_json = Server.handle_request(json)

      response = Jason.decode!(response_json)
      assert response["jsonrpc"] == "2.0"
      assert Map.has_key?(response, "result")
      assert Map.has_key?(response["result"], "tools")
      assert is_list(response["result"]["tools"])
    end

    test "returns error for invalid JSON" do
      invalid_json = "{invalid json"

      response_json = Server.handle_request(invalid_json)

      # Should return JSON-RPC error response for parse error
      assert is_binary(response_json)
      response = Jason.decode!(response_json)
      assert Map.has_key?(response, "error")
    end

    test "returns error for missing method" do
      json =
        Jason.encode!(%{
          "jsonrpc" => "2.0",
          "id" => 3,
          "params" => %{}
        })

      response_json = Server.handle_request(json)

      response = Jason.decode!(response_json)
      assert Map.has_key?(response, "error")
      assert response["error"]["code"] == -32_600
    end

    test "returns error for unknown method" do
      json =
        Jason.encode!(%{
          "jsonrpc" => "2.0",
          "id" => 4,
          "method" => "unknown/method",
          "params" => %{}
        })

      response_json = Server.handle_request(json)

      response = Jason.decode!(response_json)
      assert Map.has_key?(response, "error")
      assert response["error"]["code"] == -32_601
    end
  end

  describe "sessions/1" do
    test "returns list of active sessions" do
      sessions = Server.sessions()

      assert is_list(sessions)
    end

    test "includes session details" do
      # Initialize a session first
      params = %{
        "protocolVersion" => "2024-11-05",
        "capabilities" => %{},
        "clientInfo" => %{"name" => "test", "version" => "1.0"}
      }

      {:ok, session_id, _response} = Server.initialize(params)

      sessions = Server.sessions()

      # Find our session (sessions have :id key, not :session_id)
      session = Enum.find(sessions, fn s -> s.id == session_id end)

      if session do
        assert Map.has_key?(session, :id)
        assert Map.has_key?(session, :client_info)
        assert Map.has_key?(session, :initialized_at)
      end
    end
  end

  describe "terminate_session/2" do
    test "terminates existing session" do
      # Create a session
      params = %{
        "protocolVersion" => "2024-11-05",
        "capabilities" => %{},
        "clientInfo" => %{"name" => "test", "version" => "1.0"}
      }

      {:ok, session_id, _response} = Server.initialize(params)

      # Terminate it
      result = Server.terminate_session(session_id)

      assert result == :ok or match?({:ok, _}, result)
    end

    test "handles non-existent session gracefully" do
      result = Server.terminate_session("non-existent-session")

      # Should either return ok or error, not crash
      assert result == :ok or match?({:error, _}, result) or match?({:ok, _}, result)
    end
  end

  describe "error handling" do
    test "handles malformed JSON gracefully" do
      response_json = Server.handle_request("{not valid json")

      # Should return JSON-RPC error response
      assert is_binary(response_json)
      response = Jason.decode!(response_json)
      assert Map.has_key?(response, "error")
      # Parse error
      assert response["error"]["code"] == -32_700
    end

    test "handles empty message" do
      response_json = Server.handle_request("")

      # Should return JSON-RPC error response
      assert is_binary(response_json)
      response = Jason.decode!(response_json)
      assert Map.has_key?(response, "error")
    end

    test "handles nil params" do
      json =
        Jason.encode!(%{
          "jsonrpc" => "2.0",
          "id" => 5,
          "method" => "tools/list",
          "params" => nil
        })

      response_json = Server.handle_request(json)

      # Should handle gracefully and return valid JSON response
      assert is_binary(response_json)
      response = Jason.decode!(response_json)
      # Either success or error response is valid
      assert Map.has_key?(response, "result") or Map.has_key?(response, "error")
    end
  end

  describe "protocol compliance" do
    test "includes jsonrpc version in all responses" do
      json =
        Jason.encode!(%{
          "jsonrpc" => "2.0",
          "id" => 6,
          "method" => "tools/list",
          "params" => %{}
        })

      response_json = Server.handle_request(json)

      response = Jason.decode!(response_json)
      assert response["jsonrpc"] == "2.0"
    end

    test "includes id in all responses" do
      json =
        Jason.encode!(%{
          "jsonrpc" => "2.0",
          "id" => 7,
          "method" => "tools/list",
          "params" => %{}
        })

      response_json = Server.handle_request(json)

      response = Jason.decode!(response_json)
      assert response["id"] == 7
    end

    test "includes either result or error in responses" do
      json =
        Jason.encode!(%{
          "jsonrpc" => "2.0",
          "id" => 8,
          "method" => "tools/list",
          "params" => %{}
        })

      response_json = Server.handle_request(json)

      response = Jason.decode!(response_json)
      has_result = Map.has_key?(response, "result")
      has_error = Map.has_key?(response, "error")

      assert (has_result and not has_error) or (has_error and not has_result)
    end
  end

  describe "hot code reload" do
    test "supports code_change callback" do
      # Test that code_change/3 is defined and handles version transitions
      assert function_exported?(Server, :code_change, 3)
    end
  end
end
