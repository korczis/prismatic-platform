defmodule PrismaticConvergence.PipelineTest do
  use ExUnit.Case, async: false

  alias PrismaticConvergence.Pipeline

  describe "start_link/1" do
    test "starts a pipeline process with domain" do
      assert {:ok, pid} = Pipeline.start_link(domain: "example.com")
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts with custom frameworks" do
      assert {:ok, pid} = Pipeline.start_link(domain: "example.com", frameworks: [:nis2])
      assert {:ok, state} = Pipeline.get_state(pid)
      assert state.frameworks == [:nis2]
      GenServer.stop(pid)
    end

    test "starts with custom discovery_opts" do
      opts = [domain: "example.com", discovery_opts: [depth: :deep]]
      assert {:ok, pid} = Pipeline.start_link(opts)
      assert {:ok, state} = Pipeline.get_state(pid)
      assert state.discovery_opts == [depth: :deep]
      GenServer.stop(pid)
    end

    test "starts with named registration" do
      name = :"test_pipeline_#{System.unique_integer([:positive])}"
      assert {:ok, pid} = Pipeline.start_link(domain: "example.com", name: name)
      assert Process.whereis(name) == pid
      GenServer.stop(pid)
    end

    test "raises when domain is missing" do
      assert_raise KeyError, ~r/key :domain not found/, fn ->
        Pipeline.start_link(frameworks: [:nis2])
      end
    end
  end

  describe "get_state/1" do
    test "returns initial idle state" do
      {:ok, pid} = Pipeline.start_link(domain: "test.example.com")

      assert {:ok, state} = Pipeline.get_state(pid)
      assert state.domain == "test.example.com"
      assert state.status == :idle
      assert state.surface == nil
      assert state.rating == nil
      assert state.compliance == nil
      assert state.dd_case == nil
      assert state.learn_targets == nil
      assert state.api_endpoints == nil
      assert state.timings == %{}
      assert state.errors == %{}

      GenServer.stop(pid)
    end

    test "state has generated conv- prefixed ID" do
      {:ok, pid} = Pipeline.start_link(domain: "example.com")
      assert {:ok, state} = Pipeline.get_state(pid)

      assert is_binary(state.id)
      assert String.starts_with?(state.id, "conv-")

      GenServer.stop(pid)
    end
  end

  describe "stages/0" do
    test "returns 7 stages in correct order" do
      assert Pipeline.stages() == [
               :discover,
               :rate,
               :comply,
               :dd_generate,
               :learn_bind,
               :api_verify,
               :complete
             ]
    end

    test "stages list has expected length" do
      assert length(Pipeline.stages()) == 7
    end
  end

  # Single full pipeline execution test that validates all aspects.
  # Runs the pipeline once and checks all properties to minimize DNS overhead.
  describe "execute/2" do
    @tag timeout: 120_000
    test "full pipeline run validates all output properties" do
      {:ok, pid} = Pipeline.start_link(domain: "example.com", frameworks: [:nis2, :zkb])
      {:ok, result} = Pipeline.execute(pid)

      # Terminal status
      assert result.status in [:completed, :partial, :failed]
      assert result.domain == "example.com"

      # Total duration
      assert is_integer(result.total_duration_ms)
      assert result.total_duration_ms >= 0
      assert result.total_duration_ms < 65_000

      # Timing entries for every stage
      for stage <- Pipeline.stages() do
        assert Map.has_key?(result.timings, stage),
               "Missing timing for stage #{stage}"
      end

      # Errors map only contains valid stage keys
      for {stage, _reason} <- result.errors do
        assert stage in Pipeline.stages(),
               "Error for unknown stage: #{inspect(stage)}"
      end

      # learn_targets always populated (pure function stage)
      assert is_list(result.learn_targets)
      assert length(result.learn_targets) >= 3

      for target <- result.learn_targets do
        assert %PrismaticAcademy.LearnTarget{} = target
        assert is_atom(target.type)
        assert is_binary(target.slug)
      end

      # Base targets
      slugs = Enum.map(result.learn_targets, & &1.slug)
      assert "attack-surface" in slugs
      assert "security-rating" in slugs
      assert "convergence-pipeline" in slugs

      # Compliance framework targets
      assert "nis2-compliance" in slugs
      assert "zkb-compliance" in slugs

      # api_endpoints always a list (rescue-guarded)
      assert is_list(result.api_endpoints)

      # Pipeline ID format
      assert String.starts_with?(result.id, "conv-")

      # State persists after execution
      {:ok, state} = Pipeline.get_state(pid)
      assert state.status in [:completed, :partial, :failed]

      GenServer.stop(pid)
    end
  end

  describe "telemetry events" do
    @tag timeout: 120_000
    test "emits pipeline start, stop, and all stage events" do
      ref = make_ref()
      test_pid = self()

      handler_id = "test-pipeline-telemetry-#{inspect(ref)}"

      events = [
        [:prismatic_convergence, :pipeline, :start],
        [:prismatic_convergence, :pipeline, :stop],
        [:prismatic_convergence, :pipeline, :stage, :start],
        [:prismatic_convergence, :pipeline, :stage, :stop]
      ]

      :telemetry.attach_many(
        handler_id,
        events,
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, ref, event, measurements, metadata})
        end,
        nil
      )

      {:ok, pid} = Pipeline.start_link(domain: "telemetry-test.example.com")
      {:ok, _result} = Pipeline.execute(pid)
      GenServer.stop(pid)

      # Pipeline lifecycle events
      assert_received {:telemetry_event, ^ref,
                       [:prismatic_convergence, :pipeline, :start],
                       %{system_time: _},
                       %{pipeline_id: _, domain: "telemetry-test.example.com"}}

      assert_received {:telemetry_event, ^ref,
                       [:prismatic_convergence, :pipeline, :stop],
                       %{duration: _, error_count: _},
                       %{pipeline_id: _, domain: "telemetry-test.example.com", status: _}}

      # Stage-level events for all 7 stages
      for stage <- Pipeline.stages() do
        assert_received {:telemetry_event, ^ref,
                         [:prismatic_convergence, :pipeline, :stage, :start],
                         %{system_time: _},
                         %{stage: ^stage, domain: "telemetry-test.example.com"}}

        assert_received {:telemetry_event, ^ref,
                         [:prismatic_convergence, :pipeline, :stage, :stop],
                         %{duration: _},
                         %{stage: ^stage, domain: "telemetry-test.example.com"}}
      end

      :telemetry.detach(handler_id)
    end
  end
end
