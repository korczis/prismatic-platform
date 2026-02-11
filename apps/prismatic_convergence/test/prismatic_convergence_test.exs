defmodule PrismaticConvergenceTest do
  use ExUnit.Case, async: true

  describe "list_pipelines/0" do
    test "returns convergence_point pipeline definition" do
      pipelines = PrismaticConvergence.list_pipelines()

      assert length(pipelines) == 1
      [pipeline] = pipelines
      assert pipeline.name == :convergence_point
      assert is_list(pipeline.stages)
      assert length(pipeline.stages) == 7
      assert is_binary(pipeline.description)
    end

    test "pipeline stages are in correct order" do
      [pipeline] = PrismaticConvergence.list_pipelines()

      assert pipeline.stages == [
               :discover,
               :rate,
               :comply,
               :dd_generate,
               :learn_bind,
               :api_verify,
               :complete
             ]
    end
  end

  describe "run_pipeline/2" do
    test "returns error for unknown pipeline name" do
      assert {:error, :unknown_pipeline} =
               PrismaticConvergence.run_pipeline(:nonexistent, %{domain: "example.com"})
    end

    @tag timeout: 120_000
    test "convergence_point pipeline runs and returns map result" do
      assert {:ok, result} =
               PrismaticConvergence.run_pipeline(:convergence_point, %{domain: "example.com"})

      assert is_map(result)
      assert result.domain == "example.com"
      assert result.status in [:completed, :partial, :failed]
      assert is_map(result.timings)
      assert is_list(result.successful_stages)
      assert is_list(result.failed_stages)
    end
  end

  describe "run/2" do
    @tag timeout: 120_000
    test "executes pipeline and returns state struct" do
      assert {:ok, result} = PrismaticConvergence.run("example.com")

      assert result.domain == "example.com"
      assert result.status in [:completed, :partial, :failed]
      assert is_binary(result.id)
      assert String.starts_with?(result.id, "conv-")
      assert is_map(result.timings)
      assert is_list(result.learn_targets)
      assert length(result.learn_targets) >= 3
    end
  end

  describe "health/0" do
    test "returns healthy status with pipeline count" do
      assert {:ok, health} = PrismaticConvergence.health()
      assert health.status == :healthy
      assert is_integer(health.pipelines)
      assert health.pipelines >= 1
      assert is_integer(health.active_processes)
      assert %DateTime{} = health.timestamp
    end
  end
end
