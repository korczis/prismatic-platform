defmodule Prismatic3NL.CoordinatorTest do
  @moduledoc """
  Tests for the Prismatic3NL.Coordinator module.
  """

  use ExUnit.Case, async: false

  alias Prismatic3NL.Coordinator

  describe "process/2" do
    test "processes a simple text query" do
      query = "What is the capital of France?"
      context = %{domain: :geography}

      result = Coordinator.process(query, context)

      assert {:ok, response} = result
      assert is_map(response)
    end

    test "processes a structured query" do
      query = %{type: :question, topic: "security", domain: "cybersecurity"}
      context = %{}

      result = Coordinator.process(query, context)

      assert {:ok, response} = result
      assert is_map(response)
    end
  end

  describe "get_layer_status/0" do
    test "returns status for all layers" do
      result = Coordinator.get_layer_status()

      assert {:ok, status} = result
      assert Map.has_key?(status, :l1)
      assert Map.has_key?(status, :l2)
      assert Map.has_key?(status, :l3)
    end
  end

  describe "configure_layer/2" do
    test "configures a layer with valid config" do
      result = Coordinator.configure_layer(:l2, %{batch_size: 64})

      assert result == :ok
    end

    test "rejects invalid layer" do
      result = Coordinator.configure_layer(:invalid, %{})

      assert {:error, :unknown_layer} = result
    end
  end

  describe "health_check/0" do
    test "returns health status" do
      result = Coordinator.health_check()

      assert {:ok, health} = result
      assert Map.has_key?(health, :status)
      assert Map.has_key?(health, :layers)
    end
  end
end
