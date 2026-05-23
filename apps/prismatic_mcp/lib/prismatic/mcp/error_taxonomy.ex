defmodule Prismatic.MCP.ErrorTaxonomy do
  @moduledoc """
  Comprehensive error classification and handling system.

  Provides structured error codes, categories, recovery suggestions, and
  context management for robust error handling across the MCP tool surface.
  Enables consistent error reporting and automated recovery strategies.

  ## Error Categories

  - `:validation` — Parameter and schema validation errors
  - `:authorization` — Access control and permission errors
  - `:execution` — Tool execution and handler errors
  - `:timeout` — Time-bounded operation failures
  - `:resource` — Resource exhaustion and availability errors
  - `:configuration` — Configuration and setup errors
  - `:network` — Network connectivity and transport errors
  - `:internal` — Internal system errors and bugs

  ## Error Severity Levels

  - `:info` — Informational, operation can continue
  - `:warning` — Potential issue, operation succeeded with caveats
  - `:error` — Operation failed, user action may resolve
  - `:critical` — System-level failure, requires immediate attention

  ## Features

  - **Structured Error Codes** — Consistent error identification
  - **Recovery Suggestions** — Automated and manual recovery paths
  - **Error Context** — Rich contextual information for debugging
  - **Error Relationships** — Track related/cascading errors
  - **Metrics Integration** — Error rate tracking and alerting
  - **User Experience** — Human-readable error messages

  ## Examples

      # Build a validation error
      error = ErrorTaxonomy.build_error(
        "REQUIRED_FIELD_MISSING",
        "The 'path' parameter is required",
        %{field: "path", tool: "file.read"},
        context: %{user_session: "abc123"}
      )

      # Get recovery suggestion
      suggestion = ErrorTaxonomy.suggest_recovery(error)

      # Format for user display
      message = ErrorTaxonomy.format_user_message(error)
  """

  require Logger

  # Type definitions
  @type error_category ::
          :validation
          | :authorization
          | :execution
          | :timeout
          | :resource
          | :configuration
          | :network
          | :internal

  @type error_severity :: :info | :warning | :error | :critical

  @type structured_error :: %{
          code: String.t(),
          category: error_category(),
          severity: error_severity(),
          message: String.t(),
          details: map(),
          context: error_context(),
          recovery: recovery_suggestion() | nil,
          related_errors: [String.t()],
          timestamp: DateTime.t(),
          error_id: String.t()
        }

  @type error_context :: %{
          tool: String.t() | nil,
          parameters: map() | nil,
          timestamp: DateTime.t(),
          stack_trace: [String.t()] | nil,
          user_session: String.t() | nil,
          execution_context: execution_context() | nil
        }

  @type execution_context :: %{
          node: String.t(),
          process_id: String.t(),
          memory_usage_mb: non_neg_integer(),
          duration_ms: non_neg_integer() | nil
        }

  @type recovery_suggestion :: %{
          action: String.t(),
          description: String.t(),
          automated: boolean(),
          confidence: float(),
          recovery_code: String.t() | nil
        }

  # Error code registry with metadata
  @validation_errors %{
    "SCHEMA_PARSE_ERROR" => %{
      category: :validation,
      severity: :error,
      message_template: "Schema parsing failed: {{details.reason}}",
      recovery_action: "Check schema format and structure"
    },
    "REQUIRED_FIELD_MISSING" => %{
      category: :validation,
      severity: :error,
      message_template: "Required field '{{details.field}}' is missing",
      recovery_action: "Add the required field to your request"
    },
    "TYPE_MISMATCH" => %{
      category: :validation,
      severity: :error,
      message_template:
        "Expected {{details.expected_type}}, got {{details.actual_type}} for field '{{details.field}}'",
      recovery_action: "Convert the value to the expected type"
    },
    "CONSTRAINT_VIOLATION" => %{
      category: :validation,
      severity: :error,
      message_template: "Value violates constraint: {{details.constraint}}",
      recovery_action: "Adjust the value to meet the constraint requirements"
    },
    "ENUM_VALUE_INVALID" => %{
      category: :validation,
      severity: :error,
      message_template: "Value '{{details.value}}' is not in allowed values: {{details.allowed}}",
      recovery_action: "Use one of the allowed values"
    },
    "FORMAT_VALIDATION_FAILED" => %{
      category: :validation,
      severity: :error,
      message_template: "Value format is invalid: {{details.format_error}}",
      recovery_action: "Check the format requirements and adjust the value"
    },
    "COERCION_IMPOSSIBLE" => %{
      category: :validation,
      severity: :warning,
      message_template: "Cannot convert '{{details.value}}' to {{details.target_type}}",
      recovery_action: "Provide a value in the correct type or format"
    }
  }

  @authorization_errors %{
    "TOOL_NOT_FOUND" => %{
      category: :authorization,
      severity: :error,
      message_template: "Tool '{{details.tool_name}}' is not available",
      recovery_action: "Check the tool name spelling or verify tool availability"
    },
    "ACCESS_DENIED" => %{
      category: :authorization,
      severity: :error,
      message_template: "Access denied for operation '{{details.operation}}'",
      recovery_action: "Verify your permissions or request elevated access"
    },
    "INSUFFICIENT_SCOPE" => %{
      category: :authorization,
      severity: :error,
      message_template: "Insufficient scope '{{details.required_scope}}' for this operation",
      recovery_action: "Request the required scope from your administrator"
    },
    "DANGEROUS_TOOL_BLOCKED" => %{
      category: :authorization,
      severity: :warning,
      message_template: "Tool '{{details.tool_name}}' is classified as dangerous",
      recovery_action: "Use an alternative tool or request elevated permissions"
    },
    "RATE_LIMIT_EXCEEDED" => %{
      category: :authorization,
      severity: :warning,
      message_template: "Rate limit exceeded: {{details.limit}} requests per {{details.window}}",
      recovery_action: "Wait before retrying or request a higher rate limit"
    }
  }

  @execution_errors %{
    "TOOL_EXECUTION_FAILED" => %{
      category: :execution,
      severity: :error,
      message_template: "Tool execution failed: {{details.reason}}",
      recovery_action: "Check the parameters and retry the operation"
    },
    "HANDLER_CRASH" => %{
      category: :execution,
      severity: :critical,
      message_template: "Tool handler crashed: {{details.crash_reason}}",
      recovery_action: "Report this error to the system administrator"
    },
    "TIMEOUT_EXCEEDED" => %{
      category: :timeout,
      severity: :error,
      message_template: "Operation timed out after {{details.timeout_ms}}ms",
      recovery_action: "Retry with simpler parameters or request a timeout increase"
    },
    "RESOURCE_EXHAUSTED" => %{
      category: :resource,
      severity: :critical,
      message_template: "{{details.resource}} exhausted: {{details.current}}/{{details.limit}}",
      recovery_action: "Wait for resources to become available or contact support"
    },
    "DEPENDENCY_UNAVAILABLE" => %{
      category: :resource,
      severity: :error,
      message_template: "Required dependency '{{details.dependency}}' is unavailable",
      recovery_action: "Check system status or retry later"
    },
    "CONFIGURATION_ERROR" => %{
      category: :configuration,
      severity: :error,
      message_template: "Configuration error: {{details.config_issue}}",
      recovery_action: "Check configuration settings and correct any issues"
    }
  }

  @network_errors %{
    "CONNECTION_FAILED" => %{
      category: :network,
      severity: :error,
      message_template: "Failed to connect to {{details.endpoint}}",
      recovery_action: "Check network connectivity and endpoint availability"
    },
    "REQUEST_TIMEOUT" => %{
      category: :network,
      severity: :warning,
      message_template: "Network request timed out after {{details.timeout_ms}}ms",
      recovery_action: "Check network latency and retry with longer timeout"
    },
    "TRANSPORT_ERROR" => %{
      category: :network,
      severity: :error,
      message_template: "Transport error: {{details.transport_reason}}",
      recovery_action: "Check transport configuration and network status"
    }
  }

  @internal_errors %{
    "UNEXPECTED_ERROR" => %{
      category: :internal,
      severity: :critical,
      message_template: "An unexpected error occurred: {{details.reason}}",
      recovery_action: "Report this error with the error ID to support"
    },
    "INVALID_STATE" => %{
      category: :internal,
      severity: :error,
      message_template: "System is in an invalid state: {{details.state_issue}}",
      recovery_action: "Restart the operation or contact support"
    },
    "ASSERTION_FAILED" => %{
      category: :internal,
      severity: :critical,
      message_template: "Internal assertion failed: {{details.assertion}}",
      recovery_action: "This is a bug - please report with full context"
    }
  }

  # Combined error registry
  @all_errors Map.merge(
                @validation_errors,
                Map.merge(
                  @authorization_errors,
                  Map.merge(@execution_errors, Map.merge(@network_errors, @internal_errors))
                )
              )

  # Error metrics for tracking
  @error_metrics_ets :mcp_error_metrics

  @doc """
  Initialize error tracking metrics.

  Creates ETS table for error statistics if not already present.
  """
  @spec initialize_metrics() :: :ok
  def initialize_metrics do
    case :ets.whereis(@error_metrics_ets) do
      :undefined ->
        :ets.new(@error_metrics_ets, [:set, :named_table, :public])
        :ok

      _ ->
        :ok
    end
  end

  @doc """
  Build a structured error with full context.

  ## Parameters

  - `code` — Error code from the registry
  - `message` — Human-readable error message (overrides template)
  - `details` — Map of error-specific details
  - `opts` — Additional options
    - `:context` — Error context map
    - `:related_errors` — List of related error IDs
    - `:auto_recovery` — Enable automatic recovery suggestions

  ## Returns

  Structured error map with all metadata

  ## Examples

      iex> error = ErrorTaxonomy.build_error(
      ...>   "REQUIRED_FIELD_MISSING",
      ...>   "The 'path' parameter is required",
      ...>   %{field: "path", tool: "file.read"}
      ...> )
      iex> error.category
      :validation
      iex> error.severity
      :error
  """
  @spec build_error(String.t(), String.t(), map(), keyword()) :: structured_error()
  def build_error(code, message, details, opts \\ []) do
    error_meta =
      Map.get(@all_errors, code, %{
        category: :internal,
        severity: :error,
        message_template: "Unknown error: {{code}}",
        recovery_action: "Report this error code to support"
      })

    context = Keyword.get(opts, :context, %{})
    related_errors = Keyword.get(opts, :related_errors, [])
    auto_recovery = Keyword.get(opts, :auto_recovery, true)
    error_id = generate_error_id(code)

    # Build full context
    full_context = %{
      tool: Map.get(context, :tool),
      parameters: Map.get(context, :parameters),
      timestamp: DateTime.utc_now(),
      stack_trace: Map.get(context, :stack_trace),
      user_session: Map.get(context, :user_session),
      execution_context: build_execution_context(context)
    }

    # Generate recovery suggestion
    recovery =
      if auto_recovery do
        generate_recovery_suggestion(code, details, error_meta)
      else
        nil
      end

    error = %{
      code: code,
      category: error_meta.category,
      severity: error_meta.severity,
      message: message || render_message_template(error_meta.message_template, details),
      details: details,
      context: full_context,
      recovery: recovery,
      related_errors: related_errors,
      timestamp: DateTime.utc_now(),
      error_id: error_id
    }

    # Record metrics
    record_error_metrics(error)

    error
  end

  @doc """
  Suggest recovery action for an error.

  Analyzes the error and provides automated or manual recovery suggestions
  based on the error type, context, and historical patterns.

  ## Parameters

  - `error` — Structured error to analyze

  ## Returns

  Recovery suggestion or `nil` if no recovery available

  ## Examples

      iex> error = ErrorTaxonomy.build_error("TIMEOUT_EXCEEDED", "Operation timed out", %{timeout_ms: 30000})
      iex> suggestion = ErrorTaxonomy.suggest_recovery(error)
      iex> suggestion.automated
      false
      iex> String.contains?(suggestion.description, "retry")
      true
  """
  @spec suggest_recovery(structured_error()) :: recovery_suggestion() | nil
  def suggest_recovery(error) do
    case Map.get(@all_errors, error.code) do
      nil -> nil
      error_meta -> generate_recovery_suggestion(error.code, error.details, error_meta)
    end
  end

  @doc """
  Format error for user display.

  Creates a user-friendly error message with recovery suggestions and
  appropriate technical detail level.

  ## Parameters

  - `error` — Structured error to format
  - `opts` — Formatting options
    - `:include_error_id` — Include error ID (default: true)
    - `:include_recovery` — Include recovery suggestion (default: true)
    - `:technical_detail` — Level of technical detail (:none, :basic, :full)

  ## Returns

  User-friendly error message string

  ## Examples

      iex> error = ErrorTaxonomy.build_error("TYPE_MISMATCH", "", %{field: "count", expected_type: "integer", actual_type: "string"})
      iex> message = ErrorTaxonomy.format_user_message(error)
      iex> String.contains?(message, "Expected integer")
      true
  """
  @spec format_user_message(structured_error(), keyword()) :: String.t()
  def format_user_message(error, opts \\ []) do
    include_error_id = Keyword.get(opts, :include_error_id, true)
    include_recovery = Keyword.get(opts, :include_recovery, true)
    technical_detail = Keyword.get(opts, :technical_detail, :basic)

    parts = [error.message]

    # Add technical details based on level
    parts =
      case technical_detail do
        :none -> parts
        :basic -> parts ++ [format_basic_details(error)]
        :full -> parts ++ [format_full_details(error)]
      end

    # Add recovery suggestion
    parts =
      if include_recovery and error.recovery do
        parts ++ ["💡 #{error.recovery.description}"]
      else
        parts
      end

    # Add error ID for support
    parts =
      if include_error_id do
        parts ++ ["Error ID: #{error.error_id}"]
      else
        parts
      end

    Enum.reject(parts, &is_nil/1)
    |> Enum.join("\n\n")
  end

  @doc """
  Get error statistics and metrics.

  ## Returns

  Map with error statistics:
  - `:total_errors` — Total error count since initialization
  - `:errors_by_category` — Error count by category
  - `:errors_by_severity` — Error count by severity
  - `:top_error_codes` — Most frequent error codes
  - `:error_rate_per_hour` — Recent error rate

  ## Examples

      iex> stats = ErrorTaxonomy.error_statistics()
      iex> is_integer(stats.total_errors)
      true
  """
  @spec error_statistics() :: map()
  def error_statistics do
    initialize_metrics()

    # Calculate basic stats
    total_errors = get_metric_value("total_errors", 0)
    errors_by_category = get_category_stats()
    errors_by_severity = get_severity_stats()
    top_error_codes = get_top_error_codes(10)

    # Calculate error rate (last hour)
    error_rate = calculate_error_rate_per_hour()

    %{
      total_errors: total_errors,
      errors_by_category: errors_by_category,
      errors_by_severity: errors_by_severity,
      top_error_codes: top_error_codes,
      error_rate_per_hour: error_rate
    }
  end

  @doc """
  List all available error codes with metadata.

  ## Returns

  List of error code information maps

  ## Examples

      iex> codes = ErrorTaxonomy.list_error_codes()
      iex> length(codes) > 10
      true
  """
  @spec list_error_codes() :: [map()]
  def list_error_codes do
    Enum.map(@all_errors, fn {code, meta} ->
      %{
        code: code,
        category: meta.category,
        severity: meta.severity,
        message_template: meta.message_template,
        recovery_action: meta.recovery_action
      }
    end)
  end

  @doc """
  Clear error metrics (primarily for testing).

  ## Examples

      iex> ErrorTaxonomy.clear_metrics()
      :ok
  """
  @spec clear_metrics() :: :ok
  def clear_metrics do
    initialize_metrics()
    :ets.delete_all_objects(@error_metrics_ets)
    :ok
  end

  # Private Implementation

  defp render_message_template(template, details) do
    # Simple template rendering - could be enhanced with proper templating
    Enum.reduce(details, template, fn {key, value}, acc ->
      String.replace(acc, "{{details.#{key}}}", to_string(value))
    end)
  end

  defp build_execution_context(context) do
    %{
      node: node() |> to_string(),
      process_id: inspect(self()),
      memory_usage_mb: get_memory_usage_mb(),
      duration_ms: Map.get(context, :duration_ms)
    }
  end

  defp get_memory_usage_mb do
    memory = :erlang.memory()
    div(memory[:total], 1_048_576)
  end

  defp generate_error_id(code) do
    timestamp = System.system_time(:microsecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "#{code}_#{timestamp}_#{random}"
  end

  defp generate_recovery_suggestion(code, details, error_meta) do
    base_action = Map.get(error_meta, :recovery_action, "No recovery action available")

    # Customize recovery based on error specifics
    {description, automated, confidence} =
      case code do
        "TIMEOUT_EXCEEDED" ->
          timeout_ms = Map.get(details, :timeout_ms, 30_000)
          suggested_timeout = min(timeout_ms * 2, 300_000)

          {
            "Try again with a longer timeout (suggested: #{suggested_timeout}ms) or simplify your request",
            false,
            0.8
          }

        "REQUIRED_FIELD_MISSING" ->
          field = Map.get(details, :field, "unknown")

          {
            "Add the required field '#{field}' to your request parameters",
            false,
            0.9
          }

        "TYPE_MISMATCH" ->
          expected = Map.get(details, :expected_type, "correct type")

          {
            "Convert your input to #{expected} format",
            false,
            0.85
          }

        "RESOURCE_EXHAUSTED" ->
          {
            "Wait a moment for system resources to recover, then retry",
            true,
            0.7
          }

        _ ->
          {base_action, false, 0.5}
      end

    %{
      action: base_action,
      description: description,
      automated: automated,
      confidence: confidence,
      recovery_code: generate_recovery_code(code)
    }
  end

  defp generate_recovery_code(error_code) do
    # Simple recovery code generation - could be enhanced
    hash = :crypto.hash(:sha256, error_code) |> Base.encode16(case: :lower)
    "REC_" <> String.slice(hash, 0, 8)
  end

  defp format_basic_details(error) do
    case error.category do
      :validation ->
        field = Map.get(error.details, :field)
        if field, do: "Field: #{field}", else: nil

      :authorization ->
        tool = Map.get(error.details, :tool_name)
        if tool, do: "Tool: #{tool}", else: nil

      :execution ->
        tool = Map.get(error.context, :tool)
        if tool, do: "Tool: #{tool}", else: nil

      _ ->
        nil
    end
  end

  defp format_full_details(error) do
    details_text = format_basic_details(error)

    context_text =
      if error.context.tool do
        "Tool: #{error.context.tool}"
      else
        nil
      end

    timing_text =
      if error.context.execution_context && error.context.execution_context.duration_ms do
        "Duration: #{error.context.execution_context.duration_ms}ms"
      else
        nil
      end

    [details_text, context_text, timing_text]
    |> Enum.reject(&is_nil/1)
    |> case do
      [] -> nil
      parts -> Enum.join(parts, " | ")
    end
  end

  defp record_error_metrics(error) do
    initialize_metrics()

    # Increment total counter
    increment_metric("total_errors")

    # Category counter
    increment_metric("category_#{error.category}")

    # Severity counter
    increment_metric("severity_#{error.severity}")

    # Error code counter
    increment_metric("code_#{error.code}")

    # Timestamp for rate calculation
    record_error_timestamp()

    :ok
  end

  defp increment_metric(key) do
    :ets.update_counter(@error_metrics_ets, key, 1, {key, 0})
  end

  defp get_metric_value(key, default) do
    case :ets.lookup(@error_metrics_ets, key) do
      [{^key, value}] -> value
      [] -> default
    end
  end

  defp record_error_timestamp do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    :ets.insert(@error_metrics_ets, {"last_error_timestamp", timestamp})
  end

  defp get_category_stats do
    categories = [
      :validation,
      :authorization,
      :execution,
      :timeout,
      :resource,
      :configuration,
      :network,
      :internal
    ]

    Enum.map(categories, fn category ->
      count = get_metric_value("category_#{category}", 0)
      {category, count}
    end)
    |> Enum.into(%{})
  end

  defp get_severity_stats do
    severities = [:info, :warning, :error, :critical]

    Enum.map(severities, fn severity ->
      count = get_metric_value("severity_#{severity}", 0)
      {severity, count}
    end)
    |> Enum.into(%{})
  end

  defp get_top_error_codes(limit) do
    # Get all error code metrics
    error_codes =
      Map.keys(@all_errors)
      |> Enum.map(fn code ->
        count = get_metric_value("code_#{code}", 0)
        {code, count}
      end)
      |> Enum.filter(fn {_code, count} -> count > 0 end)
      |> Enum.sort_by(fn {_code, count} -> count end, :desc)
      |> Enum.take(limit)

    error_codes
  end

  defp calculate_error_rate_per_hour do
    # Simple error rate calculation - could be enhanced with sliding windows
    total_errors = get_metric_value("total_errors", 0)

    case :ets.lookup(@error_metrics_ets, "first_error_timestamp") do
      [] ->
        0.0

      [{"first_error_timestamp", first_timestamp}] ->
        now = DateTime.utc_now() |> DateTime.to_unix()
        duration_hours = max((now - first_timestamp) / 3600, 1)
        total_errors / duration_hours
    end
  end
end
