defmodule Prismatic.MCP.ServerMock do
  @moduledoc """
  Mock MCP server for testing MCP LiveView components.
  Provides consistent mock responses for test environment.
  """

  @doc "Mock handle_request implementation"
  def handle_request(%{method: method, params: params} = _request) do
    case method do
      "tools/list" ->
        %{
          "result" => %{
            "tools" => [
              %{
                "name" => "test_tool",
                "description" => "Test tool for mock testing",
                "inputSchema" => %{
                  "type" => "object",
                  "properties" => %{
                    "input" => %{"type" => "string", "description" => "Test input"}
                  }
                }
              }
            ]
          }
        }

      "tools/call" ->
        tool_name = get_in(params, ["name"])

        {:ok,
         %{
           content: [
             %{
               type: "text",
               text: "Mock result for tool: #{tool_name}"
             }
           ]
         }}

      "ping" ->
        {:ok, %{status: "pong"}}

      _ ->
        {:error,
         %{
           code: -32_601,
           message: "Method not found: #{method}"
         }}
    end
  end

  @doc "Mock server status"
  def status do
    %{
      status: :healthy,
      uptime: 3600,
      tools_count: 5,
      last_ping: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  @doc "Mock server health check"
  def health_check do
    {:ok, :healthy}
  end
end

defmodule Prismatic.MCP.Tools.BlackboardMock do
  @moduledoc """
  Mock Blackboard tools for testing MCP Blackboard LiveView components.
  Provides realistic mock responses for Blackboard operations.
  """

  @doc "Mock execute_tool implementation for Blackboard operations"
  def execute_tool(tool_name, params \\ %{}) do
    case tool_name do
      "blackboard.list_frames" ->
        {:ok,
         %{
           success: true,
           data: %{
             frames: ["test_frame", "agents", "tasks", "coordination"],
             count: 4
           }
         }}

      "blackboard.query" ->
        frame = Map.get(params, "frame", "test_frame")
        limit = Map.get(params, "limit", 10)

        {:ok,
         %{
           success: true,
           data: %{
             entries: generate_mock_entries(frame, limit),
             total: limit,
             frame: frame
           }
         }}

      "blackboard.get" ->
        frame = Map.get(params, "frame")
        key = Map.get(params, "key")

        {:ok,
         %{
           success: true,
           data: %{
             frame: frame,
             key: key,
             value: %{
               mock: "data",
               timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
             },
             metadata: %{created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)}
           }
         }}

      "blackboard.put" ->
        {:ok,
         %{
           success: true,
           data: %{
             operation: "put",
             frame: Map.get(params, "frame"),
             key: Map.get(params, "key"),
             stored: true
           }
         }}

      "blackboard.delete" ->
        {:ok,
         %{
           success: true,
           data: %{
             operation: "delete",
             frame: Map.get(params, "frame"),
             key: Map.get(params, "key"),
             deleted: true
           }
         }}

      "blackboard.clear_frame" ->
        {:ok,
         %{
           success: true,
           data: %{
             operation: "clear_frame",
             frame: Map.get(params, "frame"),
             cleared_entries: 5
           }
         }}

      "blackboard.stats" ->
        {:ok,
         %{
           success: true,
           data: %{
             total_entries: 150,
             total_frames: 8,
             memory_usage: "2.5 MB",
             uptime_seconds: 7200,
             operations_per_second: 45.2
           }
         }}

      "blackboard.frame_stats" ->
        frame = Map.get(params, "frame", "unknown")

        {:ok,
         %{
           success: true,
           data: %{
             frame: frame,
             entry_count: 25,
             memory_usage: "512 KB",
             last_updated: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
             avg_ttl_seconds: 3600
           }
         }}

      _ ->
        {:error,
         %{
           success: false,
           error: %{
             code: "UNKNOWN_TOOL",
             message: "Unknown Blackboard tool: #{tool_name}"
           }
         }}
    end
  end

  @doc "Mock tool_definitions for Blackboard tools"
  def tool_definitions do
    [
      %{
        "name" => "blackboard.list_frames",
        "description" => "List all available Blackboard frames",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{}
        }
      },
      %{
        "name" => "blackboard.query",
        "description" => "Query entries from a Blackboard frame",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "frame" => %{"type" => "string"},
            "limit" => %{"type" => "integer", "default" => 10}
          },
          "required" => ["frame"]
        }
      },
      %{
        "name" => "blackboard.get",
        "description" => "Get a specific entry from Blackboard",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "frame" => %{"type" => "string"},
            "key" => %{"type" => "string"}
          },
          "required" => ["frame", "key"]
        }
      }
    ]
  end

  # Helper function to generate realistic mock entries
  defp generate_mock_entries(frame, limit) do
    Enum.map(1..limit, fn i ->
      %{
        key: "#{frame}_key_#{i}",
        value: %{
          id: i,
          type: frame,
          data: "Mock data for #{frame}",
          confidence: 0.8 + i * 0.02
        },
        metadata: %{
          created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
          ttl: 3600,
          source: "mock_generator"
        }
      }
    end)
  end
end
