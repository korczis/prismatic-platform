defmodule Prismatic.Dev.Bench.Scenarios.Edit do
  @moduledoc """
  Shared steps for the "edit one file, compile, revert" scenario family
  (C, D, E, F, J). Each scenario module supplies its fixture path and
  assertion; the mechanics live here once.

  Measured step: `mix compile --warnings-as-errors --verbose` at the repo root
  through the context runner (phase `"compile"`). The design names
  `mix dev.validate fast` as the measured step; until the validation graph
  honours a verbose-compile switch the bench drives the compiler directly so
  the `modules_compiled` observer has output to read.
  """

  alias Prismatic.Dev.Bench.Context
  alias Prismatic.Dev.Bench.Fixture

  @compile_args ["compile", "--warnings-as-errors", "--verbose"]

  @doc "Arguments of the measured compile phase."
  @spec compile_args() :: [String.t()]
  def compile_args, do: @compile_args

  @doc """
  Apply the fixture edit to `<repo_root>/<relative_path>` with a marker
  labelled by the scenario letter.
  """
  @spec setup(Context.t(), String.t(), String.t()) :: {:ok, Context.t()} | {:error, String.t()}
  def setup(%Context{} = ctx, letter, relative_path) do
    marker = ctx.marker || Fixture.marker(letter)
    path = Path.join(ctx.repo_root, relative_path)

    case Fixture.apply_edit(path, marker) do
      {:ok, handle} ->
        {:ok,
         ctx
         |> Map.put(:marker, marker)
         |> Map.put(:fixture, handle)
         |> Context.note("fixture applied: #{relative_path} (#{marker})")}

      {:error, _} = error ->
        error
    end
  end

  @doc "Run the measured compile phase."
  @spec run_compile(Context.t()) :: Context.t()
  def run_compile(%Context{} = ctx), do: Context.exec(ctx, "compile", @compile_args)

  @doc "Revert the fixture recorded in the context (no-op without one)."
  @spec cleanup(Context.t()) :: :ok | {:error, String.t()}
  def cleanup(%Context{fixture: nil}), do: :ok
  def cleanup(%Context{fixture: handle}), do: Fixture.revert(handle)

  @doc """
  Assertion helper: the `"compile"` phase exists, exited 0, and its
  `modules_compiled` satisfies `predicate` (described by `expected`).
  """
  @spec assert_compile([map()], (non_neg_integer() -> boolean()), String.t()) ::
          :ok | {:violation, String.t()}
  def assert_compile(phases, predicate, expected) when is_function(predicate, 1) do
    case Enum.find(phases, &(&1.name == "compile")) do
      nil ->
        {:violation, "no compile phase recorded"}

      %{exit_status: nil} ->
        {:violation, "compile phase timed out"}

      %{exit_status: code} when code != 0 ->
        {:violation, "compile exited #{code}"}

      %{modules_compiled: count} ->
        if predicate.(count),
          do: :ok,
          else: {:violation, "modules_compiled=#{count}, expected #{expected}"}
    end
  end
end
