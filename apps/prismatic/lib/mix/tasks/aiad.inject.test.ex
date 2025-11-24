defmodule Mix.Tasks.Aiad.Inject.Test do
  @moduledoc """
  Test AIAD injection system on real projects
  """

  use Mix.Task

  @shortdoc "Test AIAD injection system"

  def run(args) do
    Mix.Task.run("app.start")

    test_path =
      case args do
        [path] -> path
        [] -> "/tmp/aiad_test_basic"
        _ -> Mix.raise("Usage: mix aiad.inject.test [PATH]")
      end

    IO.puts("=== AIAD Injection Testing ===")
    IO.puts("Target: #{test_path}")

    # Test 1: Project Analysis
    IO.puts("\n1. Testing project analysis...")

    case AIAD.ProjectAnalyzer.analyze(test_path) do
      {:ok, analysis} ->
        IO.puts("✅ Analysis successful:")
        IO.puts("   Language: #{analysis.language}")
        IO.puts("   Framework: #{analysis.framework}")
        IO.puts("   Has API: #{analysis.structure.has_api}")
        IO.puts("   Has Tests: #{analysis.structure.has_tests}")

        # Test 2: Component Selection
        IO.puts("\n2. Testing component selection...")

        case AIAD.IntelligenceSelector.select_components(analysis) do
          {:ok, selection} ->
            IO.puts("✅ Selection successful:")

            IO.puts(
              "   Agents: #{length(selection.agents)} (avg relevance: #{Float.round(selection.average_relevance, 2)})"
            )

            IO.puts("   Commands: #{length(selection.commands)}")
            IO.puts("   Workflows: #{length(selection.workflows)}")

            # Test 3: Adaptation
            IO.puts("\n3. Testing adaptation...")

            case AIAD.AdaptationEngine.adapt_components(selection, analysis) do
              {:ok, adapted} ->
                IO.puts("✅ Adaptation successful:")
                IO.puts("   References removed: #{adapted.total_references_removed}")
                IO.puts("   Quality score: #{adapted.average_quality_score}")

                # Test 4: Template Generation
                IO.puts("\n4. Testing template generation...")

                case AIAD.TemplateGenerator.generate_all_files(adapted, analysis) do
                  {:ok, templates} ->
                    IO.puts("✅ Template generation successful:")
                    IO.puts("   Files: #{map_size(templates.files)}")
                    IO.puts("   CLAUDE.md size: #{byte_size(templates.files["CLAUDE.md"])} bytes")

                    # Test 5: Injection (dry-run)
                    IO.puts("\n5. Testing injection coordinator (dry-run)...")

                    case AIAD.InjectionCoordinator.inject(test_path, dry_run: true) do
                      {:ok, report} ->
                        IO.puts("✅ Injection successful!")
                        IO.puts("   Duration: #{Float.round(report.duration_ms / 1000, 2)}s")
                        IO.puts("   Files to create: #{length(report.changes.files_to_create)}")
                        IO.puts("   Files to modify: #{length(report.changes.files_to_modify)}")

                        IO.puts("\n🎉 All tests passed! AIAD injection system is operational.")

                      {:error, reason} ->
                        IO.puts("❌ Injection failed: #{inspect(reason)}")
                    end

                  {:error, reason} ->
                    IO.puts("❌ Template generation failed: #{inspect(reason)}")
                end

              {:error, reason} ->
                IO.puts("❌ Adaptation failed: #{inspect(reason)}")
            end

          {:error, reason} ->
            IO.puts("❌ Selection failed: #{inspect(reason)}")
        end

      {:error, reason} ->
        IO.puts("❌ Analysis failed: #{inspect(reason)}")
    end
  end
end
