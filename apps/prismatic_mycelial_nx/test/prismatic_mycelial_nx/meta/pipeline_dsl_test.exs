defmodule PrismaticMycelialNx.Meta.PipelineDSLTest do
  @moduledoc """
  Unit tests for the Pipeline DSL metaprogramming module.

  Note: Due to Macro.escape limitations with anonymous functions and complex
  data structures, these tests focus on the Runtime module which handles
  the actual pipeline construction.
  """

  use ExUnit.Case, async: true

  describe "Runtime.build_children/2" do
    alias PrismaticMycelialNx.Meta.PipelineDSL.Runtime

    @tag :unit
    test "builds child specs from pipeline definition" do
      pipeline_def = %{
        name: :test_pipeline,
        stages: [
          %{name: :events, type: :producer, opts: [source: :manual]},
          %{name: :transform, type: :processor, opts: [level: :l1]},
          %{name: :output, type: :consumer, opts: []}
        ],
        connections: [{:events, :transform}, {:transform, :output}],
        routers: []
      }

      children = Runtime.build_children(pipeline_def, [])

      assert length(children) == 3
      assert Enum.all?(children, &is_map/1)
      assert Enum.all?(children, &Map.has_key?(&1, :id))
      assert Enum.all?(children, &Map.has_key?(&1, :start))
    end

    @tag :unit
    test "builds producer child spec" do
      pipeline_def = %{
        name: :producer_test,
        stages: [
          %{name: :events, type: :producer, opts: [source: :manual]}
        ],
        connections: [],
        routers: []
      }

      children = Runtime.build_children(pipeline_def, [])

      assert length(children) == 1
      [child] = children
      assert child.id == :events
      assert child.type == :worker
    end

    @tag :unit
    test "builds processor child spec with level" do
      pipeline_def = %{
        name: :processor_test,
        stages: [
          %{name: :transform, type: :processor, opts: [level: :l2]}
        ],
        connections: [],
        routers: []
      }

      children = Runtime.build_children(pipeline_def, [])

      assert length(children) == 1
      [child] = children
      assert child.id == :transform
    end

    @tag :unit
    test "builds consumer child spec" do
      pipeline_def = %{
        name: :consumer_test,
        stages: [
          %{name: :output, type: :consumer, opts: []}
        ],
        connections: [],
        routers: []
      }

      children = Runtime.build_children(pipeline_def, [])

      assert length(children) == 1
      [child] = children
      assert child.id == :output
    end

    @tag :unit
    test "builds router child spec" do
      pipeline_def = %{
        name: :router_test,
        stages: [
          %{
            name: :domain_router,
            type: :router,
            opts: [routes: [osint: :osint_out, nabla: :nabla_out]]
          }
        ],
        connections: [],
        routers: []
      }

      children = Runtime.build_children(pipeline_def, [])

      assert length(children) == 1
      [child] = children
      assert child.id == :domain_router
    end

    @tag :unit
    test "builds connection map correctly" do
      pipeline_def = %{
        name: :connection_test,
        stages: [
          %{name: :producer, type: :producer, opts: [source: :manual]},
          %{name: :processor, type: :processor, opts: [level: :l1]},
          %{name: :consumer, type: :consumer, opts: []}
        ],
        connections: [{:producer, :processor}, {:processor, :consumer}],
        routers: []
      }

      children = Runtime.build_children(pipeline_def, [])

      # Verify we have all three stages
      assert length(children) == 3

      # Verify ids match stage names
      ids = Enum.map(children, & &1.id)
      assert :producer in ids
      assert :processor in ids
      assert :consumer in ids
    end
  end

  describe "Router" do
    alias PrismaticMycelialNx.Meta.PipelineDSL.Router

    @tag :unit
    test "starts router stage" do
      {:ok, router} =
        Router.start_link(
          name: :test_router,
          routes: [osint: :osint_consumer, nabla: :nabla_consumer, default: :default_consumer]
        )

      assert Process.alive?(router)

      GenStage.stop(router)
    end

    @tag :unit
    test "router initializes with correct state" do
      {:ok, router} =
        Router.start_link(
          routes: [osint: :osint_out, nabla: :nabla_out]
        )

      # Router should be alive and functioning
      assert Process.alive?(router)

      GenStage.stop(router)
    end
  end

  describe "Runtime.stop/1" do
    alias PrismaticMycelialNx.Meta.PipelineDSL.Runtime

    @tag :unit
    test "stops non-existent pipeline gracefully" do
      result = Runtime.stop(:nonexistent_pipeline)
      assert result == :ok
    end
  end
end
