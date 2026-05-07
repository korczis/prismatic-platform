defmodule Prismatic.Orchestrator.PlanTemplatesTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.{Job, PlanTemplates, Session}

  doctest PlanTemplates

  describe "list_templates/0" do
    test "returns all available templates" do
      templates = PlanTemplates.list_templates()

      assert length(templates) == 4
      assert Enum.all?(templates, &Map.has_key?(&1, :name))
      assert Enum.all?(templates, &Map.has_key?(&1, :description))
      assert Enum.all?(templates, &Map.has_key?(&1, :job_count))
    end

    test "templates are sorted by name" do
      templates = PlanTemplates.list_templates()
      names = Enum.map(templates, & &1.name)

      assert names == Enum.sort(names)
    end
  end

  describe "get_template_metadata/1" do
    test "returns metadata for valid template" do
      {:ok, metadata} = PlanTemplates.get_template_metadata(:osint_email)

      assert metadata.name == :osint_email
      assert metadata.job_count == 5
      assert metadata.stage_count == 3
      assert is_integer(metadata.estimated_duration_ms)
      assert is_list(metadata.required_params)
      assert is_list(metadata.optional_params)
    end

    test "returns error for invalid template" do
      assert {:error, :template_not_found} = PlanTemplates.get_template_metadata(:invalid)
    end
  end

  describe "get_template_parameters/1" do
    test "returns parameter documentation" do
      {:ok, params} = PlanTemplates.get_template_parameters(:osint_email)

      assert Map.has_key?(params, :required)
      assert Map.has_key?(params, :optional)
      assert :target_email in params.required
    end

    test "returns error for invalid template" do
      assert {:error, :template_not_found} =
               PlanTemplates.get_template_parameters(:invalid)
    end
  end

  describe "apply_template/3 - osint_email" do
    setup do
      session = Session.new(%{type: "osint"}, %{}, %{})
      {:ok, session: session}
    end

    test "creates email investigation plan with required params", %{session: session} do
      params = %{target_email: "test@example.com"}

      {:ok, jobs} = PlanTemplates.apply_template(:osint_email, session, params)

      assert length(jobs) == 5
      assert Enum.all?(jobs, &(&1.session_id == session.id))
      assert Enum.all?(jobs, &(&1.type == :ir_execution))

      # Verify sequences
      sequences = Enum.map(jobs, & &1.seq) |> Enum.sort()
      assert sequences == [1, 2, 3, 4, 5]

      # Verify dependencies
      [job1, job2, job3, job4, job5] = jobs

      assert job1.dependencies == []
      assert job2.id in job2.dependencies or job1.id in job2.dependencies
      assert job3.id in job3.dependencies or job1.id in job3.dependencies
      assert length(job4.dependencies) == 2
      assert length(job5.dependencies) == 1
    end

    test "includes optional breach check when enabled", %{session: session} do
      params = %{target_email: "test@example.com", include_breaches: true}

      {:ok, jobs} = PlanTemplates.apply_template(:osint_email, session, params)

      breach_job =
        Enum.find(jobs, fn job ->
          get_in(job.payload, [:task]) == :breach_check
        end)

      assert breach_job != nil
    end

    test "includes optional social lookup when enabled", %{session: session} do
      params = %{target_email: "test@example.com", include_social: true}

      {:ok, jobs} = PlanTemplates.apply_template(:osint_email, session, params)

      social_job =
        Enum.find(jobs, fn job ->
          get_in(job.payload, [:task]) == :social_lookup
        end)

      assert social_job != nil
    end

    test "fails with missing required params", %{session: session} do
      params = %{}

      assert {:error, {:missing_required_params, [:target_email]}} =
               PlanTemplates.apply_template(:osint_email, session, params)
    end
  end

  describe "apply_template/3 - osint_domain" do
    setup do
      session = Session.new(%{type: "osint"}, %{}, %{})
      {:ok, session: session}
    end

    test "creates domain investigation plan", %{session: session} do
      params = %{target_domain: "example.com"}

      {:ok, jobs} = PlanTemplates.apply_template(:osint_domain, session, params)

      assert length(jobs) == 6
      assert Enum.all?(jobs, &(&1.session_id == session.id))

      # Verify has DNS resolution as first job
      [first_job | _] = jobs
      assert get_in(first_job.payload, [:task]) == :dns_resolution
    end

    test "includes subdomain enumeration when requested", %{session: session} do
      params = %{target_domain: "example.com", include_subdomains: true}

      {:ok, jobs} = PlanTemplates.apply_template(:osint_domain, session, params)

      subdomain_job =
        Enum.find(jobs, fn job ->
          get_in(job.payload, [:task]) == :subdomain_enumeration
        end)

      assert subdomain_job != nil
    end
  end

  describe "apply_template/3 - osint_company" do
    setup do
      session = Session.new(%{type: "osint"}, %{}, %{})
      {:ok, session: session}
    end

    test "creates company investigation plan", %{session: session} do
      params = %{ico: "12345678"}

      {:ok, jobs} = PlanTemplates.apply_template(:osint_company, session, params)

      assert length(jobs) == 7
      assert Enum.all?(jobs, &(&1.session_id == session.id))

      # Verify has business registry as first job
      [first_job | _] = jobs
      assert get_in(first_job.payload, [:task]) == :business_registry
    end

    test "includes ownership analysis when requested", %{session: session} do
      params = %{ico: "12345678", include_ownership: true}

      {:ok, jobs} = PlanTemplates.apply_template(:osint_company, session, params)

      ownership_job =
        Enum.find(jobs, fn job ->
          get_in(job.payload, [:task]) == :ownership_analysis
        end)

      assert ownership_job != nil
    end

    test "includes legal checks when requested", %{session: session} do
      params = %{ico: "12345678", include_legal: true}

      {:ok, jobs} = PlanTemplates.apply_template(:osint_company, session, params)

      legal_job =
        Enum.find(jobs, fn job ->
          get_in(job.payload, [:task]) == :legal_checks
        end)

      assert legal_job != nil
    end
  end

  describe "apply_template/3 - full_investigation" do
    setup do
      session = Session.new(%{type: "osint"}, %{}, %{})
      {:ok, session: session}
    end

    test "creates comprehensive investigation plan", %{session: session} do
      params = %{
        target: "john.doe@example.com",
        investigation_type: :person
      }

      {:ok, jobs} = PlanTemplates.apply_template(:full_investigation, session, params)

      assert length(jobs) == 10
      assert Enum.all?(jobs, &(&1.session_id == session.id))

      # Verify job sequences
      sequences = Enum.map(jobs, & &1.seq) |> Enum.sort()
      assert sequences == Enum.to_list(1..10)
    end

    test "respects priority setting", %{session: session} do
      params = %{
        target: "test@example.com",
        investigation_type: :email,
        priority: :high
      }

      {:ok, jobs} = PlanTemplates.apply_template(:full_investigation, session, params)

      # Check that high-priority jobs have correct priority
      high_priority_jobs =
        Enum.filter(jobs, fn job ->
          job.priority == :high
        end)

      assert length(high_priority_jobs) >= 3
    end

    test "fails with missing required params", %{session: session} do
      params = %{target: "test@example.com"}

      assert {:error, {:missing_required_params, [:investigation_type]}} =
               PlanTemplates.apply_template(:full_investigation, session, params)
    end
  end

  describe "template validation" do
    test "validates template existence" do
      session = Session.new(%{type: "test"}, %{}, %{})

      assert {:error, :template_not_found} =
               PlanTemplates.apply_template(:nonexistent, session, %{})
    end

    test "validates required parameters" do
      session = Session.new(%{type: "test"}, %{}, %{})

      # osint_email requires target_email
      assert {:error, {:missing_required_params, [:target_email]}} =
               PlanTemplates.apply_template(:osint_email, session, %{})

      # osint_domain requires target_domain
      assert {:error, {:missing_required_params, [:target_domain]}} =
               PlanTemplates.apply_template(:osint_domain, session, %{})

      # osint_company requires ico
      assert {:error, {:missing_required_params, [:ico]}} =
               PlanTemplates.apply_template(:osint_company, session, %{})

      # full_investigation requires target and investigation_type
      assert {:error, {:missing_required_params, params}} =
               PlanTemplates.apply_template(:full_investigation, session, %{})

      assert :target in params
      assert :investigation_type in params
    end
  end

  describe "job structure validation" do
    setup do
      session = Session.new(%{type: "osint"}, %{}, %{})
      {:ok, session: session}
    end

    test "all jobs have valid structure", %{session: session} do
      params = %{target_email: "test@example.com"}
      {:ok, jobs} = PlanTemplates.apply_template(:osint_email, session, params)

      Enum.each(jobs, fn job ->
        assert :ok = Job.validate(job)
      end)
    end

    test "all jobs have correct payload structure", %{session: session} do
      params = %{target_email: "test@example.com"}
      {:ok, jobs} = PlanTemplates.apply_template(:osint_email, session, params)

      Enum.each(jobs, fn job ->
        assert is_map(job.payload)
        assert Map.has_key?(job.payload, :task)
      end)
    end
  end
end
