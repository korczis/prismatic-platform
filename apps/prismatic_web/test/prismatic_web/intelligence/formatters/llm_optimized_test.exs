defmodule PrismaticWeb.Intelligence.Formatters.LLMOptimizedTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Intelligence.Formatters.LLMOptimized

  @moduletag :intelligence_export

  describe "format/2" do
    setup do
      sample_intelligence = %{
        scan_timestamp: DateTime.utc_now(),
        total_files: 100,
        total_size_bytes: 1_000_000,
        token_estimate: 25_000,
        platform_version: "1.0.0",
        categories: %{
          agents: create_sample_files("agent", 10),
          reports: create_sample_files("report", 5),
          knowledge: create_sample_files("knowledge", 50),
          commands: create_sample_files("command", 3),
          workflows: [],
          osint_providers: [],
          monetization: [],
          coordination: [],
          strategic: [],
          other: []
        },
        directory_structure: []
      }

      {:ok, intelligence: sample_intelligence}
    end

    test "generates single document for small intelligence sets", %{intelligence: intelligence} do
      # Small intelligence that fits in context window
      small_intelligence = Map.put(intelligence, :token_estimate, 50_000)

      {:ok, result} = LLMOptimized.format(small_intelligence, target_model: :claude)

      assert %{format: :single, content: content, metadata: metadata} = result
      assert is_binary(content)
      assert String.contains?(content, "PRISMATIC PLATFORM INTELLIGENCE PACKAGE")
      assert String.contains?(content, "FOR LLM ANALYSIS (CLAUDE)")
      assert String.contains?(content, "EXECUTIVE INTELLIGENCE SUMMARY")

      assert %{
               export_type: "llm_optimized",
               target_models: target_models,
               token_count: token_count,
               optimization_level: "maximum"
             } = metadata

      assert "claude" in target_models
      assert is_integer(token_count)
    end

    test "generates chunked format for large intelligence sets", %{intelligence: intelligence} do
      # Large intelligence that requires chunking
      large_intelligence = Map.put(intelligence, :token_estimate, 300_000)

      {:ok, result} = LLMOptimized.format(large_intelligence, target_model: :gpt4)

      assert %{format: :chunked, chunks: chunks, metadata: metadata} = result
      assert is_list(chunks)
      assert length(chunks) > 1
      # Should create 4 chunks max
      assert length(chunks) <= 4

      # Verify each chunk structure
      Enum.each(chunks, fn chunk ->
        assert %{
                 chunk_id: chunk_id,
                 title: title,
                 content: content,
                 focus: focus
               } = chunk

        assert is_integer(chunk_id)
        assert is_binary(title)
        assert is_binary(content)
        assert is_atom(focus)
        assert String.contains?(content, "PRISMATIC PLATFORM INTELLIGENCE")
      end)

      assert metadata.export_type == "llm_optimized"
    end

    test "applies target model optimizations correctly", %{intelligence: intelligence} do
      models_to_test = [
        {:claude, "CLAUDE"},
        {:gpt4_turbo, "GPT4_TURBO"},
        {:gpt4, "GPT4"}
      ]

      Enum.each(models_to_test, fn {model, expected_header} ->
        {:ok, result} = LLMOptimized.format(intelligence, target_model: model)

        content =
          case result.format do
            :single -> result.content
            :chunked -> List.first(result.chunks).content
          end

        assert String.contains?(content, expected_header)
        assert model in result.metadata.target_models
      end)
    end

    test "includes analysis focus in content", %{intelligence: intelligence} do
      focus_options = [:comprehensive, :architecture, :business, :security]

      Enum.each(focus_options, fn focus ->
        {:ok, result} =
          LLMOptimized.format(intelligence,
            target_model: :claude,
            analysis_focus: focus
          )

        content =
          case result.format do
            :single -> result.content
            :chunked -> List.first(result.chunks).content
          end

        assert String.contains?(content, String.upcase(to_string(focus)))
      end)
    end

    test "handles priority categories correctly", %{intelligence: intelligence} do
      priority_categories = [:agents, :reports]

      {:ok, result} =
        LLMOptimized.format(intelligence,
          target_model: :claude,
          prioritize_categories: priority_categories
        )

      content =
        case result.format do
          :single -> result.content
          :chunked -> List.first(result.chunks).content
        end

      # Should mention priority categories
      assert String.contains?(content, "PRIORITY INTELLIGENCE CATEGORIES") or
               String.contains?(content, "Priority Intelligence")
    end

    test "respects context limits for different models", %{intelligence: intelligence} do
      # Test with large content that should trigger chunking for smaller models
      large_intelligence = %{intelligence | token_estimate: 200_000}

      # Claude should handle it as single document
      {:ok, claude_result} = LLMOptimized.format(large_intelligence, target_model: :claude)
      # GPT-4 should chunk it
      {:ok, gpt4_result} = LLMOptimized.format(large_intelligence, target_model: :gpt4)

      # Claude might be single or chunked depending on exact size
      assert claude_result.format in [:single, :chunked]
      # GPT-4 should definitely be chunked
      assert gpt4_result.format == :chunked
    end

    test "includes comprehensive metadata", %{intelligence: intelligence} do
      {:ok, result} =
        LLMOptimized.format(intelligence,
          target_model: :claude,
          analysis_focus: :comprehensive
        )

      assert %{
               export_type: "llm_optimized",
               target_models: target_models,
               token_count: token_count,
               optimization_level: "maximum",
               context_preservation: "enabled",
               cross_references: "included",
               export_timestamp: export_timestamp
             } = result.metadata

      assert is_list(target_models)
      assert is_integer(token_count)
      assert is_binary(export_timestamp)
    end

    test "handles empty categories gracefully", %{intelligence: intelligence} do
      empty_intelligence = %{
        intelligence
        | categories: %{
            agents: [],
            reports: [],
            knowledge: [],
            commands: [],
            workflows: [],
            osint_providers: [],
            monetization: [],
            coordination: [],
            strategic: [],
            other: []
          },
          total_files: 0,
          token_estimate: 0
      }

      {:ok, result} = LLMOptimized.format(empty_intelligence)

      content =
        case result.format do
          :single -> result.content
          :chunked -> List.first(result.chunks).content
        end

      assert is_binary(content)
      assert String.contains?(content, "PRISMATIC PLATFORM INTELLIGENCE PACKAGE")
      # Should handle empty state gracefully
      assert String.contains?(content, "0 tactical assets") or
               String.contains?(content, "No assets")
    end

    test "generates proper analysis recommendations", %{intelligence: intelligence} do
      {:ok, result} =
        LLMOptimized.format(intelligence,
          target_model: :claude,
          analysis_focus: :comprehensive
        )

      content =
        case result.format do
          :single -> result.content
          :chunked -> List.first(result.chunks).content
        end

      # Should include analysis recommendations
      assert String.contains?(content, "ANALYSIS APPROACH") or
               String.contains?(content, "analysis recommendations") or
               String.contains?(content, "Focus your analysis")
    end
  end

  describe "content structure validation" do
    setup do
      sample_intelligence = %{
        scan_timestamp: DateTime.utc_now(),
        total_files: 50,
        total_size_bytes: 500_000,
        token_estimate: 12_500,
        platform_version: "1.0.0",
        categories: %{
          agents: create_sample_files("agent", 5),
          reports: create_sample_files("report", 3),
          knowledge: create_sample_files("knowledge", 25),
          commands: create_sample_files("command", 2),
          workflows: [],
          osint_providers: [],
          monetization: [],
          coordination: [],
          strategic: [],
          other: []
        },
        directory_structure: []
      }

      {:ok, intelligence: sample_intelligence}
    end

    test "includes required sections in single document format", %{intelligence: intelligence} do
      {:ok, result} = LLMOptimized.format(intelligence)

      assert result.format == :single
      content = result.content

      required_sections = [
        "PRISMATIC PLATFORM INTELLIGENCE PACKAGE",
        "EXECUTIVE INTELLIGENCE SUMMARY",
        "ANALYSIS GUIDE",
        "INTELLIGENCE CATEGORY INDEX",
        "DETAILED INTELLIGENCE CATEGORIES",
        "INTELLIGENCE APPENDIX"
      ]

      Enum.each(required_sections, fn section ->
        assert String.contains?(content, section),
               "Missing required section: #{section}"
      end)
    end

    test "includes required sections in chunked format", %{intelligence: intelligence} do
      # Force chunking by setting large token estimate
      large_intelligence = Map.put(intelligence, :token_estimate, 250_000)

      {:ok, result} = LLMOptimized.format(large_intelligence, target_model: :gpt4)

      assert result.format == :chunked
      assert length(result.chunks) > 1

      # Check that chunks have expected focus areas
      chunk_focuses = Enum.map(result.chunks, & &1.focus)

      expected_focuses = [
        :strategic_overview,
        :agents_and_priority,
        :detailed_analysis,
        :analysis_and_references
      ]

      Enum.each(expected_focuses, fn focus ->
        assert focus in chunk_focuses,
               "Missing expected chunk focus: #{focus}"
      end)
    end

    test "maintains proper markdown formatting", %{intelligence: intelligence} do
      {:ok, result} = LLMOptimized.format(intelligence)

      content =
        case result.format do
          :single -> result.content
          :chunked -> List.first(result.chunks).content
        end

      # Should have proper markdown headers
      assert String.contains?(content, "# PRISMATIC PLATFORM")
      assert String.contains?(content, "## ")
      assert String.contains?(content, "### ")

      # Should have proper markdown lists
      assert String.contains?(content, "- **")

      # Should have proper code blocks or structured content
      assert String.contains?(content, "```") or String.contains?(content, "┌─")
    end
  end

  describe "performance and optimization" do
    test "processes intelligence efficiently" do
      large_intelligence = %{
        scan_timestamp: DateTime.utc_now(),
        total_files: 1000,
        total_size_bytes: 10_000_000,
        token_estimate: 250_000,
        platform_version: "1.0.0",
        categories: %{
          agents: create_sample_files("agent", 200),
          reports: create_sample_files("report", 100),
          knowledge: create_sample_files("knowledge", 500),
          commands: create_sample_files("command", 50),
          workflows: create_sample_files("workflow", 50),
          osint_providers: create_sample_files("osint", 50),
          monetization: create_sample_files("monetization", 25),
          coordination: create_sample_files("coordination", 15),
          strategic: create_sample_files("strategic", 10),
          other: []
        },
        directory_structure: []
      }

      start_time = System.monotonic_time(:millisecond)

      {:ok, _result} = LLMOptimized.format(large_intelligence)

      end_time = System.monotonic_time(:millisecond)
      processing_time = end_time - start_time

      # Should process within reasonable time (10 seconds for large dataset)
      assert processing_time < 10_000
    end

    test "memory usage scales reasonably" do
      initial_memory = :erlang.memory(:total)

      large_intelligence = %{
        scan_timestamp: DateTime.utc_now(),
        total_files: 500,
        total_size_bytes: 5_000_000,
        token_estimate: 125_000,
        platform_version: "1.0.0",
        categories: %{
          agents: create_sample_files("agent", 100),
          reports: create_sample_files("report", 50),
          knowledge: create_sample_files("knowledge", 250),
          commands: create_sample_files("command", 25),
          workflows: create_sample_files("workflow", 25),
          osint_providers: create_sample_files("osint", 25),
          monetization: create_sample_files("monetization", 15),
          coordination: create_sample_files("coordination", 5),
          strategic: create_sample_files("strategic", 5),
          other: []
        },
        directory_structure: []
      }

      {:ok, _result} = LLMOptimized.format(large_intelligence)

      :erlang.garbage_collect()
      final_memory = :erlang.memory(:total)
      memory_increase = final_memory - initial_memory

      # Memory increase should be reasonable (less than 50MB for this test)
      assert memory_increase < 50 * 1024 * 1024
    end
  end

  # Helper function to create sample file data
  defp create_sample_files(type, count) do
    Enum.map(1..count, fn i ->
      %{
        path: ".claude/#{type}s/#{type}_#{i}.md",
        relative_path: "#{type}s/#{type}_#{i}.md",
        size_bytes: 1000 + i * 100,
        modified_at: DateTime.add(DateTime.utc_now(), -i, :hour),
        extension: ".md",
        basename: "#{type}_#{i}.md",
        content_preview: "Sample #{type} content #{i} with some preview text...",
        line_count: 10 + i,
        word_count: 50 + i * 5,
        token_estimate: 25 + i * 3,
        content_type: :markdown,
        # Every 10th file is sensitive
        is_sensitive: rem(i, 10) == 0
      }
    end)
  end
end
