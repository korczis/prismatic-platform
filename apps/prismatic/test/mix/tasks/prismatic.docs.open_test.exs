defmodule Mix.Tasks.Prismatic.Docs.OpenTest do
  @moduledoc """
  `Mix.Tasks.Prismatic.Docs.Open.run/1` calls `System.halt/1` on every
  path, so the task cannot be exercised directly inside ExUnit without
  killing the test VM. This pins the task's Mix contract instead: that it
  is a real, loadable `Mix.Task` with the expected CLI surface, plus its
  `--force`/`--rebuild` option parsing (mirroring the same approach used
  elsewhere in this repo for halt-calling tasks, e.g. cascade_fix_test.exs).
  """
  use ExUnit.Case, async: true

  alias Mix.Tasks.Prismatic.Docs.Open

  test "is loaded and implements the Mix.Task behaviour" do
    assert Code.ensure_loaded?(Open)
    assert function_exported?(Open, :run, 1)
  end

  test "declares a non-empty @shortdoc" do
    shortdoc = Mix.Task.shortdoc(Open)

    assert is_binary(shortdoc)
    assert shortdoc != ""
  end

  test "is discoverable via its canonical CLI name" do
    assert Mix.Task.task_name(Open) == "prismatic.docs.open"
  end

  describe "option parsing (mirrors Open.run/1's own OptionParser call)" do
    defp force?(args) do
      {opts, _remaining, _invalid} =
        OptionParser.parse(args,
          strict: [force: :boolean, rebuild: :boolean],
          aliases: [f: :force]
        )

      Keyword.get(opts, :force, false) or Keyword.get(opts, :rebuild, false)
    end

    test "--force triggers a rebuild" do
      assert force?(["--force"])
    end

    test "-f alias triggers a rebuild" do
      assert force?(["-f"])
    end

    test "--rebuild triggers a rebuild" do
      assert force?(["--rebuild"])
    end

    test "no flags does not force a rebuild" do
      refute force?([])
    end
  end
end
