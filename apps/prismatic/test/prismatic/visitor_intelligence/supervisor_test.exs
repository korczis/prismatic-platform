defmodule Prismatic.VisitorIntelligence.SupervisorTest do
  @moduledoc """
  Tests for HAWKEYE Visitor Intelligence Supervisor.

  Validates:
  - Child spec correctness with explicit IDs
  - No duplicate Broadway processes
  - Deterministic supervision tree inspection
  - Proper startup order (DLQ before Broadway)
  """

  use ExUnit.Case, async: false

  alias Prismatic.VisitorIntelligence.Supervisor, as: VISupervisor

  describe "child_spec/1" do
    test "returns valid child spec with module as id" do
      spec = VISupervisor.child_spec([])

      assert spec.id == VISupervisor
      assert spec.start == {VISupervisor, :start_link, [[]]}
      assert spec.type == :supervisor
    end
  end

  describe "init/1" do
    test "returns correct supervision spec with explicit child IDs" do
      # Call init directly to inspect child specs
      {:ok, {supervisor_opts, children}} = VISupervisor.init([])

      # Verify supervisor strategy
      assert supervisor_opts.strategy == :one_for_one

      # Verify exactly 2 children (no duplicate Producer)
      assert length(children) == 2

      # Verify child IDs are explicit atoms (not :undefined)
      child_ids = Enum.map(children, fn child -> child.id end)
      assert :dead_letter_queue in child_ids
      assert :broadway_pipeline in child_ids

      # Verify no :undefined IDs
      refute :undefined in child_ids
    end

    test "dead_letter_queue child spec is correct" do
      {:ok, {_opts, children}} = VISupervisor.init([])

      dlq_child = Enum.find(children, fn child -> child.id == :dead_letter_queue end)

      assert dlq_child != nil
      assert dlq_child.id == :dead_letter_queue

      {module, :start_link, args} = dlq_child.start
      assert module == Prismatic.VisitorIntelligence.Broadway.DeadLetterQueue
      assert args == [[]]
    end

    test "broadway_pipeline child spec is correct" do
      {:ok, {_opts, children}} = VISupervisor.init(workspace_id: "test_ws")

      pipeline_child = Enum.find(children, fn child -> child.id == :broadway_pipeline end)

      assert pipeline_child != nil
      assert pipeline_child.id == :broadway_pipeline

      {module, :start_link, [opts]} = pipeline_child.start
      assert module == Prismatic.VisitorIntelligence.Broadway.Pipeline
      assert opts[:workspace_id] == "test_ws"
      assert opts[:max_queue_size] == 10_000
      assert opts[:context][:workspace_id] == "test_ws"
    end

    test "passes custom max_queue_size to pipeline" do
      {:ok, {_opts, children}} = VISupervisor.init(max_queue_size: 50_000)

      pipeline_child = Enum.find(children, fn child -> child.id == :broadway_pipeline end)
      {_module, :start_link, [opts]} = pipeline_child.start

      assert opts[:max_queue_size] == 50_000
    end

    test "uses default workspace_id when not provided" do
      {:ok, {_opts, children}} = VISupervisor.init([])

      pipeline_child = Enum.find(children, fn child -> child.id == :broadway_pipeline end)
      {_module, :start_link, [opts]} = pipeline_child.start

      assert opts[:workspace_id] == "default"
      assert opts[:context][:workspace_id] == "default"
    end

    test "enrichment_enabled defaults to true" do
      {:ok, {_opts, children}} = VISupervisor.init([])

      pipeline_child = Enum.find(children, fn child -> child.id == :broadway_pipeline end)
      {_module, :start_link, [opts]} = pipeline_child.start

      assert opts[:context][:enrichment_enabled] == true
    end

    test "enrichment_enabled can be disabled" do
      {:ok, {_opts, children}} = VISupervisor.init(enrichment_enabled: false)

      pipeline_child = Enum.find(children, fn child -> child.id == :broadway_pipeline end)
      {_module, :start_link, [opts]} = pipeline_child.start

      assert opts[:context][:enrichment_enabled] == false
    end

    test "inference_enabled defaults to true" do
      {:ok, {_opts, children}} = VISupervisor.init([])

      pipeline_child = Enum.find(children, fn child -> child.id == :broadway_pipeline end)
      {_module, :start_link, [opts]} = pipeline_child.start

      assert opts[:context][:inference_enabled] == true
    end

    test "inference_enabled can be disabled" do
      {:ok, {_opts, children}} = VISupervisor.init(inference_enabled: false)

      pipeline_child = Enum.find(children, fn child -> child.id == :broadway_pipeline end)
      {_module, :start_link, [opts]} = pipeline_child.start

      assert opts[:context][:inference_enabled] == false
    end

    test "dead_letter_queue starts before broadway_pipeline" do
      {:ok, {_opts, children}} = VISupervisor.init([])

      # Children are started in order - DLQ must be first
      [first_child | _rest] = children
      assert first_child.id == :dead_letter_queue
    end
  end

  describe "child ID determinism" do
    test "child IDs are stable across multiple init calls" do
      {:ok, {_opts1, children1}} = VISupervisor.init([])
      {:ok, {_opts2, children2}} = VISupervisor.init([])

      ids1 = Enum.map(children1, & &1.id) |> Enum.sort()
      ids2 = Enum.map(children2, & &1.id) |> Enum.sort()

      assert ids1 == ids2
      assert ids1 == [:broadway_pipeline, :dead_letter_queue]
    end

    test "no Broadway worker with :undefined child ID" do
      {:ok, {_opts, children}} = VISupervisor.init([])

      # Verify no child has :undefined as ID
      Enum.each(children, fn child ->
        refute child.id == :undefined,
               "Found child with :undefined ID: #{inspect(child)}"
      end)
    end
  end

  describe "no duplicate processes" do
    test "only one Broadway Pipeline child spec" do
      {:ok, {_opts, children}} = VISupervisor.init([])

      pipeline_count =
        Enum.count(children, fn child ->
          {module, _, _} = child.start
          module == Prismatic.VisitorIntelligence.Broadway.Pipeline
        end)

      assert pipeline_count == 1,
             "Expected exactly 1 Pipeline child, found #{pipeline_count}"
    end

    test "Producer is NOT a direct child (managed by Broadway internally)" do
      {:ok, {_opts, children}} = VISupervisor.init([])

      producer_count =
        Enum.count(children, fn child ->
          {module, _, _} = child.start
          module == Prismatic.VisitorIntelligence.Broadway.Producer
        end)

      assert producer_count == 0,
             "Producer should NOT be a direct child - it's managed by Broadway. Found #{producer_count}"
    end

    test "exactly 2 children total (DLQ + Pipeline)" do
      {:ok, {_opts, children}} = VISupervisor.init([])

      assert length(children) == 2,
             "Expected exactly 2 children, found #{length(children)}: #{inspect(Enum.map(children, & &1.id))}"
    end
  end
end
