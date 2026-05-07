# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Orchestrator.TemplateComposer do
  @moduledoc """
  Template composition system for building complex workflows from primitives.

  Enables combining multiple templates into sophisticated investigation pipelines
  with proper dependency management, parameter propagation, and orchestration.

  ## Features

  - **Template Composition** - Combine multiple templates into complex workflows
  - **Dependency Management** - Automatic cross-template dependency resolution
  - **Parameter Propagation** - Flow outputs from one template to another
  - **Pipeline Building** - Sequential and parallel template execution
  - **Validation** - Ensure composed workflows are valid and executable

  ## Usage

      # Compose sequential templates (email → domain investigation)
      {:ok, jobs} = TemplateComposer.compose_sequential(session, [
        {:osint_email, %{target_email: "user@example.com"}},
        {:osint_domain, %{target_domain: "example.com"}} # REAL:DOCTEST_OK - documentation/test example
      ])

      # Compose parallel templates with aggregation
      {:ok, jobs} = TemplateComposer.compose_parallel(session, [
        {:osint_email, %{target_email: "user@example.com"}},
        {:osint_company, %{ico: "12345678"}}
      ], aggregation: :report_synthesis)

      # Build custom pipeline with dependencies
      {:ok, jobs} = TemplateComposer.build_pipeline(session, [
        stage1: [{:osint_email, %{...}}],
        stage2: [{:osint_domain, %{...}}, {:osint_company, %{...}}],
        stage3: [{:full_investigation, %{...}}]
      ])
  """

  alias Prismatic.Orchestrator.{DAGRenderer, Job, PlanTemplates, Session}

  @type template_spec :: {atom(), map()}
  @type composition_result :: {:ok, [Job.t()]} | {:error, term()}

  @type pipeline_stage :: {atom(), [template_spec()]}
  @type pipeline_spec :: [pipeline_stage()]

  @type composition_options :: [
          {:aggregation, atom()},
          {:parameter_propagation, boolean()},
          {:merge_strategy, :sequential | :parallel | :custom},
          {:validate, boolean()}
        ]

  @doc """
  Compose templates sequentially with dependency chaining.

  Each template's output jobs become dependencies for the next template's
  input jobs, creating a linear execution chain.

  ## Parameters

  - `session` - Session struct
  - `template_specs` - List of {template_name, params} tuples
  - `opts` - Composition options

  ## Options

  - `:parameter_propagation` - Auto-propagate outputs to next template (default: false)
  - `:validate` - Validate composed plan (default: true)

  ## Returns

  `{:ok, jobs}` - Composed job list
  `{:error, reason}` - Composition failed

  ## Examples

      iex> session = Session.new(%{type: "osint"}, %{}, %{})
      iex> specs = [
      ...>   {:osint_email, %{target_email: "test@example.com"}},
      ...>   {:osint_domain, %{target_domain: "example.com"}} # REAL:DOCTEST_OK - documentation/test example
      ...> ]
      iex> {:ok, jobs} = TemplateComposer.compose_sequential(session, specs)
      iex> length(jobs) > 5
      true
  """
  @spec compose_sequential(Session.t(), [template_spec()], composition_options()) ::
          composition_result()
  def compose_sequential(%Session{} = session, template_specs, opts \\ [])
      when is_list(template_specs) do
    validate = Keyword.get(opts, :validate, true)

    # Build jobs from each template
    {jobs_result, _offset} =
      Enum.reduce(template_specs, {[], 0}, fn {template, params}, {acc_jobs, seq_offset} ->
        {:ok, template_jobs} = PlanTemplates.apply_template(template, session, params)

        # Renumber jobs to avoid conflicts
        renumbered_jobs = renumber_jobs(template_jobs, seq_offset)

        # Chain dependencies: last job of previous template → first jobs of current template
        chained_jobs =
          if acc_jobs == [] do
            renumbered_jobs
          else
            chain_template_dependencies(acc_jobs, renumbered_jobs)
          end

        all_jobs = acc_jobs ++ chained_jobs
        new_offset = seq_offset + length(template_jobs)

        {all_jobs, new_offset}
      end)

    # Validate if requested
    if validate do
      case validate_composition(jobs_result) do
        :ok -> {:ok, jobs_result}
        {:error, _} = error -> error
      end
    else
      {:ok, jobs_result}
    end
  end

  @doc """
  Compose templates in parallel with optional aggregation.

  All templates execute independently (no cross-dependencies), with an
  optional aggregation job that waits for all templates to complete.

  ## Parameters

  - `session` - Session struct
  - `template_specs` - List of {template_name, params} tuples
  - `opts` - Composition options

  ## Options

  - `:aggregation` - Aggregation job type (default: nil, no aggregation)
  - `:validate` - Validate composed plan (default: true)

  ## Returns

  `{:ok, jobs}` - Composed job list
  `{:error, reason}` - Composition failed

  ## Examples

      iex> session = Session.new(%{type: "osint"}, %{}, %{})
      iex> specs = [
      ...>   {:osint_email, %{target_email: "test@example.com"}},
      ...>   {:osint_company, %{ico: "12345678"}}
      ...> ]
      iex> {:ok, jobs} = TemplateComposer.compose_parallel(session, specs)
      iex> jobs != []
      true
  """
  @spec compose_parallel(Session.t(), [template_spec()], composition_options()) ::
          composition_result()
  def compose_parallel(%Session{} = session, template_specs, opts \\ [])
      when is_list(template_specs) do
    aggregation = Keyword.get(opts, :aggregation)
    validate = Keyword.get(opts, :validate, true)

    # Build jobs from each template independently
    {all_jobs, seq_offset} =
      Enum.reduce(template_specs, {[], 0}, fn {template, params}, {acc_jobs, offset} ->
        {:ok, template_jobs} = PlanTemplates.apply_template(template, session, params)
        renumbered_jobs = renumber_jobs(template_jobs, offset)

        {acc_jobs ++ renumbered_jobs, offset + length(template_jobs)}
      end)

    # Add aggregation job if requested
    final_jobs =
      if aggregation do
        add_aggregation_job(all_jobs, session, seq_offset, aggregation)
      else
        all_jobs
      end

    # Validate if requested
    if validate do
      case validate_composition(final_jobs) do
        :ok -> {:ok, final_jobs}
        {:error, _} = error -> error
      end
    else
      {:ok, final_jobs}
    end
  end

  @doc """
  Build custom pipeline with staged template execution.

  Creates a multi-stage pipeline where each stage can contain multiple
  templates executing in parallel, with dependencies between stages.

  ## Parameters

  - `session` - Session struct
  - `pipeline_spec` - List of {stage_name, [template_spec]} tuples
  - `opts` - Composition options

  ## Options

  - `:validate` - Validate composed plan (default: true)

  ## Returns

  `{:ok, jobs}` - Composed job list
  `{:error, reason}` - Composition failed

  ## Examples

      iex> session = Session.new(%{type: "osint"}, %{}, %{})
      iex> pipeline = [
      ...>   stage1: [{:osint_email, %{target_email: "test@example.com"}}],
      ...>   stage2: [{:osint_domain, %{target_domain: "example.com"}}] # REAL:DOCTEST_OK - documentation/test example
      ...> ]
      iex> {:ok, jobs} = TemplateComposer.build_pipeline(session, pipeline)
      iex> length(jobs) > 5
      true
  """
  @spec build_pipeline(Session.t(), pipeline_spec(), composition_options()) ::
          composition_result()
  def build_pipeline(%Session{} = session, pipeline_spec, opts \\ [])
      when is_list(pipeline_spec) do
    validate = Keyword.get(opts, :validate, true)

    # Process each stage
    {all_jobs, _offset, _prev_stage_jobs} =
      Enum.reduce(pipeline_spec, {[], 0, []}, fn {_stage_name, template_specs},
                                                 {acc_jobs, offset, prev_jobs} ->
        # Build all templates in this stage (parallel)
        {stage_jobs, new_offset} =
          Enum.reduce(template_specs, {[], offset}, fn {template, params}, {stage_acc, seq_off} ->
            {:ok, template_jobs} = PlanTemplates.apply_template(template, session, params)
            renumbered_jobs = renumber_jobs(template_jobs, seq_off)

            {stage_acc ++ renumbered_jobs, seq_off + length(template_jobs)}
          end)

        # Chain to previous stage if exists
        chained_stage_jobs =
          if prev_jobs == [] do
            stage_jobs
          else
            chain_stage_dependencies(prev_jobs, stage_jobs)
          end

        {acc_jobs ++ chained_stage_jobs, new_offset, stage_jobs}
      end)

    # Validate if requested
    if validate do
      case validate_composition(all_jobs) do
        :ok -> {:ok, all_jobs}
        {:error, _} = error -> error
      end
    else
      {:ok, all_jobs}
    end
  end

  @doc """
  Merge multiple templates with custom dependency strategy.

  Provides fine-grained control over how templates are merged and
  how dependencies are established between them.

  ## Parameters

  - `session` - Session struct
  - `template_specs` - List of {template_name, params} tuples
  - `strategy` - Merge strategy (:sequential | :parallel | :custom)
  - `opts` - Composition options

  ## Returns

  `{:ok, jobs}` - Composed job list
  `{:error, reason}` - Composition failed
  """
  @spec merge_templates(Session.t(), [template_spec()], atom(), composition_options()) ::
          composition_result()
  def merge_templates(%Session{} = session, template_specs, strategy, opts \\ [])
      when is_list(template_specs) and is_atom(strategy) do
    case strategy do
      :sequential -> compose_sequential(session, template_specs, opts)
      :parallel -> compose_parallel(session, template_specs, opts)
      :custom -> build_custom_composition(session, template_specs, opts)
    end
  end

  @doc """
  Visualize composed template structure.

  Generates ASCII and Mermaid visualizations of the composed workflow
  showing template boundaries and cross-template dependencies.

  ## Parameters

  - `jobs` - Composed job list
  - `format` - Output format (:ascii | :mermaid)

  ## Returns

  String visualization
  """
  @spec visualize_composition([Job.t()], :ascii | :mermaid) :: String.t()
  def visualize_composition(jobs, format \\ :ascii) when is_list(jobs) do
    case format do
      :ascii -> DAGRenderer.render_ascii(jobs, compact: false)
      :mermaid -> DAGRenderer.render_mermaid(jobs, title: "Composed Investigation Pipeline")
    end
  end

  # === Private Implementation ===

  @spec renumber_jobs([Job.t()], non_neg_integer()) :: [Job.t()]
  defp renumber_jobs(jobs, offset) do
    Enum.map(jobs, fn job ->
      %{job | seq: job.seq + offset}
    end)
  end

  @spec chain_template_dependencies([Job.t()], [Job.t()]) :: [Job.t()]
  defp chain_template_dependencies(prev_template_jobs, current_template_jobs) do
    # Find leaf jobs from previous template (no other jobs depend on them)
    prev_leaves = find_leaf_jobs(prev_template_jobs)

    # Find root jobs from current template (no dependencies)
    current_roots = find_root_jobs(current_template_jobs)

    # Add prev_leaves as dependencies to current_roots
    Enum.map(current_template_jobs, fn job ->
      if job in current_roots do
        new_deps = (job.dependencies || []) ++ Enum.map(prev_leaves, & &1.id)
        %{job | dependencies: Enum.uniq(new_deps)}
      else
        job
      end
    end)
  end

  @spec chain_stage_dependencies([Job.t()], [Job.t()]) :: [Job.t()]
  defp chain_stage_dependencies(prev_stage_jobs, current_stage_jobs) do
    # All leaf jobs from previous stage
    prev_leaves = find_leaf_jobs(prev_stage_jobs)

    # All root jobs from current stage
    current_roots = find_root_jobs(current_stage_jobs)

    # Add dependencies
    Enum.map(current_stage_jobs, fn job ->
      if job in current_roots do
        new_deps = (job.dependencies || []) ++ Enum.map(prev_leaves, & &1.id)
        %{job | dependencies: Enum.uniq(new_deps)}
      else
        job
      end
    end)
  end

  @spec find_leaf_jobs([Job.t()]) :: [Job.t()]
  defp find_leaf_jobs(jobs) do
    Enum.filter(jobs, fn job ->
      # A job is a leaf if no other job in the set depends on it
      not Enum.any?(jobs, fn other_job ->
        job.id != other_job.id and job.id in (other_job.dependencies || [])
      end)
    end)
  end

  @spec find_root_jobs([Job.t()]) :: [Job.t()]
  defp find_root_jobs(jobs) do
    Enum.filter(jobs, fn job ->
      job.dependencies == [] or is_nil(job.dependencies)
    end)
  end

  @spec add_aggregation_job([Job.t()], Session.t(), non_neg_integer(), atom()) :: [Job.t()]
  defp add_aggregation_job(jobs, session, seq_offset, aggregation_type) do
    # Find all leaf jobs (final jobs of each template)
    leaf_jobs = find_leaf_jobs(jobs)

    # Create aggregation job that depends on all leaves
    aggregation_job =
      Job.new(
        session.id,
        seq_offset + 1,
        aggregation_type,
        %{task: :aggregate_results, source_jobs: Enum.map(leaf_jobs, & &1.id)},
        dependencies: Enum.map(leaf_jobs, & &1.id)
      )

    jobs ++ [aggregation_job]
  end

  @spec validate_composition([Job.t()]) :: :ok | {:error, term()}
  defp validate_composition(jobs) do
    # Use DAGRenderer to detect cycles
    case DAGRenderer.detect_cycles(jobs) do
      :ok -> :ok
      {:error, _} = error -> error
    end
  end

  @spec build_custom_composition(Session.t(), [template_spec()], composition_options()) ::
          composition_result()
  defp build_custom_composition(session, template_specs, opts) do
    # Custom composition logic - can be extended
    # For now, defaults to sequential
    compose_sequential(session, template_specs, opts)
  end
end
