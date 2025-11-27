defmodule Prismatic.Orchestrator.EnhancedFeaturesIntegrationTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.{
    PlanTemplates,
    DAGRenderer,
    PlanValidator,
    Session
  }

  @moduletag :integration

  describe "end-to-end orchestrator enhanced features" do
    test "complete workflow: template → validation → visualization" do
      # Step 1: Create session
      session = Session.new(%{type: "osint"}, %{}, %{})

      # Step 2: Apply email investigation template
      params = %{
        target_email: "suspect@example.com",
        depth: :comprehensive,
        include_breaches: true,
        include_social: true
      }

      {:ok, jobs} = PlanTemplates.apply_template(:osint_email, session, params)

      assert length(jobs) == 5
      assert Enum.all?(jobs, &(&1.session_id == session.id))

      # Step 3: Validate the plan
      {:ok, validation} = PlanValidator.validate_plan(jobs)

      assert validation.valid == true
      assert validation.errors == []
      assert validation.feasibility == :feasible
      assert validation.resource_estimate.total_jobs == 5

      # Step 4: Generate ASCII visualization
      ascii = DAGRenderer.render_ascii(jobs)

      assert String.contains?(ascii, "Execution DAG")
      assert String.contains?(ascii, "5 jobs")

      # Step 5: Generate Mermaid diagram
      mermaid = DAGRenderer.render_mermaid(jobs, title: "Email Investigation Plan")

      assert String.contains?(mermaid, "```mermaid")
      assert String.contains?(mermaid, "flowchart TD")
      assert String.contains?(mermaid, "Email Investigation Plan")

      # Step 6: Analyze dependency chains
      {:ok, chains} = DAGRenderer.analyze_dependency_chains(jobs)

      assert length(chains) >= 1

      # Step 7: Get execution levels
      {:ok, levels} = DAGRenderer.get_execution_levels(jobs)

      assert map_size(levels) >= 2

      # Step 8: Generate validation report
      report = PlanValidator.validation_report(jobs)

      assert String.contains?(report, "VALIDATION REPORT")
      assert String.contains?(report, "✓ VALID")
      assert String.contains?(report, "FEASIBLE")
    end

    test "template discovery and documentation" do
      # List all templates
      templates = PlanTemplates.list_templates()

      assert length(templates) == 4
      assert Enum.all?(templates, &Map.has_key?(&1, :name))
      assert Enum.all?(templates, &Map.has_key?(&1, :description))

      # Get metadata for each template
      Enum.each(templates, fn template ->
        {:ok, metadata} = PlanTemplates.get_template_metadata(template.name)
        assert metadata.job_count > 0
        assert metadata.stage_count > 0
        assert is_integer(metadata.estimated_duration_ms)

        # Get parameters
        {:ok, params} = PlanTemplates.get_template_parameters(template.name)
        assert is_list(params.required)
        assert is_list(params.optional)
      end)
    end

    test "validation detects issues" do
      session = Session.new(%{type: "test"}, %{}, %{})

      # Create invalid plan with missing dependency
      job1 =
        Prismatic.Orchestrator.Job.new(
          session.id,
          1,
          :ir_execution,
          %{},
          dependencies: ["nonexistent-job"]
        )

      {:ok, validation} = PlanValidator.validate_plan([job1])

      assert validation.valid == false
      assert length(validation.errors) > 0

      error = hd(validation.errors)
      assert error.type == :missing_dependencies
      assert error.severity == :error
    end

    test "all templates produce valid plans" do
      session = Session.new(%{type: "osint"}, %{}, %{})

      # Test osint_email template
      {:ok, email_jobs} =
        PlanTemplates.apply_template(:osint_email, session, %{target_email: "test@example.com"})

      {:ok, email_validation} = PlanValidator.validate_plan(email_jobs)
      assert email_validation.valid == true

      # Test osint_domain template
      {:ok, domain_jobs} =
        PlanTemplates.apply_template(:osint_domain, session, %{target_domain: "example.com"})

      {:ok, domain_validation} = PlanValidator.validate_plan(domain_jobs)
      assert domain_validation.valid == true

      # Test osint_company template
      {:ok, company_jobs} =
        PlanTemplates.apply_template(:osint_company, session, %{ico: "12345678"})

      {:ok, company_validation} = PlanValidator.validate_plan(company_jobs)
      assert company_validation.valid == true

      # Test full_investigation template
      {:ok, full_jobs} =
        PlanTemplates.apply_template(:full_investigation, session, %{
          target: "test@example.com",
          investigation_type: :email
        })

      {:ok, full_validation} = PlanValidator.validate_plan(full_jobs)
      assert full_validation.valid == true
    end

    test "DAG visualization for complex plans" do
      session = Session.new(%{type: "osint"}, %{}, %{})

      # Use full investigation template (most complex)
      {:ok, jobs} =
        PlanTemplates.apply_template(:full_investigation, session, %{
          target: "complex@example.com",
          investigation_type: :person,
          depth: :deep
        })

      # Generate all visualization formats
      ascii = DAGRenderer.render_ascii(jobs)
      ascii_compact = DAGRenderer.render_ascii(jobs, compact: true)
      ascii_with_metadata = DAGRenderer.render_ascii(jobs, show_metadata: true)

      mermaid = DAGRenderer.render_mermaid(jobs)
      mermaid_with_metadata = DAGRenderer.render_mermaid(jobs, show_metadata: true)

      # All should render successfully
      assert String.length(ascii) > 0
      assert String.length(ascii_compact) > 0
      assert String.length(ascii_with_metadata) > 0
      assert String.length(mermaid) > 0
      assert String.length(mermaid_with_metadata) > 0

      # Compact should be shorter than full
      assert String.length(ascii_compact) < String.length(ascii)

      # With metadata should be longer
      assert String.length(ascii_with_metadata) > String.length(ascii)
      assert String.length(mermaid_with_metadata) > String.length(mermaid)
    end

    test "resource estimation accuracy" do
      session = Session.new(%{type: "test"}, %{}, %{})

      # Create plans with different characteristics
      # Sequential plan
      sequential_jobs =
        Enum.reduce(1..5, [], fn seq, acc ->
          deps = if seq == 1, do: [], else: [List.last(acc).id]

          job =
            Prismatic.Orchestrator.Job.new(session.id, seq, :ir_execution, %{},
              dependencies: deps
            )

          acc ++ [job]
        end)

      sequential_estimate = PlanValidator.estimate_resources(sequential_jobs)

      # Parallel plan
      job1 = Prismatic.Orchestrator.Job.new(session.id, 1, :ir_execution, %{})

      parallel_jobs =
        Enum.map(2..6, fn seq ->
          Prismatic.Orchestrator.Job.new(session.id, seq, :ir_execution, %{},
            dependencies: [job1.id]
          )
        end)

      parallel_estimate = PlanValidator.estimate_resources([job1 | parallel_jobs])

      # Sequential should take longer than parallel
      assert sequential_estimate.estimated_duration_ms >
               parallel_estimate.estimated_duration_ms

      # Parallel should use more CPU
      assert parallel_estimate.estimated_cpu_cores > sequential_estimate.estimated_cpu_cores

      # Parallel should have higher max parallelism
      assert parallel_estimate.max_parallel_jobs > sequential_estimate.max_parallel_jobs
    end

    test "validation report formatting" do
      session = Session.new(%{type: "osint"}, %{}, %{})

      {:ok, jobs} =
        PlanTemplates.apply_template(:osint_email, session, %{target_email: "report@example.com"})

      report = PlanValidator.validation_report(jobs)

      # Check report sections
      assert String.contains?(report, "VALIDATION REPORT")
      assert String.contains?(report, "Status:")
      assert String.contains?(report, "RESOURCE ESTIMATE:")
      assert String.contains?(report, "Duration:")
      assert String.contains?(report, "Memory:")
      assert String.contains?(report, "CPU Cores:")
      assert String.contains?(report, "FEASIBILITY:")

      # Check formatting
      lines = String.split(report, "\n")
      assert length(lines) > 10

      # Should have header and footer separators
      assert Enum.any?(lines, &String.contains?(&1, "=========="))
    end
  end
end
