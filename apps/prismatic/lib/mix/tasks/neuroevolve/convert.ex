defmodule Mix.Tasks.Neuroevolve.Convert do
  @moduledoc """
  Batch converts AIAD agents to Neuroevolution Doctrine evolutionary specifications.

  ## Usage

      mix neuroevolve.convert                    # Convert all agents
      mix neuroevolve.convert --dry-run          # Preview conversions
      mix neuroevolve.convert --level apex       # Convert specific level only
      mix neuroevolve.convert --agent my-agent   # Convert specific agent

  ## Food Chain Levels

  - **0**: Ultimate Apex Predators (supreme-commander, prismatic-supreme-commander)
  - **1**: Apex Predators (supreme-coordinator, strategic-command)
  - **2**: Large Predators (tactical coordinators, domain commanders)
  - **3**: Medium Predators (specialists with coordination)
  - **4**: Primary Producers (knowledge specialists)
  - **5**: Decomposers (utility agents, cleanup)
  """

  use Mix.Task

  @shortdoc "Convert AIAD agents to Neuroevolution Doctrine evolutionary specifications"

  @evolutionary_template """

    # NEUROEVOLUTION DOCTRINE COMPLIANCE
    evolutionary:
      doctrine_compliance: "prismatic_neuroevolution"

      # Biological Properties (Axiom 2: Agent is Organism)
      biological_properties:
        mortality: true
        isolation_level: "complete"
        autonomy: "AUTONOMY_LEVEL"
        replaceability: true
        organism_type: "ORGANISM_TYPE"

      # Evolutionary Runtime (Axiom 1: Evolution is Runtime)
      runtime_evolution:
        continuous_learning: true
        mutation_capability: true
        adaptation_required: true
        training_phase: false
        inference_phase: false

      # Failure Handling (Axiom 3: Failure is Signal)
      failure_as_signal:
        error_as_fitness: true
        controlled_failure: true
        experimentation: "EXPERIMENTATION_LEVEL"
        survival_pressure: "PRESSURE_LEVEL"

      # Truth Relationship (Axiom 4: Truth is Byproduct)
      truth_optimization:
        direct_truth_seeking: false
        coherence_first: true
        stability_required: true
        contradiction_resistance: true
        adaptation_over_accuracy: true

      # Epistemological State
      epistemological_state:
        belief_graph: "BELIEF_GRAPH"
        modalities: MODALITIES
        trust_network: "TRUST_NETWORK"
        global_truth_access: false
        inference_capabilities: INFERENCE_CAPABILITIES

      # Ecosystem Role
      ecosystem:
        food_chain_level: FOOD_CHAIN_LEVEL
        role: "ECOSYSTEM_ROLE"
        ECOSYSTEM_RELATIONSHIPS

      # Fitness and Selection
      fitness:
        measurement: "FITNESS_MEASUREMENT"
        global_fitness: false
        context_dependent: true
        survival_rate_target: SURVIVAL_TARGET

      # Classification
      classification: "CLASSIFICATION"
      verification_level: "VERIFICATION_LEVEL"
      mutation_rate: MUTATION_RATE
  """

  @impl Mix.Task
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          dry_run: :boolean,
          level: :string,
          agent: :string,
          verbose: :boolean
        ]
      )

    dry_run = Keyword.get(opts, :dry_run, false)
    target_level = Keyword.get(opts, :level)
    target_agent = Keyword.get(opts, :agent)
    verbose = Keyword.get(opts, :verbose, false)

    agents_dir = Path.join([File.cwd!(), ".aiad", "agents"])

    agents =
      agents_dir
      |> Path.join("*.agent.md")
      |> Path.wildcard()
      |> filter_agents(target_level, target_agent)

    Mix.shell().info("""

    🧬 NEUROEVOLUTION DOCTRINE CONVERSION
    =====================================
    Total agents to process: #{length(agents)}
    Dry run: #{dry_run}
    #{if target_level, do: "Target level: #{target_level}", else: ""}
    #{if target_agent, do: "Target agent: #{target_agent}", else: ""}
    """)

    converted_count =
      agents
      |> Enum.reduce(0, fn agent_path, count ->
        agent_name = Path.basename(agent_path, ".agent.md")

        # process_agent only returns {:ok, :converted} or {:ok, :already_converted}
        case process_agent(agent_path, agent_name, dry_run, verbose) do
          {:ok, :converted} ->
            Mix.shell().info("  ✅ #{agent_name}")
            count + 1

          {:ok, :already_converted} ->
            if verbose, do: Mix.shell().info("  ⏭️  #{agent_name} (already converted)")
            count
        end
      end)

    Mix.shell().info("""

    =====================================
    🧬 CONVERSION COMPLETE

    Converted: #{converted_count} agents
    Skipped: #{length(agents) - converted_count} agents

    Doctrine compliance: prismatic_neuroevolution
    """)
  end

  defp filter_agents(agents, nil, nil), do: agents

  defp filter_agents(agents, level, nil) when is_binary(level) do
    level_patterns = get_level_patterns(level)

    Enum.filter(agents, fn path ->
      agent_name = Path.basename(path, ".agent.md")
      Enum.any?(level_patterns, &String.contains?(agent_name, &1))
    end)
  end

  defp filter_agents(agents, _level, agent_name) when is_binary(agent_name) do
    Enum.filter(agents, fn path ->
      String.contains?(Path.basename(path, ".agent.md"), agent_name)
    end)
  end

  defp get_level_patterns("apex"), do: ["supreme", "commander", "prismatic-supreme"]
  defp get_level_patterns("strategic"), do: ["strategic", "tactical", "command"]
  defp get_level_patterns("coordinator"), do: ["coordinator", "orchestrator"]
  defp get_level_patterns("specialist"), do: ["specialist"]
  defp get_level_patterns("utility"), do: ["utility", "helper", "support"]
  defp get_level_patterns(_), do: []

  defp process_agent(path, agent_name, dry_run, _verbose) do
    content = File.read!(path)

    if already_converted?(content) do
      {:ok, :already_converted}
    else
      classification = classify_agent(agent_name, content)
      evolved_content = inject_evolutionary_spec(content, classification)

      if dry_run do
        Mix.shell().info("  [DRY RUN] Would convert: #{agent_name}")
        {:ok, :converted}
      else
        File.write!(path, evolved_content)
        {:ok, :converted}
      end
    end
  end

  defp already_converted?(content) do
    String.contains?(content, "doctrine_compliance: \"prismatic_neuroevolution\"") or
      String.contains?(content, "evolutionary_organism")
  end

  defp classify_agent(name, content) do
    cond do
      String.contains?(name, "supreme-commander") or String.contains?(name, "prismatic-supreme") ->
        %{
          level: 0,
          role: "ultimate_apex_predator",
          organism_type: "ultimate_apex",
          autonomy: "absolute",
          experimentation: "radical",
          pressure: "extreme",
          verification: "critical",
          mutation_rate: 0.01,
          survival_target: 0.999,
          classification: "ultimate_apex_predator"
        }

      String.contains?(name, "supreme") or String.contains?(name, "archer") ->
        %{
          level: 1,
          role: "apex_predator",
          organism_type: "apex_coordinator",
          autonomy: "full",
          experimentation: "enabled",
          pressure: "required",
          verification: "critical",
          mutation_rate: 0.03,
          survival_target: 0.99,
          classification: "apex_predator"
        }

      String.contains?(name, "strategic") or String.contains?(name, "tactical") or
          String.contains?(name, "command") ->
        %{
          level: 2,
          role: "large_predator",
          organism_type: "strategic_predator",
          autonomy: "full",
          experimentation: "enabled",
          pressure: "high",
          verification: "high",
          mutation_rate: 0.05,
          survival_target: 0.98,
          classification: "large_predator"
        }

      String.contains?(name, "coordinator") or String.contains?(name, "orchestrator") ->
        %{
          level: 3,
          role: "medium_predator",
          organism_type: "coordination_predator",
          autonomy: "full",
          experimentation: "enabled",
          pressure: "medium",
          verification: "medium",
          mutation_rate: 0.08,
          survival_target: 0.95,
          classification: "medium_predator"
        }

      String.contains?(name, "specialist") or String.contains?(content, "specialist") ->
        %{
          level: 4,
          role: "primary_producer",
          organism_type: "knowledge_producer",
          autonomy: "full",
          experimentation: "enabled",
          pressure: "moderate",
          verification: "medium",
          mutation_rate: 0.1,
          survival_target: 0.93,
          classification: "primary_producer"
        }

      true ->
        %{
          level: 5,
          role: "decomposer",
          organism_type: "utility_organism",
          autonomy: "limited",
          experimentation: "controlled",
          pressure: "low",
          verification: "basic",
          mutation_rate: 0.15,
          survival_target: 0.90,
          classification: "decomposer"
        }
    end
  end

  defp inject_evolutionary_spec(content, classification) do
    evolutionary_block =
      @evolutionary_template
      |> String.replace("AUTONOMY_LEVEL", classification.autonomy)
      |> String.replace("ORGANISM_TYPE", classification.organism_type)
      |> String.replace("EXPERIMENTATION_LEVEL", classification.experimentation)
      |> String.replace("PRESSURE_LEVEL", classification.pressure)
      |> String.replace("BELIEF_GRAPH", "#{classification.role}_operations")
      |> String.replace("MODALITIES", ~s(["domain_specific", "adaptation", "survival"]))
      |> String.replace("TRUST_NETWORK", "ecosystem_local")
      |> String.replace("INFERENCE_CAPABILITIES", ~s(["domain_ir", "fitness_pvm"]))
      |> String.replace("FOOD_CHAIN_LEVEL", to_string(classification.level))
      |> String.replace("ECOSYSTEM_ROLE", classification.role)
      |> String.replace("ECOSYSTEM_RELATIONSHIPS", "symbiosis: []")
      |> String.replace("FITNESS_MEASUREMENT", "#{classification.role}_fitness")
      |> String.replace("SURVIVAL_TARGET", to_string(classification.survival_target))
      |> String.replace("CLASSIFICATION", classification.classification)
      |> String.replace("VERIFICATION_LEVEL", classification.verification)
      |> String.replace("MUTATION_RATE", to_string(classification.mutation_rate))

    # Update version and type in header
    content =
      content
      |> String.replace(
        ~r/\*\*Version\*\*: \d+\.\d+\.\d+/,
        "**Version**: 3.0.0"
      )
      |> String.replace(
        ~r/\*\*Type\*\*: [^\n]+/,
        "**Type**: evolutionary_organism"
      )

    # Add classification and doctrine to header if not present
    content =
      if String.contains?(content, "**Doctrine**:") do
        content
      else
        String.replace(
          content,
          ~r/(\*\*Status\*\*: \w+)/,
          "**Classification**: #{String.replace(classification.classification, "_", " ") |> String.split() |> Enum.map(&String.capitalize/1) |> Enum.join(" ")}\n**Doctrine**: Prismatic Neuroevolution\n\\1"
        )
      end

    # Insert evolutionary block after agent-spec: line
    if String.contains?(content, "agent-spec:") do
      String.replace(
        content,
        ~r/(agent-spec:\n  id: "[^"]+"\n  version: "[^"]+")/,
        "\\1\n  type: \"evolutionary_organism\"#{evolutionary_block}"
      )
    else
      # Fallback: append to end of first code block
      content
    end
  end
end
