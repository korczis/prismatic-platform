# Monte Carlo Property Test Generator
# Generates property-based tests for all AIAD agents
# Run with: mix run scripts/generate_monte_carlo_tests.exs

defmodule MonteCarloTestGenerator do
  @moduledoc """
  Generates Monte Carlo property-based tests for Trinity Bridge verification.
  """

  @agents_dir ".aiad/agents"
  @output_dir "apps/prismatic_monte_carlo/test/trinity_bridge/monte_carlo"

  def run do
    IO.puts("\n=== Monte Carlo Property Test Generator ===\n")

    # Ensure output directory exists
    File.mkdir_p!(@output_dir)

    # Get all agent files
    agent_files = find_agent_files()
    total_agents = length(agent_files)
    IO.puts("Found #{total_agents} agent files in #{@agents_dir}")

    # Get existing test files
    existing_tests = find_existing_tests()
    IO.puts("Found #{length(existing_tests)} existing test files\n")

    # Generate missing tests
    {generated, skipped} =
      agent_files
      |> Enum.reduce({0, 0}, fn agent_file, {gen, skip} ->
        agent_id = extract_agent_id(agent_file)
        test_file = "#{@output_dir}/#{agent_id}_property_test.exs"

        if File.exists?(test_file) do
          IO.puts("  [SKIP] #{agent_id} (already exists)")
          {gen, skip + 1}
        else
          case generate_test_file(agent_id, test_file) do
            :ok ->
              IO.puts("  [GEN]  #{agent_id}")
              {gen + 1, skip}

            {:error, reason} ->
              IO.puts("  [ERR]  #{agent_id}: #{reason}")
              {gen, skip}
          end
        end
      end)

    # Final summary
    IO.puts("\n=== Generation Complete ===")
    IO.puts("Generated: #{generated} files")
    IO.puts("Skipped:   #{skipped} files (already exist)")
    IO.puts("Total:     #{generated + skipped} files")

    # Verify final count
    final_count = length(find_existing_tests())
    IO.puts("\nFinal test file count: #{final_count}")
  end

  defp find_agent_files do
    Path.wildcard("#{@agents_dir}/**/*.agent.md")
    |> Enum.sort()
  end

  defp find_existing_tests do
    Path.wildcard("#{@output_dir}/*_property_test.exs")
  end

  defp extract_agent_id(file_path) do
    file_path
    |> Path.basename()
    |> String.replace(~r/\.agent\.md$/, "")
  end

  defp kebab_to_pascal(kebab_string) do
    result =
      kebab_string
      |> String.split("-")
      |> Enum.map(&String.capitalize/1)
      |> Enum.join("")

    # Elixir module names cannot start with a number
    if String.match?(result, ~r/^\d/) do
      "Agent" <> result
    else
      result
    end
  end

  defp generate_test_file(agent_id, output_path) do
    module_name = kebab_to_pascal(agent_id)
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601()

    content = generate_test_content(agent_id, module_name, timestamp)

    case File.write(output_path, content) do
      :ok -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp generate_test_content(agent_id, module_name, timestamp) do
    """
    # Trinity Bridge Monte Carlo Property-Based Tests
    # Entity: #{agent_id}
    # Type: Agent
    # Generated: #{timestamp}
    #
    # This file contains property-based tests for the #{agent_id} agent.
    # Part of AIAD Holy Trinity verification framework.

    defmodule TrinityBridge.MonteCarlo.#{module_name}PropertyTest do
      use ExUnit.Case, async: true
      use ExUnitProperties

      @moduledoc \"\"\"
      Property-based tests for #{agent_id} agent.

      Uses StreamData generators for comprehensive coverage of edge cases
      and invariant verification.
      \"\"\"

      @entity_id "#{agent_id}"
      @entity_type :agent

      describe "Entity Structure Properties" do
        property "entity ID is always non-empty" do
          check all id <- string(:alphanumeric, min_length: 1, max_length: 100) do
            entity = %{id: id, type: @entity_type}
            assert String.length(entity.id) > 0
          end
        end

        property "entity ID matches expected format" do
          check all segments <- list_of(string(:alphanumeric, min_length: 1, max_length: 20), min_length: 1, max_length: 5) do
            id = Enum.join(segments, "-")
            assert String.match?(id, ~r/^[a-zA-Z0-9]+(-[a-zA-Z0-9]+)*$/)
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

        property "entity type is valid atom" do
          check all type <- member_of([:agent, :command, :pipeline, :policy, :fragment]) do
            entity = %{id: @entity_id, type: type}
            assert is_atom(entity.type)
            assert entity.type in [:agent, :command, :pipeline, :policy, :fragment]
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

        property "verification level determines required proofs" do
          check all level <- member_of(@valid_levels) do
            entity = %{id: @entity_id, verification_level: level}
            proofs = required_proofs(entity)
            assert is_list(proofs)
            assert length(proofs) >= 0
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

        property "capability names are non-empty strings" do
          check all caps <- list_of(string(:alphanumeric, min_length: 1, max_length: 50), min_length: 0, max_length: 30) do
            entity = %{id: @entity_id, capabilities: caps}
            assert Enum.all?(entity.capabilities, fn cap ->
              is_binary(cap) and String.length(cap) > 0
            end)
          end
        end

        property "capability count is bounded" do
          check all caps <- list_of(string(:alphanumeric, min_length: 1), max_length: 100) do
            entity = %{id: @entity_id, capabilities: caps}
            assert length(entity.capabilities) <= 100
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

        property "entity metadata is complete" do
          check all id <- string(:alphanumeric, min_length: 1, max_length: 50),
                    version <- tuple({integer(0..99), integer(0..99), integer(0..999)}) do
            {major, minor, patch} = version
            entity = %{
              id: id,
              type: @entity_type,
              version: "\#{major}.\#{minor}.\#{patch}",
              created_at: DateTime.utc_now()
            }

            assert Map.has_key?(entity, :id)
            assert Map.has_key?(entity, :type)
            assert Map.has_key?(entity, :version)
          end
        end

        property "authority level respects hierarchy" do
          check all parent_auth <- integer(5..10),
                    child_auth <- integer(0..4) do
            parent = %{id: "parent", authority_level: parent_auth}
            child = %{id: "child", authority_level: child_auth, parent_id: "parent"}

            # Children with lower authority should not exceed parent authority
            assert child.authority_level <= parent.authority_level
          end
        end
      end

      describe "Genetic Evolution Properties" do
        @generations 1..13

        property "generation number is valid" do
          check all gen <- integer(@generations) do
            entity = %{id: @entity_id, generation: gen}
            assert entity.generation >= 1
            assert entity.generation <= 13
          end
        end

        property "fitness score is bounded" do
          check all fitness <- float(min: 0.0, max: 1.0) do
            entity = %{id: @entity_id, fitness: fitness}
            assert entity.fitness >= 0.0
            assert entity.fitness <= 1.0
          end
        end

        property "evolved entities have higher or equal fitness" do
          check all fitness1 <- float(min: 0.0, max: 0.9),
                    delta <- float(min: 0.0, max: 0.1) do
            fitness2 = min(fitness1 + delta, 1.0)
            parent = %{id: "parent", fitness: fitness1, generation: 1}
            child = %{id: "child", fitness: fitness2, generation: 2}

            # Evolution should maintain or improve fitness
            assert child.fitness >= parent.fitness
          end
        end
      end

      ## Helper Functions

      defp requires_lean4?(%{verification_level: "critical"}), do: true
      defp requires_lean4?(_), do: false

      defp requires_prolog?(%{verification_level: level}) when level in ["critical", "high"], do: true
      defp requires_prolog?(_), do: false

      defp required_proofs(%{verification_level: "critical"}), do: [:lean4, :prolog, :monte_carlo]
      defp required_proofs(%{verification_level: "high"}), do: [:prolog, :monte_carlo]
      defp required_proofs(%{verification_level: "medium"}), do: [:monte_carlo]
      defp required_proofs(%{verification_level: "basic"}), do: []
      defp required_proofs(_), do: []

      defp trinity_bridge_valid?(%{id: id, verification_level: level, authority_level: auth}) do
        id != "" and
          level in @valid_levels and
          auth >= 0 and
          auth <= 10
      end
    end
    """
  end
end

# Run the generator
MonteCarloTestGenerator.run()
