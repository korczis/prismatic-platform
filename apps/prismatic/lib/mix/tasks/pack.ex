defmodule Mix.Tasks.Pack do
  @moduledoc """
  Runs `scripts/pack-sources.sh` and forwards every argument to it verbatim.

  This task deliberately knows nothing about the packer's options. There is no
  option table, no mode label and no size estimate here, because a second copy
  of the script's flag surface is exactly what went stale before. The script is
  the single source of truth; ask it directly:

      mix pack --help

  ## Behaviour

    * arguments are passed through unchanged, in order;
    * stdout and stderr stream through live while the script runs;
    * the script's exit status becomes the exit status of `mix`, so a failed
      pack fails the build instead of reporting success.

  ## Examples

      mix pack --profile core
      mix pack --profile llm-max --allow-dirty
      mix pack --dry-run --json

  ## Siblings

  `mix pack.fast`, `mix pack.full`, `mix pack.chatgpt` and `mix pack.estimate`
  prepend a single argument each and are otherwise identical to this task.

  ## Script location

  The script is resolved relative to the umbrella root. Set
  `config :prismatic, :pack_script_path, "/some/other/script.sh"` to point the
  task elsewhere; tests use this to substitute a stub.
  """

  use Mix.Task

  @shortdoc "Run scripts/pack-sources.sh with the given arguments"

  @default_script "scripts/pack-sources.sh"

  defmodule ScriptNotFoundError do
    @moduledoc """
    Raised when the pack script cannot be found at the resolved location.
    """

    defexception [:path]

    @type t :: %__MODULE__{path: String.t()}

    @doc "Describes the resolved path the script was expected at."
    @impl true
    @spec message(t()) :: String.t()
    def message(%__MODULE__{path: path}) do
      "pack script not found: #{path}"
    end
  end

  @doc "Runs the pack script with `args` and halts with its exit status."
  @impl Mix.Task
  @spec run([String.t()]) :: :ok | no_return()
  def run(args) do
    case execute(args) do
      0 -> :ok
      status -> System.halt(status)
    end
  end

  @doc """
  Runs the pack script with `args` and returns its exit status.

  Output streams to the caller's group leader while the script runs. This is
  split out of `run/1` so the status can be observed without `System.halt/1`.

  Raises `ScriptNotFoundError` when the script is missing.
  """
  @spec execute([String.t()]) :: non_neg_integer()
  def execute(args) when is_list(args) do
    root = umbrella_root()
    script = resolve_script!(root)

    {_collected, status} =
      System.cmd("bash", [script | args],
        cd: root,
        into: IO.stream(:stdio, :line),
        stderr_to_stdout: true
      )

    status
  end

  defp resolve_script!(root) do
    configured = Application.get_env(:prismatic, :pack_script_path, @default_script)

    path =
      case Path.type(configured) do
        :absolute -> configured
        _relative -> Path.join(root, configured)
      end

    if File.regular?(path) do
      path
    else
      raise ScriptNotFoundError, path: path
    end
  end

  # Walks up from the current directory to the umbrella root, so the script
  # runs with the repository root as its working directory no matter which
  # application the task was invoked from.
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
