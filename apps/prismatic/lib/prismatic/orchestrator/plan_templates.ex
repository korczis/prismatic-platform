defmodule Prismatic.Orchestrator.PlanTemplates do
  @moduledoc """
  Common investigation plan templates for orchestrator execution.

  Provides pre-built DAG templates for common OSINT investigation patterns,
  enabling quick initialization of complex multi-stage workflows.

  ## Features

  - **OSINT Email Investigation** - Comprehensive email intelligence gathering
  - **OSINT Domain Investigation** - Domain reconnaissance and threat analysis
  - **OSINT Company Investigation** - Business intelligence and legal checks
  - **Full Investigation** - Complete multi-stage deep investigation

  ## Usage

      # Apply email investigation template
      {:ok, jobs} = PlanTemplates.apply_template(:osint_email, session, %{
        target_email: "user@example.com",
        depth: :comprehensive
      })

      # Apply domain investigation template
      {:ok, jobs} = PlanTemplates.apply_template(:osint_domain, session, %{
        target_domain: "suspicious-site.com",
        include_subdomains: true
      })

      # Apply company investigation template
      {:ok, jobs} = PlanTemplates.apply_template(:osint_company, session, %{
        ico: "12345678",
        country: "CZ"
      })

      # Apply full investigation template
      {:ok, jobs} = PlanTemplates.apply_template(:full_investigation, session, %{
        target: "john.doe@example.com",
        investigation_type: :person,
        depth: :deep
      })

  ## Available Templates

  - `:osint_email` - Email investigation (5 jobs, 3 stages)
  - `:osint_domain` - Domain investigation (6 jobs, 3 stages)
  - `:osint_company` - Company investigation (7 jobs, 4 stages)
  - `:full_investigation` - Full investigation (10 jobs, 5 stages)

  ## Template Discovery

      # List all available templates
      templates = PlanTemplates.list_templates()

      # Get template metadata
      {:ok, metadata} = PlanTemplates.get_template_metadata(:osint_email)

      # Get template parameters
      {:ok, params} = PlanTemplates.get_template_parameters(:osint_email)
  """

  alias Prismatic.Orchestrator.{Job, Session}

  @type template_name ::
          :osint_email
          | :osint_domain
          | :osint_company
          | :full_investigation

  @type template_metadata :: %{
          name: atom(),
          description: String.t(),
          job_count: non_neg_integer(),
          stage_count: non_neg_integer(),
          estimated_duration_ms: non_neg_integer(),
          required_params: [atom()],
          optional_params: [atom()]
        }

  @templates %{
    osint_email: %{
      description: "Comprehensive email intelligence gathering",
      job_count: 5,
      stage_count: 3,
      estimated_duration_ms: 45_000,
      required_params: [:target_email],
      optional_params: [:depth, :include_breaches, :include_social]
    },
    osint_domain: %{
      description: "Domain reconnaissance and threat analysis",
      job_count: 6,
      stage_count: 3,
      estimated_duration_ms: 60_000,
      required_params: [:target_domain],
      optional_params: [:include_subdomains, :depth, :check_certificates]
    },
    osint_company: %{
      description: "Business intelligence and legal checks",
      job_count: 7,
      stage_count: 4,
      estimated_duration_ms: 90_000,
      required_params: [:ico],
      optional_params: [:country, :depth, :include_ownership, :include_legal]
    },
    full_investigation: %{
      description: "Complete multi-stage deep investigation",
      job_count: 10,
      stage_count: 5,
      estimated_duration_ms: 180_000,
      required_params: [:target, :investigation_type],
      optional_params: [:depth, :sources, :priority]
    }
  }

  @doc """
  Apply a plan template to create a job DAG.

  ## Parameters

  - `template` - Template name (see template_name())
  - `session` - Session struct
  - `params` - Template parameters map

  ## Returns

  `{:ok, [Job.t()]}` - List of jobs forming the DAG
  `{:error, reason}` - Template not found or invalid parameters

  ## Examples

      iex> session = Session.new(%{type: "osint"}, %{}, %{})
      iex> {:ok, jobs} = PlanTemplates.apply_template(:osint_email, session, %{
      ...>   target_email: "test@example.com"
      ...> })
      iex> length(jobs)
      5
      iex> Enum.all?(jobs, &(&1.session_id == session.id))
      true

      iex> session = Session.new(%{type: "osint"}, %{}, %{})
      iex> {:error, reason} = PlanTemplates.apply_template(:invalid_template, session, %{})
      iex> reason
      :template_not_found

      iex> session = Session.new(%{type: "osint"}, %{}, %{})
      iex> {:error, reason} = PlanTemplates.apply_template(:osint_email, session, %{})
      iex> reason
      {:missing_required_params, [:target_email]}
  """
  @spec apply_template(template_name(), Session.t(), map()) ::
          {:ok, [Job.t()]} | {:error, term()}
  def apply_template(template, %Session{} = session, params) when is_map(params) do
    with {:ok, _metadata} <- validate_template(template),
         :ok <- validate_params(template, params) do
      jobs = build_template_jobs(template, session, params)
      {:ok, jobs}
    end
  end

  @doc """
  List all available templates with metadata.

  ## Returns

  List of template metadata maps.

  ## Examples

      iex> templates = PlanTemplates.list_templates()
      iex> length(templates)
      4
      iex> Enum.all?(templates, &Map.has_key?(&1, :name))
      true
      iex> Enum.all?(templates, &Map.has_key?(&1, :description))
      true
  """
  @spec list_templates() :: [template_metadata()]
  def list_templates do
    @templates
    |> Enum.map(fn {name, metadata} ->
      Map.put(metadata, :name, name)
    end)
    |> Enum.sort_by(& &1.name)
  end

  @doc """
  Get metadata for a specific template.

  ## Parameters

  - `template` - Template name

  ## Returns

  `{:ok, metadata}` - Template metadata
  `{:error, :template_not_found}` - Invalid template name

  ## Examples

      iex> {:ok, metadata} = PlanTemplates.get_template_metadata(:osint_email)
      iex> metadata.job_count
      5
      iex> metadata.stage_count
      3

      iex> {:error, reason} = PlanTemplates.get_template_metadata(:invalid)
      iex> reason
      :template_not_found
  """
  @spec get_template_metadata(template_name()) ::
          {:ok, template_metadata()} | {:error, :template_not_found}
  def get_template_metadata(template) when is_atom(template) do
    case Map.get(@templates, template) do
      nil -> {:error, :template_not_found}
      metadata -> {:ok, Map.put(metadata, :name, template)}
    end
  end

  @doc """
  Get template parameters documentation.

  ## Parameters

  - `template` - Template name

  ## Returns

  `{:ok, params_doc}` - Parameter documentation
  `{:error, :template_not_found}` - Invalid template name

  ## Examples

      iex> {:ok, params} = PlanTemplates.get_template_parameters(:osint_email)
      iex> Map.has_key?(params, :required)
      true
      iex> Map.has_key?(params, :optional)
      true
      iex> params.required
      [:target_email]
  """
  @spec get_template_parameters(template_name()) ::
          {:ok, %{required: [atom()], optional: [atom()]}}
          | {:error, :template_not_found}
  def get_template_parameters(template) when is_atom(template) do
    case Map.get(@templates, template) do
      nil ->
        {:error, :template_not_found}

      metadata ->
        {:ok,
         %{
           required: metadata.required_params,
           optional: metadata.optional_params
         }}
    end
  end

  # === Private Implementation ===

  @spec validate_template(template_name()) ::
          {:ok, template_metadata()} | {:error, :template_not_found}
  defp validate_template(template) do
    get_template_metadata(template)
  end

  @spec validate_params(template_name(), map()) ::
          :ok | {:error, {:missing_required_params, [atom()]}}
  defp validate_params(template, params) do
    {:ok, metadata} = get_template_metadata(template)
    required = metadata.required_params

    missing = Enum.filter(required, fn key -> not Map.has_key?(params, key) end)

    case missing do
      [] -> :ok
      keys -> {:error, {:missing_required_params, keys}}
    end
  end

  @spec build_template_jobs(template_name(), Session.t(), map()) :: [Job.t()]
  defp build_template_jobs(:osint_email, session, params) do
    build_osint_email_template(session, params)
  end

  defp build_template_jobs(:osint_domain, session, params) do
    build_osint_domain_template(session, params)
  end

  defp build_template_jobs(:osint_company, session, params) do
    build_osint_company_template(session, params)
  end

  defp build_template_jobs(:full_investigation, session, params) do
    build_full_investigation_template(session, params)
  end

  # === Template Builders ===

  @spec build_osint_email_template(Session.t(), map()) :: [Job.t()]
  defp build_osint_email_template(session, params) do
    depth = Map.get(params, :depth, :standard)
    include_breaches = Map.get(params, :include_breaches, true)
    include_social = Map.get(params, :include_social, true)

    base_payload = %{
      target_email: params.target_email,
      depth: depth
    }

    # Stage 1: Email Validation (no dependencies)
    job1 =
      Job.new(session.id, 1, :ir_execution, Map.put(base_payload, :task, :email_validation))

    # Stage 2: Parallel OSINT Collection (depends on validation)
    job2_payload =
      if include_breaches,
        do: Map.put(base_payload, :task, :breach_check),
        else: Map.put(base_payload, :task, :skip)

    job2 =
      Job.new(session.id, 2, :ir_execution, job2_payload, dependencies: [job1.id])

    job3_payload =
      if include_social,
        do: Map.put(base_payload, :task, :social_lookup),
        else: Map.put(base_payload, :task, :skip)

    job3 =
      Job.new(session.id, 3, :ir_execution, job3_payload, dependencies: [job1.id])

    # Stage 3: Analysis and Synthesis (depends on all collection)
    job4 =
      Job.new(session.id, 4, :ir_execution, Map.put(base_payload, :task, :risk_analysis),
        dependencies: [job2.id, job3.id]
      )

    job5 =
      Job.new(session.id, 5, :ir_execution, Map.put(base_payload, :task, :report_synthesis),
        dependencies: [job4.id]
      )

    [job1, job2, job3, job4, job5]
  end

  @spec build_osint_domain_template(Session.t(), map()) :: [Job.t()]
  defp build_osint_domain_template(session, params) do
    depth = Map.get(params, :depth, :standard)
    include_subdomains = Map.get(params, :include_subdomains, false)
    check_certificates = Map.get(params, :check_certificates, true)

    base_payload = %{
      target_domain: params.target_domain,
      depth: depth
    }

    # Stage 1: DNS Resolution (no dependencies)
    job1 =
      Job.new(session.id, 1, :ir_execution, Map.put(base_payload, :task, :dns_resolution))

    # Stage 2: Parallel Domain Intelligence
    job2 =
      Job.new(session.id, 2, :ir_execution, Map.put(base_payload, :task, :whois_lookup),
        dependencies: [job1.id]
      )

    job3_payload =
      if include_subdomains,
        do: Map.put(base_payload, :task, :subdomain_enumeration),
        else: Map.put(base_payload, :task, :skip)

    job3 =
      Job.new(session.id, 3, :ir_execution, job3_payload, dependencies: [job1.id])

    job4_payload =
      if check_certificates,
        do: Map.put(base_payload, :task, :certificate_check),
        else: Map.put(base_payload, :task, :skip)

    job4 =
      Job.new(session.id, 4, :ir_execution, job4_payload, dependencies: [job1.id])

    # Stage 3: Threat Analysis
    job5 =
      Job.new(session.id, 5, :ir_execution, Map.put(base_payload, :task, :threat_intel),
        dependencies: [job2.id, job3.id, job4.id]
      )

    # Stage 4: Report Generation
    job6 =
      Job.new(session.id, 6, :ir_execution, Map.put(base_payload, :task, :report_synthesis),
        dependencies: [job5.id]
      )

    [job1, job2, job3, job4, job5, job6]
  end

  @spec build_osint_company_template(Session.t(), map()) :: [Job.t()]
  defp build_osint_company_template(session, params) do
    depth = Map.get(params, :depth, :standard)
    country = Map.get(params, :country, "CZ")
    include_ownership = Map.get(params, :include_ownership, true)
    include_legal = Map.get(params, :include_legal, true)

    base_payload = %{
      ico: params.ico,
      country: country,
      depth: depth
    }

    # Stage 1: Business Registry Lookup
    job1 =
      Job.new(session.id, 1, :ir_execution, Map.put(base_payload, :task, :business_registry))

    # Stage 2: Parallel Intelligence Gathering
    job2_payload =
      if include_ownership,
        do: Map.put(base_payload, :task, :ownership_analysis),
        else: Map.put(base_payload, :task, :skip)

    job2 =
      Job.new(session.id, 2, :ir_execution, job2_payload, dependencies: [job1.id])

    job3_payload =
      if include_legal,
        do: Map.put(base_payload, :task, :legal_checks),
        else: Map.put(base_payload, :task, :skip)

    job3 =
      Job.new(session.id, 3, :ir_execution, job3_payload, dependencies: [job1.id])

    job4 =
      Job.new(session.id, 4, :ir_execution, Map.put(base_payload, :task, :financial_data),
        dependencies: [job1.id]
      )

    # Stage 3: Cross-Reference Analysis
    job5 =
      Job.new(session.id, 5, :ir_execution, Map.put(base_payload, :task, :cross_reference),
        dependencies: [job2.id, job3.id, job4.id]
      )

    # Stage 4: Risk Assessment and Report
    job6 =
      Job.new(session.id, 6, :ir_execution, Map.put(base_payload, :task, :risk_assessment),
        dependencies: [job5.id]
      )

    job7 =
      Job.new(session.id, 7, :ir_execution, Map.put(base_payload, :task, :report_synthesis),
        dependencies: [job6.id]
      )

    [job1, job2, job3, job4, job5, job6, job7]
  end

  @spec build_full_investigation_template(Session.t(), map()) :: [Job.t()]
  defp build_full_investigation_template(session, params) do
    depth = Map.get(params, :depth, :deep)
    sources = Map.get(params, :sources, :all)
    priority = Map.get(params, :priority, :normal)

    base_payload = %{
      target: params.target,
      investigation_type: params.investigation_type,
      depth: depth,
      sources: sources,
      priority: priority
    }

    # Stage 1: Initial Reconnaissance
    job1 =
      Job.new(session.id, 1, :ir_execution, Map.put(base_payload, :task, :initial_recon))

    # Stage 2: Parallel Deep Collection
    job2 =
      Job.new(session.id, 2, :ir_execution, Map.put(base_payload, :task, :osint_collection),
        dependencies: [job1.id],
        priority: priority
      )

    job3 =
      Job.new(session.id, 3, :ir_execution, Map.put(base_payload, :task, :social_media_intel),
        dependencies: [job1.id],
        priority: priority
      )

    job4 =
      Job.new(session.id, 4, :ir_execution, Map.put(base_payload, :task, :legal_intel),
        dependencies: [job1.id],
        priority: priority
      )

    # Stage 3: Correlation and Enrichment
    job5 =
      Job.new(session.id, 5, :ir_execution, Map.put(base_payload, :task, :data_correlation),
        dependencies: [job2.id, job3.id, job4.id]
      )

    job6 =
      Job.new(session.id, 6, :ir_execution, Map.put(base_payload, :task, :data_enrichment),
        dependencies: [job5.id]
      )

    # Stage 4: Advanced Analysis
    job7 =
      Job.new(session.id, 7, :ir_execution, Map.put(base_payload, :task, :threat_analysis),
        dependencies: [job6.id]
      )

    job8 =
      Job.new(session.id, 8, :ir_execution, Map.put(base_payload, :task, :risk_modeling),
        dependencies: [job6.id]
      )

    # Stage 5: Synthesis and Reporting
    job9 =
      Job.new(session.id, 9, :ir_execution, Map.put(base_payload, :task, :synthesis),
        dependencies: [job7.id, job8.id]
      )

    job10 =
      Job.new(session.id, 10, :ir_execution, Map.put(base_payload, :task, :final_report),
        dependencies: [job9.id]
      )

    [job1, job2, job3, job4, job5, job6, job7, job8, job9, job10]
  end
end
