defmodule Prismatic.MCP.Tools.SessionContext do
  @moduledoc """
  MCP Tools for Session Context Operations.

  NOTE: This module has compile-time warnings for PrismaticClaude modules
  because prismatic_mcp compiles before prismatic_claude in the umbrella.
  These modules are available at runtime - use module_available?/1 checks.

  Provides Model Context Protocol (MCP) tools for session context management,
  including automatic debrief generation, session loading, and analytics.

  ## Overview

  This module bridges the session context system with MCP, enabling Claude Code
  instances to automatically load context at session start and generate debriefs.

  ## Tool Categories

  ### Debrief Tools
  - `session.debrief` - Generate automatic session debrief
  - `session.startup_message` - Get formatted startup message
  - `session.platform_status` - Get current platform status

  ### Context Tools
  - `session.load_latest` - Load most recent session context
  - `session.load` - Load specific session by ID
  - `session.save` - Save current session context
  - `session.search` - Search across sessions

  ### Analytics Tools
  - `session.analytics` - Get session analytics metrics
  - `session.compression_stats` - Get compression statistics

  ## Examples

      # Via MCP JSON-RPC
      {
        "jsonrpc": "2.0",
        "method": "tools/call",
        "params": {
          "name": "session.debrief",
          "arguments": {}
        }
      }

      # Via direct call
      {:ok, result} = SessionContext.execute_tool("session.debrief", %{})

  """

  require Logger

  @vsn "1.0.0"

  # ===========================================================================
  # Tool Definitions
  # ===========================================================================

  @doc """
  Returns the list of available session context tools with their schemas.
  """
  @spec list_tools() :: [map()]
  def list_tools do
    [
      # Debrief Tools
      %{
        name: "session.debrief",
        description:
          "Generate automatic session debrief with achievements, platform state, and next steps",
        inputSchema: %{
          type: "object",
          properties: %{
            session_id: %{
              type: "string",
              description: "Specific session ID to debrief (default: latest)"
            },
            include_platform_state: %{
              type: "boolean",
              description: "Include live platform metrics (default: true)",
              default: true
            },
            max_next_steps: %{
              type: "integer",
              description: "Maximum number of recommendations (default: 5)",
              default: 5
            }
          },
          required: []
        }
      },
      %{
        name: "session.startup_message",
        description: "Get formatted startup message for session initialization",
        inputSchema: %{
          type: "object",
          properties: %{
            session_id: %{
              type: "string",
              description: "Specific session ID (default: latest)"
            }
          },
          required: []
        }
      },
      %{
        name: "session.platform_status",
        description:
          "Get current platform status including quality score, agent count, and git status",
        inputSchema: %{
          type: "object",
          properties: %{},
          required: []
        }
      },

      # Context Tools
      %{
        name: "session.load_latest",
        description: "Load the most recent session context",
        inputSchema: %{
          type: "object",
          properties: %{
            include_metadata: %{
              type: "boolean",
              description: "Include metadata in response (default: true)",
              default: true
            }
          },
          required: []
        }
      },
      %{
        name: "session.load",
        description: "Load a specific session context by ID",
        inputSchema: %{
          type: "object",
          properties: %{
            session_id: %{
              type: "string",
              description: "Session ID to load"
            }
          },
          required: ["session_id"]
        }
      },
      %{
        name: "session.save",
        description: "Save current session context",
        inputSchema: %{
          type: "object",
          properties: %{
            session_id: %{
              type: "string",
              description: "Session ID for the new context"
            },
            content: %{
              type: "string",
              description: "Markdown content to save"
            },
            extract_patterns: %{
              type: "boolean",
              description: "Extract patterns for mycelial propagation (default: true)",
              default: true
            }
          },
          required: ["session_id", "content"]
        }
      },
      %{
        name: "session.list",
        description: "List available session contexts",
        inputSchema: %{
          type: "object",
          properties: %{
            limit: %{
              type: "integer",
              description: "Maximum sessions to return (default: 50)",
              default: 50
            },
            level: %{
              type: "integer",
              description: "Filter by compression level (1-4)",
              minimum: 1,
              maximum: 4
            }
          },
          required: []
        }
      },
      %{
        name: "session.search",
        description: "Search sessions by pattern",
        inputSchema: %{
          type: "object",
          properties: %{
            pattern: %{
              type: "string",
              description: "Search pattern (regex supported)"
            },
            search_in: %{
              type: "string",
              enum: ["title", "content", "decisions", "files"],
              description: "Where to search (default: title)",
              default: "title"
            },
            limit: %{
              type: "integer",
              description: "Maximum results (default: 20)",
              default: 20
            }
          },
          required: ["pattern"]
        }
      },

      # Analytics Tools
      %{
        name: "session.analytics",
        description: "Get session analytics and metrics",
        inputSchema: %{
          type: "object",
          properties: %{
            timeframe: %{
              type: "string",
              enum: ["day", "week", "month", "all"],
              description: "Timeframe for analytics (default: week)",
              default: "week"
            }
          },
          required: []
        }
      },
      %{
        name: "session.compression_stats",
        description: "Get compression pipeline statistics",
        inputSchema: %{
          type: "object",
          properties: %{},
          required: []
        }
      }
    ]
  end

  # ===========================================================================
  # Tool Execution
  # ===========================================================================

  @doc """
  Execute a session context tool with the given arguments.
  """
  @spec execute_tool(String.t(), map()) :: {:ok, map()} | {:error, map()}
  def execute_tool(tool_name, args \\ %{}) do
    start_time = System.monotonic_time(:microsecond)

    result =
      case tool_name do
        "session.debrief" -> execute_debrief(args)
        "session.startup_message" -> execute_startup_message(args)
        "session.platform_status" -> execute_platform_status(args)
        "session.load_latest" -> execute_load_latest(args)
        "session.load" -> execute_load(args)
        "session.save" -> execute_save(args)
        "session.list" -> execute_list(args)
        "session.search" -> execute_search(args)
        "session.analytics" -> execute_analytics(args)
        "session.compression_stats" -> execute_compression_stats(args)
        _ -> {:error, error_response("INVALID_TOOL", "Unknown tool: #{tool_name}")}
      end

    end_time = System.monotonic_time(:microsecond)
    execution_time_ms = (end_time - start_time) / 1000

    wrap_response(result, tool_name, execution_time_ms)
  end

  # ===========================================================================
  # Debrief Tool Implementations
  # ===========================================================================

  defp execute_debrief(args) do
    if not module_available?(debrief_module()) do
      {:error,
       error_response("MODULE_NOT_AVAILABLE", "PrismaticClaude.SessionContext.Debrief not loaded")}
    else
      opts =
        [
          session_id: Map.get(args, "session_id"),
          include_platform_state: Map.get(args, "include_platform_state", true),
          max_next_steps: Map.get(args, "max_next_steps", 5)
        ]
        |> Enum.reject(fn {_k, v} -> is_nil(v) end)

      case debrief_module().generate(opts) do
        {:ok, debrief} ->
          {:ok,
           %{
             "session_id" => debrief.session_id,
             "summary" => debrief.summary,
             "achievements" => debrief.achievements,
             "platform_state" => map_to_string_keys(debrief.platform_state),
             "next_steps" => debrief.next_steps,
             "generated_at" => DateTime.to_iso8601(debrief.generated_at)
           }}

        {:error, reason} ->
          {:error,
           error_response("DEBRIEF_FAILED", "Failed to generate debrief: #{inspect(reason)}")}
      end
    end
  end

  defp execute_startup_message(args) do
    opts =
      if session_id = Map.get(args, "session_id") do
        [session_id: session_id]
      else
        []
      end

    case debrief_module().startup_message(opts) do
      {:ok, message} ->
        {:ok, %{"message" => message}}

      {:error, reason} ->
        {:error,
         error_response(
           "STARTUP_MESSAGE_FAILED",
           "Failed to generate startup message: #{inspect(reason)}"
         )}
    end
  end

  defp execute_platform_status(_args) do
    case debrief_module().platform_status() do
      {:ok, status} ->
        {:ok, map_to_string_keys(status)}

      {:error, reason} ->
        {:error,
         error_response(
           "PLATFORM_STATUS_FAILED",
           "Failed to get platform status: #{inspect(reason)}"
         )}
    end
  end

  # ===========================================================================
  # Context Tool Implementations
  # ===========================================================================

  defp execute_load_latest(args) do
    include_metadata = Map.get(args, "include_metadata", true)

    case loader_module().load_latest() do
      {:ok, ctx} ->
        result = %{
          "session_id" => ctx.session_id,
          "content_length" => String.length(ctx.content),
          "content_preview" => String.slice(ctx.content, 0, 500),
          "from_cache" => ctx.from_cache,
          "loaded_at" => DateTime.to_iso8601(ctx.loaded_at)
        }

        result =
          if include_metadata do
            Map.put(result, "metadata", map_to_string_keys(ctx.metadata))
          else
            result
          end

        {:ok, result}

      {:error, reason} ->
        {:error,
         error_response("LOAD_FAILED", "Failed to load latest session: #{inspect(reason)}")}
    end
  end

  defp execute_load(args) do
    session_id = Map.get(args, "session_id")

    if is_nil(session_id) do
      {:error, error_response("INVALID_PARAMS", "session_id is required")}
    else
      case loader_module().load(session_id) do
        {:ok, ctx} ->
          {:ok,
           %{
             "session_id" => ctx.session_id,
             "content_length" => String.length(ctx.content),
             "content_preview" => String.slice(ctx.content, 0, 500),
             "from_cache" => ctx.from_cache,
             "loaded_at" => DateTime.to_iso8601(ctx.loaded_at),
             "metadata" => map_to_string_keys(ctx.metadata)
           }}

        {:error, reason} ->
          {:error,
           error_response(
             "LOAD_FAILED",
             "Failed to load session #{session_id}: #{inspect(reason)}"
           )}
      end
    end
  end

  defp execute_save(args) do
    session_id = Map.get(args, "session_id")
    content = Map.get(args, "content")
    extract_patterns = Map.get(args, "extract_patterns", true)

    cond do
      is_nil(session_id) ->
        {:error, error_response("INVALID_PARAMS", "session_id is required")}

      is_nil(content) ->
        {:error, error_response("INVALID_PARAMS", "content is required")}

      true ->
        opts = [skip_patterns: not extract_patterns]

        case loader_module().save(session_id, content, opts) do
          {:ok, path} ->
            {:ok,
             %{
               "session_id" => session_id,
               "path" => path,
               "content_length" => String.length(content),
               "patterns_extracted" => extract_patterns
             }}

          {:error, reason} ->
            {:error, error_response("SAVE_FAILED", "Failed to save session: #{inspect(reason)}")}
        end
    end
  end

  defp execute_list(args) do
    limit = Map.get(args, "limit", 50)
    level = Map.get(args, "level")

    opts = [limit: limit]
    opts = if level, do: Keyword.put(opts, :level, level), else: opts

    case mycelial_context_module().list_sessions(opts) do
      {:ok, sessions} ->
        sessions_data =
          Enum.map(sessions, fn session ->
            %{
              "session_id" => session.session_id,
              "level" => session.level,
              "size" => session.size,
              "saved_at" => session.saved_at
            }
          end)

        {:ok,
         %{
           "sessions" => sessions_data,
           "count" => length(sessions_data),
           "limit" => limit
         }}

      {:error, reason} ->
        {:error, error_response("LIST_FAILED", "Failed to list sessions: #{inspect(reason)}")}
    end
  end

  defp execute_search(args) do
    pattern_str = Map.get(args, "pattern")
    search_in = Map.get(args, "search_in", "title") |> String.to_existing_atom()
    limit = Map.get(args, "limit", 20)

    if is_nil(pattern_str) do
      {:error, error_response("INVALID_PARAMS", "pattern is required")}
    else
      pattern = Regex.compile!(pattern_str, "i")

      opts = [
        pattern: pattern,
        in: search_in,
        limit: limit
      ]

      case mycelial_context_module().search_sessions(opts) do
        {:ok, results} ->
          {:ok,
           %{
             "results" => Enum.map(results, &map_to_string_keys/1),
             "count" => length(results),
             "pattern" => pattern_str,
             "search_in" => to_string(search_in)
           }}

        {:error, reason} ->
          {:error, error_response("SEARCH_FAILED", "Search failed: #{inspect(reason)}")}
      end
    end
  rescue
    Regex.CompileError ->
      {:error, error_response("INVALID_PATTERN", "Invalid regex pattern")}
  end

  # ===========================================================================
  # Analytics Tool Implementations
  # ===========================================================================

  defp execute_analytics(args) do
    timeframe = Map.get(args, "timeframe", "week")

    # Get session count by timeframe
    days =
      case timeframe do
        "day" -> 1
        "week" -> 7
        "month" -> 30
        "all" -> 365
        _ -> 7
      end

    case mycelial_context_module().list_sessions(limit: 1000) do
      {:ok, sessions} ->
        cutoff = Date.add(Date.utc_today(), -days)

        recent_sessions =
          sessions
          |> Enum.filter(fn session ->
            case Date.from_iso8601(String.slice(session.saved_at, 0, 10)) do
              {:ok, date} -> Date.compare(date, cutoff) != :lt
              _ -> false
            end
          end)

        total_size = Enum.sum(Enum.map(sessions, & &1.size))
        recent_size = Enum.sum(Enum.map(recent_sessions, & &1.size))

        by_level =
          sessions
          |> Enum.group_by(& &1.level)
          |> Enum.map(fn {level, group} -> {to_string(level), length(group)} end)
          |> Map.new()

        {:ok,
         %{
           "timeframe" => timeframe,
           "total_sessions" => length(sessions),
           "recent_sessions" => length(recent_sessions),
           "total_size_bytes" => total_size,
           "recent_size_bytes" => recent_size,
           "by_compression_level" => by_level,
           "average_size" => if(sessions != [], do: div(total_size, length(sessions)), else: 0)
         }}

      {:error, reason} ->
        {:error,
         error_response("ANALYTICS_FAILED", "Failed to get analytics: #{inspect(reason)}")}
    end
  end

  defp execute_compression_stats(_args) do
    case mycelial_context_module().stats() do
      {:ok, stats} ->
        {:ok, map_to_string_keys(stats)}

      {:error, reason} ->
        {:error,
         error_response("STATS_FAILED", "Failed to get compression stats: #{inspect(reason)}")}
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  # Use runtime module resolution to avoid compile-time dependency
  # This allows prismatic_mcp to work independently of prismatic_claude
  # Using Module.concat/1 defers module resolution to runtime

  defp debrief_module do
    Module.concat([PrismaticClaude, SessionContext, Debrief])
  end

  defp loader_module do
    Module.concat([PrismaticClaude, SessionContext, TransparentLoader])
  end

  defp mycelial_context_module do
    Module.concat([PrismaticClaude, SessionContext, MycelialContext])
  end

  defp module_available?(module) do
    Code.ensure_loaded?(module)
  end

  defp wrap_response({:ok, data}, tool_name, execution_time_ms) do
    {:ok,
     %{
       "success" => true,
       "data" => data,
       "metadata" => %{
         "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
         "execution_time_ms" => Float.round(execution_time_ms, 2),
         "operation" => tool_name,
         "version" => @vsn
       }
     }}
  end

  defp wrap_response({:error, error}, tool_name, execution_time_ms) do
    {:error,
     %{
       "success" => false,
       "error" => error,
       "metadata" => %{
         "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
         "execution_time_ms" => Float.round(execution_time_ms, 2),
         "operation" => tool_name
       }
     }}
  end

  defp error_response(code, message, details \\ %{}) do
    %{
      "code" => code,
      "message" => message,
      "details" => details
    }
  end

  defp map_to_string_keys(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), map_to_string_keys(v)}
      {k, v} when is_binary(k) -> {k, map_to_string_keys(v)}
      {k, v} -> {inspect(k), map_to_string_keys(v)}
    end)
  end

  defp map_to_string_keys(list) when is_list(list) do
    Enum.map(list, &map_to_string_keys/1)
  end

  defp map_to_string_keys(other), do: other
end
