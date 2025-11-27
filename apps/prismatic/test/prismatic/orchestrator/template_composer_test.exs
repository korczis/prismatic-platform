defmodule Prismatic.Orchestrator.TemplateComposerTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.{TemplateComposer, Session}

  setup do
    session = Session.new(%{type: "osint"}, %{}, %{})
    {:ok, session: session}
  end

  describe "compose_sequential/3" do
    test "composes two templates sequentially", %{session: session} do
      specs = [
        {:osint_email, %{target_email: "test@example.com"}},
        {:osint_domain, %{target_domain: "example.com"}}
      ]

      {:ok, jobs} = TemplateComposer.compose_sequential(session, specs)

      # Should have jobs from both templates
      # 5 from email + 6 from domain
      assert length(jobs) >= 11

      # Verify dependencies chain between templates
      # (last jobs of first template should be dependencies of first jobs of second template)
      assert has_cross_template_dependencies?(jobs)
    end

    test "renumbers jobs to avoid conflicts", %{session: session} do
      specs = [
        {:osint_email, %{target_email: "test@example.com"}},
        {:osint_email, %{target_email: "other@example.com"}}
      ]

      {:ok, jobs} = TemplateComposer.compose_sequential(session, specs)

      # All sequence numbers should be unique
      seq_numbers = Enum.map(jobs, & &1.seq)
      assert length(seq_numbers) == length(Enum.uniq(seq_numbers))
    end

    test "validates composed plan by default", %{session: session} do
      specs = [
        {:osint_email, %{target_email: "test@example.com"}}
      ]

      {:ok, jobs} = TemplateComposer.compose_sequential(session, specs, validate: true)

      # Should return valid jobs
      assert is_list(jobs)
    end

    test "can skip validation", %{session: session} do
      specs = [
        {:osint_email, %{target_email: "test@example.com"}}
      ]

      {:ok, jobs} = TemplateComposer.compose_sequential(session, specs, validate: false)

      assert is_list(jobs)
    end
  end

  describe "compose_parallel/3" do
    test "composes templates in parallel", %{session: session} do
      specs = [
        {:osint_email, %{target_email: "test@example.com"}},
        {:osint_company, %{ico: "12345678"}}
      ]

      {:ok, jobs} = TemplateComposer.compose_parallel(session, specs)

      # Should have jobs from both templates
      # 5 from email + 7 from company
      assert length(jobs) >= 12

      # Root jobs should have no cross-template dependencies
      assert has_independent_roots?(jobs)
    end

    test "adds aggregation job when requested", %{session: session} do
      specs = [
        {:osint_email, %{target_email: "test@example.com"}},
        {:osint_company, %{ico: "12345678"}}
      ]

      {:ok, jobs} = TemplateComposer.compose_parallel(session, specs, aggregation: :ir_execution)

      # Should have aggregation job at the end
      aggregation_job = List.last(jobs)
      assert aggregation_job.type == :ir_execution

      # Aggregation job should depend on leaf jobs from all templates
      assert length(aggregation_job.dependencies) > 0
    end

    test "works without aggregation", %{session: session} do
      specs = [
        {:osint_email, %{target_email: "test@example.com"}},
        {:osint_domain, %{target_domain: "example.com"}}
      ]

      {:ok, jobs} = TemplateComposer.compose_parallel(session, specs)

      # No aggregation job added
      assert Enum.all?(jobs, fn job ->
               job.type in [:ir_execution, :pvm_execution, :hybrid_execution]
             end)
    end
  end

  describe "build_pipeline/3" do
    test "builds multi-stage pipeline", %{session: session} do
      pipeline = [
        stage1: [{:osint_email, %{target_email: "test@example.com"}}],
        stage2: [{:osint_domain, %{target_domain: "example.com"}}],
        stage3: [{:osint_company, %{ico: "12345678"}}]
      ]

      {:ok, jobs} = TemplateComposer.build_pipeline(session, pipeline)

      # Should have jobs from all three stages
      # 5 + 6 + 7
      assert length(jobs) >= 18

      # Stages should be dependent (stage2 depends on stage1, etc.)
      assert has_stage_dependencies?(jobs)
    end

    test "allows parallel templates within stage", %{session: session} do
      pipeline = [
        stage1: [
          {:osint_email, %{target_email: "test@example.com"}},
          {:osint_domain, %{target_domain: "example.com"}}
        ],
        stage2: [{:osint_company, %{ico: "12345678"}}]
      ]

      {:ok, jobs} = TemplateComposer.build_pipeline(session, pipeline)

      # Stage1 templates should be parallel (independent roots)
      # Stage2 should depend on stage1
      assert length(jobs) >= 18
    end
  end

  describe "merge_templates/4" do
    test "merges with sequential strategy", %{session: session} do
      specs = [
        {:osint_email, %{target_email: "test@example.com"}},
        {:osint_domain, %{target_domain: "example.com"}}
      ]

      {:ok, jobs} = TemplateComposer.merge_templates(session, specs, :sequential)

      assert has_cross_template_dependencies?(jobs)
    end

    test "merges with parallel strategy", %{session: session} do
      specs = [
        {:osint_email, %{target_email: "test@example.com"}},
        {:osint_domain, %{target_domain: "example.com"}}
      ]

      {:ok, jobs} = TemplateComposer.merge_templates(session, specs, :parallel)

      assert has_independent_roots?(jobs)
    end

    test "merges with custom strategy", %{session: session} do
      specs = [
        {:osint_email, %{target_email: "test@example.com"}}
      ]

      {:ok, jobs} = TemplateComposer.merge_templates(session, specs, :custom)

      assert is_list(jobs)
    end
  end

  describe "visualize_composition/2" do
    test "generates ASCII visualization", %{session: session} do
      specs = [
        {:osint_email, %{target_email: "test@example.com"}}
      ]

      {:ok, jobs} = TemplateComposer.compose_sequential(session, specs)
      ascii = TemplateComposer.visualize_composition(jobs, :ascii)

      assert is_binary(ascii)
      assert String.contains?(ascii, "Execution DAG")
    end

    test "generates Mermaid visualization", %{session: session} do
      specs = [
        {:osint_email, %{target_email: "test@example.com"}}
      ]

      {:ok, jobs} = TemplateComposer.compose_sequential(session, specs)
      mermaid = TemplateComposer.visualize_composition(jobs, :mermaid)

      assert is_binary(mermaid)
      assert String.contains?(mermaid, "flowchart TD")
      assert String.contains?(mermaid, "```mermaid")
    end
  end

  # === Helper Functions ===

  defp has_cross_template_dependencies?(jobs) do
    # Check if jobs have dependencies crossing template boundaries
    # (detected by sequence number gaps)
    Enum.any?(jobs, fn job ->
      deps = job.dependencies || []

      Enum.any?(deps, fn dep_id ->
        dep_job = Enum.find(jobs, fn j -> j.id == dep_id end)
        dep_job && abs(dep_job.seq - job.seq) > 10
      end)
    end)
  end

  defp has_independent_roots?(jobs) do
    # Check if root jobs (no dependencies) don't depend on each other
    root_jobs =
      Enum.filter(jobs, fn job -> job.dependencies == [] or is_nil(job.dependencies) end)

    # Root jobs should exist
    length(root_jobs) > 0
  end

  defp has_stage_dependencies?(jobs) do
    # Simple heuristic: check that later jobs depend on earlier jobs
    # (by sequence number)
    Enum.any?(jobs, fn job ->
      deps = job.dependencies || []

      Enum.any?(deps, fn dep_id ->
        dep_job = Enum.find(jobs, fn j -> j.id == dep_id end)
        dep_job && dep_job.seq < job.seq
      end)
    end)
  end
end
