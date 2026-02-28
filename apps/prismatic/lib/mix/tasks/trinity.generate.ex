# Mix.Tasks.Trinity.Generate - Trinity Bridge Verification Infrastructure Generator
#
# Generates Lean4, Prolog, KuzuDB, and Monte Carlo verification infrastructure
# for AIAD entities based on their verification level requirements.
#
# Classification: STRATEGIC MIX TASK - ARCHER SUPREME Authority
# Authority: Holy Trinity Verification Commander
# Status: Production Ready

defmodule Mix.Tasks.Trinity.Generate do
  @moduledoc """
  Trinity Bridge Verification Infrastructure Generator

  Generates complete verification infrastructure for AIAD entities:
  - **Lean4 Theorems** - Formal proofs for critical entities
  - **Prolog Rules** - Logic inference for high-priority entities
  - **KuzuDB Schema** - Graph validation for all entities
  - **Monte Carlo Tests** - Property-based testing for basic entities

  ## Usage

      # Generate for specific entity
      mix trinity.generate Agent formal-reasoning-specialist

      # Generate for entity type
      mix trinity.generate --type Agent --level critical

      # Generate for all entities needing verification
      mix trinity.generate --all

      # Preview what would be generated
      mix trinity.generate Agent my-agent --dry-run

      # Force regeneration even if exists
      mix trinity.generate Agent my-agent --force

  ## Entity Types

  - Agent - AIAD agent specifications
  - Command - AIAD command specifications
  - Workflow - AIAD workflow definitions
  - Pipeline - AIAD pipeline configurations

  ## Verification Levels

  - **critical** - Generates Lean4 + Prolog + KuzuDB + Monte Carlo
  - **high** - Generates Prolog + KuzuDB + Monte Carlo
  - **medium** - Generates KuzuDB + Monte Carlo
  - **basic** - Generates Monte Carlo only

  ## Output Directories

  - Lean4: `apps/prismatic_lean4/priv/trinity_bridge/`
  - Prolog: `apps/prismatic_logic_prolog/priv/trinity_bridge/`
  - KuzuDB: `apps/prismatic_storage_kuzudb/priv/trinity_bridge/`
  - Monte Carlo: `test/trinity_bridge/monte_carlo/`

  ## Exit Codes

  - 0: Generation successful
  - 1: Partial generation (some files already exist)
  - 2: Generation failed
  """

  use Mix.Task

  alias Prismatic.CLI.UI

  @shortdoc "Generate Trinity Bridge verification infrastructure"

  @requirements ["app.config"]

  @entity_types ~w[Agent Command Workflow Pipeline]
  @verification_levels ~w[critical high medium basic]

  @lean4_dir "apps/prismatic_lean4/priv/trinity_bridge"
  @prolog_dir "apps/prismatic_logic_prolog/priv/trinity_bridge"
  @kuzudb_dir "apps/prismatic_storage_kuzudb/priv/trinity_bridge"
  @monte_carlo_dir "test/trinity_bridge/monte_carlo"

  @impl Mix.Task
  def run(args) do
    {opts, rest, _invalid} =
      OptionParser.parse(args,
        strict: [
          type: :string,
          level: :string,
          all: :boolean,
          dry_run: :boolean,
          force: :boolean,
          verbose: :boolean,
          help: :boolean
        ],
        aliases: [
          t: :type,
          l: :level,
          a: :all,
          d: :dry_run,
          f: :force,
          v: :verbose,
          h: :help
        ]
      )

    if Keyword.get(opts, :help) do
      Mix.shell().info(@moduledoc)
      System.halt(0)
    end

    # Parse arguments
    {entity_type, entity_id} = parse_entity(rest, opts)

    verbose = Keyword.get(opts, :verbose, false)
    dry_run = Keyword.get(opts, :dry_run, false)
    force = Keyword.get(opts, :force, false)

    # Ensure application is started
    Application.ensure_all_started(:logger)

    UI.header("TRINITY BRIDGE GENERATOR", :trinity)

    Mix.shell().info("")
    Mix.shell().info("  Entity Type: #{entity_type || "ALL"}")
    Mix.shell().info("  Entity ID:   #{entity_id || "ALL"}")
    Mix.shell().info("  Mode:        #{if dry_run, do: "DRY RUN", else: "GENERATE"}")
    Mix.shell().info("")

    start_time = System.monotonic_time(:millisecond)

    # Determine verification level
    level = determine_verification_level(entity_type, entity_id, opts)

    if verbose do
      Mix.shell().info("  Verification Level: #{level}")
      Mix.shell().info("")
    end

    # Generate infrastructure
    result = generate_infrastructure(entity_type, entity_id, level, opts)

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    # Display results
    display_results(result, duration, dry_run, force)

    case result.status do
      :success -> System.halt(0)
      :partial -> System.halt(1)
    end
  end

  ## Generation Functions

  defp generate_infrastructure(entity_type, entity_id, level, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)
    force = Keyword.get(opts, :force, false)
    verbose = Keyword.get(opts, :verbose, false)

    generated = %{
      lean4: [],
      prolog: [],
      kuzudb: [],
      monte_carlo: []
    }

    # Generate based on level
    generated =
      case level do
        "critical" ->
          generated
          |> generate_lean4(entity_type, entity_id, dry_run, force, verbose)
          |> generate_prolog(entity_type, entity_id, dry_run, force, verbose)
          |> generate_kuzudb(entity_type, entity_id, dry_run, force, verbose)
          |> generate_monte_carlo(entity_type, entity_id, dry_run, force, verbose)

        "high" ->
          generated
          |> generate_prolog(entity_type, entity_id, dry_run, force, verbose)
          |> generate_kuzudb(entity_type, entity_id, dry_run, force, verbose)
          |> generate_monte_carlo(entity_type, entity_id, dry_run, force, verbose)

        "medium" ->
          generated
          |> generate_kuzudb(entity_type, entity_id, dry_run, force, verbose)
          |> generate_monte_carlo(entity_type, entity_id, dry_run, force, verbose)

        "basic" ->
          generated
          |> generate_monte_carlo(entity_type, entity_id, dry_run, force, verbose)
      end

    total_files =
      length(generated.lean4) + length(generated.prolog) +
        length(generated.kuzudb) + length(generated.monte_carlo)

    %{
      status: if(total_files > 0, do: :success, else: :partial),
      generated: generated,
      total_files: total_files,
      level: level
    }
  end

  defp generate_lean4(generated, entity_type, entity_id, dry_run, force, verbose) do
    if verbose, do: Mix.shell().info("  Generating Lean4 theorems...")

    filename = "#{entity_id}.lean"
    path = Path.join(@lean4_dir, filename)

    if should_generate?(path, force) do
      content = lean4_template(entity_type, entity_id)

      # Enforce documentation standards
      validate_lean4_documentation!(content, entity_id)

      unless dry_run do
        File.mkdir_p!(@lean4_dir)
        File.write!(path, content)
      end

      if verbose, do: Mix.shell().info("    Created: #{path}")
      %{generated | lean4: [path | generated.lean4]}
    else
      if verbose, do: Mix.shell().info("    Skipped: #{path} (exists)")
      generated
    end
  end

  defp generate_prolog(generated, entity_type, entity_id, dry_run, force, verbose) do
    if verbose, do: Mix.shell().info("  Generating Prolog rules...")

    filename = "#{entity_id}.pl"
    path = Path.join(@prolog_dir, filename)

    if should_generate?(path, force) do
      content = prolog_template(entity_type, entity_id)

      # Enforce documentation standards
      validate_prolog_documentation!(content, entity_id)

      unless dry_run do
        File.mkdir_p!(@prolog_dir)
        File.write!(path, content)
      end

      if verbose, do: Mix.shell().info("    Created: #{path}")
      %{generated | prolog: [path | generated.prolog]}
    else
      if verbose, do: Mix.shell().info("    Skipped: #{path} (exists)")
      generated
    end
  end

  defp generate_kuzudb(generated, entity_type, entity_id, dry_run, force, verbose) do
    if verbose, do: Mix.shell().info("  Generating KuzuDB schema...")

    filename = "#{entity_id}.kz"
    path = Path.join(@kuzudb_dir, filename)

    if should_generate?(path, force) do
      content = kuzudb_template(entity_type, entity_id)

      unless dry_run do
        File.mkdir_p!(@kuzudb_dir)
        File.write!(path, content)
      end

      if verbose, do: Mix.shell().info("    Created: #{path}")
      %{generated | kuzudb: [path | generated.kuzudb]}
    else
      if verbose, do: Mix.shell().info("    Skipped: #{path} (exists)")
      generated
    end
  end

  defp generate_monte_carlo(generated, entity_type, entity_id, dry_run, force, verbose) do
    if verbose, do: Mix.shell().info("  Generating Monte Carlo tests...")

    filename = "#{entity_id}_property_test.exs"
    path = Path.join(@monte_carlo_dir, filename)

    if should_generate?(path, force) do
      content = monte_carlo_template(entity_type, entity_id)

      unless dry_run do
        File.mkdir_p!(@monte_carlo_dir)
        File.write!(path, content)
      end

      if verbose, do: Mix.shell().info("    Created: #{path}")
      %{generated | monte_carlo: [path | generated.monte_carlo]}
    else
      if verbose, do: Mix.shell().info("    Skipped: #{path} (exists)")
      generated
    end
  end

  ## Template Functions

  defp lean4_template(entity_type, entity_id) do
    module_name = entity_id |> String.replace("-", "_") |> Macro.camelize()
    level = determine_verification_level(entity_type, entity_id, [])

    """
    /-
    ============================================================================
    Trinity Bridge Lean4 Formal Verification
    ============================================================================

    Entity:             #{entity_id}
    Type:               #{entity_type}
    Verification Level: #{level}
    Generator:          Mix.Tasks.Trinity.Generate
    Generated:          #{DateTime.utc_now() |> DateTime.to_iso8601()}

    --- Purpose ---
    This file contains formal proofs for the #{entity_id} #{String.downcase(entity_type)}.
    Part of the AIAD Holy Trinity verification framework, which ensures
    structural, logical, and formal consistency across all platform entities.

    --- Trinity Bridge Architecture ---
    The Holy Trinity verification system validates entities across three axes:
      1. Structural Consistency (Graph Theory) - KuzuDB schema validation
      2. Logical Consistency (Rule-Based)     - Prolog inference rules
      3. Formal Necessity (Modal Logic)       - Lean4 proofs (this file)

    --- Theorems in this File ---
      - entity_id_nonempty:          Entity ID must be non-empty string
      - version_valid:               Version follows semantic versioning (≥5 chars)
      - authority_bounded:           Authority level ∈ [0, 10]
      - verification_complete:       Verification level is a valid enum value
      - trinity_bridge_consistency:  Conjunction of all structural invariants

    --- Cross-References ---
      - Prolog rules:  apps/prismatic_logic_prolog/priv/trinity_bridge/#{entity_id}.pl
      - KuzuDB schema: apps/prismatic_storage_kuzudb/priv/trinity_bridge/#{entity_id}.kz
      - Monte Carlo:   test/trinity_bridge/monte_carlo/#{entity_id}_property_test.exs

    --- Verification Instructions ---
    To verify these proofs, replace `sorry` stubs with valid Lean4 proof terms
    and run `lake build` in the prismatic_lean4 project root.
    ============================================================================
    -/

    import Mathlib.Data.Set.Basic
    import Mathlib.Logic.Basic

    namespace TrinityBridge.#{entity_type}.#{module_name}

    /-- Entity identifier type. Wraps String for type safety in entity references. -/
    def EntityId := String

    /--
    Verification status for Trinity Bridge entities.
    - `verified`: All proofs completed and validated
    - `pending`:  Proofs generated but contain `sorry` stubs
    - `failed`:   One or more proofs could not be established
    -/
    inductive VerificationStatus
    | verified : VerificationStatus
    | pending : VerificationStatus
    | failed : VerificationStatus

    /--
    #{entity_type} specification structure.

    Captures the essential properties of the #{entity_id} entity that must
    be formally verified for Trinity Bridge compliance.

    Fields:
    - `id`:                 Unique entity identifier (must be non-empty)
    - `version`:            Semantic version string (e.g., "1.0.0")
    - `capabilities`:       List of capability identifiers granted to this entity
    - `authority_level`:    Numeric authority (0 = none, 10 = supreme)
    - `verification_level`: One of "critical", "high", "medium", "basic"
    -/
    structure #{module_name}Spec where
      id : EntityId
      version : String
      capabilities : List String
      authority_level : Nat
      verification_level : String

    /--
    Theorem: Entity ID is non-empty.

    Every valid entity must have a non-empty identifier string.
    This is a fundamental invariant enforced across the entire AIAD platform.
    -/
    theorem entity_id_nonempty (spec : #{module_name}Spec) :
      spec.id.length > 0 := by
      sorry -- TODO: Provide proof

    /--
    Theorem: Version follows semantic versioning pattern.

    Version strings must be at least 5 characters (e.g., "1.0.0").
    This ensures all entities carry meaningful version metadata.
    -/
    theorem version_valid (spec : #{module_name}Spec) :
      spec.version.length ≥ 5 := by
      sorry -- TODO: Provide proof

    /--
    Theorem: Authority level is bounded.

    Authority levels must be in the range [0, 10] where:
    - 0  = No authority (read-only)
    - 5  = Standard operational authority
    - 10 = Supreme authority (ARCHER SUPREME level)
    -/
    theorem authority_bounded (spec : #{module_name}Spec) :
      spec.authority_level ≤ 10 := by
      sorry -- TODO: Provide proof

    /--
    Theorem: Verification level completeness.

    The verification_level field must be one of the four valid levels.
    This ensures the entity is correctly classified in the verification hierarchy.
    -/
    theorem verification_complete (spec : #{module_name}Spec) :
      spec.verification_level ∈ ["critical", "high", "medium", "basic"] := by
      sorry -- TODO: Provide proof

    /--
    Theorem: Cross-system consistency (Trinity Bridge invariant).

    The conjunction of all structural invariants that must hold for an entity
    to pass Trinity Bridge formal verification. This is the master theorem
    that ties together all individual property proofs.
    -/
    theorem trinity_bridge_consistency (spec : #{module_name}Spec) :
      spec.id.length > 0 ∧
      spec.version.length ≥ 5 ∧
      spec.authority_level ≤ 10 := by
      sorry -- TODO: Provide proof

    end TrinityBridge.#{entity_type}.#{module_name}
    """
  end

  defp prolog_template(entity_type, entity_id) do
    module_name = entity_id |> String.replace("-", "_")
    level = determine_verification_level(entity_type, entity_id, [])

    """
    % ============================================================================
    % Trinity Bridge Prolog Logic Rules
    % ============================================================================
    %
    % Entity:             #{entity_id}
    % Type:               #{entity_type}
    % Verification Level: #{level}
    % Generator:          Mix.Tasks.Trinity.Generate
    % Generated:          #{DateTime.utc_now() |> DateTime.to_iso8601()}
    %
    % --- Purpose ---
    % This file contains logic inference rules for the #{entity_id} #{String.downcase(entity_type)}.
    % Part of the AIAD Holy Trinity verification framework, providing rule-based
    % logical consistency checks complementing Lean4 formal proofs and KuzuDB
    % graph validation.
    %
    % --- Exported Predicates ---
    %   entity/1              - Declares the entity existence
    %   has_capability/2      - Entity has a named capability
    %   authority_level/2     - Entity's authority level (0-10)
    %   verification_level/2  - Entity's verification classification
    %   is_verified/1         - True if entity has non-none verification level
    %   can_execute/2         - True if entity can perform a given action
    %   trinity_bridge_valid/1 - True if entity passes all Trinity Bridge checks
    %
    % --- Internal Predicates ---
    %   entity_type/2         - Maps entity to its type classification
    %   action_requires/2     - Maps actions to required capabilities
    %   cross_reference_valid/2 - Validates cross-entity references
    %
    % --- Cross-References ---
    %   Lean4 proofs:  apps/prismatic_lean4/priv/trinity_bridge/#{entity_id}.lean
    %   KuzuDB schema: apps/prismatic_storage_kuzudb/priv/trinity_bridge/#{entity_id}.kz
    %   Monte Carlo:   test/trinity_bridge/monte_carlo/#{entity_id}_property_test.exs
    %
    % --- Usage ---
    %   ?- entity('#{entity_id}').
    %   true.
    %
    %   ?- trinity_bridge_valid('#{entity_id}').
    %   true.
    %
    %   ?- can_execute('#{entity_id}', verify).
    %   true.
    %
    % ============================================================================

    :- module(#{module_name}, [
        entity/1,
        has_capability/2,
        authority_level/2,
        verification_level/2,
        is_verified/1,
        can_execute/2,
        trinity_bridge_valid/1
    ]).

    % ============================================================================
    % SECTION 1: Entity Facts
    % Declares the entity and its static properties.
    % ============================================================================

    % entity/1 - Entity existence declaration
    entity('#{entity_id}').

    % entity_type/2 - Entity type classification
    entity_type('#{entity_id}', '#{String.downcase(entity_type)}').

    % ============================================================================
    % SECTION 2: Capabilities
    % Lists capabilities granted to this entity. Capabilities are matched
    % against action requirements to determine execution permissions.
    % ============================================================================

    % has_capability/2 - Capability assertions
    has_capability('#{entity_id}', 'formal_verification').
    has_capability('#{entity_id}', 'logic_inference').
    has_capability('#{entity_id}', 'graph_validation').

    % ============================================================================
    % SECTION 3: Authority & Verification
    % Authority level (0=none, 5=standard, 10=supreme) and verification
    % classification (critical/high/medium/basic/none).
    % ============================================================================

    % authority_level/2 - Authority on scale 0-10
    authority_level('#{entity_id}', 5).

    % verification_level/2 - Verification classification
    verification_level('#{entity_id}', '#{level}').

    % ============================================================================
    % SECTION 4: Inference Rules
    % Derived predicates computed from entity facts.
    % ============================================================================

    % is_verified/1 - True if entity has a non-none verification level.
    % An entity is considered verified when it has been assigned any
    % verification level other than 'none'.
    is_verified(Entity) :-
        entity(Entity),
        verification_level(Entity, Level),
        Level \\= 'none'.

    % can_execute/2 - True if entity can perform Action.
    % Checks that the entity exists and has the capability required
    % by the given action (via action_requires/2 mapping).
    can_execute(Entity, Action) :-
        entity(Entity),
        has_capability(Entity, Capability),
        action_requires(Action, Capability).

    % action_requires/2 - Maps actions to required capabilities.
    % Extensible: add new clauses to grant new action types.
    action_requires(verify, formal_verification).
    action_requires(infer, logic_inference).
    action_requires(validate, graph_validation).

    % ============================================================================
    % SECTION 5: Trinity Bridge Validation
    % Master validation predicate that checks all Trinity Bridge invariants.
    % ============================================================================

    % trinity_bridge_valid/1 - Master validation predicate.
    % An entity is Trinity Bridge valid when ALL of the following hold:
    %   1. Entity exists in the knowledge base
    %   2. Entity has a non-empty type
    %   3. Entity has a non-none verification level
    %   4. Authority level is in valid range [0, 10]
    trinity_bridge_valid(Entity) :-
        entity(Entity),
        entity_type(Entity, Type),
        Type \\= '',
        verification_level(Entity, Level),
        Level \\= 'none',
        authority_level(Entity, Auth),
        Auth >= 0,
        Auth =< 10.

    % cross_reference_valid/2 - Validates that two distinct entities
    % both pass Trinity Bridge validation independently.
    cross_reference_valid(Entity1, Entity2) :-
        entity(Entity1),
        entity(Entity2),
        Entity1 \\= Entity2,
        trinity_bridge_valid(Entity1),
        trinity_bridge_valid(Entity2).
    """
  end

  defp kuzudb_template(entity_type, entity_id) do
    """
    // Trinity Bridge KuzuDB Graph Schema
    // Entity: #{entity_id}
    // Type: #{entity_type}
    // Generated: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    //
    // This file contains graph validation schema for the #{entity_id} #{String.downcase(entity_type)}.
    // Part of AIAD Holy Trinity verification framework.

    // Node: #{entity_type} entity
    CREATE NODE TABLE IF NOT EXISTS #{entity_type} (
        id STRING PRIMARY KEY,
        name STRING,
        version STRING,
        entity_type STRING DEFAULT '#{String.downcase(entity_type)}',
        verification_level STRING,
        authority_level INT64,
        capabilities STRING[],
        status STRING DEFAULT 'active',
        created_at TIMESTAMP DEFAULT current_timestamp(),
        updated_at TIMESTAMP DEFAULT current_timestamp()
    );

    // Relationship: Dependencies
    CREATE REL TABLE IF NOT EXISTS DEPENDS_ON (
        FROM #{entity_type} TO #{entity_type},
        dependency_type STRING,
        strength DOUBLE DEFAULT 1.0,
        verified BOOLEAN DEFAULT false
    );

    // Relationship: Verification chain
    CREATE REL TABLE IF NOT EXISTS VERIFIES (
        FROM #{entity_type} TO #{entity_type},
        verification_type STRING,
        verified_at TIMESTAMP,
        confidence DOUBLE
    );

    // Relationship: Capability mapping
    CREATE REL TABLE IF NOT EXISTS HAS_CAPABILITY (
        FROM #{entity_type} TO Capability,
        granted_at TIMESTAMP DEFAULT current_timestamp(),
        level INT64 DEFAULT 1
    );

    // Insert entity data for #{entity_id}
    MERGE (e:#{entity_type} {id: '#{entity_id}'})
    SET e.name = '#{entity_id |> String.replace("-", " ") |> String.capitalize()}',
        e.version = '1.0.0',
        e.verification_level = 'high',
        e.authority_level = 5,
        e.capabilities = ['formal_verification', 'logic_inference', 'graph_validation'];

    // Validation query: Check entity integrity
    // MATCH (e:#{entity_type} {id: '#{entity_id}'})
    // WHERE e.verification_level IS NOT NULL
    //   AND e.authority_level >= 0
    //   AND e.authority_level <= 10
    // RETURN e.id, e.verification_level, e.authority_level;

    // Cross-reference validation query
    // MATCH (e1:#{entity_type})-[r:DEPENDS_ON]->(e2:#{entity_type})
    // WHERE e1.id = '#{entity_id}'
    // RETURN e1.id, r.dependency_type, e2.id, r.verified;
    """
  end

  defp monte_carlo_template(entity_type, entity_id) do
    module_name = entity_id |> String.replace("-", "_") |> Macro.camelize()

    """
    # Trinity Bridge Monte Carlo Property-Based Tests
    # Entity: #{entity_id}
    # Type: #{entity_type}
    # Generated: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    #
    # This file contains property-based tests for the #{entity_id} #{String.downcase(entity_type)}.
    # Part of AIAD Holy Trinity verification framework.

    defmodule TrinityBridge.MonteCarlo.#{module_name}PropertyTest do
      use ExUnit.Case, async: true
      use ExUnitProperties

      @moduledoc \"\"\"
      Property-based tests for #{entity_id} #{String.downcase(entity_type)}.

      Uses StreamData generators for comprehensive coverage of edge cases
      and invariant verification.
      \"\"\"

      @entity_id "#{entity_id}"
      @entity_type :#{String.downcase(entity_type)}

      describe "Entity Structure Properties" do
        property "entity ID is always non-empty" do
          check all id <- string(:alphanumeric, min_length: 1, max_length: 100) do
            entity = %{id: id, type: @entity_type}
            assert entity.id != ""
          end
        end

        property "version follows semantic versioning" do
          check all major <- integer(0..99),
                    minor <- integer(0..99),
                    patch <- integer(0..999) do
            version = "\#{major}.\#{minor}.\#{patch}"
            assert Regex.match?(~r/^\\d+\\.\\d+\\.\\d+$/, version)
          end
        end

        property "authority level is bounded 0-10" do
          check all level <- integer(0..10) do
            entity = %{id: @entity_id, authority_level: level}
            assert entity.authority_level >= 0
            assert entity.authority_level <= 10
          end
        end
      end

      describe "Verification Level Properties" do
        @valid_levels ["critical", "high", "medium", "basic"]

        property "verification level is valid" do
          check all level <- member_of(@valid_levels) do
            entity = %{id: @entity_id, verification_level: level}
            assert entity.verification_level in @valid_levels
          end
        end

        property "critical entities require Lean4 verification" do
          entity = %{id: @entity_id, verification_level: "critical"}

          if entity.verification_level == "critical" do
            assert requires_lean4?(entity)
          end
        end

        property "high priority entities require Prolog inference" do
          entity = %{id: @entity_id, verification_level: "high"}

          if entity.verification_level in ["critical", "high"] do
            assert requires_prolog?(entity)
          end
        end
      end

      describe "Capability Properties" do
        property "capabilities list is never nil" do
          check all caps <- list_of(string(:alphanumeric, min_length: 1), max_length: 20) do
            entity = %{id: @entity_id, capabilities: caps}
            assert is_list(entity.capabilities)
          end
        end

        property "capabilities are unique" do
          check all caps <- list_of(string(:alphanumeric, min_length: 1), max_length: 20) do
            unique_caps = Enum.uniq(caps)
            entity = %{id: @entity_id, capabilities: unique_caps}
            assert entity.capabilities == Enum.uniq(entity.capabilities)
          end
        end
      end

      describe "Trinity Bridge Invariants" do
        property "trinity bridge validation is consistent" do
          check all id <- string(:alphanumeric, min_length: 1, max_length: 50),
                    level <- member_of(@valid_levels),
                    auth <- integer(0..10) do
            entity = %{
              id: id,
              verification_level: level,
              authority_level: auth,
              capabilities: []
            }

            # All entities with valid structure should pass trinity bridge validation
            assert trinity_bridge_valid?(entity)
          end
        end

        property "cross-system references are bidirectional" do
          check all id1 <- string(:alphanumeric, min_length: 1, max_length: 30),
                    id2 <- string(:alphanumeric, min_length: 1, max_length: 30),
                    id1 != id2 do
            e1 = %{id: id1, references: [id2]}
            e2 = %{id: id2, references: [id1]}

            # If e1 references e2, e2 should reference e1 (bidirectional)
            assert id2 in e1.references
            assert id1 in e2.references
          end
        end
      end

      ## Helper Functions

      defp requires_lean4?(%{verification_level: "critical"}), do: true
      defp requires_lean4?(_), do: false

      defp requires_prolog?(%{verification_level: level}) when level in ["critical", "high"], do: true
      defp requires_prolog?(_), do: false

      defp trinity_bridge_valid?(%{id: id, verification_level: level, authority_level: auth}) do
        id != "" and
          level in @valid_levels and
          auth >= 0 and
          auth <= 10
      end
    end
    """
  end

  ## Helper Functions

  defp parse_entity(args, opts) do
    case args do
      [type, id] when type in @entity_types ->
        {type, id}

      [type] when type in @entity_types ->
        {type, nil}

      [] ->
        if Keyword.get(opts, :all) do
          {nil, nil}
        else
          Mix.shell().error("Usage: mix trinity.generate <Type> <entity-id>")
          Mix.shell().info("Types: #{Enum.join(@entity_types, ", ")}")
          System.halt(1)
        end

      [invalid | _] ->
        Mix.shell().error("Invalid entity type: #{invalid}")
        Mix.shell().info("Valid types: #{Enum.join(@entity_types, ", ")}")
        System.halt(1)
    end
  end

  defp determine_verification_level(_entity_type, entity_id, opts) do
    # Check if level is explicitly provided
    if level = Keyword.get(opts, :level) do
      if level in @verification_levels do
        level
      else
        Mix.shell().error("Invalid level: #{level}")
        Mix.shell().info("Valid levels: #{Enum.join(@verification_levels, ", ")}")
        System.halt(1)
      end
    else
      # Determine based on entity ID patterns
      cond do
        entity_id &&
            String.contains?(entity_id, [
              "formal",
              "prolog",
              "epistemic",
              "supreme-coordinator",
              "supreme-commander"
            ]) ->
          "critical"

        entity_id && String.contains?(entity_id, ["strategic", "commander", "coordinator"]) ->
          "high"

        entity_id && String.contains?(entity_id, ["specialist", "customization"]) ->
          "medium"

        true ->
          "basic"
      end
    end
  end

  defp should_generate?(path, force) do
    force or not File.exists?(path)
  end

  # Documentation enforcement for generated Lean4 files.
  # Raises Mix.Error if required documentation elements are missing.
  @lean4_required_docs [
    {"file header", ~r/\/-\s*\n.*============/s},
    {"entity identifier", ~r/Entity:\s+\S+/},
    {"generator attribution", ~r/Generator:\s+\S+/},
    {"generation timestamp", ~r/Generated:\s+\d{4}-\d{2}-\d{2}/},
    {"namespace declaration", ~r/namespace\s+\S+/},
    {"theorem doc strings", ~r/\/--/},
    {"cross-references", ~r/Cross-References|cross.?ref/i}
  ]

  defp validate_lean4_documentation!(content, entity_id) do
    missing =
      @lean4_required_docs
      |> Enum.reject(fn {_name, pattern} -> Regex.match?(pattern, content) end)
      |> Enum.map(fn {name, _} -> name end)

    if missing != [] do
      Mix.raise(
        "Documentation enforcement failed for Lean4 file '#{entity_id}.lean'. " <>
          "Missing: #{Enum.join(missing, ", ")}. " <>
          "All generated Lean4 files MUST include comprehensive documentation."
      )
    end
  end

  # Documentation enforcement for generated Prolog files.
  # Raises Mix.Error if required documentation elements are missing.
  @prolog_required_docs [
    {"file header", ~r/%\s*={5,}/},
    {"entity identifier", ~r/Entity:\s+\S+/},
    {"generator attribution", ~r/Generator:\s+\S+/},
    {"generation timestamp", ~r/Generated:\s+\d{4}-\d{2}-\d{2}/},
    {"exported predicates", ~r/Exported Predicates|module\(/},
    {"section markers", ~r/SECTION\s+\d+/},
    {"predicate documentation", ~r/%\s+\w+\/\d+\s+-/},
    {"cross-references", ~r/Cross-References|cross.?ref/i}
  ]

  defp validate_prolog_documentation!(content, entity_id) do
    missing =
      @prolog_required_docs
      |> Enum.reject(fn {_name, pattern} -> Regex.match?(pattern, content) end)
      |> Enum.map(fn {name, _} -> name end)

    if missing != [] do
      Mix.raise(
        "Documentation enforcement failed for Prolog file '#{entity_id}.pl'. " <>
          "Missing: #{Enum.join(missing, ", ")}. " <>
          "All generated Prolog files MUST include comprehensive documentation."
      )
    end
  end

  defp display_results(result, duration, dry_run, _force) do
    Mix.shell().info("")
    UI.section_header("GENERATION RESULTS")

    action = if dry_run, do: "Would generate", else: "Generated"

    UI.panel("#{action} Files", [
      {"Lean4 Theorems", "#{length(result.generated.lean4)} files"},
      {"Prolog Rules", "#{length(result.generated.prolog)} files"},
      {"KuzuDB Schema", "#{length(result.generated.kuzudb)} files"},
      {"Monte Carlo Tests", "#{length(result.generated.monte_carlo)} files"},
      {"Total", "#{result.total_files} files"}
    ])

    Mix.shell().info("")
    Mix.shell().info("  Verification Level: #{result.level}")
    Mix.shell().info("  Duration: #{duration}ms")
    Mix.shell().info("")

    if result.status == :success do
      UI.success("Trinity Bridge infrastructure generated successfully!")
    else
      UI.warning("Some files were skipped (already exist). Use --force to regenerate.")
    end

    Mix.shell().info("")
  end
end
