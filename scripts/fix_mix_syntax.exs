#!/usr/bin/env elixir

defmodule MixSyntaxFixer do
  def run do
    IO.puts("🔧 Fixing mix.exs syntax errors...")

    # Find all mix.exs files with the syntax issue
    apps_to_fix = find_problematic_apps()

    IO.puts("Found #{length(apps_to_fix)} apps to fix")

    Enum.each(apps_to_fix, &fix_app/1)

    IO.puts("✅ All mix.exs syntax errors fixed!")
  end

  defp find_problematic_apps do
    "apps"
    |> File.ls!()
    |> Enum.map(&Path.join("apps", &1))
    |> Enum.filter(&File.dir?/1)
    |> Enum.map(&Path.join(&1, "mix.exs"))
    |> Enum.filter(&File.exists?/1)
    |> Enum.filter(&has_syntax_issue?/1)
  end

  defp has_syntax_issue?(mix_file) do
    content = File.read!(mix_file)

    # Check for the pattern: deps: deps() followed immediately by test_coverage:
    String.contains?(content, "deps: deps()\n      # NMND: NO MERCY") or
    String.contains?(content, "deps: deps()\ntest_coverage:")
  end

  defp fix_app(mix_file) do
    content = File.read!(mix_file)

    # Fix the syntax issue
    fixed_content = content
    |> String.replace("deps: deps()\n      # NMND: NO MERCY", "deps: deps(),\n      # NMND: NO MERCY")
    |> String.replace("deps: deps()\ntest_coverage:", "deps: deps(),\ntest_coverage:")

    if fixed_content != content do
      File.write!(mix_file, fixed_content)
      IO.puts("  ✅ Fixed #{mix_file}")
    end
  end
end

MixSyntaxFixer.run()