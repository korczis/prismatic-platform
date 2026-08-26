defmodule Prismatic.Dev.FormatterConfigTest do
  @moduledoc """
  Regression test for the repo-root `.formatter.exs` `inputs` list.

  Mix's formatter does not consult `.gitignore`, so a `Path.wildcard`
  glob against a gitignored directory still picks up runtime-generated
  files there. `.aiad/cache/**/*.json` (the AI commit-review cache) is
  gitignored but was still being swept into `mix format --check-formatted`,
  failing unrelated commits whenever the cache was written.
  """

  use ExUnit.Case, async: false

  @repo_root Path.expand("../../../..", __DIR__)

  test "resolved formatter inputs never include a .aiad/cache/ file" do
    formatter_opts = read_formatter_exs!()
    resolved_inputs = Keyword.fetch!(formatter_opts, :inputs)

    cache_hits = Enum.filter(resolved_inputs, &String.starts_with?(&1, ".aiad/cache/"))

    assert cache_hits == [],
           "formatter inputs must exclude .aiad/cache/**, found: #{inspect(cache_hits)}"
  end

  test "a live .aiad/cache/ai-review JSON fixture is excluded from formatter inputs" do
    fixture_dir = Path.join([@repo_root, ".aiad", "cache", "ai-review"])
    File.mkdir_p!(fixture_dir)
    fixture_path = Path.join(fixture_dir, "regression-test-fixture.json")
    File.write!(fixture_path, ~s({"unformatted":   true}))

    on_exit(fn -> File.rm(fixture_path) end)

    formatter_opts = read_formatter_exs!()
    resolved_inputs = Keyword.fetch!(formatter_opts, :inputs)

    refute Path.join([".aiad", "cache", "ai-review", "regression-test-fixture.json"]) in resolved_inputs,
           "a freshly written .aiad/cache/ai-review/*.json fixture must not be a formatter input"
  end

  # `.formatter.exs`'s `Path.wildcard` calls are relative to the process cwd,
  # not to the file's own location — evaluate it from the repo root.
  defp read_formatter_exs! do
    File.cd!(@repo_root, fn ->
      {opts, _binding} = Code.eval_file(".formatter.exs")
      opts
    end)
  end
end
