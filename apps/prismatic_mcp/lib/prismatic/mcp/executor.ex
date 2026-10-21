defmodule Prismatic.MCP.Executor do
  @moduledoc """
  Canonical execution layer for all MCP tool invocations.

  Every tool call — whether arriving via stdio JSON-RPC, HTTP REST, or
  WebSocket — passes through `execute/3`. This function:

  1. Resolves the tool from the unified registry
  2. Validates the input against the tool's JSON Schema
  3. Checks authorization (read-only vs mutating, auth scope)
  4. Executes the handler within a timeout
  5. Normalizes the result into a structured envelope
  6. Emits telemetry and audit events
  7. Returns `{:ok, result_envelope}` or `{:error, error_envelope}`

  ## Result Envelope

      %{
        success: true,
        tool: "platform.describe",
        data: %{...},
        errors: [],
        warnings: [],
        audit_id: "exec_abc123",
        duration_ms: 12,
        timestamp: ~U[2026-04-12 10:00:00Z]
      }

  ## Error Envelope

      %{
        success: false,
        tool: "compile.check",
        data: nil,
        errors: [%{code: "TIMEOUT", message: "Execution exceeded 30000ms"}],
        warnings: [],
        audit_id: "exec_abc124",
        duration_ms: 30001,
        timestamp: ~U[2026-04-12 10:00:30Z]
      }

  ## Transport Usage

      # From stdio transport (Server)
      Prismatic.MCP.Executor.execute("platform.describe", %{}, source: :stdio)

      # From HTTP controller
      Prismatic.MCP.Executor.execute("compile.check", %{"app" => "prismatic_web"}, source: :http, caller: conn)

  """

  require Logger

  alias Prismatic.MCP.ToolSpec

  @type result_envelope :: %{
          success: boolean(),
          tool: String.t(),
          data: map() | nil,
          errors: [map()],
          warnings: [map()],
          audit_id: String.t(),
          duration_ms: non_neg_integer(),
          timestamp: DateTime.t()
        }

  @type execute_opts :: [
          source: :stdio | :http | :websocket | :internal,
          caller: term(),
          dry_run: boolean(),
          skip_auth: boolean()
        ]

  @doc """
  Execute a tool by name through the canonical pipeline.

  Options:
  - `:source` — transport origin (`:stdio`, `:http`, `:websocket`, `:internal`)
  - `:caller` — caller identity for audit (conn, pid, or string)
  - `:dry_run` — if `true`, validate and authorize but do not execute
  - `:skip_auth` — if `true`, bypass authorization (internal calls only)

  ## Examples

      iex> {:ok, env} = Prismatic.MCP.Executor.execute("platform.describe", %{})
      iex> env.success
      true

  """
  @spec execute(String.t(), map(), execute_opts()) ::
          {:ok, result_envelope()} | {:error, result_envelope()}
  def execute(tool_name, params \\ %{}, opts \\ []) do
    audit_id = generate_audit_id()
    source = Keyword.get(opts, :source, :internal)
    start_time = System.monotonic_time(:millisecond)

    emit_telemetry(:start, %{tool: tool_name, source: source, audit_id: audit_id})

    result =
      with {:ok, spec} <- resolve_tool(tool_name),
           :ok <- check_authorization(spec, opts),
           :ok <- validate_input(spec, params),
           :ok <- check_dry_run(opts) do
        run_with_timeout(spec, params, audit_id)
      end

    duration_ms = System.monotonic_time(:millisecond) - start_time

    envelope = build_envelope(tool_name, result, audit_id, duration_ms)

    emit_telemetry(:stop, %{
      tool: tool_name,
      source: source,
      audit_id: audit_id,
      duration_ms: duration_ms,
      success: envelope.success
    })

    log_audit(envelope, source, opts)

    if envelope.success do
      {:ok, envelope}
    else
      {:error, envelope}
    end
  end

  @doc """
  List all registered tools as MCP protocol definitions.

  Returns the list suitable for the `tools/list` JSON-RPC response.

  ## Examples

      iex> tools = Prismatic.MCP.Executor.list_tools()
      iex> is_list(tools)
      true

  """
  @spec list_tools(keyword()) :: [map()]
  def list_tools(opts \\ []) do
    filter_category = Keyword.get(opts, :category)
    filter_read_only = Keyword.get(opts, :read_only)

    registry()
    |> Enum.filter(fn {_name, spec} ->
      (is_nil(filter_category) or spec.category == filter_category) and
        (is_nil(filter_read_only) or spec.read_only? == filter_read_only)
    end)
    |> Enum.map(fn {_name, spec} -> ToolSpec.to_mcp_tool(spec) end)
    |> Enum.sort_by(& &1["name"])
  end

  @doc """
  Get metadata for a single tool.

  ## Examples

      iex> {:ok, meta} = Prismatic.MCP.Executor.tool_metadata("platform.describe")
      iex> meta.read_only?
      true

  """
  @spec tool_metadata(String.t()) :: {:ok, map()} | {:error, :not_found}
  def tool_metadata(tool_name) do
    case Map.fetch(registry(), tool_name) do
      {:ok, spec} -> {:ok, ToolSpec.metadata(spec)}
      :error -> {:error, :not_found}
    end
  end

  @doc """
  Check if a tool name is registered and allowed for execution.

  Replaces the old `Prismatic.MCP.Exec.tool_whitelisted?/1` prefix-based check
  with a registry-based lookup — a tool is allowed if it exists in the registry.

  ## Examples

      iex> Prismatic.MCP.Executor.tool_allowed?("platform.describe")
      true

      iex> Prismatic.MCP.Executor.tool_allowed?("nonexistent.tool")
      false

  """
  @spec tool_allowed?(String.t()) :: boolean()
  def tool_allowed?(tool_name) do
    Map.has_key?(registry(), tool_name)
  end

  # ---------------------------------------------------------------------------
  # Registry — single source of truth
  # ---------------------------------------------------------------------------

  # ObserveTools served over stdio (#1414). Only observe.processes, the supervision-tree
  # tool: observe.logs, observe.network and observe.dependencies still fill parts of their
  # output with placeholder data, and listing them here would present that as live state.
  @served_observe_tools ["observe.processes"]

  # Tools that run `mix compile`, `mix test`, `mix credo`, `mix quality.gates` or
  # `mix format` through System.cmd: they write _build and execute project code, so they
  # are not read-only (#1414), whatever their provider's default says. Same correction as
  # Pack below. Every other tool of these providers keeps the provider's default.
  @mutating_legacy_tools %{
    Prismatic.MCP.Tools.PlatformIntrospection => ["compile_check", "credo_analysis", "test_run"],
    Prismatic.MCP.ClaudeClient => [
      "claude.compile_check",
      "claude.test_check",
      "claude.coverage_report",
      "claude.quality_gates",
      "claude.format_check"
    ]
  }

  # The registry is built at call time by collecting tools from all providers.
  # This is cheap (no ETS lookup, just module function calls cached by the VM)
  # and guarantees the registry is always up-to-date with loaded modules.
  @spec registry() :: %{String.t() => ToolSpec.t()}
  defp registry do
    # Foundation tools are always present
    foundation_tools = Prismatic.MCP.Foundation.tool_specs()

    observe_tools = Map.take(Prismatic.MCP.ObserveTools.tool_specs(), @served_observe_tools)

    # Collect from existing tool modules (backward-compat bridge)
    legacy_tools = collect_legacy_tools()

    # Merge: foundation takes precedence over observe and legacy for same-named tools
    legacy_tools
    |> Map.merge(observe_tools)
    |> Map.merge(foundation_tools)
  end

  # Bridge existing tool modules into the unified registry.
  # Each module that exports `list_tools/0` or `tool_definitions/0` is
  # adapted into ToolSpec structs with its provider's read_only default,
  # narrowed per tool by @mutating_legacy_tools.
  defp collect_legacy_tools do
    providers = [
      {Prismatic.MCP.Tools.Blackboard, :tool_definitions, :session, false},
      {Prismatic.MCP.Tools.HealthCheck, :list_tools, :runtime, true},
      {Prismatic.MCP.Tools.Agents, :list_tools, :agent, true},
      {Prismatic.MCP.Tools.PlatformIntrospection, :tool_definitions, :development, true},
      {Prismatic.MCP.Tools.Epistemic, :tool_definitions, :session, false},
      {Prismatic.MCP.Tools.SessionContext, :tool_definitions, :session, true},
      {Prismatic.MCP.Tools.SessionHygiene, :tool_definitions, :session, false},
      {Prismatic.MCP.Tools.Reload, :tool_definitions, :runtime, false},
      {Prismatic.MCP.Tools.SEADF, :tool_definitions, :runtime, true},
      # Not read-only: it shells out to scripts/pack-sources.sh and writes a
      # multi-hundred-MB archive of the whole repository. Under read_only the
      # registry gave it auth_scope "mcp:read" and audit_class :log, so the one
      # operation that packages every source file was reachable with read
      # permission and left no persisted audit record.
      {Prismatic.MCP.Tools.Pack, :tool_definitions, :development, false},
      {Prismatic.MCP.Tools.PVMExecution, :tool_definitions, :development, true},
      {Prismatic.MCP.Tools.IRPipeline, :tool_definitions, :development, true},
      {Prismatic.MCP.Tools.ThreeNL, :tool_definitions, :runtime, true},
      {Prismatic.MCP.Tools.ClaudeServices, :list_tools, :platform, true},
      {Prismatic.MCP.ClaudeClient, :tool_definitions, :platform, true},
      {Prismatic.MCP.Tools.OsintBridge, :tool_definitions, :osint, true}
    ]

    for {mod, fun, category, read_only} <- providers,
        Code.ensure_loaded?(mod) and function_exported?(mod, fun, 0),
        tool_def <- apply(mod, fun, []),
        into: %{} do
      name = tool_def["name"] || tool_def[:name] || ""
      summary = tool_def["description"] || tool_def[:description] || ""
      input_schema = tool_def["inputSchema"] || tool_def[:inputSchema] || %{}
      tool_read_only = read_only and name not in Map.get(@mutating_legacy_tools, mod, [])

      spec =
        ToolSpec.new(name, summary, {mod, :execute_tool},
          category: category,
          read_only?: tool_read_only,
          input_schema: input_schema,
          auth_scope: if(tool_read_only, do: "mcp:read", else: "mcp:exec"),
          audit_class: if(tool_read_only, do: :log, else: :persist)
        )

      {name, spec}
    end
  end

  # ---------------------------------------------------------------------------
  # Pipeline steps
  # ---------------------------------------------------------------------------

  defp resolve_tool(tool_name) do
    case Map.fetch(registry(), tool_name) do
      {:ok, spec} ->
        {:ok, spec}

      :error ->
        {:error,
         %{code: "TOOL_NOT_FOUND", message: "Unknown tool: #{tool_name}", severity: :error}}
    end
  end

  defp check_authorization(spec, opts) do
    skip_auth = Keyword.get(opts, :skip_auth, false)

    cond do
      skip_auth ->
        :ok

      spec.dangerous? and Keyword.get(opts, :source) != :internal ->
        {:error,
         %{
           code: "DANGEROUS_TOOL_BLOCKED",
           message: "Tool #{spec.name} is classified as dangerous and requires elevated access",
           severity: :error
         }}

      not spec.read_only? and spec.auth_scope == "mcp:admin" ->
        {:error,
         %{
           code: "INSUFFICIENT_SCOPE",
           message: "Tool #{spec.name} requires admin scope",
           severity: :error
         }}

      true ->
        :ok
    end
  end

  defp validate_input(_spec, params) when not is_map(params) do
    {:error, %{code: "INVALID_INPUT", message: "Parameters must be a map", severity: :error}}
  end

  defp validate_input(%ToolSpec{input_schema: schema}, params) when is_map(params) do
    # Validate against the tool's JSON Schema if it has properties defined
    if schema_has_properties?(schema) do
      validate_json_schema(schema, params)
    else
      :ok
    end
  end

  defp schema_has_properties?(%{"properties" => props}) when map_size(props) > 0, do: true
  defp schema_has_properties?(_), do: false

  defp validate_json_schema(schema, params) do
    if Code.ensure_loaded?(ExJsonSchema.Validator) do
      try do
        resolved = ExJsonSchema.Schema.resolve(schema)

        case ExJsonSchema.Validator.validate(resolved, params) do
          :ok ->
            :ok

          {:error, errors} ->
            messages =
              errors
              |> Enum.take(3)
              |> Enum.map(fn {msg, path} -> "#{path}: #{msg}" end)
              |> Enum.join("; ")

            {:error,
             %{
               code: "SCHEMA_VALIDATION_FAILED",
               message: "Input validation failed: #{messages}",
               severity: :error
             }}
        end
      rescue
        _e in [ExJsonSchema.Schema.InvalidSchemaError, ArgumentError] ->
          # If schema itself is invalid, skip validation rather than crash
          :ok
      end
    else
      :ok
    end
  end

  defp check_dry_run(opts) do
    if Keyword.get(opts, :dry_run, false) do
      {:error,
       %{
         code: "DRY_RUN",
         message: "Dry run: validation passed, execution skipped",
         severity: :info
       }}
    else
      :ok
    end
  end

  defp run_with_timeout(spec, params, audit_id) do
    task =
      Task.async(fn ->
        invoke_handler(spec, params)
      end)

    case Task.yield(task, spec.timeout_ms) || Task.shutdown(task) do
      {:ok, {:ok, data}} ->
        {:ok, data}

      {:ok, {:error, reason}} when is_binary(reason) ->
        {:error, %{code: "TOOL_ERROR", message: reason, severity: :error}}

      {:ok, {:error, %{} = error_map}} ->
        {:error, Map.merge(%{code: "TOOL_ERROR", severity: :error}, error_map)}

      nil ->
        Logger.warning("[MCP.Executor] Tool #{spec.name} timed out after #{spec.timeout_ms}ms",
          audit_id: audit_id,
          tool: spec.name
        )

        {:error,
         %{
           code: "TIMEOUT",
           message: "Execution exceeded #{spec.timeout_ms}ms",
           severity: :error
         }}

      {:exit, reason} ->
        Logger.error("[MCP.Executor] Tool #{spec.name} crashed: #{inspect(reason)}",
          audit_id: audit_id,
          tool: spec.name
        )

        {:error, %{code: "TOOL_CRASH", message: "Tool execution crashed", severity: :error}}
    end
  end

  defp invoke_handler(%ToolSpec{handler: {mod, fun}, name: tool_name}, params)
       when is_atom(mod) and is_atom(fun) do
    # Legacy tool modules use execute_tool(tool_name, params) with 2 args.
    # Foundation tools use handler.(params) with 1 arg.
    if function_exported?(mod, fun, 2) do
      apply(mod, fun, [tool_name, params])
    else
      apply(mod, fun, [params])
    end
  end

  defp invoke_handler(%ToolSpec{handler: handler}, params) when is_function(handler, 1) do
    handler.(params)
  end

  # ---------------------------------------------------------------------------
  # Envelope construction
  # ---------------------------------------------------------------------------

  defp build_envelope(tool_name, {:ok, data}, audit_id, duration_ms) do
    %{
      success: true,
      tool: tool_name,
      data: normalize_data(data),
      errors: [],
      warnings: [],
      audit_id: audit_id,
      duration_ms: duration_ms,
      timestamp: DateTime.utc_now()
    }
  end

  defp build_envelope(tool_name, {:error, error}, audit_id, duration_ms) do
    %{
      success: false,
      tool: tool_name,
      data: nil,
      errors: [normalize_error(error)],
      warnings: [],
      audit_id: audit_id,
      duration_ms: duration_ms,
      timestamp: DateTime.utc_now()
    }
  end

  defp normalize_data(data) when is_map(data), do: data
  defp normalize_data(data) when is_list(data), do: %{items: data}
  defp normalize_data(data) when is_binary(data), do: %{message: data}
  defp normalize_data(data), do: %{value: inspect(data)}

  defp normalize_error(%{code: _, message: _} = error), do: error
  defp normalize_error(%{"code" => code, "message" => msg}), do: %{code: code, message: msg}
  defp normalize_error(msg) when is_binary(msg), do: %{code: "ERROR", message: msg}
  defp normalize_error(other), do: %{code: "ERROR", message: inspect(other)}

  # ---------------------------------------------------------------------------
  # Telemetry & Audit
  # ---------------------------------------------------------------------------

  defp emit_telemetry(:start, metadata) do
    :telemetry.execute(
      [:prismatic, :mcp, :executor, :start],
      %{system_time: System.system_time()},
      metadata
    )
  end

  defp emit_telemetry(:stop, metadata) do
    :telemetry.execute(
      [:prismatic, :mcp, :executor, :stop],
      %{duration: metadata.duration_ms},
      metadata
    )
  end

  defp log_audit(envelope, source, opts) do
    caller = Keyword.get(opts, :caller, :anonymous)

    level = if envelope.success, do: :info, else: :warning

    Logger.log(level, "[MCP.Audit] #{envelope.tool}",
      audit_id: envelope.audit_id,
      success: envelope.success,
      duration_ms: envelope.duration_ms,
      source: source,
      caller: inspect(caller)
    )

    # Persist to ETS audit log for runtime introspection
    Prismatic.MCP.AuditLog.record(%{
      audit_id: envelope.audit_id,
      tool: envelope.tool,
      success: envelope.success,
      duration_ms: envelope.duration_ms,
      source: source,
      caller: caller,
      timestamp: envelope.timestamp
    })
  end

  defp generate_audit_id do
    "exec_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end
end
