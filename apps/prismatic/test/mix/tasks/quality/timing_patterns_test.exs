defmodule Mix.Tasks.Quality.TimingPatternsTest do
  @moduledoc """
  Guards the whitelist of the timing-pattern quality gate.

  Every entry in `@whitelist_file_patterns` suppresses findings, so an entry that
  matches nothing is dead weight and an entry that matches too much silently
  disables the gate over real code. The list carried
  `~r{sparkline/lib/sparkline/vision/providers/}` long after `apps/sparkline` was
  deleted — an exclusion that could never fire again.
  """

  use ExUnit.Case, async: true

  @moduletag :unit

  @source Path.expand(
            Path.join([
              __DIR__,
              "..",
              "..",
              "..",
              "..",
              "lib",
              "mix",
              "tasks",
              "quality",
              "timing_patterns.ex"
            ])
          )

  describe "whitelist hygiene" do
    test "excludes no path belonging to a retired application" do
      source = File.read!(@source)

      refute source =~ "sparkline",
             "the whitelist must not exclude paths under the retired sparkline app"

      refute source =~ "ai_drift",
             "the whitelist must not exclude paths under the retired ai_drift app"
    end

    test "every whitelisted app-directory prefix names a directory that exists" do
      # Only prefixes that name an umbrella app are checked: the rest of the list
      # is made of suffix and fragment patterns that are not paths on their own.
      umbrella_root =
        Path.expand(Path.join([__DIR__, "..", "..", "..", "..", "..", ".."]))

      apps = File.ls!(Path.join(umbrella_root, "apps"))

      stale =
        Regex.scan(~r/~r\{([a-z_]+)\/lib\//, File.read!(@source))
        |> Enum.map(fn [_, app] -> app end)
        |> Enum.uniq()
        |> Enum.reject(&(&1 in apps))

      assert stale == [],
             "whitelist excludes paths under apps that no longer exist: #{inspect(stale)}"
    end
  end

  describe "task contract" do
    test "the Mix task is loadable and exposes run/1" do
      assert Code.ensure_loaded?(Mix.Tasks.Quality.TimingPatterns)
      assert function_exported?(Mix.Tasks.Quality.TimingPatterns, :run, 1)
    end
  end
end
