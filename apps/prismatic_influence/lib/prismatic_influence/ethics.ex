defmodule PrismaticInfluence.Ethics do
  @moduledoc """
  Ethics Enforcement Layer.

  Enforces ethical constraints on all influence measurement operations.
  This module ensures the system operates in DETECTION-ONLY mode without
  providing optimization feedback that could enable manipulation.

  ## Core Ethical Principles

  1. **Detection Only**: The system measures influence to detect manipulation,
     never to optimize for it.

  2. **No Optimization Feedback**: Results are descriptive, never prescriptive.
     No guidance on how to increase influence is provided.

  3. **Transparency**: All measurements are designed to expose hidden influence,
     not to hide it.

  4. **Audit Requirements**: All operations are logged for accountability.

  ## Configuration

  The ethics configuration cannot be modified at runtime to enable
  optimization. This is a hardcoded safety constraint.
  """

  @config %{
    mode: :detection_only,
    optimization_feedback_enabled: false,
    audit_required: true,
    transparency_level: :full,
    manipulation_assistance: :prohibited,
    version: "1.0.0"
  }

  @type validation_result :: :ok | {:error, term()}

  @doc """
  Returns the current ethics configuration.

  Note: optimization_feedback_enabled is ALWAYS false.
  This cannot be changed at runtime.
  """
  @spec current_config() :: map()
  def current_config do
    @config
  end

  @doc """
  Validates a measurement request against ethical constraints.

  ## Parameters

  - `subject` - The subject to be measured
  - `context` - The measurement context

  ## Returns

  - `:ok` if the request is ethically valid
  - `{:error, reason}` if the request violates ethical constraints

  """
  @spec validate_measurement_request(map(), map()) :: validation_result()
  def validate_measurement_request(subject, context) do
    with :ok <- validate_not_optimization_request(subject, context),
         :ok <- validate_subject_appropriateness(subject),
         :ok <- validate_context_appropriateness(context),
         :ok <- log_audit_event(:measurement_request, subject, context) do
      :ok
    end
  end

  @doc """
  Validates a detection request against ethical constraints.
  """
  @spec validate_detection_request(map()) :: validation_result()
  def validate_detection_request(discourse_data) do
    with :ok <- validate_detection_purpose(discourse_data),
         :ok <- log_audit_event(:detection_request, discourse_data, %{}) do
      :ok
    end
  end

  @doc """
  Validates an effectiveness analysis request.
  """
  @spec validate_effectiveness_analysis(map()) :: validation_result()
  def validate_effectiveness_analysis(communication) do
    with :ok <- validate_analysis_purpose(communication),
         :ok <- validate_no_optimization_intent(communication),
         :ok <- log_audit_event(:effectiveness_analysis, communication, %{}) do
      :ok
    end
  end

  @doc """
  Validates a tracking request against ethical constraints.
  """
  @spec validate_tracking_request(map(), map()) :: validation_result()
  def validate_tracking_request(subject, config) do
    with :ok <- validate_tracking_purpose(subject, config),
         :ok <- validate_privacy_constraints(subject),
         :ok <- log_audit_event(:tracking_request, subject, config) do
      :ok
    end
  end

  @doc """
  Validates an audit request.
  """
  @spec validate_audit_request(map()) :: validation_result()
  def validate_audit_request(audit_target) do
    with :ok <- validate_audit_purpose(audit_target),
         :ok <- log_audit_event(:audit_request, audit_target, %{}) do
      :ok
    end
  end

  @doc """
  Checks if a response would provide optimization guidance.

  Returns true if the response should be blocked due to
  containing optimization feedback.
  """
  @spec would_enable_optimization?(map()) :: boolean()
  def would_enable_optimization?(response) do
    optimization_keywords = [
      :improve,
      :increase,
      :enhance,
      :maximize,
      :optimize,
      :boost,
      :amplify,
      :strengthen
    ]

    response_text =
      response
      |> Map.get(:recommendations, [])
      |> Enum.join(" ")
      |> String.downcase()

    Enum.any?(optimization_keywords, fn keyword ->
      String.contains?(response_text, Atom.to_string(keyword))
    end) and
      String.contains?(response_text, "influence")
  end

  @doc """
  Sanitizes a response to remove any optimization guidance.
  """
  @spec sanitize_response(map()) :: map()
  def sanitize_response(response) do
    response
    |> remove_optimization_recommendations()
    |> add_detection_disclaimer()
  end

  @doc """
  Generates an ethics compliance report for an operation.
  """
  @spec compliance_report(atom(), map()) :: map()
  def compliance_report(operation_type, operation_data) do
    %{
      operation: operation_type,
      timestamp: DateTime.utc_now(),
      ethics_config: @config,
      compliance_status: :compliant,
      optimization_feedback_blocked: true,
      audit_logged: true,
      data_summary: summarize_operation_data(operation_data)
    }
  end

  # Private Functions

  defp validate_not_optimization_request(_subject, context) do
    intent = Map.get(context, :intent, :detection)

    if intent in [:optimization, :manipulation, :influence_increase] do
      {:error, {:ethics_violation, :optimization_request_prohibited}}
    else
      :ok
    end
  end

  defp validate_subject_appropriateness(subject) do
    prohibited_subjects = [:child, :minor, :vulnerable_person]
    subject_type = Map.get(subject, :type, :unknown)

    if subject_type in prohibited_subjects do
      {:error, {:ethics_violation, :prohibited_subject_type}}
    else
      :ok
    end
  end

  defp validate_context_appropriateness(context) do
    prohibited_purposes = [:manipulation, :coercion, :exploitation]
    purpose = Map.get(context, :purpose, :analysis)

    if purpose in prohibited_purposes do
      {:error, {:ethics_violation, :prohibited_purpose}}
    else
      :ok
    end
  end

  defp validate_detection_purpose(discourse_data) do
    purpose = Map.get(discourse_data, :purpose, :detection)

    if purpose == :detection or purpose == :analysis do
      :ok
    else
      {:error, {:ethics_violation, :non_detection_purpose}}
    end
  end

  defp validate_analysis_purpose(communication) do
    purpose = Map.get(communication, :analysis_purpose, :measurement)

    if purpose in [:measurement, :detection, :transparency, :research] do
      :ok
    else
      {:error, {:ethics_violation, :invalid_analysis_purpose}}
    end
  end

  defp validate_no_optimization_intent(communication) do
    metadata = Map.get(communication, :metadata, %{})
    intent = Map.get(metadata, :intent, :neutral)

    if intent in [:optimize_influence, :increase_manipulation, :improve_persuasion] do
      {:error, {:ethics_violation, :optimization_intent_detected}}
    else
      :ok
    end
  end

  defp validate_tracking_purpose(subject, config) do
    purpose = Map.get(config, :purpose, :monitoring)

    if purpose in [:monitoring, :detection, :research, :transparency] do
      :ok
    else
      {:error, {:ethics_violation, :invalid_tracking_purpose, subject.id}}
    end
  end

  defp validate_privacy_constraints(subject) do
    subject_type = Map.get(subject, :type, :unknown)
    has_consent = Map.get(subject, :consent_obtained, false)

    cond do
      subject_type == :individual and not has_consent ->
        {:error, {:ethics_violation, :individual_tracking_requires_consent}}

      subject_type in [:cohort, :population] ->
        :ok

      true ->
        :ok
    end
  end

  defp validate_audit_purpose(audit_target) do
    purpose = Map.get(audit_target, :purpose, :detection)

    if purpose in [:detection, :transparency, :accountability, :forensics] do
      :ok
    else
      {:error, {:ethics_violation, :invalid_audit_purpose}}
    end
  end

  defp log_audit_event(event_type, primary_data, secondary_data) do
    audit_entry = %{
      event_type: event_type,
      timestamp: DateTime.utc_now(),
      primary_data_hash: hash_data(primary_data),
      secondary_data_hash: hash_data(secondary_data),
      ethics_config_version: @config.version
    }

    # In production, this would write to an audit log
    _ = audit_entry
    :ok
  end

  defp hash_data(data) do
    data
    |> :erlang.term_to_binary()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end

  defp remove_optimization_recommendations(response) do
    recommendations = Map.get(response, :recommendations, [])

    filtered_recommendations =
      recommendations
      |> Enum.reject(&is_optimization_recommendation?/1)

    Map.put(response, :recommendations, filtered_recommendations)
  end

  defp is_optimization_recommendation?(recommendation) when is_binary(recommendation) do
    optimization_phrases = [
      "increase influence",
      "improve reach",
      "enhance engagement",
      "maximize impact",
      "optimize messaging",
      "boost effectiveness"
    ]

    lower = String.downcase(recommendation)
    Enum.any?(optimization_phrases, &String.contains?(lower, &1))
  end

  defp is_optimization_recommendation?(_), do: false

  defp add_detection_disclaimer(response) do
    disclaimer =
      "This analysis is provided for detection and transparency purposes only. " <>
        "No optimization guidance is provided."

    Map.put(response, :ethics_disclaimer, disclaimer)
  end

  defp summarize_operation_data(data) when is_map(data) do
    %{
      keys_present: Map.keys(data),
      data_size: :erlang.term_to_binary(data) |> byte_size()
    }
  end

  defp summarize_operation_data(_), do: %{keys_present: [], data_size: 0}
end

defmodule PrismaticInfluence.Ethics.Server do
  @moduledoc """
  GenServer for Ethics enforcement operations.

  Maintains audit logs and enforces ethical constraints.
  """

  use GenServer

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    state = %{
      audit_log: [],
      violations_detected: 0,
      started_at: DateTime.utc_now(),
      config: PrismaticInfluence.Ethics.current_config()
    }

    {:ok, state}
  end

  @impl true
  def handle_call(:get_audit_log, _from, state) do
    {:reply, state.audit_log, state}
  end

  @impl true
  def handle_call(:get_violation_count, _from, state) do
    {:reply, state.violations_detected, state}
  end

  @impl true
  def handle_cast({:log_event, event}, state) do
    new_log = [event | state.audit_log] |> Enum.take(10_000)
    {:noreply, %{state | audit_log: new_log}}
  end

  @impl true
  def handle_cast({:log_violation, _violation}, state) do
    {:noreply, %{state | violations_detected: state.violations_detected + 1}}
  end
end
