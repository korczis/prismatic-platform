defmodule Prismatic.Blackboard.Integrations.AgentRuntime do
  @moduledoc """
  Bridge between `PrismaticAgents.Runtime.Agent` task results and the
  event-sourced Blackboard.

  Two ways to use it:

  ## 1. Explicit record (recommended for callers that already know the board_id)

      {:ok, result} = PrismaticAgents.execute_task("osint-engines-specialist", task)

      Prismatic.Blackboard.Integrations.AgentRuntime.record_agent_result(
        board_id,
        "osint-engines-specialist",
        result,
        run_id: run_id,
        confidence: 0.85,
        actor: %{kind: :agent, id: "osint-engines-specialist"}
      )

  ## 2. Telemetry-driven auto-append

  Callers who already use `PrismaticAgents.Telemetry.execute_span/4` can
  inject `board_id` into the metadata map; the attached handler picks it
  up automatically:

      PrismaticAgents.Telemetry.execute_span(
        agent_id,
        :osint_search,
        %{board_id: board_id, run_id: run_id, model: "claude-3.5-sonnet"},
        fn ->
          # task body — return value becomes :result in metadata
        end
      )

      # Once at boot:
      Prismatic.Blackboard.Integrations.AgentRuntime.attach()

  Type inference: agent_id is mapped to a Blackboard entry type via the
  built-in `infer_entry_type/2` table. Override per call by passing
  `entry_type: :evidence` (or similar) into the metadata map.

  All entries created via this integration carry an idempotency key
  derived from `run_id <> ":" <> agent_id` (or the explicit
  `:idempotency_key` opt) so retries are safe.
  """

  require Logger

  alias Prismatic.Blackboard

  @handler_id "blackboard-agent-runtime-integration"

  @default_entry_types %{
    "osint-engines-specialist" => :observation,
    "email-intelligence-specialist" => :evidence,
    "czech-business-intelligence-specialist" => :evidence,
    "czech-legal-specialist" => :artifact,
    "domain-intelligence-specialist" => :artifact,
    "risk-intelligence-commander" => :claim,
    "identity-intelligence-commander" => :hypothesis,
    "threat-analyst" => :claim
  }

  @doc """
  Append an entry derived from an agent's task result.

  ## Required arguments

    - `board_id` — UUID of the target board
    - `agent_id` — string identifier of the agent
    - `result` — map with at least one of `:summary`/`:text`/`:title`/`:statement`
      or a string (wrapped automatically)

  ## Options

    - `:run_id` — investigation/run identifier for idempotency
    - `:trace_id` — telemetry trace correlation id
    - `:model` — model identifier (e.g. "claude-3.5-sonnet")
    - `:confidence` — 0.0..1.0
    - `:entry_type` — override the inferred type
    - `:actor` — caller-supplied actor (defaults to `%{kind: :agent, id: agent_id}`)
    - `:idempotency_key` — override the derived key
  """
  @spec record_agent_result(Ecto.UUID.t(), String.t(), map() | String.t(), keyword()) ::
          {:ok, Blackboard.Entry.t()} | {:error, term()}
  def record_agent_result(board_id, agent_id, result, opts \\ [])

  def record_agent_result(board_id, agent_id, result, opts)
      when is_binary(board_id) and is_binary(agent_id) and is_map(result) do
    type = opts[:entry_type] || infer_entry_type(agent_id, opts[:task_type])
    body = result_to_body(type, result)
    confidence = opts[:confidence]

    provenance =
      %{
        "source" => "agent",
        "agent_id" => agent_id,
        "task_type" => stringify(opts[:task_type]),
        "model" => opts[:model],
        "run_id" => opts[:run_id],
        "trace_id" => opts[:trace_id],
        "confidence" => confidence,
        "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
      }
      |> Enum.reject(fn {_k, v} -> is_nil(v) end)
      |> Map.new()

    actor = opts[:actor] || %{kind: :agent, id: agent_id}
    key = opts[:idempotency_key] || derive_key(agent_id, opts)

    Blackboard.append_entry(
      board_id,
      %{type: type, body: body, confidence: confidence, provenance: provenance},
      actor: actor,
      idempotency_key: key
    )
  end

  def record_agent_result(board_id, agent_id, result, opts) when is_binary(result) do
    record_agent_result(board_id, agent_id, %{"summary" => result}, opts)
  end

  def record_agent_result(_, _, _, _), do: {:error, :invalid_arguments}

  @doc """
  Attach the telemetry handler. Idempotent. Listens to:
    [:prismatic, :agents, :execute, :stop]
    [:prismatic_agents, :task, :completed]
  Both forms are supported because the upstream emitter has been observed
  to use either prefix in different platform locations.
  """
  @spec attach() :: :ok
  def attach do
    case :telemetry.attach_many(
           @handler_id,
           events(),
           &__MODULE__.handle_event/4,
           %{}
         ) do
      :ok -> :ok
      {:error, :already_exists} -> :ok
    end
  end

  @spec detach() :: :ok
  def detach do
    :telemetry.detach(@handler_id)
    :ok
  end

  @spec events() :: [[atom()]]
  def events do
    [
      [:prismatic, :agents, :execute, :stop],
      [:prismatic_agents, :task, :completed]
    ]
  end

  @spec infer_entry_type(String.t(), atom() | String.t() | nil) ::
          Blackboard.Entry.entry_type()
  def infer_entry_type(agent_id, _task_type \\ nil) when is_binary(agent_id) do
    Map.get(@default_entry_types, agent_id, :artifact)
  end

  @doc false
  def handle_event([:prismatic, :agents, :execute, :stop], measurements, metadata, _config) do
    handle_completion(metadata, measurements)
  end

  def handle_event([:prismatic_agents, :task, :completed], measurements, metadata, _config) do
    handle_completion(metadata, measurements)
  end

  def handle_event(_other, _, _, _), do: :ok

  defp handle_completion(metadata, measurements) do
    case extract_required(metadata) do
      {:ok, %{board_id: board_id, agent_id: agent_id, result: result}} ->
        record_agent_result(
          board_id,
          agent_id,
          result,
          run_id: Map.get(metadata, :run_id),
          trace_id: Map.get(metadata, :trace_id),
          model: Map.get(metadata, :model),
          task_type: Map.get(metadata, :task_type),
          confidence: Map.get(metadata, :confidence) || Map.get(measurements, :confidence)
        )
        |> case do
          {:ok, _entry} ->
            :ok

          {:error, reason} ->
            Logger.warning(
              "[blackboard.agent_runtime] auto-append failed: #{inspect(reason)} agent=#{agent_id}"
            )

            :ok
        end

      :skip ->
        :ok
    end
  rescue
    err ->
      Logger.warning(
        "[blackboard.agent_runtime] handler raised: " <>
          Exception.format(:error, err, __STACKTRACE__)
      )

      :ok
  end

  defp extract_required(metadata) do
    board_id = Map.get(metadata, :board_id)
    agent_id = Map.get(metadata, :agent_id)
    result = Map.get(metadata, :result)

    cond do
      not is_binary(board_id) -> :skip
      not is_binary(agent_id) -> :skip
      not is_map(result) and not is_binary(result) -> :skip
      true -> {:ok, %{board_id: board_id, agent_id: agent_id, result: result}}
    end
  end

  # ----------------------------------------------------------------------------
  # body shaping per entry type
  # ----------------------------------------------------------------------------

  defp result_to_body(:claim, %{} = result) do
    %{
      "statement" =>
        first_present(result, ["statement", :statement, "summary", :summary]) || "(unspecified)",
      "domain" => first_present(result, ["domain", :domain]) || "agent"
    }
  end

  defp result_to_body(:evidence, %{} = result) do
    %{
      "summary" => first_present(result, ["summary", :summary, "text", :text]) || "(unspecified)",
      "direction" => first_present(result, ["direction", :direction]) || "neutral",
      "reliability" => maybe_float(first_present(result, ["reliability", :reliability]))
    }
    |> drop_nils()
  end

  defp result_to_body(:hypothesis, %{} = result) do
    %{
      "statement" =>
        first_present(result, ["statement", :statement, "summary", :summary]) || "(unspecified)",
      "prior" => maybe_float(first_present(result, ["prior", :prior]))
    }
    |> drop_nils()
  end

  defp result_to_body(:task, %{} = result) do
    %{
      "title" => first_present(result, ["title", :title, "summary", :summary]) || "(unspecified)",
      "priority" => first_present(result, ["priority", :priority]) || "normal"
    }
  end

  defp result_to_body(:decision, %{} = result) do
    %{
      "verdict" =>
        first_present(result, ["verdict", :verdict, "summary", :summary]) || "(unspecified)",
      "rationale" => first_present(result, ["rationale", :rationale]) || "(no rationale)"
    }
  end

  defp result_to_body(:signal, %{} = result) do
    %{
      "kind" => first_present(result, ["kind", :kind]) || "agent_signal",
      "data" => Map.drop(result, ["kind", :kind, "severity", :severity]),
      "severity" => first_present(result, ["severity", :severity]) || "info"
    }
  end

  defp result_to_body(:observation, %{} = result) do
    %{"summary" => first_present(result, ["summary", :summary, "text", :text]) || "(unspecified)"}
  end

  defp result_to_body(:artifact, %{} = result) do
    %{
      "ref" => first_present(result, ["ref", :ref, "url", :url, "id", :id]) || "(unspecified)",
      "kind" => first_present(result, ["kind", :kind]) || "doc"
    }
  end

  defp result_to_body(:human_note, %{} = result) do
    %{
      "author" => first_present(result, ["author", :author]) || "agent",
      "text" => first_present(result, ["text", :text, "summary", :summary]) || "(unspecified)"
    }
  end

  defp result_to_body(:conflict, %{} = result), do: result

  defp first_present(map, keys) do
    Enum.find_value(keys, fn k ->
      case Map.get(map, k) do
        v when is_binary(v) and v != "" -> v
        v when is_number(v) -> v
        _ -> nil
      end
    end)
  end

  defp maybe_float(nil), do: nil
  defp maybe_float(v) when is_float(v), do: v
  defp maybe_float(v) when is_integer(v), do: v * 1.0

  defp maybe_float(v) when is_binary(v) do
    case Float.parse(v) do
      {f, _} -> f
      :error -> nil
    end
  end

  defp maybe_float(_), do: nil

  defp drop_nils(%{} = map) do
    Enum.reject(map, fn {_k, v} -> is_nil(v) end) |> Map.new()
  end

  defp derive_key(agent_id, opts) do
    case opts[:run_id] do
      nil -> nil
      run_id when is_binary(run_id) -> run_id <> ":" <> agent_id
      _ -> nil
    end
  end

  defp stringify(nil), do: nil
  defp stringify(a) when is_atom(a), do: Atom.to_string(a)
  defp stringify(s) when is_binary(s), do: s
  defp stringify(other), do: inspect(other)
end
