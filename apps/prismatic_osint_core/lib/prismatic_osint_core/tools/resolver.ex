defmodule PrismaticOsintCore.Tools.Resolver do
  @moduledoc """
  Tool path resolution and availability checking.

  ## Resolution Order

  1. Check PATH (System.find_executable/1)
  2. Check bin/external/<tool>
  3. Return tool_unavailable signal

  ## Philosophy

  Missing tools are NOT failures. They are valid epistemic signals.
  A tool that cannot run provides information: we cannot test this hypothesis
  with this tool at this time.
  """

  require Logger

  @type resolution_result ::
          {:ok, String.t()}
          | {:tool_unavailable, map()}

  @type run_result ::
          {:ok, binary(), integer()}
          | {:error, term()}
          | {:tool_unavailable, map()}

  @doc """
  Resolve the path to a tool.

  ## Parameters

  - `tool_name` - Name of the tool (e.g., "httpx", "amass")
  - `opts` - Options:
    - `:version` - Required version (for hint in unavailable signal)
    - `:project_root` - Override project root detection

  ## Returns

  - `{:ok, path}` - Tool found at path
  - `{:tool_unavailable, signal}` - Tool not available
  """
  @spec resolve(String.t(), keyword()) :: resolution_result()
  def resolve(tool_name, opts \\ []) do
    version = Keyword.get(opts, :version, "latest")
    project_root = Keyword.get(opts, :project_root, detect_project_root())

    cond do
      # Check PATH first
      path = System.find_executable(tool_name) ->
        {:ok, path}

      # Check bin/external
      project_root != nil and
          File.exists?(Path.join([project_root, "bin", "external", tool_name])) ->
        {:ok, Path.join([project_root, "bin", "external", tool_name])}

      # Tool unavailable
      true ->
        {:tool_unavailable, tool_unavailable_signal(tool_name, version)}
    end
  end

  @doc """
  Run a tool with arguments and capture output.

  ## Parameters

  - `tool_name` - Name of the tool
  - `args` - List of arguments
  - `opts` - Options:
    - `:timeout` - Timeout in milliseconds (default 60_000)
    - `:version` - Required version
    - `:stdin` - Input to send to stdin
    - `:env` - Environment variables
    - `:project_root` - Override project root

  ## Returns

  - `{:ok, output, exit_code}` - Tool ran successfully
  - `{:error, reason}` - Tool execution failed
  - `{:tool_unavailable, signal}` - Tool not available
  """
  @spec run(String.t(), [String.t()], keyword()) :: run_result()
  def run(tool_name, args, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 60_000)

    case resolve(tool_name, opts) do
      {:ok, path} ->
        run_tool(path, args, timeout, opts)

      {:tool_unavailable, _} = unavailable ->
        unavailable
    end
  end

  @doc """
  Check if a tool is available.
  """
  @spec available?(String.t(), keyword()) :: boolean()
  def available?(tool_name, opts \\ []) do
    case resolve(tool_name, opts) do
      {:ok, _} -> true
      {:tool_unavailable, _} -> false
    end
  end

  @doc """
  List all tools in bin/external directory.

  Uses git ls-tree for O(1) indexed lookup when available,
  falls back to File.ls! for non-git environments.
  """
  @spec list_external_tools(keyword()) :: [String.t()]
  def list_external_tools(opts \\ []) do
    project_root = Keyword.get(opts, :project_root, detect_project_root())

    if project_root do
      external_dir = Path.join([project_root, "bin", "external"])
      relative_dir = "bin/external"

      # Try git ls-tree first for O(1) performance
      case list_via_git_tree(project_root, relative_dir) do
        {:ok, tools} ->
          tools

        {:error, _} ->
          # Fallback to File.ls! for non-git environments
          if File.dir?(external_dir) do
            external_dir
            # credo:disable-for-next-line Prismatic.Credo.Check.PathWildcardInLib
            |> File.ls!()
            |> Enum.reject(&String.starts_with?(&1, "."))
            |> Enum.filter(fn name ->
              path = Path.join(external_dir, name)
              File.regular?(path) and not File.dir?(path)
            end)
          else
            []
          end
      end
    else
      []
    end
  end

  # Use git ls-tree for O(1) indexed lookup
  defp list_via_git_tree(project_root, relative_dir) do
    case System.cmd("git", ["ls-tree", "--name-only", "HEAD", relative_dir],
           cd: project_root,
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        tools =
          output
          |> String.split("\n", trim: true)
          |> Enum.map(&Path.basename/1)
          |> Enum.reject(&String.starts_with?(&1, "."))

        {:ok, tools}

      {_, _} ->
        {:error, :git_unavailable}
    end
  rescue
    _ in [ErlangError, File.Error, ArgumentError, RuntimeError] -> {:error, :git_unavailable}
  end

  @doc """
  Get tool version if available.
  """
  @spec get_version(String.t(), keyword()) ::
          {:ok, String.t()} | :unknown | {:tool_unavailable, map()}
  def get_version(tool_name, opts \\ []) do
    case resolve(tool_name, opts) do
      {:ok, path} ->
        extract_version(path, tool_name)

      {:tool_unavailable, _} = unavailable ->
        unavailable
    end
  end

  @doc """
  Generate a summary of tool availability.
  """
  @spec availability_summary(keyword()) :: map()
  def availability_summary(opts \\ []) do
    tools = [
      "httpx",
      "nuclei",
      "amass",
      "subfinder",
      "naabu",
      "dnsx",
      "katana",
      "ffuf",
      "jq",
      "yq",
      "rg",
      "gh",
      "gau",
      "gowitness",
      "tlsx",
      "uncover",
      "theHarvester",
      "sherlock",
      "maigret",
      "holehe",
      "nmap",
      "exiftool",
      "pdftotext",
      "whois",
      "dig"
    ]

    results =
      tools
      |> Enum.map(fn tool ->
        case resolve(tool, opts) do
          {:ok, path} -> {tool, :available, path}
          {:tool_unavailable, _} -> {tool, :unavailable, nil}
        end
      end)

    available = Enum.filter(results, fn {_, status, _} -> status == :available end)
    unavailable = Enum.filter(results, fn {_, status, _} -> status == :unavailable end)

    %{
      total: length(tools),
      available: length(available),
      unavailable: length(unavailable),
      tools:
        Enum.into(results, %{}, fn {name, status, path} ->
          {name, %{status: status, path: path}}
        end)
    }
  end

  # Private functions

  defp detect_project_root do
    # Try to find project root by looking for mix.exs
    cwd = File.cwd!()

    cond do
      File.exists?(Path.join(cwd, "mix.exs")) ->
        cwd

      File.exists?(Path.join([cwd, "..", "..", "mix.exs"])) ->
        Path.expand(Path.join([cwd, "..", ".."]))

      true ->
        # Check environment variable
        System.get_env("PRISMATIC_ROOT")
    end
  end

  defp tool_unavailable_signal(tool_name, version) do
    %{
      type: :tool_unavailable,
      tool: tool_name,
      required_version: version,
      hint: "Run ./scripts/bootstrap_osint_tools.sh",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  defp run_tool(path, args, timeout, opts) do
    env = Keyword.get(opts, :env, [])
    stdin = Keyword.get(opts, :stdin)

    # Erlang Port.open env tuples require charlists for both name and value;
    # passing binaries triggers "invalid option in list" at erts_internal:open_port.
    # Mirrors the fix in apps/prismatic_mcp/lib/prismatic/mcp/server_manager.ex.
    charlist_env =
      Enum.map(env, fn
        {k, v} when is_binary(k) or is_binary(v) -> {to_charlist(k), to_charlist(v)}
        {k, v} -> {k, v}
      end)

    port_opts = [
      :binary,
      :exit_status,
      :use_stdio,
      :stderr_to_stdout,
      args: args,
      env: charlist_env
    ]

    try do
      port = Port.open({:spawn_executable, path}, port_opts)

      if stdin do
        Port.command(port, stdin)
      end

      collect_output(port, "", timeout)
    catch
      :error, reason ->
        {:error, reason}
    end
  end

  defp collect_output(port, acc, timeout) do
    receive do
      {^port, {:data, data}} ->
        collect_output(port, acc <> data, timeout)

      {^port, {:exit_status, code}} ->
        {:ok, acc, code}
    after
      timeout ->
        Port.close(port)
        {:error, :timeout}
    end
  end

  defp extract_version(path, tool_name) do
    version_args =
      case tool_name do
        "jq" -> ["--version"]
        "yq" -> ["--version"]
        "rg" -> ["--version"]
        "gh" -> ["--version"]
        "ffuf" -> ["-V"]
        "gowitness" -> ["version"]
        _ -> ["-version"]
      end

    case System.cmd(path, version_args, stderr_to_stdout: true) do
      {output, 0} ->
        case Regex.run(~r/[vV]?(\d+\.\d+(?:\.\d+)?)/, output) do
          [_, version] -> {:ok, version}
          nil -> :unknown
        end

      _ ->
        :unknown
    end
  rescue
    _ in [ErlangError, File.Error, ArgumentError, Regex.CompileError, RuntimeError] -> :unknown
  end
end
