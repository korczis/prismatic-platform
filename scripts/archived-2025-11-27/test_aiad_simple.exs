#!/usr/bin/env elixir
# Simple AIAD injection test

Mix.install([:jason])

defmodule TestRunner do
  def test_project_analyzer(path) do
    IO.puts("=== Testing ProjectAnalyzer ===")

    try do
      case AIAD.ProjectAnalyzer.analyze(path) do
        {:ok, analysis} ->
          IO.puts("✅ Analysis successful:")
          IO.puts("   Language: #{analysis.language}")
          IO.puts("   Framework: #{analysis.framework}")
          IO.puts("   Has API: #{analysis.structure.has_api}")
          IO.puts("   Has Tests: #{analysis.structure.has_tests}")
          {:ok, analysis}

        {:error, reason} ->
          IO.puts("❌ Analysis failed: #{reason}")
          {:error, reason}
      end
    rescue
      e ->
        IO.puts("❌ Exception: #{inspect(e)}")
        {:error, e}
    end
  end

  def test_intelligence_selector(analysis) do
    IO.puts("\n=== Testing IntelligenceSelector ===")

    try do
      case AIAD.IntelligenceSelector.select_components(analysis) do
        {:ok, selection} ->
          IO.puts("✅ Selection successful:")
          IO.puts("   Agents: #{length(selection.agents)}")
          IO.puts("   Commands: #{length(selection.commands)}")
          IO.puts("   Average relevance: #{Float.round(selection.average_relevance, 2)}")
          {:ok, selection}

        {:error, reason} ->
          IO.puts("❌ Selection failed: #{reason}")
          {:error, reason}
      end
    rescue
      e ->
        IO.puts("❌ Exception: #{inspect(e)}")
        {:error, e}
    end
  end

  def run_test(path) do
    IO.puts("🔍 Testing AIAD modules with path: #{path}")

    with {:ok, analysis} <- test_project_analyzer(path),
         {:ok, _selection} <- test_intelligence_selector(analysis) do
      IO.puts("\n🎉 All tests passed!")
      :ok
    else
      error ->
        IO.puts("\n💥 Test failed: #{inspect(error)}")
        :error
    end
  end
end

# Run test
path = System.argv() |> List.first() || "/tmp/aiad_test_basic"
TestRunner.run_test(path)