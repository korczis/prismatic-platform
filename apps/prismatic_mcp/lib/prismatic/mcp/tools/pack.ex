defmodule Prismatic.MCP.Tools.Pack do
  @moduledoc """
  MCP tools that forward to `scripts/pack-sources.sh`.

  Every tool here is a passthrough. The arguments a caller supplies reach the
  script unchanged, in order, and nothing in this module interprets them. That
  is deliberate: this wrapper previously kept its own table of the script's
  flags, and the table went stale — it advertised `garden`, `mycelial`,
  `osint`, `split` and `quality`, all of which the script had already demoted
  to deprecated no-ops, and it described `--focus` as a selection filter when
  the script uses it as the body text of `FOCUS.md` in snapshot mode. A tool
  called by an agent has no operator watching the console, so a flag that is
  accepted and quietly dropped produces a wrong artifact that nobody notices.

  The script is the single source of truth for its own flag surface. Ask it:

      {"name": "pack.create", "arguments": {"args": ["--help"]}}

  ## Tools

    * `pack.create`   — run the script with the given arguments
    * `pack.fast`     — `--profile core` prepended
    * `pack.full`     — `--profile full` prepended
    * `pack.estimate` — `--estimate` prepended

  Prepended arguments come first, so a caller's own `--profile` overrides them.

  `pack.status` used to exist and has been removed: no invocation of the script
  corresponds to it. It scanned a directory for `prismatic-platform-*.zip`,
  which is not an operation the script offers, and `zip` is not even the
  script's default format (`tar.gz` is). `--list` shows the contents of an
  archive after creating it, and `--verify ARCHIVE` audits one named archive;
  neither is a directory listing. Both remain reachable through `pack.create`.

  ## Result shape

  On success the caller receives the script's `exit_status`, `stdout` and
  `stderr` separately, plus the `args` that were actually used. Nothing is
  scraped out of the output — pass `--json` and parse `stdout` if you need the
  archive path, because the script's human-readable output is not an interface.

  A non-zero exit status is returned as an error result carrying the same
  fields, never as a success shape with the failure buried in the text.

  ## Script location

  Resolved relative to the umbrella root. Set
  `config :prismatic, :pack_script_path, "/some/other/script.sh"` to point
  elsewhere; tests use this to substitute a stub. This is the same key
  `mix pack` reads, so both wrappers always run the same script.
  """

  require Logger

  @default_script "scripts/pack-sources.sh"

  # Set for the wrapping shell only, so the script's stderr lands in a file we
  # can read back separately from its stdout.
  @stderr_env "PRISMATIC_PACK_STDERR"

  # `$0` is the script, `"$@"` the arguments — each preserved as one word, so
  # nothing is re-split or glob-expanded on the way through the shell.
  @shell_wrapper ~S(exec bash "$0" "$@" 2>"$PRISMATIC_PACK_STDERR")

  # The only script knowledge this module holds: one prepended flag per tool.
  @tools [
    {"pack.create", [],
     "Run scripts/pack-sources.sh. Arguments are forwarded verbatim; " <>
       ~s(call with args ["--help"] for the authoritative flag reference.)},
    {"pack.fast", ["--profile", "core"],
     "Run scripts/pack-sources.sh with --profile core prepended " <>
       "(the smallest reviewable snapshot)."},
    {"pack.full", ["--profile", "full"],
     "Run scripts/pack-sources.sh with --profile full prepended."},
    {"pack.estimate", ["--estimate"],
     "Run scripts/pack-sources.sh with --estimate prepended: size and token " <>
       "estimate only, no archive is written."}
  ]

  @tool_names Enum.map(@tools, fn {name, _prefix, _description} -> name end)

  @args_description String.trim("""
                    Arguments passed to scripts/pack-sources.sh verbatim, one list element per shell word.
                    """)

  # ============================================================================
  # Tool definitions
  # ============================================================================

  @doc """
  Returns the MCP tool definitions.

  Each schema advertises exactly one parameter, `args`, because that is the
  only thing this module can honour. `additionalProperties: false` makes a
  caller's unrecognised key a schema violation rather than a silent no-op.
  """
  @spec tool_definitions() :: [map()]
  def tool_definitions do
    for {name, _prefix, description} <- @tools do
      %{
        "name" => name,
        "description" => description,
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{
            "args" => %{
              "type" => "array",
              "description" => @args_description,
              "items" => %{"type" => "string"}
            }
          },
          "required" => [],
          "additionalProperties" => false
        }
      }
    end
  end

  @doc "Names of the tools this module provides."
  @spec tool_names() :: [String.t()]
  def tool_names, do: @tool_names

  # ============================================================================
  # Tool execution
  # ============================================================================

  @doc """
  Runs `tool_name` with `params`.

  `params` accepts a single key, `args`, holding a list of strings. Any other
  key is rejected rather than ignored.
  """
  @spec execute_tool(String.t(), map()) :: {:ok, map()} | {:error, map()}
  def execute_tool(tool_name, params) when is_map(params) do
    case prefix_for(tool_name) do
      {:ok, prefix} ->
        with {:ok, args} <- caller_args(params) do
          run_script(tool_name, prefix ++ args)
        end

      :error ->
        {:error,
         %{
           code: "PACK_UNKNOWN_TOOL",
           message:
             "Unknown pack tool: #{tool_name}. Known tools: #{Enum.join(@tool_names, ", ")}",
           severity: :error
         }}
    end
  end

  # ============================================================================
  # Parameters
  # ============================================================================

  defp prefix_for(tool_name) do
    case Enum.find(@tools, fn {name, _prefix, _description} -> name == tool_name end) do
      {_name, prefix, _description} -> {:ok, prefix}
      nil -> :error
    end
  end

  defp caller_args(params) do
    normalized = Map.new(params, fn {key, value} -> {stringify_key(key), value} end)

    case Map.keys(normalized) -- ["args"] do
      [] -> validate_args(Map.get(normalized, "args", []))
      unknown -> {:error, unknown_parameters(unknown)}
    end
  end

  defp stringify_key(key) when is_atom(key), do: Atom.to_string(key)
  defp stringify_key(key) when is_binary(key), do: key
  defp stringify_key(key), do: inspect(key)

  defp validate_args(nil), do: {:ok, []}

  defp validate_args(args) when is_list(args) do
    if Enum.all?(args, &is_binary/1) do
      {:ok, args}
    else
      {:error,
       %{
         code: "PACK_INVALID_ARGUMENTS",
         message:
           "args must be a list of strings; got #{inspect(args)}. " <>
             "Numbers must be written as strings, e.g. [\"--depth\", \"100\"].",
         severity: :error
       }}
    end
  end

  defp validate_args(other) do
    {:error,
     %{
       code: "PACK_INVALID_ARGUMENTS",
       message: "args must be a list of strings; got #{inspect(other)}",
       severity: :error
     }}
  end

  defp unknown_parameters(unknown) do
    %{
      code: "PACK_UNKNOWN_PARAMETERS",
      message:
        "Unsupported parameter(s): #{Enum.join(Enum.sort(unknown), ", ")}. " <>
          "This tool takes only args, a list of scripts/pack-sources.sh arguments. " <>
          "Options the script no longer honours (--garden, --mycelial, --osint, " <>
          "--split, --quality, --upload) are deprecated no-ops there and are not " <>
          "accepted here.",
      severity: :error
    }
  end

  # ============================================================================
  # Script invocation
  # ============================================================================

  defp run_script(tool_name, args) do
    root = umbrella_root()

    case resolve_script(root) do
      {:ok, script} -> invoke(tool_name, script, root, args)
      {:error, path} -> {:error, script_not_found(path)}
    end
  end

  defp invoke(tool_name, script, root, args) do
    Logger.info("[MCP Pack] #{tool_name}: #{script} #{Enum.join(args, " ")}")

    stderr_path =
      Path.join(
        System.tmp_dir!(),
        "prismatic-pack-stderr-#{System.unique_integer([:positive])}"
      )

    {stdout, exit_status} =
      System.cmd("bash", ["-c", @shell_wrapper, script | args],
        cd: root,
        env: [{@stderr_env, stderr_path}]
      )

    stderr = take_stderr(stderr_path)

    result = %{
      tool: tool_name,
      script: script,
      args: args,
      exit_status: exit_status,
      stdout: stdout,
      stderr: stderr
    }

    if exit_status == 0 do
      {:ok, result}
    else
      Logger.error("[MCP Pack] #{tool_name} exited #{exit_status}: #{excerpt(stderr, stdout)}")

      {:error,
       Map.merge(result, %{
         code: "PACK_SCRIPT_FAILED",
         message: "scripts/pack-sources.sh exited #{exit_status}: #{excerpt(stderr, stdout)}",
         severity: :error
       })}
    end
  end

  defp take_stderr(path) do
    content =
      case File.read(path) do
        {:ok, data} ->
          data

        {:error, reason} ->
          Logger.warning("[MCP Pack] stderr capture unreadable: #{:file.format_error(reason)}")
          "<stderr capture unavailable: #{:file.format_error(reason)}>"
      end

    _ = File.rm(path)
    content
  end

  # The last of stderr, falling back to stdout, for consumers that read only
  # the error message. The full streams are always in the result.
  defp excerpt(stderr, stdout) do
    text = if String.trim(stderr) == "", do: stdout, else: stderr
    trimmed = String.trim(text)

    if String.length(trimmed) > 500 do
      "..." <> String.slice(trimmed, -500, 500)
    else
      trimmed
    end
  end

  defp script_not_found(path) do
    %{
      code: "PACK_SCRIPT_NOT_FOUND",
      message: "pack script not found: #{path}",
      severity: :error,
      script: path
    }
  end

  defp resolve_script(root) do
    configured = Application.get_env(:prismatic, :pack_script_path, @default_script)

    path =
      case Path.type(configured) do
        :absolute -> configured
        _relative -> Path.join(root, configured)
      end

    if File.regular?(path), do: {:ok, path}, else: {:error, path}
  end

  # Walks up to the umbrella root so the script runs with the repository root
  # as its working directory, whichever application the tool was called from.
  defp umbrella_root do
    cwd = File.cwd!()
    find_umbrella_root(cwd, cwd)
  end

  defp find_umbrella_root(dir, fallback) do
    parent = Path.dirname(dir)

    cond do
      File.dir?(Path.join(dir, "apps")) and File.regular?(Path.join(dir, "mix.exs")) -> dir
      parent == dir -> fallback
      true -> find_umbrella_root(parent, fallback)
    end
  end
end
