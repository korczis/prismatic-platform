defmodule Prismatic.Todo.ClassifierTest do
  use ExUnit.Case, async: true

  alias Prismatic.Todo.Classifier

  describe "classify/1" do
    test "classifies stub TODOs" do
      todo = %{file: "lib/foo.ex", content: "raise \"not implemented\"", has_ticket: false}
      result = Classifier.classify(todo)
      assert result.type == :stub
    end

    test "classifies third-party TODOs" do
      todo = %{file: "deps/jason/lib/encoder.ex", content: "# TODO: optimize", has_ticket: false}
      result = Classifier.classify(todo)
      assert result.type == :third_party
    end

    test "classifies meta TODOs" do
      todo = %{file: "lib/foo.ex", content: "# TODO", has_ticket: false}
      result = Classifier.classify(todo)
      assert result.type == :meta
    end

    test "classifies implementation TODOs" do
      todo = %{file: "lib/foo.ex", content: "# TODO: add validation", has_ticket: false}
      result = Classifier.classify(todo)
      assert result.type == :implementation
    end

    test "classifies critical priority" do
      todo = %{file: "lib/foo.ex", content: "# FIXME: security issue", has_ticket: false}
      result = Classifier.classify(todo)
      assert result.priority == :critical
    end

    test "classifies high priority" do
      todo = %{file: "lib/foo.ex", content: "# TODO: urgent performance fix", has_ticket: false}
      result = Classifier.classify(todo)
      assert result.priority == :high
    end

    test "classifies medium priority when has ticket" do
      todo = %{file: "lib/foo.ex", content: "# TODO: refactor this", has_ticket: true}
      result = Classifier.classify(todo)
      assert result.priority == :medium
    end

    test "classifies low priority by default" do
      todo = %{file: "lib/foo.ex", content: "# TODO: clean up", has_ticket: false}
      result = Classifier.classify(todo)
      assert result.priority == :low
    end
  end

  describe "classify_all/1" do
    test "classifies a list of TODOs" do
      todos = [
        %{file: "lib/a.ex", content: "# TODO: stub", has_ticket: false},
        %{file: "deps/b.ex", content: "# TODO: vendor", has_ticket: true}
      ]

      results = Classifier.classify_all(todos)
      assert length(results) == 2
      assert Enum.all?(results, &Map.has_key?(&1, :type))
      assert Enum.all?(results, &Map.has_key?(&1, :priority))
    end

    test "handles empty list" do
      assert Classifier.classify_all([]) == []
    end
  end
end
