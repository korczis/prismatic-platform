defmodule Prismatic.Blackboard.Integrations.DecisionPipeline do
  @moduledoc """
  Bridge between `Prismatic.DecisionPipeline` and the event-sourced Blackboard.

  Two ways to use it:

  ## 1. Explicit push (recommended for callers that already know the board_id)

      {:ok, decision} = Prismatic.DecisionPipeline.run(input, source: :liveview_dd)

      Prismatic.Blackboard.Integrations.DecisionPipeline.record_decision(
        board_id,
        decision,
        actor: %{kind: :system, id: "decision_pipeline"}
      )

  ## 2. Run-and-record convenience wrapper

      {:ok, decision, entry} =
        Prismatic.Blackboard.Integrations.DecisionPipeline.run_and_record(
          board_id,
          input,
          pipeline_opts: [source: :liveview_dd],
          actor: %{kind: :human, id: user_id, role: :analyst}
        )

  ## 3. Telemetry observer (logs decision-pipeline activity but does NOT
     auto-append — telemetry metadata doesn't carry the full Decision struct
     in the upstream emitter at `apps/prismatic_core/lib/prismatic/decision_pipeline.ex`.
     Auto-append would require an upstream change there. For now this handler
     simply emits a Blackboard-namespaced telemetry event so observability
     dashboards can correlate decisions with boards by `decision_id`.)

      Prismatic.Blackboard.Integrations.DecisionPipeline.attach()

  All idempotency keys default to the Decision's UUID (`decision.id`), making
  retries safe.
  """

  require Logger

  alias Prismatic.Blackboard

  @handler_id "blackboard-decision-pipeline-integration"

  @doc """
  Append a `:decision` entry on `board_id` reflecting the given Decision.

  Returns `{:ok, entry}` on success, `{:error, reason}` otherwise.

  Body shape (validated by `Prismatic.Blackboard.Entry.validate_body/2`):

      %{
        "verdict" => "<decision.decision serialized>",
        "rationale" => "<short explanation summary>",
        "decision_pipeline_id" => decision.id
      }

  Provenance includes the upstream pipeline metadata so future agents can
  trace where the decision came from.
  """
  @spec record_decision(Ecto.UUID.t(), struct() | map(), keyword()) ::
          {:ok, Blackboard.Entry.t()} | {:error, term()}
  def record_decision(board_id, decision, opts \\ [])

  def record_decision(board_id, %{__struct__: _} = decision, opts) when is_binary(board_id) do
    do_record_decision(board_id, decision_to_map(decision), opts)
  end

  def record_decision(board_id, %{} = decision, opts) when is_binary(board_id) do
    do_record_decision(board_id, decision, opts)
  end

  defp do_record_decision(board_id, decision_map, opts) do
    decision_id = decision_map[:id] || decision_map["id"]

    if valid_decision_id?(decision_id) do
      append_decision_entry(board_id, decision_map, decision_id, opts)
    else
      {:error, :missing_decision_id}
    end
  end

  defp valid_decision_id?(id), do: is_binary(id) and id != ""

  defp append_decision_entry(board_id, decision_map, decision_id, opts) do
    verdict = serialize_verdict(decision_map[:decision] || decision_map["decision"])
    confidence = decision_map[:confidence] || decision_map["confidence"]
    explanation = decision_map[:explanation] || decision_map["explanation"] || %{}
    metadata = decision_map[:metadata] || decision_map["metadata"] || %{}

    body = %{
      "verdict" => verdict,
      "rationale" => rationale(explanation, decision_map),
      "decision_pipeline_id" => decision_id
    }

    provenance = %{
      "source" => "decision_pipeline",
      "decision_id" => decision_id,
      "decision_metadata" => sanitize_metadata(metadata)
    }

    Blackboard.append_entry(
      board_id,
      %{type: :decision, body: body, confidence: confidence, provenance: provenance},
      actor: opts[:actor],
      idempotency_key: opts[:idempotency_key] || decision_id
    )
  end

  @doc """
  Run `Prismatic.DecisionPipeline.run/2` and on success append a `:decision`
  entry to `board_id`. Returns `{:ok, decision, entry}` on full success,
  `{:ok, decision}` if the pipeline succeeded but the append failed (the
  decision result is preserved so callers don't lose it), or `{:error, reason}`
  if the pipeline itself errored.
  """
  @spec run_and_record(Ecto.UUID.t(), map(), keyword()) ::
          {:ok, struct() | map(), Blackboard.Entry.t()}
          | {:ok, struct() | map()}
          | {:error, term()}
  def run_and_record(board_id, input, opts \\ []) when is_binary(board_id) and is_map(input) do
    case ensure_pipeline_loaded() do
      :ok -> do_run_and_record(board_id, input, opts)
      :error -> {:error, :decision_pipeline_unavailable}
    end
  end

  defp do_run_and_record(board_id, input, opts) do
    pipeline_opts = Keyword.get(opts, :pipeline_opts, [])
    actor = Keyword.get(opts, :actor)

    case Prismatic.DecisionPipeline.run(input, pipeline_opts) do
      {:ok, decision} -> attempt_record(board_id, decision, actor)
      {:error, _decision} = err -> err
    end
  end

  defp attempt_record(board_id, decision, actor) do
    case record_decision(board_id, decision, actor: actor) do
      {:ok, entry} ->
        {:ok, decision, entry}

      {:error, reason} ->
        Logger.warning(
          "[blackboard.decision_pipeline] decision succeeded but board append failed: #{inspect(reason)}"
        )

        {:ok, decision}
    end
  end

  @doc """
  Attach the telemetry observer + auto-append handler.

  As of the upstream change in `apps/prismatic_core/lib/prismatic/decision_pipeline.ex`
  the `[:prismatic, :decision, :complete]` event metadata now carries the
  full `decision.metadata` map under the `:decision_metadata` key. When that
  map contains `:board_id`, this handler auto-appends a `:decision` entry
  with provenance derived from the telemetry payload.

  The append is idempotent (keyed on `decision_id`) and best-effort: any
  failure (validation, store unavailable, etc.) is logged at warning level
  and swallowed — telemetry handlers never raise.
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
      [:prismatic, :decision, :complete],
      [:prismatic, :decision, :stage, :exception]
    ]
  end

  @doc false
  def handle_event(
        [:prismatic, :decision, :complete],
        measurements,
        metadata,
        _config
      ) do
    Prismatic.Blackboard.Telemetry.emit(
      [:integration, :decision, :observed],
      %{count: 1, confidence: Map.get(measurements, :confidence, 0.0)},
      %{
        decision_id: Map.get(metadata, :decision_id),
        domain: Map.get(metadata, :domain),
        status: Map.get(metadata, :status)
      }
    )

    maybe_auto_append(measurements, metadata)
    :ok
  rescue
    err ->
      Logger.warning(
        "[blackboard.decision_pipeline] telemetry observer raised: " <>
          Exception.format(:error, err, __STACKTRACE__)
      )

      :ok
  end

  def handle_event([:prismatic, :decision, :stage, :exception], _measurements, metadata, _) do
    Logger.warning(
      "[blackboard.decision_pipeline] decision stage raised: stage=#{inspect(Map.get(metadata, :stage))}"
    )

    :ok
  end

  # ----------------------------------------------------------------------------
  # internal helpers
  # ----------------------------------------------------------------------------

  defp maybe_auto_append(measurements, metadata) do
    decision_metadata = Map.get(metadata, :decision_metadata) || %{}
    board_id = Map.get(decision_metadata, :board_id) || Map.get(decision_metadata, "board_id")

    cond do
      not is_binary(board_id) ->
        :ok

      Map.get(metadata, :status) != :ok ->
        # Skip auto-append for failed pipelines; caller can record failures
        # explicitly via record_decision/3 if desired.
        :ok

      true ->
        decision_id = Map.get(metadata, :decision_id)
        decision_type = Map.get(metadata, :decision_type)
        confidence = Map.get(measurements, :confidence)
        domain = Map.get(metadata, :domain)

        synthesized = %{
          id: decision_id,
          decision: decision_type,
          confidence: confidence,
          explanation: %{},
          metadata: Map.put(decision_metadata, :domain, domain)
        }

        actor = Map.get(decision_metadata, :actor) || %{kind: :system, id: "decision_pipeline"}

        case record_decision(board_id, synthesized, actor: actor) do
          {:ok, _entry} ->
            :ok

          {:error, reason} ->
            Logger.warning(
              "[blackboard.decision_pipeline] auto-append failed: #{inspect(reason)} decision_id=#{decision_id}"
            )

            :ok
        end
    end
  end

  defp decision_to_map(decision) do
    Map.from_struct(decision)
  end

  defp serialize_verdict(nil), do: "(no verdict)"
  defp serialize_verdict(s) when is_binary(s), do: s
  defp serialize_verdict(a) when is_atom(a) and not is_nil(a), do: Atom.to_string(a)
  defp serialize_verdict(other), do: inspect(other)

  defp rationale(%{} = explanation, _decision) do
    explanation
    |> Map.get("reasoning") ||
      explanation
      |> Map.get(:reasoning) ||
      explanation
      |> Map.get("summary") ||
      explanation
      |> Map.get(:summary) ||
      "(no rationale)"
  end

  defp rationale(_, _), do: "(no rationale)"

  defp sanitize_metadata(%{} = metadata) do
    Map.new(metadata, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), sanitize_value(v)}
      {k, v} when is_binary(k) -> {k, sanitize_value(v)}
    end)
  end

  defp sanitize_metadata(_), do: %{}

  defp sanitize_value(%DateTime{} = dt), do: DateTime.to_iso8601(dt)

  defp sanitize_value(v) when is_atom(v) and not is_nil(v) and not is_boolean(v),
    do: Atom.to_string(v)

  defp sanitize_value(v) when is_map(v), do: sanitize_metadata(v)
  defp sanitize_value(v), do: v

  defp ensure_pipeline_loaded do
    case Code.ensure_loaded(Prismatic.DecisionPipeline) do
      {:module, _} -> :ok
      _ -> :error
    end
  end
end
