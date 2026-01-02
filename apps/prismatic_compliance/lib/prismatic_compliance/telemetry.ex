defmodule PrismaticCompliance.Telemetry do
  @moduledoc """
  Telemetry integration for PrismaticCompliance.

  Emits telemetry events for compliance framework operations including
  framework evaluation, control evaluation, and API calls.

  ## Events

  ### Framework Evaluation
  - `[:compliance, :framework, :evaluated]`
    - Measurements: `%{duration: integer(), finding_count: integer(), evidence_count: integer()}`
    - Metadata: `%{framework_id: atom(), compliance_score: float(), target: term()}`

  ### Control Evaluation
  - `[:compliance, :control, :evaluated]`
    - Measurements: `%{duration: integer(), evidence_matched: integer()}`
    - Metadata: `%{control_id: String.t(), status: atom(), score: float()}`

  ### API Calls
  - `[:compliance, :api, :called]`
    - Measurements: `%{duration: integer()}`
    - Metadata: `%{function: atom(), args_count: integer(), result: atom()}`

  ## Usage

  Attach handlers in your application startup:

      :telemetry.attach_many(
        "compliance-logger",
        [
          [:compliance, :framework, :evaluated],
          [:compliance, :control, :evaluated],
          [:compliance, :api, :called]
        ],
        &MyHandler.handle_event/4,
        %{}
      )

  """

  @doc """
  Emits a telemetry event for framework evaluation.

  ## Parameters

  - `framework_id` - The framework that was evaluated
  - `target` - The target being evaluated (investigation ID, etc.)
  - `duration_ms` - Duration of evaluation in milliseconds
  - `metrics` - Map containing `finding_count`, `evidence_count`, `compliance_score`

  ## Examples

      Telemetry.emit_framework_evaluated(:nis2, "inv-123", 150, %{
        finding_count: 13,
        evidence_count: 25,
        compliance_score: 0.72
      })

  """
  @spec emit_framework_evaluated(atom(), term(), non_neg_integer(), map()) :: :ok
  @doc """
  Emits framework evaluated given framework id and given target and given duration ms and given metrics.

iex> PrismaticCompliance.Telemetry.emit_framework_evaluated("id_1", arg_1, arg_1, arg_1)
    result

iex> PrismaticCompliance.Telemetry.emit_framework_evaluated("id_2", arg_2, arg_2, arg_2)
    result

iex> PrismaticCompliance.Telemetry.emit_framework_evaluated("id_3", arg_3, arg_3, arg_3)
    result
  """
  def emit_framework_evaluated(framework_id, target, duration_ms, metrics) do
    :telemetry.execute(
      [:compliance, :framework, :evaluated],
      %{
        duration: duration_ms,
        finding_count: Map.get(metrics, :finding_count, 0),
        evidence_count: Map.get(metrics, :evidence_count, 0)
      },
      %{
        framework_id: framework_id,
        target: target,
        compliance_score: Map.get(metrics, :compliance_score, 0.0),
        status: Map.get(metrics, :status, :success)
      }
    )
  end

  @doc """
  Emits a telemetry event for control evaluation.

  ## Parameters

  - `control_id` - The control that was evaluated
  - `duration_ms` - Duration of evaluation in milliseconds
  - `status` - Result status (:compliant, :partial, :non_compliant, :not_assessed)
  - `metrics` - Map containing `evidence_matched`, `score`

  ## Examples

      Telemetry.emit_control_evaluated("NIS2-SEC-001-C1", 5, :compliant, %{
        evidence_matched: 3,
        score: 0.95
      })

  """
  @spec emit_control_evaluated(String.t(), non_neg_integer(), atom(), map()) :: :ok
  @doc """
  Emits control evaluated given control id and given duration ms and given status and given metrics.

iex> PrismaticCompliance.Telemetry.emit_control_evaluated("id_1", arg_1, arg_1, arg_1)
    result

iex> PrismaticCompliance.Telemetry.emit_control_evaluated("id_2", arg_2, arg_2, arg_2)
    result

iex> PrismaticCompliance.Telemetry.emit_control_evaluated("id_3", arg_3, arg_3, arg_3)
    result
  """
  def emit_control_evaluated(control_id, duration_ms, status, metrics) do
    :telemetry.execute(
      [:compliance, :control, :evaluated],
      %{
        duration: duration_ms,
        evidence_matched: Map.get(metrics, :evidence_matched, 0)
      },
      %{
        control_id: control_id,
        status: status,
        score: Map.get(metrics, :score, 0.0)
      }
    )
  end

  @doc """
  Emits a telemetry event for API calls.

  ## Parameters

  - `function` - The function that was called
  - `duration_ms` - Duration of the call in milliseconds
  - `result` - Result type (:ok, :error)
  - `metadata` - Additional metadata

  ## Examples

      Telemetry.emit_api_called(:evaluate_framework, 200, :ok, %{
        framework_id: :nis2,
        target: "inv-123"
      })

  """
  @spec emit_api_called(atom(), non_neg_integer(), atom(), map()) :: :ok
  @doc """
  Emits api called given function and given duration ms and given result.

iex> PrismaticCompliance.Telemetry.emit_api_called(fn x -> x end, arg_1, arg_1, arg_1)
    result

iex> PrismaticCompliance.Telemetry.emit_api_called(fn x -> x end, arg_2, arg_2, arg_2)
    result

iex> PrismaticCompliance.Telemetry.emit_api_called(fn x -> x end, arg_3, arg_3, arg_3)
    result
  """
  def emit_api_called(function, duration_ms, result, metadata \\ %{}) do
    :telemetry.execute(
      [:compliance, :api, :called],
      %{
        duration: duration_ms
      },
      Map.merge(metadata, %{
        function: function,
        result: result
      })
    )
  end

  @doc """
  Wraps a function with telemetry timing and event emission.

  ## Parameters

  - `event_name` - The base event name (without prefix)
  - `metadata` - Metadata to include in the event
  - `fun` - Function to execute and time

  ## Returns

  The result of the function, with telemetry emitted.

  ## Examples

      result = Telemetry.span(:framework_evaluation, %{framework_id: :nis2}, fn ->
        PrismaticCompliance.assess(results, :nis2)
      end)

  """
  @spec span(atom(), map(), (-> term())) :: term()
  @doc """
  Executes span.

iex> PrismaticCompliance.Telemetry.span("name_1", arg_1, fn x -> x end)
    result

iex> PrismaticCompliance.Telemetry.span("name_2", arg_2, fn x -> x end)
    result

iex> PrismaticCompliance.Telemetry.span("name_3", arg_3, fn x -> x end)
    result
  """
  def span(event_name, metadata, fun) when is_function(fun, 0) do
    start_time = System.monotonic_time(:millisecond)

    try do
      result = fun.()
      duration = System.monotonic_time(:millisecond) - start_time

      result_type = case result do
        {:ok, _} -> :ok
        {:error, _} -> :error
        :ok -> :ok
        :error -> :error
        _ -> :ok
      end

      emit_api_called(event_name, duration, result_type, metadata)
      result
    rescue
      e ->
        duration = System.monotonic_time(:millisecond) - start_time
        emit_api_called(event_name, duration, :error, Map.put(metadata, :error, inspect(e)))
        reraise e, __STACKTRACE__
    end
  end

  @doc """
  Returns a list of all telemetry events emitted by this module.

  Useful for attaching handlers to all compliance events at once.

  ## Examples

      :telemetry.attach_many("my-handler", Telemetry.events(), &handler/4, nil)

  """
  @spec events() :: [[atom()]]
  def events do
    [
      [:compliance, :framework, :evaluated],
      [:compliance, :control, :evaluated],
      [:compliance, :api, :called]
    ]
  end
end
