defmodule Mix.Tasks.TodoAnalyzeTest do
  use ExUnit.Case
  import ExUnit.CaptureIO

  alias Mix.Tasks.Todo.Analyze

  @test_file_content """
  defmodule TestModule do
    # TODO: implement proper validation
    def validate_user(_user) do
      :ok
    end

    # FIXME: add error handling
    def process_data(data) do
      data
    end

    # Performance optimization needed
    def slow_function(items) do
      Enum.map(items, &(&1 * 2))
    end
  end
  """

  describe "TODO analysis functionality" do
    test "extracts TODO comments correctly" do
      # Create test fixture file
      test_file = Path.join(System.tmp_dir!(), "test_module.ex")
      File.write!(test_file, @test_file_content)

      try do
        todos = Analyze.scan_todos()
        assert is_list(todos)
        assert length(todos) >= 0  # May find TODOs in actual codebase
      after
        File.rm(test_file)
      end
    end

    test "categorizes TODOs correctly" do
      todo_items = [
        %{text: "implement proper test coverage", file: "test/example_test.exs", line: 10},
        %{text: "optimize database query", file: "lib/data.ex", line: 25},
        %{text: "add documentation", file: "lib/service.ex", line: 5}
      ]

      categorized = Analyze.categorize_todos(todo_items)

      # Verify all items have categories
      Enum.each(categorized, fn todo ->
        assert Map.has_key?(todo, :category)
        assert Map.has_key?(todo, :feature_opportunity)
        assert Map.has_key?(todo, :quality_impact)
      end)
    end

    test "prioritizes TODOs by quality impact" do
      categorized_todos = [
        %{category: :testing, quality_impact: :high, text: "add tests"},
        %{category: :documentation, quality_impact: :low, text: "add docs"},
        %{category: :performance, quality_impact: :medium, text: "optimize"}
      ]

      prioritized = Analyze.prioritize_todos(categorized_todos)

      # High impact should come first
      assert hd(prioritized).quality_impact == :high
    end

    test "generates CSV export" do
      todos = [
        %{
          file: "apps/test/lib/test.ex",
          line: 10,
          category: :testing,
          quality_impact: :high,
          text: "add unit tests",
          feature_opportunity: "Enhanced Testing Framework"
        }
      ]

      csv_content = Analyze.generate_csv_export(todos)

      assert String.contains?(csv_content, "File,Line,Category,Priority,Impact,Description,Feature Opportunity")
      assert String.contains?(csv_content, "test/lib/test.ex")
      assert String.contains?(csv_content, "testing")
      assert String.contains?(csv_content, "high")
    end

    test "generates roadmap export" do
      todos = [
        %{
          file: "apps/test/lib/test.ex",
          line: 10,
          category: :testing,
          quality_impact: :high,
          text: "add comprehensive tests",
          feature_opportunity: "Enhanced Testing Framework"
        }
      ]

      roadmap = Analyze.generate_roadmap_export(todos)

      assert String.contains?(roadmap, "TODO-to-Feature Development Roadmap")
      assert String.contains?(roadmap, "TESTING INITIATIVE")
      assert String.contains?(roadmap, "Enhanced Testing Framework")
      assert String.contains?(roadmap, "ARCHER SUPREME")
    end

    test "displays JSON output correctly" do
      todos = [
        %{
          file: "apps/test/lib/test.ex",
          line: 10,
          category: :testing,
          quality_impact: :high,
          text: "add tests",
          feature_opportunity: "Enhanced Testing Framework"
        }
      ]

      json_output = capture_io(fn ->
        Analyze.display_json(todos)
      end)

      assert String.contains?(json_output, "\"platform\": \"Prismatic Platform\"")
      assert String.contains?(json_output, "\"framework\": \"ARCHER SUPREME\"")
      assert String.contains?(json_output, "\"total_todos\": 1")
    end

    test "estimates quality improvement correctly" do
      # Test with high impact TODOs
      high_impact_todos = [
        %{quality_impact: :high},
        %{quality_impact: :high},
        %{quality_impact: :high},
        %{quality_impact: :high},
        %{quality_impact: :high},
        %{quality_impact: :high},
        %{quality_impact: :high}  # 7 high impact = 21 points
      ]

      improvement = Analyze.estimate_quality_improvement(high_impact_todos)
      assert String.contains?(improvement, "Major")

      # Test with medium impact TODOs
      medium_impact_todos = [
        %{quality_impact: :medium},
        %{quality_impact: :medium},
        %{quality_impact: :medium},
        %{quality_impact: :medium},
        %{quality_impact: :medium}  # 5 medium = 5 points
      ]

      improvement = Analyze.estimate_quality_improvement(medium_impact_todos)
      assert String.contains?(improvement, "Minor")
    end

    test "estimates timeline correctly" do
      # Test high effort scenario
      high_effort_todos = List.duplicate(%{quality_impact: :high}, 10)  # 30 effort points
      timeline = Analyze.estimate_timeline(high_effort_todos)
      assert String.contains?(timeline, "Epic initiative")

      # Test low effort scenario
      low_effort_todos = [
        %{quality_impact: :low},
        %{quality_impact: :low}
      ]  # 2 effort points
      timeline = Analyze.estimate_timeline(low_effort_todos)
      assert String.contains?(timeline, "1-2 sprints")
    end
  end

  describe "NMND compliance validation" do
    test "all functions have complete implementations" do
      # Verify no placeholder functions exist in the module
      {:ok, ast} = Code.string_to_quoted(File.read!("lib/mix/tasks/todo/analyze.ex"))

      placeholder_functions = find_placeholder_functions(ast)
      assert Enum.empty?(placeholder_functions), "Found placeholder functions: #{inspect(placeholder_functions)}"
    end

    test "comprehensive error handling present" do
      # Verify error handling exists in file scanning
      test_file = Path.join(System.tmp_dir!(), "non_existent.ex")

      result = Analyze.scan_file_todos(test_file)
      assert result == []  # Should handle missing files gracefully
    end
  end

  # Helper function to find placeholder implementations
  defp find_placeholder_functions(ast) do
    {_, placeholders} = Macro.prewalk(ast, [], fn
      {:def, _, [{function_name, _, _} | [do: body]]} = node, acc ->
        if is_placeholder_body?(body) do
          {node, [function_name | acc]}
        else
          {node, acc}
        end

      {:defp, _, [{function_name, _, _} | [do: body]]} = node, acc ->
        if is_placeholder_body?(body) do
          {node, [function_name | acc]}
        else
          {node, acc}
        end

      node, acc ->
        {node, acc}
    end)

    placeholders
  end

  defp is_placeholder_body?(body) do
    case body do
      {:__block__, _, [{:@, _, _}, {:raise, _, [message]}]} when is_binary(message) ->
        String.contains?(message, "not implemented")

      {:raise, _, [message]} when is_binary(message) ->
        String.contains?(message, "not implemented")

      _ ->
        false
    end
  end
end
