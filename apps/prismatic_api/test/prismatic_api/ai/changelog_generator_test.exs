defmodule PrismaticApi.AI.ChangelogGeneratorTest do
  @moduledoc """
  Comprehensive tests for AI Changelog Generator.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.AI.ChangelogGenerator
  alias PrismaticApi.Discovery.Registry

  setup do
    case GenServer.whereis(Registry) do
      nil -> start_supervised!(Registry)
      _pid -> :ok
    end

    :ok
  end

  describe "generate_current/0" do
    test "returns a changelog struct" do
      changelog = ChangelogGenerator.generate_current()

      assert is_map(changelog)
      assert Map.has_key?(changelog, :version)
      assert Map.has_key?(changelog, :date)
      assert Map.has_key?(changelog, :entries)
      assert Map.has_key?(changelog, :breaking_changes)
      assert Map.has_key?(changelog, :summary)
    end

    test "version is a string" do
      changelog = ChangelogGenerator.generate_current()
      assert is_binary(changelog.version)
    end

    test "date is today" do
      changelog = ChangelogGenerator.generate_current()
      assert changelog.date == Date.utc_today()
    end

    test "entries is a list" do
      changelog = ChangelogGenerator.generate_current()
      assert is_list(changelog.entries)
    end

    test "summary is a string" do
      changelog = ChangelogGenerator.generate_current()
      assert is_binary(changelog.summary)
    end
  end

  describe "generate_diff/2" do
    test "returns a changelog for ref range" do
      changelog = ChangelogGenerator.generate_diff("HEAD~5", "HEAD")

      assert is_map(changelog)
      assert Map.has_key?(changelog, :version)
      assert String.contains?(changelog.version, "...")
      assert Map.has_key?(changelog, :entries)
    end
  end

  describe "analyze_against_baseline/1" do
    test "handles empty baseline" do
      entries = ChangelogGenerator.analyze_against_baseline(%{})
      assert is_list(entries)
    end

    test "handles nil baseline" do
      entries = ChangelogGenerator.analyze_against_baseline(nil)
      assert is_list(entries)
    end
  end

  describe "export/2" do
    setup do
      changelog = ChangelogGenerator.generate_current()
      {:ok, changelog: changelog}
    end

    test "exports to markdown format", %{changelog: changelog} do
      markdown = ChangelogGenerator.export(changelog, :markdown)

      assert is_binary(markdown)
      assert String.contains?(markdown, "# Changelog")
    end

    test "exports to json format", %{changelog: changelog} do
      json = ChangelogGenerator.export(changelog, :json)

      assert is_binary(json)
      assert {:ok, decoded} = Jason.decode(json)
      assert is_map(decoded)
    end

    test "exports to html format", %{changelog: changelog} do
      html = ChangelogGenerator.export(changelog, :html)

      assert is_binary(html)
      assert String.contains?(html, "<!DOCTYPE html>")
    end

    test "default format is markdown", %{changelog: changelog} do
      result = ChangelogGenerator.export(changelog)
      assert String.contains?(result, "# Changelog")
    end
  end

  describe "generate_migration_guide/1" do
    test "returns no migration required for empty breaking changes" do
      changelog = %{version: "1.0.0", breaking_changes: []}
      guide = ChangelogGenerator.generate_migration_guide(changelog)
      assert guide == "No migration required."
    end

    test "generates guide for breaking changes" do
      changelog = %{
        version: "2.0.0",
        breaking_changes: [
          %{
            type: :removed,
            summary: "Removed endpoint",
            details: "No longer available",
            endpoint: "/api/v1/old",
            breaking: :major,
            migration: "Use new endpoint"
          }
        ]
      }

      guide = ChangelogGenerator.generate_migration_guide(changelog)
      assert String.contains?(guide, "# Migration Guide")
      assert String.contains?(guide, "2.0.0")
    end
  end
end
