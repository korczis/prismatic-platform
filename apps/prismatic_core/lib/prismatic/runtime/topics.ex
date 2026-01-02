defmodule Prismatic.Runtime.Topics do
  @moduledoc """
  # Prismatic Runtime Topics - The Communication Backbone

  Centralized topic registry for the unified PubSub event spine.

  All topics follow the prismatic:* namespace with structured hierarchies:
  - `prismatic:heartbeat` - Global system pulse (1Hz)
  - `prismatic:run:*` - Orchestration lifecycle events
  - `prismatic:step:*` - Individual step execution events
  - `prismatic:commands` - UI → System command channel
  - `prismatic:mendel:policy` - Meta-agent optimization events

  ## Event Payload Contract

  All events MUST include versioning for backward compatibility:

      %{
        "v" => 1,                    # Payload version (REQUIRED)
        "t" => "2025-10-31T...",     # ISO8601 UTC timestamp (REQUIRED)
        "agent" => %{                # Agent identity (when applicable)
          "mod" => "Module.Name",
          "id" => "agent-uuid"
        },
        "data" => %{...}             # Event-specific payload
      }

  ## Usage

      iex> Prismatic.Runtime.Topics.heartbeat()
      "prismatic:heartbeat"

      iex> Prismatic.Runtime.Topics.run("started")
      "prismatic:run:started"

      iex> Prismatic.Runtime.Topics.step("finished")
      "prismatic:step:finished"
  """

  @prefix "prismatic"

  # Core Topics
  @doc "Global system heartbeat - published every 1 second with aggregated metrics"
  def heartbeat, do: "#{@prefix}:heartbeat"

  @doc "UI command channel - commands from web interface to system"
  def commands, do: "#{@prefix}:commands"

  @doc "Mendel meta-agent policy optimization events"
  def mendel_policy, do: "#{@prefix}:mendel:policy"

  # Run Lifecycle Topics
  @doc "Run lifecycle events: started, status, finished"
  @spec run(term()) :: term()
  @doc """
  Executes run.

    iex> Prismatic.Runtime.Topics.run(arg_1)
    result

    iex> Prismatic.Runtime.Topics.run(arg_2)
    result

    iex> Prismatic.Runtime.Topics.run(arg_3)
    result
  """
  def run(event) when event in ~w(started status finished)a do
    "#{@prefix}:run:#{event}"
  end

  @spec run(term()) :: term()
  def run(event) when is_binary(event) and event in ~w(started status finished) do
    "#{@prefix}:run:#{event}"
  end

  # Step Execution Topics
  @doc "Step execution events: enqueued, started, finished, failed, timeout, retry"
  @spec step(term()) :: term()
  @doc """
  Executes step.

    iex> Prismatic.Runtime.Topics.step(arg_1)
    result

    iex> Prismatic.Runtime.Topics.step(arg_2)
    result

    iex> Prismatic.Runtime.Topics.step(arg_3)
    result
  """
  def step(event) when event in ~w(enqueued started finished failed timeout retry)a do
    "#{@prefix}:step:#{event}"
  end

  def step(event)
      when is_binary(event) and event in ~w(enqueued started finished failed timeout retry) do
    "#{@prefix}:step:#{event}"
  end

  @doc "List all valid run events"
  def run_events, do: ~w(started status finished)

  @doc "List all valid step events"
  def step_events, do: ~w(enqueued started finished failed timeout retry)

  @doc "List all core system topics"
  @spec core_topics() :: term()
  def core_topics do
    [
      heartbeat(),
      commands(),
      mendel_policy()
    ]
  end

  @doc "Generate all run topics"
  @spec all_run_topics() :: list()
  def all_run_topics do
    Enum.map(run_events(), &run/1)
  end

  @doc "Generate all step topics"
  @spec all_step_topics() :: list()
  def all_step_topics do
    Enum.map(step_events(), &step/1)
  end

  @doc "List all system topics"
  @spec all_topics() :: list()
  def all_topics do
    core_topics() ++ all_run_topics() ++ all_step_topics()
  end

  @doc "Validate if a topic follows the prismatic namespace"
  def valid_topic?(topic) when is_binary(topic) do
    String.starts_with?(topic, @prefix <> ":")
  end

  def valid_topic?(_), do: false

  @doc "Extract event type from a topic"
  @spec extract_event(term()) :: term()
  @doc """
  Executes extract event.

    iex> Prismatic.Runtime.Topics.extract_event(arg_1)
    result

    iex> Prismatic.Runtime.Topics.extract_event(arg_2)
    result

    iex> Prismatic.Runtime.Topics.extract_event(arg_3)
    result
  """
  def extract_event(topic) when is_binary(topic) do
    case String.split(topic, ":") do
      ["prismatic", "run", event] -> {:run, event}
      ["prismatic", "step", event] -> {:step, event}
      ["prismatic", "heartbeat"] -> {:heartbeat, nil}
      ["prismatic", "commands"] -> {:commands, nil}
      ["prismatic", "mendel", "policy"] -> {:mendel, "policy"}
      _ -> {:unknown, nil}
    end
  end

  @doc "Check if topic is a run topic"
  def run_topic?(topic), do: String.starts_with?(topic, "#{@prefix}:run:")

  @doc "Check if topic is a step topic"
  def step_topic?(topic), do: String.starts_with?(topic, "#{@prefix}:step:")

  @doc "Check if topic is the heartbeat topic"
  def heartbeat_topic?(topic), do: topic == heartbeat()

  @doc "Check if topic is a command topic"
  def command_topic?(topic), do: topic == commands()

  @doc "Check if topic is a mendel topic"
  def mendel_topic?(topic), do: String.starts_with?(topic, "#{@prefix}:mendel:")
end
