defmodule Prismatic.Credo.Check.EmptyCheckGuardTest do
  use ExUnit.Case, async: true

  alias Prismatic.Credo.Check.EmptyCheckGuard

  defp source_file(code, filename \\ "lib/test_module.ex") do
    """
    defmodule TestModule do
      #{code}
    end
    """
    |> Credo.SourceFile.parse(filename, "test_module")
  end

  describe "length/1 checks" do
    test "detects Enum.empty?(list)" do
      code = """
      def check(list) do
        if Enum.empty?(list) do
          :empty
        end
      end
      """

      issues = EmptyCheckGuard.run(source_file(code), [])

      assert length(issues) == 1
      issue = hd(issues)
      assert issue.message =~ "Enum.empty?(list)"
      assert issue.message =~ "O(n)"
    end

    test "detects Enum.empty?(list)" do
      code = """
      def check(list) do
        if Enum.empty?(list) do
          :empty
        end
      end
      """

      issues = EmptyCheckGuard.run(source_file(code), [])

      assert length(issues) == 1
      assert hd(issues).message =~ "Enum.empty?(list)"
    end

    test "detects not Enum.empty?(list)" do
      code = """
      def check(list) do
        if not Enum.empty?(list) do
          :has_items
        end
      end
      """

      issues = EmptyCheckGuard.run(source_file(code), [])

      assert length(issues) == 1
      assert hd(issues).message =~ "not Enum.empty?(list)"
    end

    test "detects not Enum.empty?(list)" do
      code = """
      def check(list) do
        if not Enum.empty?(list) do
          :has_items
        end
      end
      """

      issues = EmptyCheckGuard.run(source_file(code), [])

      assert length(issues) == 1
      assert hd(issues).message =~ "not Enum.empty?(list)"
    end

    test "detects not Enum.empty?(list)" do
      code = """
      def check(list) do
        if not Enum.empty?(list) do
          :has_items
        end
      end
      """

      issues = EmptyCheckGuard.run(source_file(code), [])

      assert length(issues) == 1
      assert hd(issues).message =~ "not Enum.empty?(list)"
    end

    test "suggests pattern matching" do
      code = """
      def check(list) do
        if Enum.empty?(list), do: :empty
      end
      """

      issues = EmptyCheckGuard.run(source_file(code), [])

      issue = hd(issues)
      assert issue.message =~ "Enum.empty?"
      assert issue.message =~ "pattern matching"
    end
  end

  describe "Enum.count/1 checks" do
    test "detects Enum.count(enum) == 0" do
      code = """
      def check(items) do
        if Enum.count(items) == 0 do
          :empty
        end
      end
      """

      issues = EmptyCheckGuard.run(source_file(code), [])

      assert length(issues) == 1
      issue = hd(issues)
      assert issue.message =~ "Enum.count(enum) == 0"
      assert issue.message =~ "O(n)"
    end

    test "detects 0 == Enum.count(enum)" do
      code = """
      def check(items) do
        if 0 == Enum.count(items) do
          :empty
        end
      end
      """

      issues = EmptyCheckGuard.run(source_file(code), [])

      assert length(issues) == 1
    end

    test "detects Enum.count(enum) > 0" do
      code = """
      def check(items) do
        if Enum.count(items) > 0 do
          :has_items
        end
      end
      """

      issues = EmptyCheckGuard.run(source_file(code), [])

      assert length(issues) == 1
      assert hd(issues).message =~ "Enum.count(enum) > 0"
    end

    test "suggests Enum.empty?" do
      code = """
      def check(items) do
        if Enum.count(items) == 0, do: :empty
      end
      """

      issues = EmptyCheckGuard.run(source_file(code), [])

      assert hd(issues).message =~ "Enum.empty?"
    end
  end

  describe "map_size/1 checks" do
    test "detects map_size(map) == 0" do
      code = """
      def check(map) do
        if map_size(map) == 0 do
          :empty
        end
      end
      """

      issues = EmptyCheckGuard.run(source_file(code), [])

      assert length(issues) == 1
      assert hd(issues).message =~ "map_size(map) == 0"
    end

    test "detects 0 == map_size(map)" do
      code = """
      def check(map) do
        if 0 == map_size(map) do
          :empty
        end
      end
      """

      issues = EmptyCheckGuard.run(source_file(code), [])

      assert length(issues) == 1
    end

    test "suggests map == %{}" do
      code = """
      def check(map) do
        if map_size(map) == 0, do: :empty
      end
      """

      issues = EmptyCheckGuard.run(source_file(code), [])

      assert hd(issues).message =~ "map == %{}"
    end
  end

  describe "configuration options" do
    test "can disable length checks" do
      code = """
      def check(list) do
        if Enum.empty?(list), do: :empty
      end
      """

      issues = EmptyCheckGuard.run(source_file(code), check_length: false)

      assert issues == []
    end

    test "can disable Enum.count checks" do
      code = """
      def check(items) do
        if Enum.count(items) == 0, do: :empty
      end
      """

      issues = EmptyCheckGuard.run(source_file(code), check_enum_count: false)

      assert issues == []
    end

    test "can disable map_size checks" do
      code = """
      def check(map) do
        if map_size(map) == 0, do: :empty
      end
      """

      issues = EmptyCheckGuard.run(source_file(code), check_map_size: false)

      assert issues == []
    end

    test "respects exclude_paths" do
      code = """
      def test_helper(list) do
        if Enum.empty?(list), do: :empty
      end
      """

      issues = EmptyCheckGuard.run(source_file(code, "test/helpers.exs"), exclude_paths: ["test/"])

      assert issues == []
    end
  end

  describe "correct patterns not flagged" do
    test "ignores Enum.empty?" do
      code = """
      def check(list) do
        if Enum.empty?(list), do: :empty
      end
      """

      issues = EmptyCheckGuard.run(source_file(code), [])

      assert issues == []
    end

    test "ignores pattern matching" do
      code = """
      def check([]), do: :empty
      def check([_ | _]), do: :has_items
      """

      issues = EmptyCheckGuard.run(source_file(code), [])

      assert issues == []
    end

    test "ignores case with pattern matching" do
      code = """
      def check(list) do
        case list do
          [] -> :empty
          [_ | _] -> :has_items
        end
      end
      """

      issues = EmptyCheckGuard.run(source_file(code), [])

      assert issues == []
    end

    test "ignores match? macro" do
      code = """
      def check(list) do
        if match?([], list), do: :empty
      end
      """

      issues = EmptyCheckGuard.run(source_file(code), [])

      assert issues == []
    end

    test "ignores length for other comparisons" do
      code = """
      def check(list) do
        if length(list) > 5, do: :many
      end
      """

      issues = EmptyCheckGuard.run(source_file(code), [])

      assert issues == []
    end
  end

  describe "multiple violations" do
    test "detects multiple issues in same function" do
      code = """
      def check(list, items, map) do
        cond do
          Enum.empty?(list) -> :list_empty
          Enum.count(items) == 0 -> :items_empty
          map_size(map) == 0 -> :map_empty
          true -> :all_have_data
        end
      end
      """

      issues = EmptyCheckGuard.run(source_file(code), [])

      assert length(issues) == 3
    end
  end
end
