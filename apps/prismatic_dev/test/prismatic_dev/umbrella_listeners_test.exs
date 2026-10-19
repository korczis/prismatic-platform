defmodule Prismatic.Dev.UmbrellaListenersTest do
  @moduledoc """
  Regression guard for #2077: the Mix compile listener `Phoenix.CodeReloader`
  must be active only in `:dev`, in every `mix.exs` that declares listeners.

  The `:listeners` expression is read out of each `mix.exs` source and
  evaluated under the Mix environments that matter. Loading the projects
  through `Mix.Project.in_project/4` is not an option here: when the suite
  runs from the umbrella root, the root project is already on Mix's project
  stack and pushing it again raises "another project with the same name was
  already defined" (Mix 1.19 `project.ex:262-270`, `project_stack.ex:255`),
  and loading `apps/prismatic_web/mix.exs` would push a second project into
  this test run. Evaluating the declared expression tests the exact text Mix
  evaluates, without either side effect.
  """

  use ExUnit.Case, async: false

  @repo_root Path.expand("../../../..", __DIR__)
  @mix_files ["mix.exs", "apps/prismatic_web/mix.exs"]

  setup do
    original = Mix.env()
    on_exit(fn -> Mix.env(original) end)
    :ok
  end

  for file <- @mix_files do
    describe file do
      test "declares exactly one :listeners entry" do
        assert [_expr] = listeners_exprs(unquote(file))
      end

      test "has no listeners outside :dev" do
        [expr] = listeners_exprs(unquote(file))

        for env <- [:test, :prod] do
          Mix.env(env)
          assert eval(expr) == [], "#{unquote(file)} activates listeners in #{inspect(env)}"
        end
      end

      test "keeps Phoenix.CodeReloader in :dev (positive control)" do
        [expr] = listeners_exprs(unquote(file))
        Mix.env(:dev)
        assert eval(expr) == [Phoenix.CodeReloader]
      end
    end
  end

  defp listeners_exprs(relative) do
    {_ast, found} =
      @repo_root
      |> Path.join(relative)
      |> File.read!()
      |> Code.string_to_quoted!()
      |> Macro.prewalk([], fn
        {:listeners, expr} = node, acc -> {node, [expr | acc]}
        node, acc -> {node, acc}
      end)

    Enum.reverse(found)
  end

  defp eval(expr) do
    {value, _binding} = Code.eval_quoted(expr)
    value
  end
end
