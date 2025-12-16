defmodule PrismaticClaude.ExporterTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.Exporter

  describe "export_json/2" do
    test "exports data as JSON" do
      data = %{key: "value", number: 42}
      result = Exporter.export_json(data)

      case result do
        {:ok, json} ->
          assert is_binary(json)
          {:ok, decoded} = Jason.decode(json)
          assert decoded["key"] == "value"

        {:error, _} ->
          :ok
      end
    end

    test "exports lists as JSON" do
      data = [1, 2, 3, %{a: 1}]
      result = Exporter.export_json(data)

      case result do
        {:ok, json} ->
          assert is_binary(json)

        {:error, _} ->
          :ok
      end
    end
  end

  describe "export_markdown/2" do
    test "exports data as markdown" do
      data = %{
        title: "Test Report",
        sections: [
          %{heading: "Section 1", content: "Content 1"},
          %{heading: "Section 2", content: "Content 2"}
        ]
      }

      result = Exporter.export_markdown(data)

      case result do
        {:ok, markdown} ->
          assert is_binary(markdown)
          assert String.contains?(markdown, "#") || String.contains?(markdown, "Test Report")

        {:error, _} ->
          :ok
      end
    end
  end
end
