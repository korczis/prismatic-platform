defmodule Prismatic.SobelowConfRegressionTest do
  @moduledoc """
  Regression guard for the repository-root `.sobelow-conf`.

  Sobelow evaluates `.sobelow-conf` as Elixir via `Code.eval_file/1`. When the
  file was written in YAML style (bare `exit: true`, `skip:`/`ignore:` with
  `- item` lists, no enclosing `[ ... ]` and no commas) the GitLab
  `sobelow-sast` analyzer crashed on every pipeline with:

      ** (MatchError) no match of right hand side value:
         {:error, {[line: 17, column: 1], "syntax error before: ", "exit"}}
      lib/mix/tasks/sobelow.ex:137: Mix.Tasks.Sobelow.run/1

  This test reproduces that scenario: it asserts the config parses as Elixir
  and evaluates to a keyword list. See GitLab issue #1818.
  """
  use ExUnit.Case, async: true

  defp locate_conf do
    Enum.find_value(
      [
        Path.expand(".sobelow-conf", File.cwd!()),
        Path.expand("../../../../.sobelow-conf", __DIR__)
      ],
      fn path -> if File.exists?(path), do: path end
    )
  end

  test ".sobelow-conf exists and is locatable from the test" do
    assert locate_conf(), "could not locate repository-root .sobelow-conf"
  end

  test ".sobelow-conf parses as valid Elixir (no YAML-style syntax error)" do
    source = locate_conf() |> File.read!()

    case Code.string_to_quoted(source) do
      {:ok, _ast} ->
        :ok

      {:error, {meta, message, token}} ->
        flunk(".sobelow-conf is not valid Elixir: #{inspect(meta)} #{message}#{inspect(token)}")
    end
  end

  test ".sobelow-conf evaluates to a keyword list" do
    {value, _binding} = Code.eval_file(locate_conf())

    assert Keyword.keyword?(value),
           "expected .sobelow-conf to evaluate to a keyword list, got: #{inspect(value)}"
  end
end
