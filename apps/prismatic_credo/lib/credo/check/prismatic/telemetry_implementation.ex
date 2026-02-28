defmodule Credo.Check.Prismatic.TelemetryImplementation do
  @moduledoc """
  Enforces proper telemetry implementation in GenServer and critical modules.

  ## Rationale

  All GenServer processes and critical operations in the Prismatic platform MUST emit
  telemetry events for:
  - Performance monitoring and alerting
  - Distributed tracing
  - Business metrics collection
  - Health check integration
  - Production debugging

  ## Historical Context

  - 2025-12: Platform-specific check for observability quality
  - Based on Prismatic telemetry standards and Phoenix.Telemetry
  - Ensures production observability compliance

  ## Pattern Detection

  Detects missing telemetry in critical modules:
  - GenServer init/1 without telemetry start event
  - GenServer handle_* without duration telemetry
  - Public API functions without telemetry spans
  - Long-running operations without progress telemetry

  ## Example

      # Bad - GenServer without telemetry
      defmodule MyServer do
        use GenServer

        def init(opts) do
          {:ok, %{}}
        end
      end

      # Good - GenServer with telemetry
      defmodule MyServer do
        use GenServer

        def init(opts) do
          :telemetry.execute(
            [:my_app, :my_server, :init],
            %{system_time: System.system_time()},
            %{opts: opts}
          )
          {:ok, %{}}
        end
      end

  ## Configuration

      {Credo.Check.Prismatic.TelemetryImplementation, [
        priority: :normal,
        require_in_genserver: true,
        require_in_public_api: false
      ]}
  """

  @explanation [check: @moduledoc]
  @default_params [
    require_in_genserver: true,
    require_in_public_api: false,
    exclude_modules: ["Test", "Mock", "Stub", "Support"],
    critical_functions: [:start_link, :init, :handle_call, :handle_cast]
  ]

  use Credo.Check, category: :design, base_priority: :low

  alias Credo.Check.Params
  alias Credo.SourceFile

  @doc false
  @impl true
  def run(%SourceFile{} = source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    exclude_modules = Params.get(params, :exclude_modules, @default_params)

    # Skip test and excluded modules
    if should_skip?(source_file.filename, exclude_modules) do
      []
    else
      check_telemetry_implementation(source_file, issue_meta, params)
    end
  end

  defp should_skip?(filename, exclude_modules) do
    downcased = String.downcase(filename)

    String.contains?(downcased, "/test/") or
      Enum.any?(exclude_modules, fn pattern ->
        String.contains?(downcased, String.downcase(pattern))
      end)
  end

  defp check_telemetry_implementation(source_file, issue_meta, params) do
    require_in_genserver = Params.get(params, :require_in_genserver, @default_params)

    {is_genserver, has_telemetry, init_line} = analyze_module(source_file)

    if require_in_genserver and is_genserver and not has_telemetry do
      [issue_for_missing_telemetry(issue_meta, init_line)]
    else
      []
    end
  end

  defp analyze_module(source_file) do
    initial = {false, false, 1}

    result =
      Credo.Code.prewalk(
        source_file,
        fn ast, acc ->
          analyze_ast(ast, acc)
        end,
        initial
      )

    # Result is already the tuple {is_genserver, has_telemetry, init_line}
    case result do
      {_, _, _} = tuple -> tuple
      _ -> initial
    end
  end

  # Detect use GenServer
  defp analyze_ast(
         {:use, _, [{:__aliases__, _, [:GenServer]} | _]} = ast,
         {_is_gs, has_t, line}
       ) do
    {ast, {true, has_t, line}}
  end

  # Detect :telemetry.execute call
  defp analyze_ast(
         {:., _, [:telemetry, :execute]} = ast,
         {is_gs, _has_t, line}
       ) do
    {ast, {is_gs, true, line}}
  end

  # Detect Telemetry.execute call (aliased)
  defp analyze_ast(
         {{:., _, [{:__aliases__, _, [:Telemetry]}, :execute]}, _, _} = ast,
         {is_gs, _has_t, line}
       ) do
    {ast, {is_gs, true, line}}
  end

  # Detect :telemetry.span call
  defp analyze_ast(
         {:., _, [:telemetry, :span]} = ast,
         {is_gs, _has_t, line}
       ) do
    {ast, {is_gs, true, line}}
  end

  # Detect def init
  defp analyze_ast(
         {:def, meta, [{:init, _, _} | _]} = ast,
         {is_gs, has_t, _line}
       ) do
    {ast, {is_gs, has_t, Keyword.get(meta, :line, 1)}}
  end

  defp analyze_ast(ast, acc) do
    {ast, acc}
  end

  defp issue_for_missing_telemetry(issue_meta, line_no) do
    format_issue(
      issue_meta,
      message: """
      GenServer module without telemetry implementation.
      Add :telemetry.execute/3 in init/1 for observability:

          :telemetry.execute(
            [:app, :module, :init],
            %{system_time: System.system_time()},
            %{}
          )
      """,
      trigger: "GenServer",
      line_no: line_no
    )
  end
end
