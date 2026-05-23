defmodule Prismatic.MCP.ResultEnvelope do
  @moduledoc """
  Type-safe response envelope with comprehensive metadata.

  Provides structured, consistent response format for all MCP tool executions.
  Includes execution metadata, error context, performance metrics, and
  audit information for comprehensive observability and debugging.

  ## Envelope Structure

  All tool executions return a consistent envelope structure:

      %ResultEnvelope{
        success: true,                    # Operation success flag
        tool: "platform.describe",       # Tool name
        version: "2.1.0",               # Schema version
        data: %{...},                   # Tool result data (success only)
        errors: [...],                  # Validation/execution errors
        warnings: [...],                # Non-blocking warnings
        metadata: %{...},               # Execution metadata
        audit_trail: %{...}            # Audit and tracking info
      }

  ## Features

  - **Type Safety** — Enforced structure via struct and validation
  - **Rich Metadata** — Execution timing, resource usage, context
  - **Error Handling** — Structured error collection with context
  - **Performance Tracking** — Built-in performance metrics
  - **Audit Trail** — Complete execution audit information
  - **Schema Versioning** — Forward/backward compatibility support

  ## Examples

      # Successful execution
      envelope = ResultEnvelope.new(:success, "file.read", %{
        content: "file content here",
        encoding: "utf8",
        size_bytes: 1024
      })

      # Failed execution
      envelope = ResultEnvelope.new(:error, "file.read", [
        %{code: "FILE_NOT_FOUND", message: "File does not exist"}
      ])

      # With custom metadata
      envelope = ResultEnvelope.new(:success, "compile.check", results,
        execution_duration_ms: 5432,
        warnings: [%{code: "DEPRECATED_API", message: "Using deprecated function"}]
      )
  """

  require Logger

  alias Prismatic.MCP.ErrorTaxonomy

  @type success_status :: :success | :error
  @type tool_version :: String.t()
  @type audit_id :: String.t()

  @type t :: %__MODULE__{
          success: boolean(),
          tool: String.t(),
          version: tool_version(),
          data: map() | nil,
          errors: [structured_error()],
          warnings: [structured_warning()],
          metadata: envelope_metadata(),
          audit_trail: audit_entry()
        }

  @type structured_error :: %{
          code: String.t(),
          message: String.t(),
          field: String.t() | nil,
          details: map(),
          severity: atom()
        }

  @type structured_warning :: %{
          code: String.t(),
          message: String.t(),
          field: String.t() | nil,
          details: map(),
          severity: :info | :warning
        }

  @type envelope_metadata :: %{
          audit_id: audit_id(),
          duration_ms: non_neg_integer(),
          timestamp: DateTime.t(),
          schema_version: String.t(),
          runtime_context: runtime_context(),
          performance_metrics: performance_metrics(),
          validation_summary: validation_summary()
        }

  @type runtime_context :: %{
          node: String.t(),
          environment: String.t(),
          process_id: String.t(),
          memory_usage_kb: non_neg_integer(),
          cpu_time_ms: non_neg_integer(),
          scheduler_id: non_neg_integer()
        }

  @type performance_metrics :: %{
          validation_duration_ms: non_neg_integer(),
          execution_duration_ms: non_neg_integer(),
          serialization_duration_ms: non_neg_integer(),
          total_duration_ms: non_neg_integer(),
          memory_peak_kb: non_neg_integer(),
          gc_count: non_neg_integer()
        }

  @type validation_summary :: %{
          parameters_processed: non_neg_integer(),
          coercions_applied: non_neg_integer(),
          defaults_applied: non_neg_integer(),
          constraints_checked: non_neg_integer()
        }

  @type audit_entry :: %{
          execution_id: String.t(),
          tool_invocation_count: non_neg_integer(),
          parent_execution_id: String.t() | nil,
          user_session_id: String.t() | nil,
          source_ip: String.t() | nil,
          user_agent: String.t() | nil,
          authorization_scope: String.t() | nil,
          rate_limit_remaining: non_neg_integer() | nil
        }

  @type envelope_options :: [
          execution_duration_ms: non_neg_integer(),
          validation_duration_ms: non_neg_integer(),
          warnings: [structured_warning()],
          user_session_id: String.t(),
          parent_execution_id: String.t(),
          source_ip: String.t(),
          authorization_scope: String.t(),
          schema_version: String.t(),
          custom_metadata: map()
        ]

  @enforce_keys [:success, :tool, :metadata, :audit_trail]
  defstruct [
    :success,
    :tool,
    :data,
    :errors,
    :warnings,
    :metadata,
    :audit_trail,
    version: "1.0.0"
  ]

  # Current envelope schema version
  @current_schema_version "1.2.0"
  @default_timeout_ms 30_000

  @doc """
  Create a new result envelope.

  ## Parameters

  - `status` — `:success` or `:error`
  - `tool_name` — Tool identifier
  - `data_or_errors` — Result data (success) or error list (failure)
  - `opts` — Additional envelope options

  ## Options

  - `:execution_duration_ms` — Tool execution time
  - `:validation_duration_ms` — Parameter validation time
  - `:warnings` — Non-blocking warnings
  - `:user_session_id` — User session identifier
  - `:parent_execution_id` — Parent execution for nested calls
  - `:source_ip` — Client IP address
  - `:authorization_scope` — Authorization scope used
  - `:schema_version` — Override default schema version
  - `:custom_metadata` — Additional metadata

  ## Returns

  Complete result envelope struct

  ## Examples

      # Success envelope
      iex> envelope = ResultEnvelope.new(:success, "platform.describe", %{name: "Prismatic Platform"})
      iex> envelope.success
      true
      iex> envelope.data.name
      "Prismatic Platform"

      # Error envelope
      iex> errors = [%{code: "INVALID_INPUT", message: "Path is required"}]
      iex> envelope = ResultEnvelope.new(:error, "file.read", errors)
      iex> envelope.success
      false
      iex> length(envelope.errors)
      1
  """
  @spec new(success_status(), String.t(), term(), envelope_options()) :: t()
  def new(status, tool_name, data_or_errors, opts \\ []) do
    start_time = System.monotonic_time(:microsecond)

    # Generate unique identifiers
    audit_id = generate_audit_id()
    execution_id = generate_execution_id()

    # Build envelope based on status
    {success, data, errors} = build_status_fields(status, data_or_errors)

    # Extract warnings from options
    warnings = Keyword.get(opts, :warnings, [])

    # Build comprehensive metadata
    metadata = build_metadata(audit_id, tool_name, opts, start_time)

    # Build audit trail
    audit_trail = build_audit_trail(execution_id, opts)

    # Get schema version
    schema_version = Keyword.get(opts, :schema_version, @current_schema_version)

    envelope = %__MODULE__{
      success: success,
      tool: tool_name,
      version: schema_version,
      data: data,
      errors: errors,
      warnings: warnings,
      metadata: metadata,
      audit_trail: audit_trail
    }

    # Log envelope creation for audit
    log_envelope_creation(envelope)

    envelope
  end

  @doc """
  Validate envelope structure and content.

  Ensures envelope follows the required format and contains valid data.
  Useful for testing and debugging envelope generation.

  ## Parameters

  - `envelope` — Result envelope to validate

  ## Returns

  - `:ok` — Envelope is valid
  - `{:error, validation_errors}` — List of validation issues

  ## Examples

      iex> envelope = ResultEnvelope.new(:success, "test.tool", %{result: "ok"})
      iex> ResultEnvelope.validate_envelope(envelope)
      :ok

      iex> invalid_envelope = %{invalid: true}
      iex> ResultEnvelope.validate_envelope(invalid_envelope)
      {:error, ["Not a valid ResultEnvelope struct"]}
  """
  @spec validate_envelope(t() | term()) :: :ok | {:error, [String.t()]}
  def validate_envelope(%__MODULE__{} = envelope) do
    errors = []

    # Validate required fields
    errors =
      if is_nil(envelope.tool) or envelope.tool == "" do
        ["Tool name cannot be nil or empty" | errors]
      else
        errors
      end

    errors =
      if is_nil(envelope.metadata) do
        ["Metadata cannot be nil" | errors]
      else
        errors
      end

    errors =
      if is_nil(envelope.audit_trail) do
        ["Audit trail cannot be nil" | errors]
      else
        errors
      end

    # Validate success/error consistency
    errors =
      cond do
        envelope.success and not is_nil(envelope.data) and is_list(envelope.errors) and
            length(envelope.errors) == 0 ->
          errors

        not envelope.success and is_nil(envelope.data) and is_list(envelope.errors) and
            length(envelope.errors) > 0 ->
          errors

        true ->
          ["Success flag must be consistent with data/errors presence" | errors]
      end

    # Validate error structure
    errors =
      if is_list(envelope.errors) do
        validate_errors(envelope.errors) ++ errors
      else
        ["Errors must be a list" | errors]
      end

    # Validate warnings structure
    errors =
      if is_list(envelope.warnings) do
        validate_warnings(envelope.warnings) ++ errors
      else
        ["Warnings must be a list" | errors]
      end

    if errors == [] do
      :ok
    else
      {:error, Enum.reverse(errors)}
    end
  end

  def validate_envelope(_), do: {:error, ["Not a valid ResultEnvelope struct"]}

  @doc """
  Convert envelope to map for JSON serialization.

  Produces a clean map representation suitable for transport over JSON-RPC,
  HTTP, or other text-based protocols.

  ## Parameters

  - `envelope` — Result envelope to serialize
  - `opts` — Serialization options
    - `:include_metadata` — Include execution metadata (default: true)
    - `:include_audit` — Include audit trail (default: false)
    - `:compact` — Minimal representation (default: false)

  ## Returns

  Map representation of the envelope

  ## Examples

      iex> envelope = ResultEnvelope.new(:success, "test", %{value: 42})
      iex> map = ResultEnvelope.to_map(envelope)
      iex> map["success"]
      true
      iex> map["data"]["value"]
      42
  """
  @spec to_map(t(), keyword()) :: map()
  def to_map(%__MODULE__{} = envelope, opts \\ []) do
    include_metadata = Keyword.get(opts, :include_metadata, true)
    include_audit = Keyword.get(opts, :include_audit, false)
    compact = Keyword.get(opts, :compact, false)

    base_map = %{
      "success" => envelope.success,
      "tool" => envelope.tool,
      "version" => envelope.version
    }

    # Add data or errors based on success
    base_map =
      if envelope.success do
        Map.put(base_map, "data", envelope.data)
      else
        Map.put(base_map, "errors", envelope.errors)
      end

    # Add warnings if present
    base_map =
      if envelope.warnings != [] do
        Map.put(base_map, "warnings", envelope.warnings)
      else
        base_map
      end

    # Add metadata if requested and not compact
    base_map =
      if include_metadata and not compact do
        Map.put(base_map, "metadata", serialize_metadata(envelope.metadata))
      else
        base_map
      end

    # Add audit trail if specifically requested
    base_map =
      if include_audit do
        Map.put(base_map, "audit", serialize_audit_trail(envelope.audit_trail))
      else
        base_map
      end

    # Add timestamp for all responses
    Map.put(base_map, "timestamp", DateTime.to_iso8601(envelope.metadata.timestamp))
  end

  @doc """
  Get envelope summary for logging and metrics.

  Returns a compact summary suitable for structured logging and
  metrics collection without sensitive data.

  ## Parameters

  - `envelope` — Result envelope to summarize

  ## Returns

  Summary map with key metrics

  ## Examples

      iex> envelope = ResultEnvelope.new(:success, "test", %{value: 42})
      iex> summary = ResultEnvelope.summary(envelope)
      iex> summary.success
      true
      iex> is_integer(summary.duration_ms)
      true
  """
  @spec summary(t()) :: map()
  def summary(%__MODULE__{} = envelope) do
    %{
      success: envelope.success,
      tool: envelope.tool,
      duration_ms: envelope.metadata.performance_metrics.total_duration_ms,
      error_count: length(envelope.errors),
      warning_count: length(envelope.warnings),
      data_size: estimate_data_size(envelope.data),
      audit_id: envelope.metadata.audit_id,
      timestamp: envelope.metadata.timestamp
    }
  end

  @doc """
  Create an error envelope from an exception.

  Convenience function for converting caught exceptions into structured
  error envelopes with appropriate error codes and context.

  ## Parameters

  - `tool_name` — Tool that encountered the exception
  - `exception` — Exception struct or error term
  - `opts` — Additional envelope options

  ## Returns

  Error envelope with structured error information

  ## Examples

      iex> envelope = ResultEnvelope.from_exception("test.tool", %RuntimeError{message: "Something broke"})
      iex> envelope.success
      false
      iex> hd(envelope.errors).code
      "TOOL_EXECUTION_FAILED"
  """
  @spec from_exception(String.t(), Exception.t() | term(), envelope_options()) :: t()
  def from_exception(tool_name, exception, opts \\ []) do
    error = exception_to_structured_error(exception)
    new(:error, tool_name, [error], opts)
  end

  # Private Implementation Functions

  defp build_status_fields(:success, data) do
    {true, data, []}
  end

  defp build_status_fields(:error, errors) when is_list(errors) do
    {false, nil, errors}
  end

  defp build_status_fields(:error, error) do
    {false, nil, [error]}
  end

  defp build_metadata(audit_id, _tool_name, opts, start_time) do
    execution_duration = Keyword.get(opts, :execution_duration_ms, 0)
    validation_duration = Keyword.get(opts, :validation_duration_ms, 0)
    total_duration = System.monotonic_time(:microsecond) - start_time
    total_duration_ms = div(total_duration, 1000)

    schema_version = Keyword.get(opts, :schema_version, @current_schema_version)

    %{
      audit_id: audit_id,
      duration_ms: total_duration_ms,
      timestamp: DateTime.utc_now(),
      schema_version: schema_version,
      runtime_context: build_runtime_context(),
      performance_metrics:
        build_performance_metrics(
          execution_duration,
          validation_duration,
          total_duration_ms
        ),
      validation_summary: build_validation_summary(opts)
    }
  end

  defp build_runtime_context do
    memory_info = :erlang.memory()
    process_info = Process.info(self())

    %{
      node: node() |> to_string(),
      environment:
        Application.get_env(:prismatic_mcp, :environment, "development") |> to_string(),
      process_id: inspect(self()),
      memory_usage_kb: div(memory_info[:total], 1024),
      cpu_time_ms: get_process_cpu_time_ms(process_info),
      scheduler_id: :erlang.system_info(:scheduler_id)
    }
  end

  defp get_process_cpu_time_ms(process_info) do
    case Keyword.get(process_info, :runtime, {0, 0}) do
      {time_us, _} -> div(time_us, 1000)
      _ -> 0
    end
  end

  defp build_performance_metrics(execution_duration, validation_duration, total_duration) do
    memory_info = :erlang.memory()
    gc_info = :erlang.statistics(:garbage_collection)

    serialization_duration = max(0, total_duration - execution_duration - validation_duration)

    %{
      validation_duration_ms: validation_duration,
      execution_duration_ms: execution_duration,
      serialization_duration_ms: serialization_duration,
      total_duration_ms: total_duration,
      memory_peak_kb: div(memory_info[:total], 1024),
      gc_count: elem(gc_info, 0)
    }
  end

  defp build_validation_summary(opts) do
    # Extract validation metrics from processing context if available
    custom_metadata = Keyword.get(opts, :custom_metadata, %{})

    %{
      parameters_processed: Map.get(custom_metadata, :parameters_processed, 0),
      coercions_applied: Map.get(custom_metadata, :coercions_applied, 0),
      defaults_applied: Map.get(custom_metadata, :defaults_applied, 0),
      constraints_checked: Map.get(custom_metadata, :constraints_checked, 0)
    }
  end

  defp build_audit_trail(execution_id, opts) do
    %{
      execution_id: execution_id,
      tool_invocation_count: get_tool_invocation_count(),
      parent_execution_id: Keyword.get(opts, :parent_execution_id),
      user_session_id: Keyword.get(opts, :user_session_id),
      source_ip: Keyword.get(opts, :source_ip),
      user_agent: Keyword.get(opts, :user_agent),
      authorization_scope: Keyword.get(opts, :authorization_scope),
      rate_limit_remaining: Keyword.get(opts, :rate_limit_remaining)
    }
  end

  defp generate_audit_id do
    timestamp = System.system_time(:microsecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "audit_#{timestamp}_#{random}"
  end

  defp generate_execution_id do
    timestamp = System.system_time(:microsecond)
    random = :crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower)
    "exec_#{timestamp}_#{random}"
  end

  defp get_tool_invocation_count do
    # Simple counter - could be enhanced with ETS or persistent storage
    case Process.get(:mcp_tool_invocation_count) do
      nil ->
        Process.put(:mcp_tool_invocation_count, 1)
        1

      count ->
        new_count = count + 1
        Process.put(:mcp_tool_invocation_count, new_count)
        new_count
    end
  end

  defp validate_errors([]), do: []

  defp validate_errors(errors) when is_list(errors) do
    Enum.reduce(errors, [], fn error, acc ->
      case validate_single_error(error) do
        :ok -> acc
        {:error, msg} -> [msg | acc]
      end
    end)
  end

  defp validate_single_error(error) when is_map(error) do
    required_keys = ["code", "message"]
    missing_keys = required_keys -- Map.keys(error)

    if missing_keys == [] do
      :ok
    else
      {:error, "Error missing required keys: #{Enum.join(missing_keys, ", ")}"}
    end
  end

  defp validate_single_error(_), do: {:error, "Error must be a map"}

  defp validate_warnings([]), do: []

  defp validate_warnings(warnings) when is_list(warnings) do
    Enum.reduce(warnings, [], fn warning, acc ->
      case validate_single_warning(warning) do
        :ok -> acc
        {:error, msg} -> [msg | acc]
      end
    end)
  end

  defp validate_single_warning(warning) when is_map(warning) do
    required_keys = ["code", "message"]
    missing_keys = required_keys -- Map.keys(warning)

    if missing_keys == [] do
      :ok
    else
      {:error, "Warning missing required keys: #{Enum.join(missing_keys, ", ")}"}
    end
  end

  defp validate_single_warning(_), do: {:error, "Warning must be a map"}

  defp serialize_metadata(metadata) do
    %{
      "audit_id" => metadata.audit_id,
      "duration_ms" => metadata.duration_ms,
      "timestamp" => DateTime.to_iso8601(metadata.timestamp),
      "schema_version" => metadata.schema_version,
      "runtime" => serialize_runtime_context(metadata.runtime_context),
      "performance" => serialize_performance_metrics(metadata.performance_metrics),
      "validation" => serialize_validation_summary(metadata.validation_summary)
    }
  end

  defp serialize_runtime_context(context) do
    %{
      "node" => context.node,
      "environment" => context.environment,
      "process_id" => context.process_id,
      "memory_usage_kb" => context.memory_usage_kb
    }
  end

  defp serialize_performance_metrics(metrics) do
    %{
      "total_duration_ms" => metrics.total_duration_ms,
      "execution_duration_ms" => metrics.execution_duration_ms,
      "validation_duration_ms" => metrics.validation_duration_ms,
      "memory_peak_kb" => metrics.memory_peak_kb
    }
  end

  defp serialize_validation_summary(summary) do
    %{
      "parameters_processed" => summary.parameters_processed,
      "coercions_applied" => summary.coercions_applied,
      "constraints_checked" => summary.constraints_checked
    }
  end

  defp serialize_audit_trail(audit) do
    %{
      "execution_id" => audit.execution_id,
      "tool_invocation_count" => audit.tool_invocation_count,
      "parent_execution_id" => audit.parent_execution_id,
      "user_session_id" => audit.user_session_id
    }
  end

  defp estimate_data_size(nil), do: 0

  defp estimate_data_size(data) when is_map(data) do
    # Rough estimate - could be more precise
    data |> inspect() |> byte_size()
  end

  defp estimate_data_size(data), do: data |> inspect() |> byte_size()

  defp exception_to_structured_error(%{__exception__: true, message: message} = exception) do
    %{
      code: "TOOL_EXECUTION_FAILED",
      message: message,
      field: nil,
      details: %{
        exception_type: exception.__struct__ |> to_string(),
        stack_trace: format_stacktrace()
      },
      severity: :error
    }
  end

  defp exception_to_structured_error(error_term) do
    %{
      code: "UNEXPECTED_ERROR",
      message: "An unexpected error occurred: #{inspect(error_term)}",
      field: nil,
      details: %{
        error_term: inspect(error_term),
        stack_trace: format_stacktrace()
      },
      severity: :error
    }
  end

  defp format_stacktrace do
    case Process.info(self(), :current_stacktrace) do
      {_, stacktrace} ->
        stacktrace
        |> Enum.take(5)
        |> Enum.map(&Exception.format_stacktrace_entry/1)

      _ ->
        []
    end
  end

  defp log_envelope_creation(envelope) do
    Logger.debug("ResultEnvelope created",
      audit_id: envelope.metadata.audit_id,
      tool: envelope.tool,
      success: envelope.success,
      duration_ms: envelope.metadata.duration_ms
    )
  end
end
