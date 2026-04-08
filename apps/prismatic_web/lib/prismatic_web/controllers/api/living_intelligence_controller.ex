defmodule PrismaticWeb.API.LivingIntelligenceController do
  @moduledoc """
  REST API controller for Living Intelligence operations.

  Provides endpoints for:
  - Getting consciousness state and stats
  - Executing living intelligence actions
  - Running living cycles
  - Toggling continuous mode
  - Checking subsystem health

  ## Endpoints

  - `GET /api/mycelial/living/status` - Get current status and metrics
  - `GET /api/mycelial/living/consciousness` - Get consciousness state
  - `GET /api/mycelial/living/subsystems` - Check subsystem health
  - `POST /api/mycelial/living/execute` - Execute an action
  - `POST /api/mycelial/living/cycle` - Run a living cycle
  - `POST /api/mycelial/living/continuous` - Toggle continuous mode
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias OpenApiSpex.Schema
  alias Prismatic.Mycelium.Living.LivingIntelligence

  require Logger

  tags(["Living Intelligence"])

  operation(:status,
    summary: "Get living intelligence status",
    description:
      "Get comprehensive living intelligence status including consciousness level, fitness score, evolution generation, and system stats.",
    tags: ["Living Intelligence"],
    responses: [
      ok:
        {"System status", "application/json",
         %Schema{
           type: :object,
           properties: %{
             ok: %Schema{type: :boolean},
             data: %Schema{type: :object},
             timestamp: %Schema{type: :string, format: :"date-time"}
           }
         }},
      service_unavailable:
        {"Service unavailable", "application/json",
         %Schema{
           type: :object,
           properties: %{ok: %Schema{type: :boolean}, error: %Schema{type: :string}, reason: %Schema{type: :string}}
         }}
    ]
  )

  @doc """
  Get current living intelligence status.

  Returns comprehensive status including:
  - Consciousness level
  - Fitness score
  - Evolution generation
  - Active subsystems count
  - Stats (executions, cycles, etc.)
  - Running state
  """
  @spec status(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def status(conn, _params) do
    case fetch_status() do
      {:ok, status} ->
        conn
        |> put_status(:ok)
        |> json(%{
          ok: true,
          data: status,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        })

      {:error, reason} ->
        conn
        |> put_status(:service_unavailable)
        |> json(%{
          ok: false,
          error: "Living Intelligence unavailable",
          reason: classify_service_error(reason)
        })
    end
  end

  operation(:consciousness,
    summary: "Get consciousness state",
    description:
      "Get detailed consciousness information including level, fitness score, evolution generation, and active capabilities.",
    tags: ["Living Intelligence"],
    responses: [
      ok:
        {"Consciousness state", "application/json",
         %Schema{
           type: :object,
           properties: %{
             ok: %Schema{type: :boolean},
             data: %Schema{type: :object},
             timestamp: %Schema{type: :string, format: :"date-time"}
           }
         }},
      service_unavailable:
        {"Service unavailable", "application/json",
         %Schema{type: :object, properties: %{ok: %Schema{type: :boolean}, error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  Get current consciousness state.

  Returns detailed consciousness information:
  - Consciousness level (0.0-1.0)
  - Fitness score (0.0-1.0)
  - Evolution generation
  - Active capabilities
  - Knowledge synthesis state
  """
  @spec consciousness(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def consciousness(conn, _params) do
    case safe_call(fn -> LivingIntelligence.get_consciousness_state() end) do
      {:ok, state} ->
        conn
        |> put_status(:ok)
        |> json(%{
          ok: true,
          data: state,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        })

      {:error, reason} ->
        conn
        |> put_status(:service_unavailable)
        |> json(%{
          ok: false,
          error: "Could not fetch consciousness state",
          reason: inspect(reason)
        })
    end
  end

  operation(:subsystems,
    summary: "Check subsystem health",
    description:
      "Check health status of all living subsystems: Introspection, LiveAST, SelfEvolution, AgentSwarm, FormalLayer, MendelEvolution.",
    tags: ["Living Intelligence"],
    responses: [
      ok:
        {"Subsystem health", "application/json",
         %Schema{
           type: :object,
           properties: %{
             ok: %Schema{type: :boolean},
             data: %Schema{type: :object},
             timestamp: %Schema{type: :string, format: :"date-time"}
           }
         }},
      service_unavailable:
        {"Service unavailable", "application/json",
         %Schema{type: :object, properties: %{ok: %Schema{type: :boolean}, error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  Check subsystem health.

  Returns health status for all living subsystems:
  - Introspection
  - LiveAST
  - SelfEvolution
  - AgentSwarm
  - FormalLayer
  - MendelEvolution
  """
  @spec subsystems(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def subsystems(conn, _params) do
    case safe_call(fn -> LivingIntelligence.check_subsystems() end) do
      {:ok, subsystems} ->
        conn
        |> put_status(:ok)
        |> json(%{
          ok: true,
          data: normalize_subsystems(subsystems),
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        })

      {:error, reason} ->
        conn
        |> put_status(:service_unavailable)
        |> json(%{
          ok: false,
          error: "Could not check subsystems",
          reason: inspect(reason)
        })
    end
  end

  operation(:execute,
    summary: "Execute living intelligence action",
    description: "Execute a living intelligence action. Valid actions: analyze, evolve, coordinate, transform, verify.",
    tags: ["Living Intelligence"],
    request_body:
      {"Action parameters", "application/json",
       %Schema{
         type: :object,
         required: [:action],
         properties: %{
           action: %Schema{
             type: :string,
             enum: ["analyze", "evolve", "coordinate", "transform", "verify"],
             description: "Action to execute"
           },
           options: %Schema{type: :object, description: "Optional action parameters"}
         }
       }},
    responses: [
      ok:
        {"Action result", "application/json",
         %Schema{
           type: :object,
           properties: %{ok: %Schema{type: :boolean}, action: %Schema{type: :string}, data: %Schema{type: :object}}
         }},
      bad_request:
        {"Invalid action", "application/json",
         %Schema{
           type: :object,
           properties: %{
             ok: %Schema{type: :boolean},
             error: %Schema{type: :string},
             valid_actions: %Schema{type: :array, items: %Schema{type: :string}}
           }
         }},
      unprocessable_entity:
        {"Action failed", "application/json",
         %Schema{type: :object, properties: %{ok: %Schema{type: :boolean}, error: %Schema{type: :string}}}},
      service_unavailable:
        {"Service unavailable", "application/json",
         %Schema{type: :object, properties: %{ok: %Schema{type: :boolean}, error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  Execute a living intelligence action.

  ## Parameters

  - `action` - Action to execute: "analyze", "evolve", "coordinate", "transform", "verify"
  - `options` - Optional parameters for the action

  ## Example

  ```json
  POST /api/mycelial/living/execute
  {
    "action": "analyze",
    "options": {}
  }
  ```
  """
  @spec execute(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def execute(conn, %{"action" => action_string} = params) do
    action = String.to_existing_atom(action_string)
    options = Map.get(params, "options", [])

    opts =
      Keyword.new(options, fn {k, v} -> {String.to_existing_atom(k), v} end)

    case safe_call(fn -> LivingIntelligence.execute(action, opts) end) do
      {:ok, {:ok, result}} ->
        conn
        |> put_status(:ok)
        |> json(%{
          ok: true,
          action: action,
          data: safe_serialize(result),
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        })

      {:ok, {:error, reason}} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{
          ok: false,
          action: action,
          error: "Action failed",
          reason: inspect(reason)
        })

      {:error, reason} ->
        conn
        |> put_status(:service_unavailable)
        |> json(%{
          ok: false,
          error: "Could not execute action",
          reason: inspect(reason)
        })
    end
  rescue
    ArgumentError ->
      conn
      |> put_status(:bad_request)
      |> json(%{
        ok: false,
        error: "Invalid action",
        valid_actions: ["analyze", "evolve", "coordinate", "transform", "verify"]
      })
  end

  def execute(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{
      ok: false,
      error: "Missing required parameter: action",
      valid_actions: ["analyze", "evolve", "coordinate", "transform", "verify"]
    })
  end

  operation(:cycle,
    summary: "Run living intelligence cycle",
    description:
      "Execute all living intelligence phases in sequence: introspection, evolution evaluation, swarm coordination, formal verification, consciousness synthesis.",
    tags: ["Living Intelligence"],
    request_body:
      {"Cycle options", "application/json",
       %Schema{
         type: :object,
         properties: %{
           options: %Schema{type: :object, description: "Optional cycle parameters"}
         }
       }},
    responses: [
      ok:
        {"Cycle result", "application/json",
         %Schema{
           type: :object,
           properties: %{
             ok: %Schema{type: :boolean},
             data: %Schema{type: :object},
             timestamp: %Schema{type: :string, format: :"date-time"}
           }
         }},
      unprocessable_entity:
        {"Cycle failed", "application/json",
         %Schema{type: :object, properties: %{ok: %Schema{type: :boolean}, error: %Schema{type: :string}}}},
      service_unavailable:
        {"Service unavailable", "application/json",
         %Schema{type: :object, properties: %{ok: %Schema{type: :boolean}, error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  Run a complete living cycle.

  Executes all living intelligence phases in sequence:
  1. Introspection
  2. Evolution evaluation
  3. Swarm coordination
  4. Formal verification
  5. Consciousness synthesis
  """
  @spec cycle(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def cycle(conn, params) do
    options = Map.get(params, "options", [])

    opts =
      Keyword.new(options, fn {k, v} -> {String.to_existing_atom(k), v} end)

    case safe_call(fn -> LivingIntelligence.run_living_cycle(opts) end) do
      {:ok, {:ok, result}} ->
        conn
        |> put_status(:ok)
        |> json(%{
          ok: true,
          data: safe_serialize(result),
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        })

      {:ok, {:error, reason}} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{
          ok: false,
          error: "Living cycle failed",
          reason: inspect(reason)
        })

      {:error, reason} ->
        conn
        |> put_status(:service_unavailable)
        |> json(%{
          ok: false,
          error: "Could not run living cycle",
          reason: inspect(reason)
        })
    end
  end

  operation(:continuous,
    summary: "Toggle continuous mode",
    description: "Enable or disable continuous living intelligence mode with configurable interval.",
    tags: ["Living Intelligence"],
    request_body:
      {"Continuous mode settings", "application/json",
       %Schema{
         type: :object,
         required: [:enabled],
         properties: %{
           enabled: %Schema{type: :boolean, description: "Enable or disable continuous mode"},
           interval: %Schema{type: :integer, description: "Interval in milliseconds (default: 900000 = 15 minutes)"}
         }
       }},
    responses: [
      ok:
        {"Mode toggled", "application/json",
         %Schema{
           type: :object,
           properties: %{
             ok: %Schema{type: :boolean},
             continuous_mode: %Schema{type: :boolean},
             interval_ms: %Schema{type: :integer, nullable: true},
             timestamp: %Schema{type: :string, format: :"date-time"}
           }
         }},
      bad_request:
        {"Missing parameter", "application/json",
         %Schema{type: :object, properties: %{ok: %Schema{type: :boolean}, error: %Schema{type: :string}}}},
      service_unavailable:
        {"Service unavailable", "application/json",
         %Schema{type: :object, properties: %{ok: %Schema{type: :boolean}, error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  Toggle continuous mode.

  ## Parameters

  - `enabled` - Boolean to enable/disable continuous mode
  - `interval` - Optional interval in milliseconds (default: 15 minutes)
  """
  @spec continuous(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def continuous(conn, %{"enabled" => enabled} = params) do
    interval = Map.get(params, "interval", 15 * 60 * 1000)

    result =
      if enabled do
        safe_call(fn -> LivingIntelligence.enable_continuous_mode(interval: interval) end)
      else
        safe_call(fn -> LivingIntelligence.disable_continuous_mode() end)
      end

    case result do
      {:ok, _} ->
        conn
        |> put_status(:ok)
        |> json(%{
          ok: true,
          continuous_mode: enabled,
          interval_ms: if(enabled, do: interval),
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        })

      {:error, reason} ->
        conn
        |> put_status(:service_unavailable)
        |> json(%{
          ok: false,
          error: "Could not toggle continuous mode",
          reason: inspect(reason)
        })
    end
  end

  def continuous(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{
      ok: false,
      error: "Missing required parameter: enabled"
    })
  end

  # Private helper functions

  defp fetch_status do
    safe_call(fn ->
      state = LivingIntelligence.get_consciousness_state()
      stats = LivingIntelligence.get_stats()
      subsystems = LivingIntelligence.check_subsystems()

      %{
        running: true,
        consciousness_level: Map.get(state, :consciousness_level, 0.5),
        fitness_score: Map.get(state, :fitness_score, 0.5),
        evolution_generation: Map.get(state, :evolution_generation, 0),
        continuous_mode: Map.get(state, :continuous_mode, false),
        subsystems_count: count_subsystems(subsystems),
        stats: stats,
        uptime_seconds: calculate_uptime(state)
      }
    end)
  end

  defp safe_call(fun) do
    {:ok, fun.()}
  rescue
    e ->
      Logger.warning("[LivingIntelligenceController] Error: #{inspect(e)}")
      {:error, e}
  catch
    :exit, reason ->
      Logger.warning("[LivingIntelligenceController] Exit: #{inspect(reason)}")
      {:error, reason}
  end

  defp normalize_subsystems(subsystems) when is_map(subsystems), do: subsystems

  defp normalize_subsystems(subsystems) when is_list(subsystems) do
    Map.new(subsystems, fn
      {name, status} -> {to_string(name), to_string(status)}
      name when is_atom(name) -> {to_string(name), "available"}
      name -> {to_string(name), "unknown"}
    end)
  end

  defp normalize_subsystems(_), do: %{}

  defp count_subsystems(subsystems) when is_map(subsystems), do: map_size(subsystems)
  defp count_subsystems(subsystems) when is_list(subsystems), do: length(subsystems)
  defp count_subsystems(_), do: 0

  defp calculate_uptime(state) do
    case Map.get(state, :started_at) do
      %DateTime{} = started_at ->
        DateTime.diff(DateTime.utc_now(), started_at, :second)

      _ ->
        0
    end
  end

  # DateTime must be checked before map since DateTime is also a struct (map)
  defp safe_serialize(%DateTime{} = dt) do
    DateTime.to_iso8601(dt)
  end

  defp safe_serialize(%NaiveDateTime{} = dt) do
    NaiveDateTime.to_iso8601(dt)
  end

  defp safe_serialize(%Date{} = d) do
    Date.to_iso8601(d)
  end

  defp safe_serialize(%Time{} = t) do
    Time.to_iso8601(t)
  end

  # Handle structs by converting to map first
  defp safe_serialize(%{__struct__: _} = struct) do
    struct
    |> Map.from_struct()
    |> safe_serialize()
  end

  defp safe_serialize(data) when is_map(data) do
    Map.new(data, fn {k, v} -> {safe_serialize_key(k), safe_serialize(v)} end)
  end

  defp safe_serialize(data) when is_list(data) do
    Enum.map(data, &safe_serialize/1)
  end

  defp safe_serialize(data) when is_atom(data), do: to_string(data)
  defp safe_serialize(data) when is_tuple(data), do: data |> Tuple.to_list() |> safe_serialize()
  defp safe_serialize(data) when is_pid(data), do: inspect(data)
  defp safe_serialize(data) when is_reference(data), do: inspect(data)
  defp safe_serialize(data) when is_function(data), do: "function"
  defp safe_serialize(data), do: data

  defp safe_serialize_key(key) when is_atom(key), do: to_string(key)
  defp safe_serialize_key(key), do: key

  defp classify_service_error(%DBConnection.ConnectionError{}), do: "database_unavailable"
  defp classify_service_error(%{__exception__: true}), do: "service_error"
  defp classify_service_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp classify_service_error(_reason), do: "internal_error"
end
