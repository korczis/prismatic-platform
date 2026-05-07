defmodule Prismatic.OrphanAppConfigTest do
  @moduledoc """
  Regression: every cold boot of `mix phx.server` was emitting

      You have configured application :pdf_generator in your configuration file,
      but the application is not available.
      You have configured application :prismatic_dark in your configuration file,
      but the application is not available.

  Both `:pdf_generator` and `:prismatic_dark` were removed during the umbrella
  cleanup (commit 8bcd3a48c8) but their `config/{config,runtime,test}.exs`
  blocks were left behind. They have been deleted; this test grep-locks the
  config tree so the orphans can't sneak back in.

  If a future contributor adds either app back as a real dependency, update
  the allowlist in this test to ignore that file.
  """
  use ExUnit.Case, async: true

  @repo_root File.cwd!() |> Path.join("../..") |> Path.expand()
  @config_dir Path.join(@repo_root, "config")

  @forbidden_apps ~w(
    pdf_generator
    prismatic_dark
    prismatic_customer_success
    prismatic_osint_monitoring
    prismatic_convergence
  )
  @config_files ~w(config.exs dev.exs prod.exs runtime.exs test.exs test_optimized.exs)

  describe "orphan app configurations" do
    for app <- @forbidden_apps do
      @app app

      test "no config/*.exs file references :#{@app}" do
        violations = find_violations(@app)

        assert violations == [],
               "Found references to deleted app :#{@app} in config tree:\n" <>
                 Enum.map_join(violations, "\n", fn {file, line, content} ->
                   "  #{file}:#{line}: #{String.trim(content)}"
                 end)
      end
    end
  end

  defp find_violations(app) do
    @config_files
    |> Enum.map(&Path.join(@config_dir, &1))
    |> Enum.filter(&File.exists?/1)
    |> Enum.flat_map(fn path ->
      path
      |> File.read!()
      |> String.split("\n")
      |> Enum.with_index(1)
      |> Enum.filter(fn {line, _idx} ->
        String.match?(line, ~r/\bconfig\s+:#{Regex.escape(app)}\b/)
      end)
      |> Enum.map(fn {line, idx} -> {Path.basename(path), idx, line} end)
    end)
  end
end
