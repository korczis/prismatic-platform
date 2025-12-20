defmodule PrismaticMcp.Cooperation.MCPTools do
  @moduledoc """
  MCP Tools for Claude cooperation and multi-agent coordination.

  This module implements simplified MCP tools that work with the existing
  PrismaticMcp.Cooperation module API.
  """

  require Logger
  alias PrismaticMcp.Cooperation

  @doc """
  Returns the list of MCP tools provided by this module.
  """
  def __mcp_tools__ do
    [
      %{
        name: "cooperation_init_session",
        description: "Initialize a new cooperation session",
        function: :cooperation_init_session,
        inputSchema: %{
          type: "object",
          properties: %{
            orchestrator: %{type: "string"},
            specialists: %{type: "array", items: %{type: "string"}},
            task: %{type: "string"}
          },
          required: ["orchestrator", "specialists", "task"]
        }
      },
      %{
        name: "cooperation_list_sessions",
        description: "List all cooperation sessions",
        function: :cooperation_list_sessions,
        inputSchema: %{type: "object", properties: {}}
      },
      %{
        name: "cooperation_send_envelope",
        description: "Send a message envelope between agents",
        function: :cooperation_send_envelope,
        inputSchema: %{
          type: "object",
          properties: %{
            session_id: %{type: "string"},
            envelope_type: %{type: "string"},
            from: %{type: "string"},
            to: %{type: "string"},
            content: %{type: "object"}
          },
          required: ["session_id", "envelope_type", "from", "to", "content"]
        }
      }
    ]
  end

  # Tool implementations using existing Cooperation module API

  @spec cooperation_init_session(map()) :: {:ok, String.t()} | {:error, term()}
  def cooperation_init_session(args) do
    config = %{
      orchestrator: Map.get(args, "orchestrator"),
      specialists: Map.get(args, "specialists", []),
      task: Map.get(args, "task")
    }

    case Cooperation.init_session(config) do
      {:ok, session} when is_map(session) ->
        session_id = Map.get(session, :id)
        Logger.info("Cooperation session #{session_id} initialized")
        {:ok, %{"session_id" => session_id}}

      {:error, reason} ->
        Logger.error("Failed to initialize session: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @spec cooperation_list_sessions(map()) :: {:ok, list()}
  def cooperation_list_sessions(_args) do
    sessions = Cooperation.list_sessions()
    {:ok, %{"sessions" => sessions}}
  end

  @spec cooperation_send_envelope(map()) :: {:ok, map()} | {:error, term()}
  def cooperation_send_envelope(args) do
    session_id = Map.get(args, "session_id")
    envelope_type_str = Map.get(args, "envelope_type")

    # Convert string to atom safely
    envelope_type =
      case envelope_type_str do
        "goal" -> :goal
        "plan" -> :plan
        "act" -> :act
        "result" -> :result
        "checkpoint" -> :checkpoint
        "escalation" -> :escalation
        _ -> {:error, :invalid_envelope_type}
      end

    case envelope_type do
      {:error, reason} ->
        {:error, reason}

      valid_type ->
        envelope_data = %{
          from: Map.get(args, "from"),
          to: Map.get(args, "to"),
          payload: Map.get(args, "content")
        }

        case Cooperation.send_envelope(session_id, valid_type, envelope_data) do
          :ok ->
            {:ok, %{"status" => "sent"}}

          {:error, reason} ->
            {:error, reason}
        end
    end
  end
end
