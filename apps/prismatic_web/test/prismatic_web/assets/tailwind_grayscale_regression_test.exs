defmodule PrismaticWeb.Assets.TailwindGrayscaleRegressionTest do
  @moduledoc """
  Regression test for Tailwind v3 gray shade typos that break
  `tailwind --watch` with CssSyntaxError and stall asset compilation.

  Tailwind v3's default gray palette is {50, 100, 200, 300, 400, 500,
  600, 700, 800, 900, 950}. Intermediate shades (150, 250, 350, 450,
  550, 650, 750, 850) do not exist by default and any `@apply
  bg-gray-650` or similar in a project CSS file produces:

      The `bg-gray-650` class does not exist. If `bg-gray-650` is a
      custom class, make sure it is defined within a `@layer` directive.

  Tailwind exits 0 with no bundle written, so the failure is silent
  unless you read the watcher stderr.

  Originally caught: 2026-05-05, advanced_table.css L300+L314 typos
  (gray-650, gray-750) blocking the entire app.css bundle from updating.
  """
  use ExUnit.Case, async: true

  @css_dir Path.expand("../../../assets/css", __DIR__)
  @bad_shades ~w[150 250 350 450 550 650 750 850]

  test "no non-standard Tailwind gray shades in project CSS files" do
    bad_pattern = "gray-(?:#{Enum.join(@bad_shades, "|")})"
    {:ok, regex} = Regex.compile(bad_pattern)

    violations =
      @css_dir
      |> Path.join("*.css")
      |> Path.wildcard()
      |> Enum.flat_map(&scan_file(&1, regex))

    assert violations == [], """
    Found non-standard Tailwind gray shades. Tailwind v3 supports only
    50/100/200/300/400/500/600/700/800/900/950 in the default gray
    palette. These offending lines will fail `tailwind --watch` with
    CssSyntaxError and silently stall the priv/static/assets/app.css
    bundle:

    #{format_violations(violations)}

    Fix: pick the nearest valid shade (e.g. gray-650 -> gray-600,
    gray-750 -> gray-700) or define a custom shade in tailwind.config.js
    `theme.extend.colors.gray`.
    """
  end

  defp scan_file(path, regex) do
    path
    |> File.read!()
    |> String.split("\n")
    |> Enum.with_index(1)
    |> Enum.filter(fn {line, _} -> Regex.match?(regex, line) end)
    |> Enum.map(fn {line, num} -> {Path.basename(path), num, String.trim(line)} end)
  end

  defp format_violations(list) do
    list
    |> Enum.map(fn {file, line, content} -> "  #{file}:#{line}  #{content}" end)
    |> Enum.join("\n")
  end
end
