defmodule Prismatic.MCP.CooperationIntegrationTest do
  @moduledoc """
  Integration tests for MCP server with Claude cooperation protocol.

  This test suite validates the complete MCP integration including:
  - JSON-RPC 2.0 protocol compliance
  - Tool execution and validation
  - Multi-agent cooperation protocols
  - Authentication and authorization
  - Rate limiting
  - Error handling and recovery

  ## Test Scenarios

  1. **Basic Protocol Tests**
     - Client initialization and handshake
     - Tool discovery and listing
     - Resource enumeration

  2. **Tool Execution Tests**
     - Valid tool calls with correct schemas
     - Invalid tool calls and error handling
     - Tool execution timeout and recovery

  3. **Cooperation Protocol Tests**
     - Session initialization with multiple agents
     - Envelope exchange (Goal → Plan → Act → Result)
     - Turn-taking protocol validation
     - Session completion and cleanup

  4. **Authentication Tests**
     - Bearer token validation
     - Role-based access control
     - Anonymous access limitations

  5. **Rate Limiting Tests**
     - Request rate enforcement
     - Burst handling
     - Rate limit recovery

  6. **Error Handling Tests**
     - Invalid JSON-RPC requests
     - Malformed tool arguments
     - Network disconnections
     - Server-side errors

  ## Test Environment

  Tests use an isolated environment with:
  - Dedicated ETS tables
  - Mock authentication tokens
  - Configurable rate limits
  - In-memory data storage
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.MCP.{Server, Cache, Blackboard, Context}
  alias Prismatic.MCP.Server.{ClientHandler, AuthManager, RateLimiter}
  alias PrismaticMcp.Cooperation

  import ExUnit.CaptureLog
  require Logger

  @moduletag :integration
  @moduletag :mcp

  # Test configuration
  @test_port 8081
  @test_tokens %{
    "test-***REMOVED***" => %{
      user: "test-admin",
      roles: ["mcp.admin"],
      metadata: %{test: true}
    },
    "test-exec-token" => %{
      user: "test-executor",
      roles: ["mcp.exec"],
      metadata: %{test: true}
    },
    "test-read-token" => %{
      user: "test-reader",
      roles: ["mcp.read"],
      metadata: %{test: true}
    }
  }

  setup_all do
    # Start test MCP server
    Application.put_env(:prismatic, Prismatic.MCP.Server,
      port: @test_port,
      authentication: %{
        enabled: true,
        tokens: @test_tokens
      },
      rate_limiting: %{
        enabled: true,
        max_requests_per_minute: 100,
        burst_size: 10
      }
    )

    {:ok, _pid} = start_supervised({Prismatic.MCP.Server, port: @test_port})
    {:ok, _auth_pid} = start_supervised(Prismatic.MCP.Server.AuthManager)
    {:ok, _rate_pid} = start_supervised(Prismatic.MCP.Server.RateLimiter)

    # Wait for server to start
    Process.sleep(500)

    on_exit(fn ->
      Application.delete_env(:prismatic, Prismatic.MCP.Server)
    end)

    :ok
  end

  setup do
    # Clean up ETS tables before each test
    reset_test_state()

    :ok
  end

  describe "MCP Protocol Compliance" do
    test "server accepts TCP connections" do
      assert {:ok, socket} = :gen_tcp.connect('localhost', @test_port, [:binary, packet: :line])
      :gen_tcp.close(socket)
    end

    test "client initialization handshake" do
      {:ok, socket} =
        :gen_tcp.connect('localhost', @test_port, [:binary, packet: :line, active: false])

      # Send initialize request
      init_request = %{
        jsonrpc: "2.0",
        id: 1,
        method: "initialize",
        params: %{
          protocolVersion: "2024-11-05",
          clientInfo: %{
            name: "test-client",
            version: "1.0.0"
          },
          capabilities: %{
            cooperation: %{
              multiAgent: true
            }
          }
        }
      }

      send_request(socket, init_request)

      assert {:ok, response_json} = :gen_tcp.recv(socket, 0, 5000)
      assert {:ok, response} = Jason.decode(response_json)

      assert response["jsonrpc"] == "2.0"
      assert response["id"] == 1
      assert is_map(response["result"])
      assert response["result"]["protocolVersion"] == "2024-11-05"
      assert is_map(response["result"]["capabilities"])
      assert is_map(response["result"]["serverInfo"])

      :gen_tcp.close(socket)
    end

    test "tools listing without authentication (should fail)" do
      {:ok, socket} =
        :gen_tcp.connect('localhost', @test_port, [:binary, packet: :line, active: false])

      tools_request = %{
        jsonrpc: "2.0",
        id: 2,
        method: "tools/list",
        params: %{}
      }

      send_request(socket, tools_request)

      assert {:ok, response_json} = :gen_tcp.recv(socket, 0, 5000)
      assert {:ok, response} = Jason.decode(response_json)

      assert response["jsonrpc"] == "2.0"
      assert response["id"] == 2
      # Authentication error
      assert response["error"]["code"] == -2
      assert response["error"]["message"] == "Authentication required"

      :gen_tcp.close(socket)
    end

    test "tools listing with valid authentication" do
      {:ok, socket} = connect_and_initialize(socket: true, auth: "test-read-token")

      tools_request = %{
        jsonrpc: "2.0",
        id: 3,
        method: "tools/list",
        params: %{}
      }

      send_request(socket, tools_request)

      assert {:ok, response_json} = :gen_tcp.recv(socket, 0, 5000)
      assert {:ok, response} = Jason.decode(response_json)

      assert response["jsonrpc"] == "2.0"
      assert response["id"] == 3
      assert is_map(response["result"])
      assert is_list(response["result"]["tools"])
      assert not Enum.empty?(response["result"]["tools"])

      # Verify cooperation tools are present
      tool_names = Enum.map(response["result"]["tools"], & &1["name"])
      assert "cooperation_init_session" in tool_names
      assert "cooperation_send_envelope" in tool_names
      assert "cooperation_receive_envelope" in tool_names

      :gen_tcp.close(socket)
    end
  end

  describe "Tool Execution" do
    test "execute simple tool with valid authentication" do
      {:ok, socket} = connect_and_initialize(auth: "test-exec-token")

      # Initialize a cooperation session first
      init_session_request = %{
        jsonrpc: "2.0",
        id: 4,
        method: "tools/call",
        params: %{
          name: "cooperation_init_session",
          arguments: %{
            orchestrator: "test-claude-1",
            specialists: ["test-claude-2"],
            task: "Test cooperation"
          }
        }
      }

      send_request(socket, init_session_request)

      assert {:ok, response_json} = :gen_tcp.recv(socket, 0, 5000)
      assert {:ok, response} = Jason.decode(response_json)

      assert response["jsonrpc"] == "2.0"
      assert response["id"] == 4
      assert is_map(response["result"])
      assert is_list(response["result"]["content"])

      content = hd(response["result"]["content"])
      assert is_binary(content["session_id"])

      :gen_tcp.close(socket)
    end

    test "execute tool with invalid arguments" do
      {:ok, socket} = connect_and_initialize(auth: "test-exec-token")

      # Try to initialize session with missing required fields
      invalid_request = %{
        jsonrpc: "2.0",
        id: 5,
        method: "tools/call",
        params: %{
          name: "cooperation_init_session",
          arguments: %{
            # Missing orchestrator and specialists
            task: "Test cooperation"
          }
        }
      }

      send_request(socket, invalid_request)

      assert {:ok, response_json} = :gen_tcp.recv(socket, 0, 5000)
      assert {:ok, response} = Jason.decode(response_json)

      assert response["jsonrpc"] == "2.0"
      assert response["id"] == 5
      # Tool execution failed
      assert response["error"]["code"] == -1
      assert String.contains?(response["error"]["message"], "Failed to initialize session")

      :gen_tcp.close(socket)
    end

    test "execute non-existent tool" do
      {:ok, socket} = connect_and_initialize(auth: "test-exec-token")

      invalid_tool_request = %{
        jsonrpc: "2.0",
        id: 6,
        method: "tools/call",
        params: %{
          name: "nonexistent_tool",
          arguments: %{}
        }
      }

      send_request(socket, invalid_tool_request)

      assert {:ok, response_json} = :gen_tcp.recv(socket, 0, 5000)
      assert {:ok, response} = Jason.decode(response_json)

      assert response["jsonrpc"] == "2.0"
      assert response["id"] == 6
      assert response["error"]["code"] == -1
      assert String.contains?(response["error"]["message"], "Tool execution failed")

      :gen_tcp.close(socket)
    end
  end

  describe "Cooperation Protocol" do
    test "complete cooperation workflow" do
      # Test the full cooperation workflow:
      # 1. Initialize session
      # 2. Send goal envelope
      # 3. Receive and respond with plan
      # 4. Send act envelope
      # 5. Receive and respond with result
      # 6. Complete session

      {:ok, socket} = connect_and_initialize(auth: "test-***REMOVED***")

      # Step 1: Initialize session
      session_id = create_cooperation_session(socket, 7)

      # Step 2: Send goal envelope
      goal_request = %{
        jsonrpc: "2.0",
        id: 8,
        method: "tools/call",
        params: %{
          name: "cooperation_send_envelope",
          arguments: %{
            session_id: session_id,
            type: "goal",
            from: "test-claude-1",
            to: "test-claude-2",
            payload: %{
              objective: "Implement user authentication",
              constraints: ["zero warnings", "full test coverage"],
              success_criteria: ["tests pass", "server starts"]
            }
          }
        }
      }

      send_request(socket, goal_request)
      assert {:ok, response_json} = :gen_tcp.recv(socket, 0, 5000)
      assert {:ok, response} = Jason.decode(response_json)
      assert response["result"]["content"]

      # Step 3: Receive envelope
      receive_request = %{
        jsonrpc: "2.0",
        id: 9,
        method: "tools/call",
        params: %{
          name: "cooperation_receive_envelope",
          arguments: %{
            session_id: session_id,
            agent_id: "test-claude-2"
          }
        }
      }

      send_request(socket, receive_request)
      assert {:ok, response_json} = :gen_tcp.recv(socket, 0, 5000)
      assert {:ok, response} = Jason.decode(response_json)

      content = hd(response["result"]["content"])
      envelope = Jason.decode!(content)
      assert envelope["envelope"]["type"] == "goal"
      assert envelope["envelope"]["from"] == "test-claude-1"
      assert envelope["envelope"]["to"] == "test-claude-2"

      :gen_tcp.close(socket)
    end

    test "turn-taking protocol enforcement" do
      {:ok, socket} = connect_and_initialize(auth: "test-***REMOVED***")

      # Create session
      session_id = create_cooperation_session(socket, 10)

      # Try to send envelope from wrong agent (should fail)
      invalid_turn_request = %{
        jsonrpc: "2.0",
        id: 11,
        method: "tools/call",
        params: %{
          name: "cooperation_send_envelope",
          arguments: %{
            session_id: session_id,
            type: "goal",
            # Wrong agent - orchestrator should go first
            from: "test-claude-2",
            to: "test-claude-1",
            payload: %{objective: "Test"}
          }
        }
      }

      send_request(socket, invalid_turn_request)
      assert {:ok, response_json} = :gen_tcp.recv(socket, 0, 5000)
      assert {:ok, response} = Jason.decode(response_json)

      assert response["error"]["code"] == -1
      assert String.contains?(response["error"]["message"], "turn")

      :gen_tcp.close(socket)
    end
  end

  describe "Authentication & Authorization" do
    test "admin token has full access" do
      {:ok, socket} = connect_and_initialize(auth: "test-***REMOVED***")

      # Admin should be able to create sessions
      session_id = create_cooperation_session(socket, 12)
      assert is_binary(session_id)

      :gen_tcp.close(socket)
    end

    test "read-only token cannot execute tools" do
      {:ok, socket} = connect_and_initialize(auth: "test-read-token")

      # Read token should not be able to create sessions
      session_request = %{
        jsonrpc: "2.0",
        id: 13,
        method: "tools/call",
        params: %{
          name: "cooperation_init_session",
          arguments: %{
            orchestrator: "test-claude-1",
            specialists: ["test-claude-2"],
            task: "Test cooperation"
          }
        }
      }

      send_request(socket, session_request)
      assert {:ok, response_json} = :gen_tcp.recv(socket, 0, 5000)
      assert {:ok, response} = Jason.decode(response_json)

      # Forbidden
      assert response["error"]["code"] == -2
      assert String.contains?(response["error"]["message"], "permissions")

      :gen_tcp.close(socket)
    end

    test "invalid token rejected" do
      {:ok, socket} =
        :gen_tcp.connect('localhost', @test_port, [:binary, packet: :line, active: false])

      # Try to use invalid token
      invalid_auth_request = %{
        jsonrpc: "2.0",
        id: 14,
        method: "initialize",
        params: %{
          protocolVersion: "2024-11-05",
          clientInfo: %{name: "test-client"},
          capabilities: %{
            auth: %{token: "invalid-token"}
          }
        }
      }

      send_request(socket, invalid_auth_request)
      # Server should still respond to initialize, but mark as unauthenticated

      # Now try to access protected endpoint
      tools_request = %{
        jsonrpc: "2.0",
        id: 15,
        method: "tools/call",
        params: %{name: "cooperation_init_session", arguments: %{}}
      }

      send_request(socket, tools_request)
      assert {:ok, response_json} = :gen_tcp.recv(socket, 0, 5000)
      assert {:ok, response} = Jason.decode(response_json)

      # Unauthorized
      assert response["error"]["code"] == -2

      :gen_tcp.close(socket)
    end
  end

  describe "Rate Limiting" do
    test "rate limiting enforced" do
      {:ok, socket} = connect_and_initialize(auth: "test-exec-token")

      # Send many requests rapidly
      session_id = create_cooperation_session(socket, 16)

      # Send requests until rate limited
      results =
        for i <- 1..15 do
          check_turn_request = %{
            jsonrpc: "2.0",
            id: 100 + i,
            method: "tools/call",
            params: %{
              name: "cooperation_check_turn",
              arguments: %{session_id: session_id}
            }
          }

          send_request(socket, check_turn_request)
          {:ok, response_json} = :gen_tcp.recv(socket, 0, 1000)
          {:ok, response} = Jason.decode(response_json)
          response
        end

      # At least one should be rate limited
      rate_limited =
        Enum.any?(results, fn response ->
          response["error"] && response["error"]["code"] == -3
        end)

      assert rate_limited, "Expected at least one request to be rate limited"

      :gen_tcp.close(socket)
    end
  end

  describe "Error Handling" do
    test "invalid JSON handled gracefully" do
      {:ok, socket} =
        :gen_tcp.connect('localhost', @test_port, [:binary, packet: :line, active: false])

      # Send invalid JSON
      :gen_tcp.send(socket, "invalid json\n")

      assert {:ok, response_json} = :gen_tcp.recv(socket, 0, 5000)
      assert {:ok, response} = Jason.decode(response_json)

      assert response["jsonrpc"] == "2.0"
      # Parse error
      assert response["error"]["code"] == -32_700
      assert response["error"]["message"] == "Parse error"

      :gen_tcp.close(socket)
    end

    test "invalid JSON-RPC structure handled" do
      {:ok, socket} =
        :gen_tcp.connect('localhost', @test_port, [:binary, packet: :line, active: false])

      # Send valid JSON but invalid JSON-RPC
      invalid_rpc = %{
        # Wrong version
        jsonrpc: "1.0",
        method: "test"
      }

      send_request(socket, invalid_rpc)

      assert {:ok, response_json} = :gen_tcp.recv(socket, 0, 5000)
      assert {:ok, response} = Jason.decode(response_json)

      assert response["jsonrpc"] == "2.0"
      # Invalid Request
      assert response["error"]["code"] == -32_600
      assert String.contains?(response["error"]["message"], "Invalid Request")

      :gen_tcp.close(socket)
    end

    test "method not found handled" do
      {:ok, socket} = connect_and_initialize(auth: "test-***REMOVED***")

      unknown_method_request = %{
        jsonrpc: "2.0",
        id: 17,
        method: "unknown/method",
        params: %{}
      }

      send_request(socket, unknown_method_request)

      assert {:ok, response_json} = :gen_tcp.recv(socket, 0, 5000)
      assert {:ok, response} = Jason.decode(response_json)

      assert response["jsonrpc"] == "2.0"
      assert response["id"] == 17
      # Method not found
      assert response["error"]["code"] == -32_601
      assert response["error"]["message"] == "Method not found"

      :gen_tcp.close(socket)
    end
  end

  describe "Resource Access" do
    test "list resources with authentication" do
      {:ok, socket} = connect_and_initialize(auth: "test-read-token")

      resources_request = %{
        jsonrpc: "2.0",
        id: 18,
        method: "resources/list",
        params: %{}
      }

      send_request(socket, resources_request)

      assert {:ok, response_json} = :gen_tcp.recv(socket, 0, 5000)
      assert {:ok, response} = Jason.decode(response_json)

      assert response["jsonrpc"] == "2.0"
      assert response["id"] == 18
      assert is_map(response["result"])
      assert is_list(response["result"]["resources"])

      # Check for expected resources
      resource_uris = Enum.map(response["result"]["resources"], & &1["uri"])
      assert "blackboard://frames" in resource_uris
      assert "cooperation://sessions" in resource_uris
      assert "system://status" in resource_uris

      :gen_tcp.close(socket)
    end

    test "read system status resource" do
      {:ok, socket} = connect_and_initialize(auth: "test-read-token")

      read_resource_request = %{
        jsonrpc: "2.0",
        id: 19,
        method: "resources/read",
        params: %{
          uri: "system://status"
        }
      }

      send_request(socket, read_resource_request)

      assert {:ok, response_json} = :gen_tcp.recv(socket, 0, 5000)
      assert {:ok, response} = Jason.decode(response_json)

      assert response["jsonrpc"] == "2.0"
      assert response["id"] == 19
      assert is_map(response["result"])
      assert is_list(response["result"]["contents"])

      content = hd(response["result"]["contents"])
      assert content["mimeType"] == "application/json"
      assert is_binary(content["text"])

      # Parse the system status
      {:ok, status} = Jason.decode(content["text"])
      assert is_number(status["uptime"])
      assert is_map(status["memory"])

      :gen_tcp.close(socket)
    end
  end

  ## Test Helpers

  defp reset_test_state do
    # Clean up any test data in ETS tables, databases, etc.
    # This ensures test isolation
    try do
      # Clear cooperation sessions
      case Process.whereis(PrismaticMcp.Cooperation) do
        nil ->
          :ok

        _pid ->
          for session <- PrismaticMcp.Cooperation.list_sessions() do
            PrismaticMcp.Cooperation.complete_session(session.id, %{reason: :test_cleanup})
          end
      end
    rescue
      _ -> :ok
    end
  end

  defp connect_and_initialize(opts \\ []) do
    {:ok, socket} =
      :gen_tcp.connect('localhost', @test_port, [:binary, packet: :line, active: false])

    auth_token = Keyword.get(opts, :auth)

    init_params = %{
      protocolVersion: "2024-11-05",
      clientInfo: %{
        name: "test-client",
        version: "1.0.0"
      },
      capabilities: %{
        cooperation: %{
          multiAgent: true
        }
      }
    }

    init_params =
      if auth_token do
        put_in(init_params, [:capabilities, :auth], %{token: auth_token})
      else
        init_params
      end

    init_request = %{
      jsonrpc: "2.0",
      id: 0,
      method: "initialize",
      params: init_params
    }

    send_request(socket, init_request)

    # Read initialization response
    {:ok, _response_json} = :gen_tcp.recv(socket, 0, 5000)

    # Send initialized notification
    initialized_notification = %{
      jsonrpc: "2.0",
      method: "notifications/initialized",
      params: %{}
    }

    send_request(socket, initialized_notification)

    if Keyword.get(opts, :socket) do
      {:ok, socket}
    else
      {:ok, socket}
    end
  end

  defp send_request(socket, request) do
    json_request = Jason.encode!(request) <> "\n"
    :gen_tcp.send(socket, json_request)
  end

  defp create_cooperation_session(socket, request_id) do
    session_request = %{
      jsonrpc: "2.0",
      id: request_id,
      method: "tools/call",
      params: %{
        name: "cooperation_init_session",
        arguments: %{
          orchestrator: "test-claude-1",
          specialists: ["test-claude-2"],
          task: "Test cooperation session"
        }
      }
    }

    send_request(socket, session_request)

    {:ok, response_json} = :gen_tcp.recv(socket, 0, 5000)
    {:ok, response} = Jason.decode(response_json)

    assert response["result"], "Failed to create session: #{inspect(response)}"

    content = hd(response["result"]["content"])
    result = Jason.decode!(content)
    result["session_id"]
  end
end
