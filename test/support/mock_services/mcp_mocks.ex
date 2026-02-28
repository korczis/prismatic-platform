defmodule PrismaticPlatform.MockServices.MCPMocks do
  @moduledoc """
  MCP (Model Context Protocol) server mock services for E2E testing.

  Provides realistic mock responses for:
  - Prismatic MCP (Blackboard, agent coordination)
  - GitHub MCP (repository, issues, PRs)
  - PostgreSQL MCP (database queries)
  - Memory MCP (persistent knowledge base)

  ## Features

  - **JSON-RPC protocol** - Matches MCP specification
  - **Tool execution** - Mock tool calls with realistic responses
  - **Server lifecycle** - Start/stop, health checks
  - **Request tracking** - Verify MCP tool calls

  ## Usage

  ```elixir
  # Configure Prismatic MCP mock
  MCPMocks.configure_prismatic_mcp(
    scenario: :success,
    tools: ["blackboard.get", "blackboard.put"],
    latency_ms: 50
  )

  # Make MCP request
  {:ok, response} = MCPMocks.prismatic_mcp_call("blackboard.get", %{
    frame: "test_frame",
    key: "test_key"
  })

  # Verify request
  requests = MCPMocks.prismatic_mcp_requests()
  assert length(requests) == 1
  ```
  """

  alias PrismaticPlatform.MockServices

  ## Prismatic MCP Mocks

  @doc """
  Configures Prismatic MCP mock.

  ## Options

  - `:scenario` - Response scenario (default: `:success`)
  - `:latency_ms` - Response latency
  - `:tools` - Available tools list
  - `:custom_data` - Custom response data
  """
  def configure_prismatic_mcp(opts \\ []) do
    scenario = Keyword.get(opts, :scenario, :success)
    latency_ms = Keyword.get(opts, :latency_ms, 0)
    tools = Keyword.get(opts, :tools)

    response_data =
      if tools do
        %{
          jsonrpc: "2.0",
          id: 1,
          result: %{
            tools:
              Enum.map(tools, fn tool_name ->
                %{
                  name: tool_name,
                  description: "Mock tool: #{tool_name}",
                  inputSchema: %{
                    type: "object",
                    properties: %{}
                  }
                }
              end)
          }
        }
      end

    MockServices.configure(:prismatic_mcp,
      scenario: scenario,
      latency_ms: latency_ms,
      response_data: response_data,
      headers: [{"content-type", "application/json"}]
    )
  end

  @doc "Simulates Prismatic MCP tools/list"
  def prismatic_mcp_list_tools(opts \\ []) do
    MockServices.request(:prismatic_mcp, "/mcp/tools/list", %{}, opts)
  end

  @doc "Simulates Prismatic MCP tools/call"
  def prismatic_mcp_call(tool_name, params, opts \\ []) do
    response_data = generate_tool_response(tool_name, params)

    MockServices.request(:prismatic_mcp, "/mcp/tools/call",
      %{name: tool_name, arguments: params},
      Keyword.put(opts, :response_data, response_data)
    )
  end

  @doc "Gets all Prismatic MCP requests"
  def prismatic_mcp_requests do
    MockServices.get_requests(:prismatic_mcp)
  end

  ## GitHub MCP Mocks

  @doc """
  Configures GitHub MCP mock.

  ## Options

  - `:scenario` - Response scenario (default: `:success`)
  - `:latency_ms` - Response latency
  - `:tools` - Available tools list
  """
  def configure_github_mcp(opts \\ []) do
    scenario = Keyword.get(opts, :scenario, :success)
    latency_ms = Keyword.get(opts, :latency_ms, 0)

    MockServices.configure(:github_mcp,
      scenario: scenario,
      latency_ms: latency_ms,
      headers: [{"content-type", "application/json"}]
    )
  end

  @doc "Simulates GitHub MCP create_issue"
  def github_mcp_create_issue(repo, title, body, opts \\ []) do
    response_data = %{
      jsonrpc: "2.0",
      id: 1,
      result: %{
        issue: %{
          id: :rand.uniform(1_000_000),
          number: :rand.uniform(1000),
          title: title,
          body: body,
          state: "open",
          html_url: "https://github.com/#{repo}/issues/#{:rand.uniform(1000)}"
        }
      }
    }

    MockServices.request(
      :github_mcp,
      "/mcp/tools/call",
      %{name: "github.create_issue", arguments: %{repo: repo, title: title, body: body}},
      Keyword.put(opts, :response_data, response_data)
    )
  end

  @doc "Gets all GitHub MCP requests"
  def github_mcp_requests do
    MockServices.get_requests(:github_mcp)
  end

  ## PostgreSQL MCP Mocks

  @doc """
  Configures PostgreSQL MCP mock.

  ## Options

  - `:scenario` - Response scenario (default: `:success`)
  - `:latency_ms` - Response latency
  - `:query_results` - Custom query results
  """
  def configure_postgres_mcp(opts \\ []) do
    scenario = Keyword.get(opts, :scenario, :success)
    latency_ms = Keyword.get(opts, :latency_ms, 0)

    MockServices.configure(:postgres_mcp,
      scenario: scenario,
      latency_ms: latency_ms,
      headers: [{"content-type", "application/json"}]
    )
  end

  @doc "Simulates PostgreSQL MCP query"
  def postgres_mcp_query(sql, params \\ [], opts \\ []) do
    response_data = %{
      jsonrpc: "2.0",
      id: 1,
      result: %{
        rows: [
          %{id: 1, name: "Test Record", created_at: DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second))}
        ],
        rowCount: 1,
        fields: [
          %{name: "id", type: "int4"},
          %{name: "name", type: "text"},
          %{name: "created_at", type: "timestamptz"}
        ]
      }
    }

    MockServices.request(
      :postgres_mcp,
      "/mcp/tools/call",
      %{name: "postgres.query", arguments: %{sql: sql, params: params}},
      Keyword.put(opts, :response_data, response_data)
    )
  end

  @doc "Gets all PostgreSQL MCP requests"
  def postgres_mcp_requests do
    MockServices.get_requests(:postgres_mcp)
  end

  ## Memory MCP Mocks

  @doc """
  Configures Memory MCP mock.

  ## Options

  - `:scenario` - Response scenario (default: `:success`)
  - `:latency_ms` - Response latency
  - `:memories` - Custom memory data
  """
  def configure_memory_mcp(opts \\ []) do
    scenario = Keyword.get(opts, :scenario, :success)
    latency_ms = Keyword.get(opts, :latency_ms, 0)

    MockServices.configure(:memory_mcp,
      scenario: scenario,
      latency_ms: latency_ms,
      headers: [{"content-type", "application/json"}]
    )
  end

  @doc "Simulates Memory MCP store"
  def memory_mcp_store(content, metadata \\ %{}, opts \\ []) do
    response_data = %{
      jsonrpc: "2.0",
      id: 1,
      result: %{
        memory: %{
          id: "mem-#{:rand.uniform(1_000_000)}",
          content: content,
          metadata: metadata,
          embedding: List.duplicate(0.5, 1536),
          created_at: DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second))
        }
      }
    }

    MockServices.request(
      :memory_mcp,
      "/mcp/tools/call",
      %{name: "memory.store", arguments: %{content: content, metadata: metadata}},
      Keyword.put(opts, :response_data, response_data)
    )
  end

  @doc "Simulates Memory MCP search"
  def memory_mcp_search(query, opts \\ []) do
    response_data = %{
      jsonrpc: "2.0",
      id: 1,
      result: %{
        memories: [
          %{
            id: "mem-#{:rand.uniform(1_000_000)}",
            content: "Mock memory matching: #{query}",
            similarity: 0.85,
            metadata: %{},
            created_at: DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second))
          }
        ]
      }
    }

    MockServices.request(
      :memory_mcp,
      "/mcp/tools/call",
      %{name: "memory.search", arguments: %{query: query}},
      Keyword.put(opts, :response_data, response_data)
    )
  end

  @doc "Gets all Memory MCP requests"
  def memory_mcp_requests do
    MockServices.get_requests(:memory_mcp)
  end

  ## Bulk Configuration

  @doc """
  Configures all MCP mocks with the same scenario.

  ## Examples

      MCPMocks.configure_all_mcp(scenario: :success, latency_ms: 50)
  """
  def configure_all_mcp(opts \\ []) do
    configure_prismatic_mcp(opts)
    configure_github_mcp(opts)
    configure_postgres_mcp(opts)
    configure_memory_mcp(opts)
  end

  @doc """
  Clears all MCP request logs.
  """
  def clear_all_mcp_requests do
    MockServices.clear_requests(:prismatic_mcp)
    MockServices.clear_requests(:github_mcp)
    MockServices.clear_requests(:postgres_mcp)
    MockServices.clear_requests(:memory_mcp)
  end

  ## Private Helpers

  defp generate_tool_response("blackboard.get", %{frame: frame, key: key}) do
    %{
      jsonrpc: "2.0",
      id: 1,
      result: %{
        frame: frame,
        key: key,
        value: %{
          mock: "data",
          timestamp: DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second))
        },
        metadata: %{
          created_at: DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second)),
          ttl: 3600
        }
      }
    }
  end

  defp generate_tool_response("blackboard.put", %{frame: frame, key: key, value: value}) do
    %{
      jsonrpc: "2.0",
      id: 1,
      result: %{
        operation: "put",
        frame: frame,
        key: key,
        value: value,
        stored: true
      }
    }
  end

  defp generate_tool_response("blackboard.query", %{frame: frame}) do
    %{
      jsonrpc: "2.0",
      id: 1,
      result: %{
        entries: [
          %{
            key: "#{frame}_key_1",
            value: %{data: "Mock entry 1"},
            metadata: %{created_at: DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second))}
          }
        ],
        total: 1,
        frame: frame
      }
    }
  end

  defp generate_tool_response(tool_name, _params) do
    %{
      jsonrpc: "2.0",
      id: 1,
      result: %{
        tool: tool_name,
        success: true,
        message: "Mock response for #{tool_name}"
      }
    }
  end
end
