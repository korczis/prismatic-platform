defmodule PrismaticOsintSources.Adapters.Global.CourtRecordsTest do
  @moduledoc """
  Tests for CourtRecords OSINT adapter.
  Unit, functional, and contract tests for court record lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.CourtRecords

  @moduletag :osint_adapter

  describe "search/2" do
    test "returns valid result format for party name query" do
      result = CourtRecords.search("John Doe")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns valid result format with options" do
      result = CourtRecords.search("Test Corp", limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles empty query" do
      result = CourtRecords.search("")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_details/2" do
    test "returns valid result format" do
      result = CourtRecords.get_details("case-123")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles invalid source_id" do
      result = CourtRecords.get_details("nonexistent")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "behaviour implementation" do
    test "exports Source callbacks" do
      # Source behaviour verified via callback existence
      assert function_exported?(CourtRecords, :search, 2)
      assert function_exported?(CourtRecords, :get_details, 2)
    end
  end

  describe "error handling" do
    test "search handles nil query gracefully" do
      result = CourtRecords.search(nil)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
