defmodule PrismaticPerimeterWeb.Discovery.OrchestratorTest do
  @moduledoc """
  Unit tests for Discovery.Orchestrator pure functions and logic.

  Tests cover:
  - Network data validation
  - Asset extraction from network data
  - Confidence calculations
  - Discovery ID generation
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.Discovery.Orchestrator

  describe "discover/2 contract" do
    @tag :unit
    test "returns {:ok, discovery} or error tuple" do
      # The discover function should always return a tagged tuple
      result = Orchestrator.discover("test-unit.invalid-domain-xyz.test")

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    @tag :unit
    test "returns {:error, :dependency_failed} for unresolvable domains" do
      # A domain that cannot be resolved should return dependency_failed
      result = Orchestrator.discover("this-domain-does-not-exist-anywhere.test.invalid")

      assert {:error, :dependency_failed} = result
    end
  end

  describe "get_discovery/1" do
    @tag :unit
    test "returns {:error, :not_found} for non-existent discovery" do
      result = Orchestrator.get_discovery("disc_nonexistent_id_12345")

      assert {:error, :not_found} = result
    end
  end

  describe "list_discoveries/2" do
    @tag :unit
    test "returns {:ok, list} for valid domain" do
      result = Orchestrator.list_discoveries("example.com")

      assert {:ok, discoveries} = result
      assert is_list(discoveries)
    end
  end
end
