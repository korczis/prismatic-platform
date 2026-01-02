defmodule Darwinization.RuntimeIntegration do
  @moduledoc """
  Integration layer between Darwinization and RuntimeAdapter.

  Provides hooks for:
  - Task type detection from request context
  - Lineage selection before request execution
  - Outcome recording after request completion
  - Blackboard logging for deterministic replay

  ## Request Flow

  1. **Request Start**: `select_lineage_for_request/2`
     - Determines task_type from request context
     - Calls DarwinEngine.select_lineage/2
     - Logs lineage selection to Blackboard
     - Returns {lineage_id, task_type} for session metadata

  2. **Request Completion**: `record_request_outcome/3`
     - Collects execution metrics (latency, cost, success)
     - Runs IR linting if applicable
     - Creates FitnessSample
     - Records outcome via DarwinEngine
     - Logs outcome to Blackboard

  3. **Replay Mode**: `replay_lineage_decision/2`
     - Reads lineage decision from Blackboard
     - Skips selection heuristics
     - Returns recorded lineage for deterministic replay

  ## Task Type Detection

  Task types are derived from request context using configurable rules:

  - Explicit `:task_type` parameter (highest priority)
  - Context pattern matching (e.g. investigation_id → "investigation")
  - Provider/model combination (e.g. "claude-3-5" + "osint" → "osint_claude")
  - Prompt keyword analysis (fallback)
  - Default task type (last resort)

  ## Blackboard Integration

  Logs structured events for replay:

  ```elixir
  # Lineage selection event
  %{
    event_type: "lineage_selected",
    timestamp: "2025-11-15T10:30:00Z",
    session_id: "session_123",
    task_type: "email_investigation",
    lineage_id: "lin_abc123",
    selection_reason: "highest_fitness",
    fitness_score: 0.87,
    metadata: %{...}
  }

  # Outcome recorded event
  %{
    event_type: "lineage_outcome",
    timestamp: "2025-11-15T10:31:30Z",
    session_id: "session_123",
    lineage_id: "lin_abc123",
    success?: true,
    latency_ms: 1250.0,
    cost_units: 850,
    fitness_sample: %{...}
  }
  ```
  """

  require Logger
  alias Darwinization.{DarwinEngine, FitnessSample}

  @type request_context :: map()
  @type session_metadata :: map()
  @type request_outcome :: map()
  @type lineage_decision :: {String.t(), String.t()}  # {lineage_id, task_type}

  # Task type detection rules (configurable)
  @task_type_rules %{
    # Explicit task types
    explicit: %{
      "email_investigation" => "email_investigation",
      "osint_investigation" => "osint_investigation",
      "risk_assessment" => "risk_assessment",
      "identity_verification" => "identity_verification"
    },

    # Context-based patterns
    context_patterns: [
      {[:investigation_id], "investigation"},
      {[:case_id], "case_analysis"},
      {[:email], "email_investigation"},
      {[:domain], "domain_analysis"},
      {[:ip_address], "ip_investigation"}
    ],

    # Provider + model combinations
    provider_model: %{
      {:anthropic, "claude-3-5-sonnet"} => "claude_analysis",
      {:openai, "gpt-4"} => "gpt4_analysis",
      {:ollama, :any} => "local_analysis"
    },

    # Prompt keywords (simple implementation)
    prompt_keywords: %{
      ["osint", "investigation"] => "osint_investigation",
      ["email", "breach"] => "email_investigation",
      ["risk", "assessment"] => "risk_assessment",
      ["identity", "verification"] => "identity_verification"
    },

    # Default fallback
    default: "general_analysis"
  }

  @doc """
  Selects appropriate lineage for incoming request.

  ## Parameters

  - `request_context` - Map with request details (:provider, :prompt, :session_id, etc.)
  - `opts` - Selection options:
    - `:replay_mode` - Use recorded lineage decisions instead of selection
    - `:force_task_type` - Override task type detection
    - `:exclude_experimental` - Skip experimental lineages

  ## Returns

  - `{:ok, {lineage_id, task_type}}` - Selected lineage and detected task type
  - `{:error, reason}` - Selection failed

  ## Examples

      context = %{
        provider: :anthropic,
        prompt: "Investigate email security for john@example.com",
        session_id: "session_123",
        investigation_id: "inv_456"
      }

      {:ok, {lineage_id, task_type}} = RuntimeIntegration.select_lineage_for_request(context)
      # => {:ok, {"lin_abc123", "email_investigation"}}
  """
  @spec select_lineage_for_request(request_context(), keyword()) ::
    {:ok, lineage_decision()} | {:error, term()}
  def select_lineage_for_request(context, opts \\ []) do
    session_id = Map.get(context, :session_id)

    # Check if in replay mode
    if Keyword.get(opts, :replay_mode, false) do
      replay_lineage_decision(session_id, context)
    else
      # Normal selection flow
      with {:ok, task_type} <- determine_task_type(context, opts),
           {:ok, lineage} <- DarwinEngine.select_lineage(task_type, opts) do

        lineage_decision = {lineage.id, task_type}

        # Log to Blackboard for replay capability
        log_lineage_selection(session_id, lineage, task_type, context)

        {:ok, lineage_decision}
      end
    end
  end

  @doc """
  Records outcome after request completion.

  ## Parameters

  - `lineage_decision` - The {lineage_id, task_type} from request start
  - `outcome` - Map with execution results:
    - `:success?` - Boolean success indicator
    - `:latency_ms` - Execution duration
    - `:cost_units` - Resource consumption (optional)
    - `:ir_case` - IR case for linting (optional)
    - `:error` - Error details if failed
  - `session_metadata` - Session context map

  ## Returns

  - `:ok` - Outcome recorded successfully
  - `{:error, reason}` - Recording failed

  ## Examples

      outcome = %{
        success?: true,
        latency_ms: 1250.0,
        cost_units: 850,
        ir_case: ir_case_struct
      }

      :ok = RuntimeIntegration.record_request_outcome(
        {"lin_abc123", "email_investigation"},
        outcome,
        session_metadata
      )
  """
  @spec record_request_outcome(lineage_decision(), request_outcome(), session_metadata()) ::
    :ok | {:error, term()}
  def record_request_outcome({lineage_id, task_type}, outcome, session_metadata) do
    session_id = Map.get(session_metadata, :session_id)

    with {:ok, sample} <- build_fitness_sample(lineage_id, task_type, outcome, session_metadata),
         :ok <- DarwinEngine.record_outcome(sample) do

      # Log to Blackboard
      log_outcome_recorded(session_id, sample, outcome)

      Logger.debug("Recorded outcome for lineage #{lineage_id}: success=#{sample.success?}, latency=#{sample.latency_ms}ms")
      :ok
    end
  end

  @doc """
  Determines task type from request context.

  Applies configured detection rules in priority order:
  1. Explicit task_type parameter
  2. Context pattern matching
  3. Provider + model combination
  4. Prompt keyword analysis
  5. Default fallback

  ## Examples

      {:ok, "email_investigation"} = determine_task_type(%{
        task_type: "email_investigation"
      })

      {:ok, "investigation"} = determine_task_type(%{
        investigation_id: "inv_123",
        provider: :anthropic
      })
  """
  @spec determine_task_type(request_context(), keyword()) :: {:ok, String.t()}
  @doc """
  Executes determine task type.

    iex> Darwinization.RuntimeIntegration.determine_task_type(arg_1, arg_1)
    result

    iex> Darwinization.RuntimeIntegration.determine_task_type(arg_2, arg_2)
    result

    iex> Darwinization.RuntimeIntegration.determine_task_type(arg_3, arg_3)
    result
  """
  def determine_task_type(context, opts \\ []) do
    # Check for forced override
    case Keyword.get(opts, :force_task_type) do
      nil -> apply_task_type_rules(context)
      forced_type -> {:ok, forced_type}
    end
  end

  @doc """
  Replays lineage decision from Blackboard logs.

  Used during session replay to maintain deterministic behavior.

  ## Parameters

  - `session_id` - Session to replay
  - `context` - Request context for verification

  ## Returns

  - `{:ok, {lineage_id, task_type}}` - Recorded lineage decision
  - `{:error, reason}` - No recorded decision found

  ## Examples

      {:ok, {lineage_id, task_type}} = replay_lineage_decision("session_123", context)
  """
  @spec replay_lineage_decision(String.t(), request_context()) ::
    {:ok, lineage_decision()} | {:error, term()}
  def replay_lineage_decision(session_id, context) when is_binary(session_id) do
    # Query Blackboard for lineage_selected events
    case query_blackboard_lineage_events(session_id, context) do
      {:ok, event} ->
        lineage_id = Map.get(event, "lineage_id")
        task_type = Map.get(event, "task_type")

        if lineage_id && task_type do
          Logger.debug("Replaying lineage decision: #{lineage_id} for #{task_type}")
          {:ok, {lineage_id, task_type}}
        else
          {:error, :invalid_replay_event}
        end

      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Validates RuntimeAdapter integration health.

  Checks that DarwinEngine is running and Blackboard is accessible.

  ## Returns

  - `:ok` - Integration healthy
  - `{:error, reason}` - Integration issue detected
  """
  @spec health_check() :: :ok | {:error, term()}
  def health_check do
    with :ok <- check_darwin_engine(),
         :ok <- check_blackboard_access() do
      :ok
    end
  end

  # Private implementation

  defp apply_task_type_rules(context) do
    rules = @task_type_rules

    # Rule 1: Explicit task type
    case Map.get(context, :task_type) do
      nil -> apply_context_patterns(context, rules)
      explicit_type when is_binary(explicit_type) ->
        normalized = Map.get(rules.explicit, explicit_type, explicit_type)
        {:ok, normalized}
    end
  end

  defp apply_context_patterns(context, rules) do
    # Rule 2: Context pattern matching
    case find_matching_pattern(context, rules.context_patterns) do
      {:ok, task_type} -> {:ok, task_type}
      :not_found -> apply_provider_model_rules(context, rules)
    end
  end

  defp find_matching_pattern(context, patterns) do
    Enum.find_value(patterns, :not_found, fn {keys, task_type} ->
      if Enum.any?(keys, &Map.has_key?(context, &1)) do
        {:ok, task_type}
      end
    end)
  end

  defp apply_provider_model_rules(context, rules) do
    # Rule 3: Provider + model combination
    provider = Map.get(context, :provider)
    model = Map.get(context, :model)

    case Map.get(rules.provider_model, {provider, model}) do
      nil ->
        # Try with :any model
        case Map.get(rules.provider_model, {provider, :any}) do
          nil -> apply_prompt_keyword_rules(context, rules)
          task_type -> {:ok, task_type}
        end
      task_type -> {:ok, task_type}
    end
  end

  defp apply_prompt_keyword_rules(context, rules) do
    # Rule 4: Prompt keyword analysis (simple implementation)
    prompt = Map.get(context, :prompt, "")

    case find_matching_keywords(prompt, rules.prompt_keywords) do
      {:ok, task_type} -> {:ok, task_type}
      :not_found -> {:ok, rules.default}
    end
  end

  defp find_matching_keywords(prompt, keyword_rules) do
    prompt_lower = String.downcase(prompt)

    Enum.find_value(keyword_rules, :not_found, fn {keywords, task_type} ->
      if Enum.all?(keywords, &String.contains?(prompt_lower, &1)) do
        {:ok, task_type}
      end
    end)
  end

  defp build_fitness_sample(lineage_id, task_type, outcome, session_metadata) do
    # Extract IR linting metrics if IR case provided
    {ir_errors, ir_warnings} = extract_ir_metrics(outcome)

    sample_attrs = %{
      lineage_id: lineage_id,
      task_type: task_type,
      success?: Map.get(outcome, :success?, false),
      latency_ms: Map.get(outcome, :latency_ms),
      cost_units: Map.get(outcome, :cost_units),
      ir_lint_errors: ir_errors,
      ir_lint_warnings: ir_warnings,
      session_id: Map.get(session_metadata, :session_id),
      metadata: extract_sample_metadata(outcome, session_metadata)
    }

    FitnessSample.new(sample_attrs)
  end

  defp extract_ir_metrics(%{ir_case: ir_case}) when not is_nil(ir_case) do
    # IR.Linter.lint/1 always returns {:ok, issues} - no error case needed
    {:ok, issues} = IR.Linter.lint(ir_case)
    errors = Enum.count(issues, &(&1.severity == :error))
    warnings = Enum.count(issues, &(&1.severity == :warning))
    {errors, warnings}
  end
  defp extract_ir_metrics(_outcome), do: {0, 0}

  defp extract_sample_metadata(outcome, session_metadata) do
    %{
      provider: Map.get(session_metadata, :provider),
      model: Map.get(session_metadata, :model),
      error_details: Map.get(outcome, :error),
      context_size: Map.get(session_metadata, :context_size)
    }
  end

  defp log_lineage_selection(session_id, lineage, task_type, context) do
    event = %{
      event_type: "lineage_selected",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      session_id: session_id,
      task_type: task_type,
      lineage_id: lineage.id,
      lineage_name: lineage.name,
      lineage_version: lineage.version,
      lineage_status: lineage.status,
      selection_reason: "fitness_weighted",
      metadata: %{
        provider: Map.get(context, :provider),
        model: Map.get(context, :model),
        request_context: Map.take(context, [:investigation_id, :case_id, :email])
      }
    }

    # Log to Blackboard (optional - only if module available)
    # Use apply/3 to avoid compile-time warnings when module is not available
    blackboard_module = Prismatic.SignalBlackboard
    if Code.ensure_loaded?(blackboard_module) do
      blackboard_key = "darwin_lineage_events:#{session_id}"
      apply(blackboard_module, :append_memory, [blackboard_key, event])
    end

    Logger.debug("Logged lineage selection: #{lineage.id} for #{task_type}")
  end

  defp log_outcome_recorded(session_id, sample, _outcome) do
    event = %{
      event_type: "lineage_outcome",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      session_id: session_id,
      lineage_id: sample.lineage_id,
      task_type: sample.task_type,
      success?: sample.success?,
      latency_ms: sample.latency_ms,
      cost_units: sample.cost_units,
      ir_lint_errors: sample.ir_lint_errors,
      ir_lint_warnings: sample.ir_lint_warnings,
      metadata: sample.metadata
    }

    # Use apply/3 to avoid compile-time warnings when module is not available
    blackboard_module = Prismatic.SignalBlackboard
    if Code.ensure_loaded?(blackboard_module) do
      blackboard_key = "darwin_lineage_events:#{session_id}"
      apply(blackboard_module, :append_memory, [blackboard_key, event])
    end

    Logger.debug("Logged outcome: #{sample.lineage_id} success=#{sample.success?}")
  end

  defp query_blackboard_lineage_events(session_id, _context) do
    # Use apply/3 to avoid compile-time warnings when module is not available
    blackboard_module = Prismatic.SignalBlackboard
    if Code.ensure_loaded?(blackboard_module) do
      blackboard_key = "darwin_lineage_events:#{session_id}"

      case apply(blackboard_module, :get_memory, [blackboard_key]) do
        {:ok, events} ->
          # Find the most recent lineage_selected event
          lineage_events = Enum.filter(events, &(&1["event_type"] == "lineage_selected"))

          case List.last(lineage_events) do
            nil -> {:error, :no_lineage_events}
            event -> {:ok, event}
          end

        {:error, reason} -> {:error, reason}
      end
    else
      {:error, :blackboard_unavailable}
    end
  end

  defp check_darwin_engine do
    try do
      case DarwinEngine.stats() do
        %{} -> :ok
        _ -> {:error, :invalid_darwin_engine_response}
      end
    rescue
      _ -> {:error, :darwin_engine_not_responding}
    end
  end

  defp check_blackboard_access do
    # Use apply/3 to avoid compile-time warnings when module is not available
    blackboard_module = Prismatic.SignalBlackboard
    if Code.ensure_loaded?(blackboard_module) do
      try do
        # Test Blackboard access with a simple operation
        test_key = "darwin_health_check:#{System.system_time()}"
        test_value = %{timestamp: DateTime.utc_now()}

        case apply(blackboard_module, :append_memory, [test_key, test_value]) do
          :ok -> :ok
          {:error, reason} -> {:error, {:blackboard_error, reason}}
        end
      rescue
        _ -> {:error, :blackboard_not_accessible}
      end
    else
      {:error, :blackboard_module_not_available}
    end
  end
end
