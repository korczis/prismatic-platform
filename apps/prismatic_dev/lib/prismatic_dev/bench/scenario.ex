defmodule Prismatic.Dev.Bench.Scenario do
  @moduledoc """
  Behaviour every benchmark scenario implements, plus the scenario registry
  and the one orchestration function (`execute/2`).

  A scenario is four deterministic steps over a `Prismatic.Dev.Bench.Context`:

    * `setup/1`   — prepare preconditions (apply the fixture edit)
    * `run/1`     — the measured step(s); each `Context.exec/4` call is a phase
    * `assert/2`  — semantic assertion over the phases: `:ok` or
      `{:violation, message}`; never a wall-clock comparison (E39.2)
    * `cleanup/1` — revert the fixture; runs even if `run/1` raised

  `fixture_path/0` names the repo-relative file the scenario edits (`nil` for
  no-op scenarios) so `mix dev.bench --dry-run` can print — and tests can
  verify — that every fixture exists in the repository.
  """

  alias Prismatic.Dev.Bench.Context

  @callback name() :: String.t()
  @callback description() :: String.t()
  @callback fixture_path() :: String.t() | nil
  @callback expectation() :: String.t()
  @callback setup(Context.t()) :: {:ok, Context.t()} | {:error, String.t()}
  @callback run(Context.t()) :: Context.t()
  @callback assert(Context.t(), [map()]) :: :ok | {:violation, String.t()}
  @callback cleanup(Context.t()) :: :ok | {:error, String.t()}

  @registry [
    Prismatic.Dev.Bench.Scenarios.WarmNoop,
    Prismatic.Dev.Bench.Scenarios.Leaf,
    Prismatic.Dev.Bench.Scenarios.Core,
    Prismatic.Dev.Bench.Scenarios.TestOnly,
    Prismatic.Dev.Bench.Scenarios.Heex,
    Prismatic.Dev.Bench.Scenarios.RuntimeConfig
  ]

  @typedoc "Outcome of one scenario execution."
  @type outcome :: %{
          scenario: String.t(),
          context: Context.t(),
          assertion: %{pass: boolean(), message: String.t()},
          duration_ms: non_neg_integer(),
          exit_status: integer() | nil,
          cleanup: :ok | {:error, String.t()}
        }

  @doc "Registered scenario modules, in letter order."
  @spec all() :: [module()]
  def all, do: @registry

  @doc """
  Find a scenario by letter (`"C"`, case-insensitive) or module short name
  (`"leaf"`).
  """
  @spec fetch(String.t()) :: {:ok, module()} | :error
  def fetch(id) when is_binary(id) do
    wanted = String.downcase(id)

    Enum.find_value(@registry, :error, fn mod ->
      letter = mod.name() |> String.downcase()
      short = mod |> Module.split() |> List.last() |> Macro.underscore()
      if wanted in [letter, short], do: {:ok, mod}, else: nil
    end)
  end

  @doc """
  Dry-run plan row for a scenario: what it edits, what it runs, what it asserts.
  """
  @spec plan(module()) :: map()
  def plan(mod) do
    %{
      scenario: mod.name(),
      module: inspect(mod),
      description: mod.description(),
      fixture_path: mod.fixture_path(),
      expectation: mod.expectation()
    }
  end

  @doc """
  Run one scenario end-to-end: setup → run → assert → cleanup.

  AI-review P0: the guarantee here is precise, not absolute — worth stating
  exactly, since the earlier form of this doc ("cleanup/1 is executed in an
  after clause") implied a stronger guarantee than any user code on the BEAM
  can actually make. What IS guaranteed: `cleanup/1` runs exactly once,
  before the outcome is built or any exception is re-raised, for every
  ordinary Elixir termination of `run/1` — a normal return, a `raise`, a
  `throw`, or an `exit` — because `run/1` executes inside a `try/catch` and
  `cleanup/1` is called unconditionally right after that block, on both the
  success and crash paths, before the crash path's `:erlang.raise/3`
  re-propagates it with the original kind/reason/stacktrace. What is NOT,
  and cannot be, guaranteed: a `SIGKILL` of the OS process, or `run/1`
  calling `System.halt/0,1` itself. Both terminate the BEAM immediately —
  there is no user code on the BEAM, `try/after` included, that can run in
  response to either, so no amount of restructuring this function closes
  that gap. A fixture left unreverted by one of those two specific failure
  modes is a known, structural limit of this benchmark harness, not a bug in
  `execute/2`; recovering from it is a job for something OUTSIDE the crashed
  process (a supervisor, or the next `mix dev.bench` invocation's own setup
  step re-establishing a clean fixture state before it runs), not for this
  function.
  """
  @spec execute(module(), Context.t()) :: outcome()
  def execute(mod, %Context{} = ctx) do
    t0 = System.monotonic_time(:millisecond)

    case mod.setup(ctx) do
      {:ok, ready} ->
        # Cleanup must run exactly once, even when run/1 crashes; the crash is
        # re-raised afterwards with its original stacktrace.
        result =
          try do
            {:ok, mod.run(ready)}
          catch
            kind, reason -> {:crash, kind, reason, __STACKTRACE__}
          end

        cleanup = mod.cleanup(ready)

        case result do
          {:ok, ran} ->
            build_outcome(mod, ran, assertion(mod.assert(ran, ran.phases)), t0, cleanup)

          {:crash, kind, reason, stacktrace} ->
            :erlang.raise(kind, reason, stacktrace)
        end

      {:error, reason} ->
        build_outcome(mod, ctx, %{pass: false, message: "setup failed: #{reason}"}, t0, :ok)
    end
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp assertion(:ok), do: %{pass: true, message: "ok"}
  defp assertion({:violation, message}), do: %{pass: false, message: message}

  defp build_outcome(mod, ctx, assertion, t0, cleanup) do
    %{
      scenario: mod.name(),
      context: ctx,
      assertion: assertion,
      duration_ms: System.monotonic_time(:millisecond) - t0,
      exit_status: last_exit_status(ctx.phases),
      cleanup: cleanup
    }
  end

  defp last_exit_status([]), do: nil
  defp last_exit_status(phases), do: List.last(phases).exit_status
end
