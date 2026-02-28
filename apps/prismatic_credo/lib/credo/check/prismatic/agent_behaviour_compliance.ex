defmodule Credo.Check.Prismatic.AgentBehaviourCompliance do
  @moduledoc """
  Enforces proper agent behaviour implementation in Prismatic agent modules.

  ## Rationale

  All Prismatic agents MUST implement the `PrismaticAgents.Coordination.AgentBehaviour`
  behaviour to ensure:
  - Consistent agent discovery and registration
  - Proper capability declaration
  - Standardized task execution interface
  - Health monitoring compatibility
  - Telemetry integration

  ## Historical Context

  - 2025-12: Platform-specific check for agent coordination quality
  - Based on 251+ agents in the AIAD ecosystem
  - Ensures agent registry consistency

  ## Pattern Detection

  Detects modules that appear to be agents but don't properly implement the behaviour:
  - Modules with "Agent" in name without `@behaviour` declaration
  - Agent modules missing `capabilities/0` callback
  - Agent modules missing `execute/2` callback

  ## Example

      # Bad - Agent without behaviour
      defmodule MyApp.Agents.DataAgent do
        def process(data), do: {:ok, data}
      end

      # Good - Agent with proper behaviour
      defmodule MyApp.Agents.DataAgent do
        @behaviour PrismaticAgents.Coordination.AgentBehaviour

        @impl true
        def capabilities, do: [:data_processing, :analysis]

        @impl true
        def execute(task, context) do
          {:ok, process(task, context)}
        end
      end

  ## Configuration

      {Credo.Check.Prismatic.AgentBehaviourCompliance, [
        priority: :high,
        agent_module_patterns: ["Agent", "Agents"],
        exclude_patterns: ["Test", "Mock", "Stub"]
      ]}
  """

  @explanation [check: @moduledoc]
  @default_params [
    agent_module_patterns: ["Agent"],
    exclude_patterns: ["Test", "Mock", "Stub", "Behaviour", "Behavior"],
    required_behaviour: "PrismaticAgents.Coordination.AgentBehaviour"
  ]

  use Credo.Check, category: :design, base_priority: :high

  alias Credo.Check.Params
  alias Credo.SourceFile

  @doc false
  @impl true
  def run(%SourceFile{} = source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    agent_patterns = Params.get(params, :agent_module_patterns, @default_params)
    exclude_patterns = Params.get(params, :exclude_patterns, @default_params)

    # Only check agent-related modules
    if is_agent_module?(source_file.filename, agent_patterns, exclude_patterns) do
      check_agent_compliance(source_file, issue_meta, params)
    else
      []
    end
  end

  defp is_agent_module?(filename, agent_patterns, exclude_patterns) do
    basename = Path.basename(filename, ".ex")
    downcased = String.downcase(basename)

    has_agent_pattern =
      Enum.any?(agent_patterns, fn pattern ->
        String.contains?(downcased, String.downcase(pattern))
      end)

    is_excluded =
      Enum.any?(exclude_patterns, fn pattern ->
        String.contains?(downcased, String.downcase(pattern))
      end)

    has_agent_pattern and not is_excluded
  end

  defp check_agent_compliance(source_file, issue_meta, params) do
    {has_behaviour, has_capabilities, has_execute, module_line} =
      analyze_module(source_file)

    required_behaviour = Params.get(params, :required_behaviour, @default_params)

    issues = []

    # Check for behaviour declaration
    issues =
      if not has_behaviour do
        [issue_for_missing_behaviour(issue_meta, module_line, required_behaviour) | issues]
      else
        issues
      end

    # Check for capabilities/0 if behaviour is declared
    issues =
      if has_behaviour and not has_capabilities do
        [issue_for_missing_callback(issue_meta, module_line, "capabilities/0") | issues]
      else
        issues
      end

    # Check for execute/2 if behaviour is declared
    issues =
      if has_behaviour and not has_execute do
        [issue_for_missing_callback(issue_meta, module_line, "execute/2") | issues]
      else
        issues
      end

    issues
  end

  defp analyze_module(source_file) do
    initial = {false, false, false, 1}

    result =
      Credo.Code.prewalk(
        source_file,
        fn ast, acc ->
          analyze_ast(ast, acc)
        end,
        initial
      )

    # Result is already the tuple {has_behaviour, has_capabilities, has_execute, line}
    case result do
      {_, _, _, _} = tuple -> tuple
      _ -> initial
    end
  end

  defp analyze_ast({:defmodule, meta, _} = ast, {has_b, has_c, has_e, _line}) do
    {ast, {has_b, has_c, has_e, Keyword.get(meta, :line, 1)}}
  end

  # Detect @behaviour declaration
  defp analyze_ast(
         {:@, _, [{:behaviour, _, [{:__aliases__, _, parts}]}]} = ast,
         {_has_b, has_c, has_e, line}
       ) do
    behaviour_name = parts |> Enum.map(&Atom.to_string/1) |> Enum.join(".")

    if String.contains?(behaviour_name, "AgentBehaviour") do
      {ast, {true, has_c, has_e, line}}
    else
      {ast, {false, has_c, has_e, line}}
    end
  end

  # Detect capabilities/0 function
  defp analyze_ast(
         {:def, _, [{:capabilities, _, args}, _]} = ast,
         {has_b, _has_c, has_e, line}
       )
       when is_nil(args) or args == [] do
    {ast, {has_b, true, has_e, line}}
  end

  # Detect execute/2 function
  defp analyze_ast(
         {:def, _, [{:execute, _, [_, _]}, _]} = ast,
         {has_b, has_c, _has_e, line}
       ) do
    {ast, {has_b, has_c, true, line}}
  end

  defp analyze_ast(ast, acc) do
    {ast, acc}
  end

  defp issue_for_missing_behaviour(issue_meta, line_no, required_behaviour) do
    format_issue(
      issue_meta,
      message: """
      Agent module missing @behaviour declaration.
      Add: @behaviour #{required_behaviour}
      """,
      trigger: "AgentBehaviour",
      line_no: line_no
    )
  end

  defp issue_for_missing_callback(issue_meta, line_no, callback) do
    format_issue(
      issue_meta,
      message: """
      Agent module missing required callback: #{callback}
      Implement this callback for AgentBehaviour compliance.
      """,
      trigger: callback,
      line_no: line_no
    )
  end
end
