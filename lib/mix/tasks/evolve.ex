defmodule Mix.Tasks.Evolve do
  @moduledoc """
  AIAD Ecosystem Evolution Command System

  Revolutionary command providing continuous, intelligent evolution of the entire
  AIAD (.claude/) ecosystem through graph-diff analysis, cross-domain mycelial
  propagation, genetic optimization, and zero-regression quality enforcement.

  ## Usage

      mix evolve <phase> [--scope <scope>] [--intensity <level>] [options]

  ## Phases

  - `plan` - Ecosystem graph analysis and planning
  - `validate` - Sandbox execution with quality gates
  - `apply` - Staged evolution with rollback safety
  - `verify` - Post-evolution KPI validation
  - `report` - Evidence documentation and context update

  ## Examples

      mix evolve plan --scope all --analysis-depth comprehensive
      mix evolve validate --scope commands --gates zero-tolerance
      mix evolve apply --scope workflows --staged --rollback-ready
      mix evolve verify --scope all --kpi --regression-check
      mix evolve report --scope all --evidence --compliance

  Authority: SUPREME | Classification: EVOLUTIONARY
  """

  use Mix.Task
  alias Prismatic.Evolution.{Applicator, Orchestrator, Planner, Reporter, Validator, Verifier}

  @shortdoc "AIAD Ecosystem Evolution System"

  @switches [
    scope: :string,
    intensity: :string,
    session_id: :string,
    analysis_depth: :string,
    gates: :string,
    staged: :boolean,
    rollback_ready: :boolean,
    kpi: :boolean,
    regression_check: :boolean,
    evidence: :boolean,
    compliance: :boolean,
    mycelial: :boolean,
    genetic: :boolean,
    sandbox: :boolean
  ]

  @aliases [
    s: :scope,
    i: :intensity,
    g: :gates,
    k: :kpi,
    r: :regression_check,
    e: :evidence,
    c: :compliance,
    m: :mycelial,
    x: :genetic
  ]

  def run(args) do
    {opts, args, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    case args do
      [] ->
        show_help()

      [phase | _] ->
        execute_phase(phase, opts)
    end
  end

  defp execute_phase(phase, opts) do
    session_id = opts[:session_id] || generate_session_id()
    scope = safe_scope_atom(opts[:scope] || "all")
    intensity = safe_intensity_atom(opts[:intensity] || "moderate")

    Mix.shell().info("🚀 Evolution Phase: #{phase} (scope: #{scope}, intensity: #{intensity})")
    Mix.shell().info("📋 Session ID: #{session_id}")

    start_dependencies()

    case phase do
      "plan" ->
        Planner.execute(scope, intensity, session_id, opts)

      "validate" ->
        Validator.execute(scope, intensity, session_id, opts)

      "apply" ->
        Applicator.execute(scope, intensity, session_id, opts)

      "verify" ->
        Verifier.execute(scope, intensity, session_id, opts)

      "report" ->
        Reporter.execute(scope, intensity, session_id, opts)

      "full" ->
        Orchestrator.execute_full_cycle(scope, intensity, session_id, opts)

      unknown ->
        Mix.shell().error("❌ Unknown evolution phase: #{unknown}")
        show_help()
    end
  rescue
    error ->
      Mix.shell().error("💥 Evolution Error: #{inspect(error)}")
      System.halt(1)
  end

  defp start_dependencies do
    Application.ensure_all_started(:logger)
    Application.ensure_all_started(:telemetry)
    Application.ensure_all_started(:jason)
    Application.ensure_all_started(:prismatic)
  end

  defp generate_session_id do
    "evolution_#{DateTime.utc_now() |> DateTime.to_unix()}"
  end

  defp show_help do
    Mix.shell().info("""
    🚀 Evolution Command - AIAD Ecosystem Evolution System

    USAGE:
        mix evolve <phase> [options]

    PHASES:
        plan      - Ecosystem graph analysis and planning
        validate  - Sandbox execution with quality gates
        apply     - Staged evolution with rollback safety
        verify    - Post-evolution KPI validation
        report    - Evidence documentation and context update
        full      - Complete evolution cycle (all phases)

    OPTIONS:
        --scope <scope>           Evolution scope (all, commands, agents, workflows, etc.)
        --intensity <level>       Evolution intensity (conservative, moderate, aggressive)
        --session-id <id>         Custom session identifier
        --analysis-depth <level>  Graph analysis depth (surface, deep, comprehensive)
        --gates <gate-set>        Quality gate set (standard, strict, zero-tolerance)
        --staged                  Enable staged deployment
        --rollback-ready          Prepare automatic rollback triggers
        --kpi                     Include KPI validation
        --regression-check        Enable regression analysis
        --evidence                Generate evidence documentation
        --compliance              Include compliance verification
        --mycelial                Enable mycelial propagation
        --genetic                 Enable genetic operations

    SCOPE OPTIONS:
        all, commands, agents, workflows, mcp, docs, ui, tests
        osint, nabla, catch, societies, mycelial, genetic, emergence

    EXAMPLES:
        mix evolve plan --scope all --analysis-depth comprehensive
        mix evolve validate --scope commands --gates zero-tolerance
        mix evolve full --scope all --intensity moderate --mycelial --genetic

    Authority: SUPREME | Domain: AIAD Ecosystem Evolution
    """)
  end

  # Safe atom conversion with whitelist
  defp safe_scope_atom(scope) when scope in ["all", "commands", "agents", "workflows", "mcp", "docs", "ui", "tests"], do: String.to_existing_atom(scope)
  defp safe_scope_atom(_), do: :all

  defp safe_intensity_atom(intensity) when intensity in ["conservative", "moderate", "aggressive"], do: String.to_existing_atom(intensity)
  defp safe_intensity_atom(_), do: :moderate
end
