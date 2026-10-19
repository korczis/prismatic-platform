defmodule Prismatic.Dev.Bench.Context do
  @moduledoc """
  Mutable-by-return execution context threaded through a scenario's
  `setup/1 → run/1 → assert/2 → cleanup/1`.

  The context owns the **runner** — the only way a scenario starts a
  subprocess. The default runner is `Prismatic.Dev.Validation.PortRunner.run/6`
  at the repo root with `MIX_BUILD_ROOT` set from `Prismatic.Dev.Env` (and any
  inherited `MIX_BUILD_PATH` removed, #2077); tests
  inject a fake runner and never spawn anything. `exec/4` measures one phase
  (wall time around the runner call only), derives `modules_compiled` from the
  output through `Prismatic.Dev.Bench.Observer` and appends a
  `Prismatic.Dev.Bench.Record.phase/2` entry.
  """

  alias Prismatic.Dev.Bench.Observer
  alias Prismatic.Dev.Bench.Record
  alias Prismatic.Dev.Validation.PortRunner

  @default_timeout_ms 20 * 60 * 1_000

  @enforce_keys [:repo_root, :build_path, :runner]
  defstruct repo_root: nil,
            build_path: nil,
            runner: nil,
            timeout_ms: @default_timeout_ms,
            marker: nil,
            fixture: nil,
            phases: [],
            outputs: %{},
            notes: [],
            cache_state: :warm,
            assigns: %{}

  @typedoc """
  Runner contract: `(executable, args, cwd, env, timeout_ms) -> PortRunner.result()`.
  """
  @type runner ::
          (String.t(),
           [String.t()],
           String.t(),
           %{optional(String.t()) => String.t() | nil},
           pos_integer() ->
             PortRunner.result())

  @typedoc "Scenario execution context."
  @type t :: %__MODULE__{
          repo_root: String.t(),
          build_path: String.t(),
          runner: runner(),
          timeout_ms: pos_integer(),
          marker: String.t() | nil,
          fixture: struct() | nil,
          phases: [Record.phase()],
          outputs: %{optional(String.t()) => String.t()},
          notes: [String.t()],
          cache_state: atom(),
          assigns: map()
        }

  @doc "Default phase deadline (20 minutes)."
  @spec default_timeout_ms() :: pos_integer()
  def default_timeout_ms, do: @default_timeout_ms

  @doc """
  Build a context. `:runner` defaults to `default_runner/0`.
  """
  @spec new(keyword()) :: t()
  def new(opts) do
    struct!(
      __MODULE__,
      opts
      |> Keyword.put_new(:runner, default_runner())
      |> Keyword.put_new(:timeout_ms, @default_timeout_ms)
    )
  end

  @doc """
  The production runner: `PortRunner.run/6` over a git-scrubbed environment.
  """
  @spec default_runner() :: runner()
  def default_runner do
    fn executable, args, cwd, env, timeout_ms ->
      PortRunner.run(executable, args, cwd, env, timeout_ms)
    end
  end

  @doc """
  Run `mix args` as one measured phase named `name`.

  Options: `:cwd` (default: repo root), `:env` (merged over the default
  `MIX_BUILD_ROOT`/`MIX_ENV`), `:executable` (default `"mix"`). The phase
  entry records wall time, exit status (`nil` on timeout) and
  `modules_compiled` from the output; the raw output is kept in
  `outputs[name]` for the scenario's assertion.

  AI-review P1: a `{:timeout, output}` result here does NOT mean the
  spawned process is still running — by the time `default_runner/0`'s
  `PortRunner.run/6` RETURNS `{:timeout, _}`, it has already sent SIGTERM
  then SIGKILL to the process group and confirmed the port closed (see
  `PortRunner.terminate/2`). `exit_status: nil` records only that the
  process did not exit on its own before the deadline, never that this
  function or its caller still needs to kill/reap anything — there is
  nothing left alive to kill by the time `exec/4` sees this branch. A
  CUSTOM `:runner` (tests inject one) that does not honor this same
  kill-before-return contract could reintroduce the exact hazard the
  review flagged — a subsequent bench phase racing a still-running
  compiler holding a `_build` lock — which is why `default_runner/0` is
  the only runner meant for real subprocess execution; test runners are
  expected to be synchronous fakes with nothing to kill in the first
  place.
  """
  @spec exec(t(), String.t(), [String.t()], keyword()) :: t()
  def exec(%__MODULE__{} = ctx, name, args, opts \\ []) do
    cwd = Keyword.get(opts, :cwd, ctx.repo_root)
    executable = Keyword.get(opts, :executable, "mix")
    env = Map.merge(default_env(ctx), Keyword.get(opts, :env, %{}))

    since = System.os_time(:second)
    t0 = System.monotonic_time(:millisecond)
    result = ctx.runner.(executable, args, cwd, env, ctx.timeout_ms)
    duration_ms = System.monotonic_time(:millisecond) - t0

    {output, exit_status} =
      case result do
        {:ok, output, code} -> {output, code}
        {:timeout, output} -> {output, nil}
      end

    # Count only the tree this phase compiled into: `<root>/<MIX_ENV>`.
    beams =
      Observer.beams_changed_count(Path.join(ctx.build_path, env["MIX_ENV"] || "dev"), since)

    phase =
      Record.phase(name,
        duration_ms: duration_ms,
        exit_status: exit_status,
        modules_compiled: Observer.modules_compiled(output)
      )

    ctx
    |> Map.update!(:phases, &(&1 ++ [phase]))
    |> Map.update!(:outputs, &Map.put(&1, name, output))
    |> note("phase #{name}: beams_changed_by_mtime=#{beams}")
  end

  @doc "Append a free-form note."
  @spec note(t(), String.t()) :: t()
  def note(%__MODULE__{} = ctx, text), do: Map.update!(ctx, :notes, &(&1 ++ [text]))

  @doc "Store a scenario-private value."
  @spec assign(t(), atom(), term()) :: t()
  def assign(%__MODULE__{} = ctx, key, value),
    do: Map.update!(ctx, :assigns, &Map.put(&1, key, value))

  @doc "Find a phase by name."
  @spec phase(t(), String.t()) :: Record.phase() | nil
  def phase(%__MODULE__{phases: phases}, name), do: Enum.find(phases, &(&1.name == name))

  @doc """
  Environment every phase inherits: the private build root, the dev env, and
  `MIX_BUILD_PATH` unset (`nil`). Mix ignores `MIX_BUILD_ROOT` whenever
  `MIX_BUILD_PATH` is set, and `MIX_BUILD_PATH` collapses every env into one
  tree (#2077), so an inherited value must not reach the subprocess.
  """
  @spec default_env(t()) :: %{String.t() => String.t() | nil}
  def default_env(%__MODULE__{build_path: build_path}) do
    %{"MIX_BUILD_ROOT" => build_path, "MIX_BUILD_PATH" => nil, "MIX_ENV" => "dev"}
  end
end
