defmodule Prismatic.Runtime.Event do
  @moduledoc """
  # Prismatic Runtime Event - Unified Event Spine

  Standardized event publishing with versioned payloads for the mycelial architecture.

  All events follow a strict contract with version 1 payloads, ISO8601 timestamps,
  and agent identity where applicable. This ensures backward compatibility and
  enables sophisticated event sourcing and replay capabilities.

  ## Payload Contract (v=1)

      %{
        "v" => 1,                    # Version (REQUIRED - enables migrations)
        "t" => "2025-10-31T15:30:00.000000Z",  # ISO8601 UTC (REQUIRED)
        "agent" => %{                # Agent identity (when applicable)
          "mod" => "Prismatic.Agents.SomethingAgent",
          "id" => "agent-uuid-1234"
        },
        "run_id" => "run-uuid",      # Run context (when applicable)
        "step_id" => "step-uuid",    # Step context (when applicable)
        "data" => %{...}             # Event-specific data
      }

  ## Usage

      # Heartbeat with system metrics
      Event.heartbeat(%{
        "inflight" => 5,
        "ok" => 42,
        "failed" => 2,
        "timeout" => 1,
        "avg_latency_ms" => 850,
        "agents" => %{...}
      })

      # Run lifecycle
      Event.run("started", "run-123", %{"society" => "lamas"})
      Event.run("finished", "run-123", %{"status" => "ok", "duration_ms" => 5000})

      # Step execution
      Event.step("started", "run-123", "step-456", %{"agent" => %{...}})
      Event.step("finished", "run-123", "step-456", %{"result" => "success"})
  """

  require Logger
  alias Prismatic.Runtime.Topics

  # PubSub instance
  @pubsub Application.compile_env(:prismatic, :pubsub, Prismatic.PubSub)

  # Payload version
  @version 1

  ## Heartbeat Events

  @doc """
  Publish global system heartbeat with aggregated metrics.

  Expected data format:
  - inflight: number of active steps
  - ok: successful step count
  - failed: failed step count
  - timeout: timeout step count
  - avg_latency_ms: average step latency
  - agents: map of agent_id => agent_status
  """
  @spec heartbeat(term()) :: term()
  @doc """
  Executes heartbeat.

    iex> Prismatic.Runtime.Event.heartbeat(arg_1)
    result

    iex> Prismatic.Runtime.Event.heartbeat(arg_2)
    result

    iex> Prismatic.Runtime.Event.heartbeat(arg_3)
    result
  """
  def heartbeat(data) when is_map(data) do
    payload = build_payload(data)

    broadcast(Topics.heartbeat(), payload)

    # Log heartbeat for debugging (rate-limited)
    if rem(System.system_time(:second), 10) == 0 do
      Logger.debug(
        "💓 Heartbeat: #{data["inflight"] || 0} inflight, avg #{data["avg_latency_ms"] || 0}ms"
      )
    end

    :ok
  end

  ## Run Lifecycle Events

  @doc """
  Publish run lifecycle events: started, status, finished.

  Events include run_id and run-specific context.
  """
  @spec run(atom() | term(), String.t() | integer(), list() | map()) :: term()
  @doc """
  Executes run.

    iex> Prismatic.Runtime.Event.run(arg_1, "id_1", arg_1)
    result

    iex> Prismatic.Runtime.Event.run(arg_2, "id_2", arg_2)
    result

    iex> Prismatic.Runtime.Event.run(arg_3, "id_3", arg_3)
    result
  """
  def run(event, run_id, data \\ %{})
      when event in ~w(started status finished)a and is_binary(run_id) do
    payload =
      build_payload(data)
      |> Map.put("run_id", run_id)

    topic = Topics.run(event)
    broadcast(topic, payload)

    Logger.debug("🚀 Run #{event}: #{run_id}")
    :ok
  end

  ## Step Execution Events

  @doc """
  Publish step execution events: enqueued, started, finished, failed, timeout, retry.

  Events include run_id, step_id, and step-specific context.
  """
  @spec step(atom() | term(), String.t() | integer(), String.t() | integer(), list() | map()) :: term()
  @doc """
  Executes step.

    iex> Prismatic.Runtime.Event.step(arg_1, "id_1", "id_1", arg_1)
    result

    iex> Prismatic.Runtime.Event.step(arg_2, "id_2", "id_2", arg_2)
    result

    iex> Prismatic.Runtime.Event.step(arg_3, "id_3", "id_3", arg_3)
    result
  """
  def step(event, run_id, step_id, data \\ %{})
      when event in ~w(enqueued started finished failed timeout retry)a and
             is_binary(run_id) and is_binary(step_id) do
    payload =
      build_payload(data)
      |> Map.put("run_id", run_id)
      |> Map.put("step_id", step_id)

    topic = Topics.step(event)
    broadcast(topic, payload)

    # Log step events with rate limiting for spam prevention
    case event do
      step when step in ~w(started finished failed timeout)a ->
        Logger.debug("⚡ Step #{event}: #{step_id} (run: #{run_id})")

      _ ->
        # Skip logging for enqueued/retry to reduce noise
        :ok
    end

    :ok
  end

  ## Command Events

  @doc """
  Publish command result events back to UI.

  Commands originate from UI via prismatic:commands topic
  and responses are published to same topic with result data.
  """
  @spec command_result(term(), term(), term()) :: term()
  @doc """
  Executes command result.

    iex> Prismatic.Runtime.Event.command_result("id_1", arg_1, arg_1)
    result

    iex> Prismatic.Runtime.Event.command_result("id_2", arg_2, arg_2)
    result

    iex> Prismatic.Runtime.Event.command_result("id_3", arg_3, arg_3)
    result
  """
  def command_result(command_id, result, data \\ %{}) when is_binary(command_id) do
    payload =
      build_payload(data)
      |> Map.put("command_id", command_id)
      |> Map.put("result", result)

    broadcast(Topics.commands(), payload)

    Logger.debug("🎛️ Command result: #{command_id} → #{inspect(result)}")
    :ok
  end

  ## Mendel Policy Events

  @doc """
  Publish Mendel meta-agent policy optimization events.

  Used for policy updates, rollbacks, and optimization progress.
  """
  @spec mendel_policy(term(), term()) :: term()
  @doc """
  Executes mendel policy.

    iex> Prismatic.Runtime.Event.mendel_policy(arg_1, arg_1)
    result

    iex> Prismatic.Runtime.Event.mendel_policy(arg_2, arg_2)
    result

    iex> Prismatic.Runtime.Event.mendel_policy(arg_3, arg_3)
    result
  """
  def mendel_policy(policy_type, data \\ %{}) when is_binary(policy_type) do
    payload =
      build_payload(data)
      |> Map.put("policy_type", policy_type)

    broadcast(Topics.mendel_policy(), payload)

    Logger.debug("🧬 Mendel policy: #{policy_type}")
    :ok
  end

  ## Generic Event Publishing

  @doc """
  Publish arbitrary event to any topic with versioned payload.

  Use this for custom events that don't fit the standard patterns.
  """
  @spec publish(term(), term()) :: term()
  @doc """
  Executes publish.

    iex> Prismatic.Runtime.Event.publish(arg_1, arg_1)
    result

    iex> Prismatic.Runtime.Event.publish(arg_2, arg_2)
    result

    iex> Prismatic.Runtime.Event.publish(arg_3, arg_3)
    result
  """
  def publish(topic, data) when is_binary(topic) and is_map(data) do
    if Topics.valid_topic?(topic) do
      payload = build_payload(data)
      broadcast(topic, payload)

      Logger.debug("📡 Event: #{topic}")
      :ok
    else
      Logger.error("Invalid topic: #{topic} (must start with 'prismatic:')")
      {:error, :invalid_topic}
    end
  end

  ## Helper Functions

  @doc """
  Build standardized payload with version, timestamp, and data.

  Ensures all events follow the v=1 contract for consistency.
  """
  @spec build_payload(term()) :: term()
  @doc """
  Builds payload given data.

    iex> Prismatic.Runtime.Event.build_payload(arg_1)
    %{...}

    iex> Prismatic.Runtime.Event.build_payload(arg_2)
    %{...}

    iex> Prismatic.Runtime.Event.build_payload(arg_3)
    %{...}
  """
  def build_payload(data) when is_map(data) do
    %{
      "v" => @version,
      "t" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      "data" => data
    }
  end

  @doc """
  Add agent identity to payload for agent-specific events.

  Agent identity format: %{"mod" => "Module.Name", "id" => "uuid"}
  """
  @spec with_agent(map(), term(), String.t() | integer()) :: struct() | map()
  @doc """
  Returns with agent given payload and given agent module and given agent id.

    iex> Prismatic.Runtime.Event.with_agent(arg_1, arg_1, "id_1")
    result

    iex> Prismatic.Runtime.Event.with_agent(arg_2, arg_2, "id_2")
    result

    iex> Prismatic.Runtime.Event.with_agent(arg_3, arg_3, "id_3")
    result
  """
  def with_agent(payload, agent_module, agent_id)
      when is_map(payload) and is_atom(agent_module) and is_binary(agent_id) do
    Map.put(payload, "agent", %{
      "mod" => to_string(agent_module),
      "id" => agent_id
    })
  end

  @doc """
  Extract event metadata for telemetry and monitoring.

  Returns structured metadata for :telemetry.execute/3 calls.
  """
  @spec extract_metadata(term()) :: term()
  @doc """
  Executes extract metadata.

    iex> Prismatic.Runtime.Event.extract_metadata(arg_1)
    result

    iex> Prismatic.Runtime.Event.extract_metadata(arg_2)
    result

    iex> Prismatic.Runtime.Event.extract_metadata(arg_3)
    result
  """
  def extract_metadata(payload) when is_map(payload) do
    %{
      version: Map.get(payload, "v"),
      timestamp: Map.get(payload, "t"),
      run_id: Map.get(payload, "run_id"),
      step_id: Map.get(payload, "step_id"),
      agent_mod: get_in(payload, ["agent", "mod"]),
      agent_id: get_in(payload, ["agent", "id"])
    }
  end

  ## Private Functions

  # Broadcast with telemetry and error handling
  defp broadcast(topic, payload) do
    start_time = System.monotonic_time(:microsecond)

    try do
      result = Phoenix.PubSub.broadcast(@pubsub, topic, {:prismatic, topic, payload})

      # Emit telemetry
      end_time = System.monotonic_time(:microsecond)
      duration = end_time - start_time

      :telemetry.execute(
        [:prismatic, :runtime, :event, :published],
        %{duration: duration},
        %{topic: topic, payload_size: payload_size(payload)}
      )

      result
    rescue
      error ->
        Logger.error("Failed to broadcast event to #{topic}: #{inspect(error)}")

        :telemetry.execute(
          [:prismatic, :runtime, :event, :error],
          %{},
          %{topic: topic, error: inspect(error)}
        )

        {:error, error}
    end
  end

  # Calculate payload size for monitoring
  defp payload_size(payload) do
    payload
    |> Jason.encode!()
    |> byte_size()
  rescue
    _ -> 0
  end
end
