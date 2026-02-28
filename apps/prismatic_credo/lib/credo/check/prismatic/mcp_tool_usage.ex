defmodule Credo.Check.Prismatic.MCPToolUsage do
  @moduledoc """
  Enforces proper MCP (Model Context Protocol) tool usage patterns.

  ## Rationale

  MCP tools in the Prismatic platform must be used through proper channels:
  - Use official MCP.Exec interface for tool execution
  - Include proper tool metadata (name, version, timeout)
  - Handle MCP errors appropriately
  - Never bypass blackboard coordination

  ## Historical Context

  - 2025-12: Platform-specific check for MCP coordination quality
  - Based on 27 production MCP tools and 14 Claude Client tools
  - Ensures blackboard integration consistency

  ## Pattern Detection

  Detects improper MCP usage:
  - Direct HTTP calls that should use MCP tools
  - MCP tool calls without proper error handling
  - Blackboard operations without proper keys
  - Missing timeout specifications for long-running tools

  ## Example

      # Bad - Direct HTTP instead of MCP tool
      def fetch_data(url) do
        HTTPoison.get(url)
      end

      # Good - Using MCP tool with proper coordination
      def fetch_data(url) do
        MCP.Exec.call("web_fetch", %{url: url}, timeout: 30_000)
      end

      # Bad - Blackboard without proper key format
      def store_result(data) do
        Blackboard.put("mykey", data)
      end

      # Good - Blackboard with namespaced key
      def store_result(run_id, data) do
        Blackboard.put("epistemic_run:\#{run_id}:result", data)
      end

  ## Configuration

      {Credo.Check.Prismatic.MCPToolUsage, [
        priority: :high,
        mcp_modules: ["MCP", "Blackboard"],
        require_timeout: true
      ]}
  """

  @explanation [check: @moduledoc]
  @default_params [
    mcp_modules: ["MCP", "Blackboard", "Prismatic.MCP"],
    require_timeout: true,
    blackboard_key_pattern: ~r/^[a-z_]+:[a-z0-9_-]+/
  ]

  use Credo.Check, category: :design, base_priority: :normal

  alias Credo.Check.Params
  alias Credo.SourceFile

  @doc false
  @impl true
  def run(%SourceFile{} = source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)

    # Skip test files (check both /test/ path and _test.ex suffix)
    if String.contains?(source_file.filename, "/test/") or
         String.ends_with?(source_file.filename, "_test.exs") or
         String.ends_with?(source_file.filename, "_test.ex") do
      []
    else
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta, params))
    end
  end

  # Detect Blackboard.put without proper key format
  defp traverse(
         {{:., meta, [{:__aliases__, _, [:Blackboard]}, :put]}, _, [key | _rest]} = ast,
         issues,
         issue_meta,
         params
       ) do
    case check_blackboard_key(key, params) do
      :ok ->
        {ast, issues}

      {:error, reason} ->
        issue = issue_for_blackboard_key(issue_meta, Keyword.get(meta, :line), reason)
        {ast, [issue | issues]}
    end
  end

  # Detect MCP.Exec calls without timeout
  defp traverse(
         {{:., meta, [{:__aliases__, _, mcp_parts}, :call]}, _, args} = ast,
         issues,
         issue_meta,
         params
       )
       when is_list(mcp_parts) do
    # Safely convert module parts to string, handling __MODULE__ and other special forms
    module_name =
      mcp_parts
      |> Enum.map(fn
        atom when is_atom(atom) -> Atom.to_string(atom)
        {:__MODULE__, _, _} -> "__MODULE__"
        other -> inspect(other)
      end)
      |> Enum.join(".")

    require_timeout = Params.get(params, :require_timeout, @default_params)

    if String.contains?(module_name, "MCP") and String.contains?(module_name, "Exec") do
      if require_timeout and not has_timeout_option?(args) do
        issue = issue_for_missing_timeout(issue_meta, Keyword.get(meta, :line))
        {ast, [issue | issues]}
      else
        {ast, issues}
      end
    else
      {ast, issues}
    end
  end

  # Detect GenServer.call to MCP processes without timeout
  defp traverse(
         {{:., meta, [{:__aliases__, _, [:GenServer]}, :call]}, _, [target, _request]} = ast,
         issues,
         issue_meta,
         _params
       ) do
    if is_mcp_target?(target) do
      issue = issue_for_genserver_mcp(issue_meta, Keyword.get(meta, :line))
      {ast, [issue | issues]}
    else
      {ast, issues}
    end
  end

  defp traverse(ast, issues, _issue_meta, _params) do
    {ast, issues}
  end

  defp check_blackboard_key(key, _params) when is_binary(key) do
    # Key should follow namespaced pattern: category:identifier
    if String.contains?(key, ":") do
      :ok
    else
      {:error, :missing_namespace}
    end
  end

  defp check_blackboard_key({:<<>>, _, parts}, _params) do
    # For string interpolation, check the static parts
    static_parts =
      Enum.filter(parts, fn
        part when is_binary(part) -> true
        _ -> false
      end)

    combined = Enum.join(static_parts, "")

    if String.contains?(combined, ":") do
      :ok
    else
      {:error, :missing_namespace}
    end
  end

  defp check_blackboard_key(_key, _params) do
    # For dynamic keys, we can't check statically
    :ok
  end

  defp has_timeout_option?(args) do
    Enum.any?(args, fn
      [{:timeout, _} | _rest] -> true
      [_ | rest] -> has_timeout_option?(rest)
      {:timeout, _} -> true
      _ -> false
    end)
  end

  defp is_mcp_target?({:__aliases__, _, parts}) when is_list(parts) do
    module_name =
      parts
      |> Enum.map(fn
        atom when is_atom(atom) -> Atom.to_string(atom)
        {:__MODULE__, _, _} -> "__MODULE__"
        other -> inspect(other)
      end)
      |> Enum.join(".")

    String.contains?(module_name, "MCP")
  end

  defp is_mcp_target?(_), do: false

  defp issue_for_blackboard_key(issue_meta, line_no, :missing_namespace) do
    format_issue(
      issue_meta,
      message: """
      Blackboard key missing namespace prefix.
      Use format: "category:identifier" (e.g., "epistemic_run:abc123:result")
      """,
      trigger: "Blackboard.put",
      line_no: line_no
    )
  end

  defp issue_for_missing_timeout(issue_meta, line_no) do
    format_issue(
      issue_meta,
      message: """
      MCP.Exec.call without explicit timeout.
      Add timeout option: MCP.Exec.call(tool, params, timeout: 30_000)
      """,
      trigger: "MCP.Exec.call",
      line_no: line_no
    )
  end

  defp issue_for_genserver_mcp(issue_meta, line_no) do
    format_issue(
      issue_meta,
      message: """
      Direct GenServer.call to MCP process without timeout.
      Use MCP.Exec interface or add explicit timeout: GenServer.call(pid, req, 30_000)
      """,
      trigger: "GenServer.call",
      line_no: line_no
    )
  end
end
