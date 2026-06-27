defmodule Mix.Tasks.Re.SeedZelenecTest do
  @moduledoc """
  Structural tests for the `mix re.seed_zelenec` task.

  The task itself starts the application and performs a live Sreality fetch +
  DB writes, so it is intentionally NOT executed here. These tests verify the
  task is a well-formed `Mix.Task`: it exists, exports `run/1`, declares a
  `@shortdoc`, and registers a `@moduledoc` (the help surface).
  """

  use ExUnit.Case, async: true

  @task Mix.Tasks.Re.SeedZelenec

  test "module is loaded and is a Mix.Task" do
    Code.ensure_loaded!(@task)
    assert function_exported?(@task, :run, 1)
  end

  test "declares the Mix.Task behaviour" do
    behaviours =
      @task.module_info(:attributes)
      |> Keyword.get_values(:behaviour)
      |> List.flatten()

    assert Mix.Task in behaviours
  end

  test "exposes a non-empty @shortdoc for `mix help`" do
    shortdoc = Mix.Task.shortdoc(@task)
    assert is_binary(shortdoc)
    assert shortdoc =~ "Zeleneč"
  end

  test "carries a @moduledoc help surface" do
    {:docs_v1, _, _, _, %{"en" => moduledoc}, _, _} = Code.fetch_docs(@task)
    assert moduledoc =~ "Nový Zeleneč"
    assert moduledoc =~ "mix re.seed_zelenec"
  end
end
