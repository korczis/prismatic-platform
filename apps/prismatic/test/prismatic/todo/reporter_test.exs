defmodule Prismatic.Todo.ReporterTest do
  use ExUnit.Case, async: true

  alias Prismatic.Todo.Reporter

  @sample_todos [
    %{
      file: "lib/foo.ex",
      line: 10,
      content: "# TODO: add validation",
      has_ticket: true,
      type: :implementation,
      priority: :medium
    },
    %{
      file: "lib/bar.ex",
      line: 5,
      content: "# FIXME: security issue",
      has_ticket: false,
      type: :implementation,
      priority: :critical
    },
    %{
      file: "lib/baz.ex",
      line: 20,
      content: "# TODO: clean up",
      has_ticket: false,
      type: :stub,
      priority: :low
    }
  ]

  describe "to_text/1" do
    test "generates text report with summary" do
      report = Reporter.to_text(@sample_todos)
      assert report =~ "TODO Audit Report"
      assert report =~ "Total TODOs:         3"
      assert report =~ "With ticket:         1"
      assert report =~ "Without ticket:      2"
    end

    test "includes critical TODOs section" do
      report = Reporter.to_text(@sample_todos)
      assert report =~ "Critical TODOs"
      assert report =~ "lib/bar.ex:5"
    end

    test "handles empty list" do
      report = Reporter.to_text([])
      assert report =~ "Total TODOs:         0"
      assert report =~ "Compliance rate:     100.0%"
    end
  end

  describe "to_json/1" do
    test "generates valid JSON" do
      json = Reporter.to_json(@sample_todos)
      assert {:ok, parsed} = Jason.decode(json)
      assert parsed["summary"]["total"] == 3
      assert parsed["summary"]["with_ticket"] == 1
    end

    test "includes all TODO entries" do
      json = Reporter.to_json(@sample_todos)
      {:ok, parsed} = Jason.decode(json)
      assert length(parsed["todos"]) == 3
    end
  end

  describe "report/2" do
    test "defaults to text format" do
      report = Reporter.report(@sample_todos)
      assert report =~ "TODO Audit Report"
    end

    test "supports json format option" do
      report = Reporter.report(@sample_todos, format: :json)
      assert {:ok, _} = Jason.decode(report)
    end

    test "supports string format option" do
      report = Reporter.report(@sample_todos, format: "json")
      assert {:ok, _} = Jason.decode(report)
    end
  end

  describe "to_analyzer_format/1" do
    test "returns map with expected keys" do
      result = Reporter.to_analyzer_format(@sample_todos)
      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :total)
      assert Map.has_key?(result, :with_ticket)
      assert Map.has_key?(result, :without_ticket)
      assert Map.has_key?(result, :compliance_rate)
      assert Map.has_key?(result, :by_file)
      assert Map.has_key?(result, :samples)
    end

    test "calculates correct status" do
      assert Reporter.to_analyzer_format([]).status == :perfect

      all_ticketed = [%{file: "a.ex", line: 1, content: "x", has_ticket: true}]
      assert Reporter.to_analyzer_format(all_ticketed).status == :compliant

      few_unticketd =
        Enum.map(1..3, fn i ->
          %{file: "a.ex", line: i, content: "x", has_ticket: false}
        end)

      assert Reporter.to_analyzer_format(few_unticketd).status == :mostly_compliant
    end
  end
end
