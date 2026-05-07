defmodule Prismatic.Orchestrator.DAGRendererTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.{DAGRenderer, Job, Session}

  doctest DAGRenderer

  setup do
    session = Session.new(%{type: "test"}, %{}, %{})
    {:ok, session: session}
  end

  describe "render_ascii/2" do
    test "renders simple linear DAG", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{task: :recon})
      job2 = Job.new(session.id, 2, :ir_execution, %{task: :analysis}, dependencies: [job1.id])

      ascii = DAGRenderer.render_ascii([job1, job2])

      assert String.contains?(ascii, "Execution DAG")
      assert String.contains?(ascii, "[1]")
      assert String.contains?(ascii, "[2]")
      assert String.contains?(ascii, "ir_execution")
    end

    test "renders parallel DAG", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{task: :recon})
      job2 = Job.new(session.id, 2, :ir_execution, %{task: :osint}, dependencies: [job1.id])
      job3 = Job.new(session.id, 3, :ir_execution, %{task: :social}, dependencies: [job1.id])

      job4 =
        Job.new(session.id, 4, :ir_execution, %{task: :synthesis},
          dependencies: [job2.id, job3.id]
        )

      ascii = DAGRenderer.render_ascii([job1, job2, job3, job4])

      assert String.contains?(ascii, "4 jobs")
      assert String.contains?(ascii, "[1]")
      assert String.contains?(ascii, "[2]")
      assert String.contains?(ascii, "[3]")
      assert String.contains?(ascii, "[4]")
    end

    test "renders with metadata when requested", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{task: :recon}, priority: :high)

      ascii = DAGRenderer.render_ascii([job1], show_metadata: true)

      assert String.contains?(ascii, "task: recon")
      assert String.contains?(ascii, "priority: high")
    end

    test "renders in compact mode", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{task: :recon})
      job2 = Job.new(session.id, 2, :ir_execution, %{task: :analysis}, dependencies: [job1.id])

      ascii = DAGRenderer.render_ascii([job1, job2], compact: true)

      refute String.contains?(ascii, "╔")
      refute String.contains?(ascii, "═")
      assert String.contains?(ascii, "===")
    end
  end

  describe "render_mermaid/2" do
    test "renders simple linear DAG", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{task: :recon})
      job2 = Job.new(session.id, 2, :ir_execution, %{task: :analysis}, dependencies: [job1.id])

      mermaid = DAGRenderer.render_mermaid([job1, job2])

      assert String.contains?(mermaid, "```mermaid")
      assert String.contains?(mermaid, "flowchart TD")
      assert String.contains?(mermaid, "job1")
      assert String.contains?(mermaid, "job2")
      assert String.contains?(mermaid, "job1 --> job2")
    end

    test "renders with custom title", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})

      mermaid = DAGRenderer.render_mermaid([job1], title: "Custom Investigation Plan")

      assert String.contains?(mermaid, "Custom Investigation Plan")
    end

    test "renders with metadata", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{task: :recon})

      mermaid = DAGRenderer.render_mermaid([job1], show_metadata: true)

      assert String.contains?(mermaid, "recon")
      assert String.contains?(mermaid, "<br/>")
    end

    test "includes styling for root and leaf nodes", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})
      job2 = Job.new(session.id, 2, :ir_execution, %{}, dependencies: [job1.id])

      mermaid = DAGRenderer.render_mermaid([job1, job2])

      assert String.contains?(mermaid, "classDef root")
      assert String.contains?(mermaid, "classDef leaf")
      assert String.contains?(mermaid, "class job1")
      assert String.contains?(mermaid, "class job2")
    end

    test "handles complex parallel DAG", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})
      job2 = Job.new(session.id, 2, :ir_execution, %{}, dependencies: [job1.id])
      job3 = Job.new(session.id, 3, :ir_execution, %{}, dependencies: [job1.id])
      job4 = Job.new(session.id, 4, :ir_execution, %{}, dependencies: [job2.id, job3.id])

      mermaid = DAGRenderer.render_mermaid([job1, job2, job3, job4])

      assert String.contains?(mermaid, "job1 --> job2")
      assert String.contains?(mermaid, "job1 --> job3")
      assert String.contains?(mermaid, "job2 --> job4")
      assert String.contains?(mermaid, "job3 --> job4")
    end
  end

  describe "analyze_dependency_chains/1" do
    test "finds single chain in linear DAG", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})
      job2 = Job.new(session.id, 2, :ir_execution, %{}, dependencies: [job1.id])
      job3 = Job.new(session.id, 3, :ir_execution, %{}, dependencies: [job2.id])

      {:ok, chains} = DAGRenderer.analyze_dependency_chains([job1, job2, job3])

      assert length(chains) == 1
      assert length(hd(chains)) == 3
    end

    test "finds multiple chains in parallel DAG", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})
      job2 = Job.new(session.id, 2, :ir_execution, %{}, dependencies: [job1.id])
      job3 = Job.new(session.id, 3, :ir_execution, %{}, dependencies: [job1.id])

      {:ok, chains} = DAGRenderer.analyze_dependency_chains([job1, job2, job3])

      assert length(chains) == 2
      assert Enum.all?(chains, fn chain -> hd(chain).id == job1.id end)
    end

    test "detects cycles in DAG", %{session: session} do
      # Create circular dependency (manually for test)
      job1 = %Job{Job.new(session.id, 1, :ir_execution, %{}) | dependencies: ["job-2"]}

      job2 = %Job{
        Job.new(session.id, 2, :ir_execution, %{})
        | id: "job-2",
          dependencies: [job1.id]
      }

      assert {:error, :cycle_detected} = DAGRenderer.analyze_dependency_chains([job1, job2])
    end
  end

  describe "get_execution_levels/1" do
    test "assigns single level for independent jobs", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})
      job2 = Job.new(session.id, 2, :ir_execution, %{})
      job3 = Job.new(session.id, 3, :ir_execution, %{})

      {:ok, levels} = DAGRenderer.get_execution_levels([job1, job2, job3])

      assert map_size(levels) == 1
      assert length(levels[0]) == 3
    end

    test "assigns multiple levels for sequential jobs", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})
      job2 = Job.new(session.id, 2, :ir_execution, %{}, dependencies: [job1.id])
      job3 = Job.new(session.id, 3, :ir_execution, %{}, dependencies: [job2.id])

      {:ok, levels} = DAGRenderer.get_execution_levels([job1, job2, job3])

      assert map_size(levels) == 3
      assert length(levels[0]) == 1
      assert length(levels[1]) == 1
      assert length(levels[2]) == 1
    end

    test "groups parallel jobs in same level", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})
      job2 = Job.new(session.id, 2, :ir_execution, %{}, dependencies: [job1.id])
      job3 = Job.new(session.id, 3, :ir_execution, %{}, dependencies: [job1.id])
      job4 = Job.new(session.id, 4, :ir_execution, %{}, dependencies: [job2.id, job3.id])

      {:ok, levels} = DAGRenderer.get_execution_levels([job1, job2, job3, job4])

      assert map_size(levels) == 3
      # job1
      assert length(levels[0]) == 1
      # job2 and job3 (parallel)
      assert length(levels[1]) == 2
      # job4
      assert length(levels[2]) == 1
    end

    test "detects cycles", %{session: session} do
      job1 = %Job{Job.new(session.id, 1, :ir_execution, %{}) | dependencies: ["job-2"]}

      job2 = %Job{
        Job.new(session.id, 2, :ir_execution, %{})
        | id: "job-2",
          dependencies: [job1.id]
      }

      assert {:error, {:cycle_detected, _}} = DAGRenderer.get_execution_levels([job1, job2])
    end
  end

  describe "detect_cycles/1" do
    test "returns ok for acyclic DAG", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})
      job2 = Job.new(session.id, 2, :ir_execution, %{}, dependencies: [job1.id])
      job3 = Job.new(session.id, 3, :ir_execution, %{}, dependencies: [job2.id])

      assert :ok = DAGRenderer.detect_cycles([job1, job2, job3])
    end

    test "returns ok for parallel DAG", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})
      job2 = Job.new(session.id, 2, :ir_execution, %{}, dependencies: [job1.id])
      job3 = Job.new(session.id, 3, :ir_execution, %{}, dependencies: [job1.id])

      assert :ok = DAGRenderer.detect_cycles([job1, job2, job3])
    end

    test "detects simple cycle", %{session: session} do
      job1 = %Job{Job.new(session.id, 1, :ir_execution, %{}) | dependencies: ["job-2"]}

      job2 = %Job{
        Job.new(session.id, 2, :ir_execution, %{})
        | id: "job-2",
          dependencies: [job1.id]
      }

      assert {:error, {:cycle_detected, cycle_jobs}} = DAGRenderer.detect_cycles([job1, job2])
      assert is_list(cycle_jobs)
      assert length(cycle_jobs) >= 2
    end

    test "returns ok for empty job list" do
      assert :ok = DAGRenderer.detect_cycles([])
    end

    test "returns ok for single job" do
      session = Session.new(%{type: "test"}, %{}, %{})
      job1 = Job.new(session.id, 1, :ir_execution, %{})

      assert :ok = DAGRenderer.detect_cycles([job1])
    end
  end

  describe "complex DAG scenarios" do
    test "handles diamond dependency pattern", %{session: session} do
      # Diamond: 1 -> 2,3 -> 4
      job1 = Job.new(session.id, 1, :ir_execution, %{})
      job2 = Job.new(session.id, 2, :ir_execution, %{}, dependencies: [job1.id])
      job3 = Job.new(session.id, 3, :ir_execution, %{}, dependencies: [job1.id])
      job4 = Job.new(session.id, 4, :ir_execution, %{}, dependencies: [job2.id, job3.id])

      jobs = [job1, job2, job3, job4]

      # Should render without errors
      ascii = DAGRenderer.render_ascii(jobs)
      assert String.contains?(ascii, "4 jobs")

      # Should detect no cycles
      assert :ok = DAGRenderer.detect_cycles(jobs)

      # Should have correct levels
      {:ok, levels} = DAGRenderer.get_execution_levels(jobs)
      assert map_size(levels) == 3
    end

    test "handles wide parallel execution", %{session: session} do
      job1 = Job.new(session.id, 1, :ir_execution, %{})

      # Create 10 parallel jobs depending on job1
      parallel_jobs =
        Enum.map(2..11, fn seq ->
          Job.new(session.id, seq, :ir_execution, %{}, dependencies: [job1.id])
        end)

      jobs = [job1 | parallel_jobs]

      # Should handle large parallelism
      {:ok, levels} = DAGRenderer.get_execution_levels(jobs)
      assert map_size(levels) == 2
      assert length(levels[1]) == 10
    end

    test "handles deep sequential chain", %{session: session} do
      # Create chain of 20 sequential jobs
      jobs =
        Enum.reduce(1..20, [], fn seq, acc ->
          deps = if seq == 1, do: [], else: [List.last(acc).id]
          job = Job.new(session.id, seq, :ir_execution, %{}, dependencies: deps)
          acc ++ [job]
        end)

      # Should handle deep chains
      {:ok, levels} = DAGRenderer.get_execution_levels(jobs)
      assert map_size(levels) == 20

      # Should find single long chain
      {:ok, chains} = DAGRenderer.analyze_dependency_chains(jobs)
      assert length(chains) == 1
      assert length(hd(chains)) == 20
    end
  end
end
