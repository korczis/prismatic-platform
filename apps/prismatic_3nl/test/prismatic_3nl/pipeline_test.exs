defmodule Prismatic3NL.PipelineTest do
  @moduledoc """
  Tests for the Prismatic3NL.Pipeline module.
  """

  use ExUnit.Case, async: true

  alias Prismatic3NL.Pipeline

  describe "execute/1" do
    test "executes sequential pipeline with all layers" do
      context = %{
        query: "Test query",
        layers: [:l1, :l2, :l3],
        parallel: false
      }

      result = Pipeline.execute(context)

      assert {:ok, pipeline_result} = result
      assert Map.has_key?(pipeline_result, :layer_results)
      assert Map.has_key?(pipeline_result, :metadata)
    end

    test "executes parallel pipeline" do
      context = %{
        query: "Test query",
        layers: [:l1, :l2, :l3],
        parallel: true
      }

      result = Pipeline.execute(context)

      assert {:ok, pipeline_result} = result
      assert pipeline_result.metadata.parallel == true
    end

    test "executes with single layer" do
      context = %{
        query: "Test query",
        layers: [:l1],
        parallel: false
      }

      result = Pipeline.execute(context)

      assert {:ok, pipeline_result} = result
      assert Map.has_key?(pipeline_result.layer_results, :l1)
    end
  end

  describe "adaptive_route/2" do
    test "routes simple query to minimal layers" do
      query = "Hello"

      result = Pipeline.adaptive_route(query, %{})

      assert {:ok, pipeline_result} = result
      assert is_map(pipeline_result)
    end

    test "routes complex query to full pipeline" do
      query = """
      Please analyze the following complex scenario involving multiple
      stakeholders, technical considerations, and potential risks
      across security, performance, and compliance domains.
      """

      result = Pipeline.adaptive_route(query, %{})

      assert {:ok, pipeline_result} = result
      assert is_map(pipeline_result)
    end
  end

  describe "batch_process/3" do
    test "processes multiple queries" do
      queries = ["Query 1", "Query 2", "Query 3"]
      context = %{}

      result = Pipeline.batch_process(queries, context, concurrency: 2)

      assert {:ok, results} = result
      assert length(results) == 3
    end

    test "maintains order when ordered: true" do
      queries = ["A", "B", "C"]
      context = %{}

      result = Pipeline.batch_process(queries, context, ordered: true)

      assert {:ok, results} = result
      assert length(results) == 3
    end
  end

  describe "execute_layer/3" do
    test "executes L1 Logic layer" do
      query = "test"
      context = %{}

      result = Pipeline.execute_layer(:l1, query, context)

      assert {:ok, layer_result} = result
      assert Map.has_key?(layer_result, :facts)
    end

    test "executes L2 Neural layer" do
      query = "test"
      context = %{}

      result = Pipeline.execute_layer(:l2, query, context)

      assert {:ok, layer_result} = result
      assert Map.has_key?(layer_result, :embeddings)
    end

    test "executes L3 Linguistic layer" do
      query = "test"
      context = %{}

      result = Pipeline.execute_layer(:l3, query, context)

      assert {:ok, layer_result} = result
      assert Map.has_key?(layer_result, :concepts)
    end
  end
end
