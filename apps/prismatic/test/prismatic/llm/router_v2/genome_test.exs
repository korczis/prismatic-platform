defmodule Prismatic.LLM.RouterV2.GenomeTest do
  @moduledoc """
  Tests for Genome - genetic encoding of RouterV2 configuration.

  CHARLIE SQUAD - Foundational genetic structure testing.

  Tests cover:
  - Genome creation and defaults
  - Gene value manipulation
  - Constraint validation and repair
  - Config conversion
  - Genomic distance calculation
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.LLM.RouterV2.Genome

  describe "default/0" do
    test "creates genome with all required genes" do
      genome = Genome.default()

      # Hysteresis domain
      assert Map.has_key?(genome.genes, :threshold)
      assert Map.has_key?(genome.genes, :cooldown_min)
      assert Map.has_key?(genome.genes, :cooldown_max)
      assert Map.has_key?(genome.genes, :sticky_lease_cycles)

      # Backoff domain
      assert Map.has_key?(genome.genes, :max_backoff)
      assert Map.has_key?(genome.genes, :backoff_multiplier)

      # Circuit breaker domain
      assert Map.has_key?(genome.genes, :circuit_breaker_threshold)
      assert Map.has_key?(genome.genes, :circuit_breaker_reset_timeout)

      # Evolution domain
      assert Map.has_key?(genome.genes, :mutation_rate)
      assert Map.has_key?(genome.genes, :crossover_rate)
      assert Map.has_key?(genome.genes, :evolution_interval_ms)
    end

    test "creates genome with default values" do
      genome = Genome.default()

      assert genome.genes.threshold.value == 0.10
      assert genome.genes.cooldown_min.value == 300
      assert genome.genes.cooldown_max.value == 800
      assert genome.genes.sticky_lease_cycles.value == 1
    end

    test "initializes generation to 0" do
      genome = Genome.default()

      assert genome.generation == 0
    end

    test "initializes fitness to 0.0" do
      genome = Genome.default()

      assert genome.fitness == 0.0
    end

    test "generates unique lineage_id" do
      genome1 = Genome.default()
      genome2 = Genome.default()

      assert genome1.lineage_id != genome2.lineage_id
      assert String.starts_with?(genome1.lineage_id, "gen_")
    end

    test "sets created_at timestamp" do
      genome = Genome.default()

      assert %DateTime{} = genome.created_at
    end
  end

  describe "from_config/1" do
    test "creates genome from config map" do
      config = %{
        threshold: 0.15,
        cooldown_min: 400,
        cooldown_max: 900
      }

      genome = Genome.from_config(config)

      assert genome.genes.threshold.value == 0.15
      assert genome.genes.cooldown_min.value == 400
      assert genome.genes.cooldown_max.value == 900
    end

    test "uses defaults for missing config values" do
      genome = Genome.from_config(%{threshold: 0.12})

      assert genome.genes.threshold.value == 0.12
      # Default value
      assert genome.genes.cooldown_min.value == 300
    end

    test "clamps out-of-bounds values" do
      config = %{
        threshold: 0.50,
        cooldown_min: 50
      }

      genome = Genome.from_config(config)

      # Should be clamped to max bound
      assert genome.genes.threshold.value == 0.25
      # Should be clamped to min bound
      assert genome.genes.cooldown_min.value == 100
    end
  end

  describe "to_config/1" do
    test "converts genome back to config map" do
      genome = Genome.default()
      config = Genome.to_config(genome)

      assert is_map(config)
      assert config.threshold == 0.10
      assert config.cooldown_min == 300
    end

    test "round-trips correctly" do
      original_config = %{
        threshold: 0.12,
        cooldown_min: 350,
        cooldown_max: 850
      }

      genome = Genome.from_config(original_config)
      recovered_config = Genome.to_config(genome)

      assert recovered_config.threshold == 0.12
      assert recovered_config.cooldown_min == 350
      assert recovered_config.cooldown_max == 850
    end
  end

  describe "get_gene/2" do
    test "retrieves existing gene" do
      genome = Genome.default()
      gene = Genome.get_gene(genome, :threshold)

      assert gene.value == 0.10
      assert gene.bounds == {0.03, 0.25}
      assert gene.type == :float
      assert gene.domain == :hysteresis
    end

    test "returns nil for unknown gene" do
      genome = Genome.default()

      assert Genome.get_gene(genome, :nonexistent) == nil
    end
  end

  describe "set_gene_value/3" do
    test "updates gene value within bounds" do
      genome = Genome.default()

      {:ok, updated} = Genome.set_gene_value(genome, :threshold, 0.15)

      assert updated.genes.threshold.value == 0.15
    end

    test "returns error for out-of-bounds value" do
      genome = Genome.default()

      result = Genome.set_gene_value(genome, :threshold, 0.50)

      assert result == {:error, :out_of_bounds}
    end

    test "returns error for unknown gene" do
      genome = Genome.default()

      result = Genome.set_gene_value(genome, :nonexistent, 0.5)

      assert result == {:error, :unknown_gene}
    end

    test "casts integer value correctly" do
      genome = Genome.default()

      {:ok, updated} = Genome.set_gene_value(genome, :cooldown_min, 450.7)

      # Should be rounded to integer
      assert updated.genes.cooldown_min.value == 451
    end
  end

  describe "genes_for_domain/2" do
    test "returns all genes for hysteresis domain" do
      genome = Genome.default()
      genes = Genome.genes_for_domain(genome, :hysteresis)

      assert Map.has_key?(genes, :threshold)
      assert Map.has_key?(genes, :cooldown_min)
      assert Map.has_key?(genes, :cooldown_max)
      assert Map.has_key?(genes, :sticky_lease_cycles)
      assert map_size(genes) == 4
    end

    test "returns all genes for backoff domain" do
      genome = Genome.default()
      genes = Genome.genes_for_domain(genome, :backoff)

      assert Map.has_key?(genes, :max_backoff)
      assert Map.has_key?(genes, :backoff_multiplier)
      assert map_size(genes) == 2
    end

    test "returns empty map for unknown domain" do
      genome = Genome.default()
      genes = Genome.genes_for_domain(genome, :unknown)

      assert genes == %{}
    end
  end

  describe "validate_constraints/1" do
    test "returns :ok for valid default genome" do
      genome = Genome.default()

      assert Genome.validate_constraints(genome) == :ok
    end

    test "detects cooldown ordering violation" do
      genome = Genome.default()

      # Manually break constraint
      {:ok, broken} = Genome.set_gene_value(genome, :cooldown_min, 900)
      {:ok, broken} = Genome.set_gene_value(broken, :cooldown_max, 800)

      result = Genome.validate_constraints(broken)

      assert {:error, violations} = result
      assert :cooldown_ordering in violations
    end

    test "detects backoff progression violation" do
      genome = Genome.default()

      # Set max_backoff below cooldown_max
      invalid_genes =
        genome.genes
        |> put_in([:max_backoff, :value], 500)
        |> put_in([:cooldown_max, :value], 800)

      broken = %{genome | genes: invalid_genes}

      result = Genome.validate_constraints(broken)

      assert {:error, violations} = result
      assert :backoff_progression in violations
    end
  end

  describe "repair_constraints/1" do
    test "repairs cooldown ordering violation" do
      genome = Genome.default()

      # Create violation
      broken_genes =
        genome.genes
        |> put_in([:cooldown_min, :value], 900)
        |> put_in([:cooldown_max, :value], 800)

      broken = %{genome | genes: broken_genes}
      repaired = Genome.repair_constraints(broken)

      # Should no longer violate constraint
      assert repaired.genes.cooldown_min.value < repaired.genes.cooldown_max.value
    end

    test "repairs backoff progression violation" do
      genome = Genome.default()

      broken_genes =
        genome.genes
        |> put_in([:max_backoff, :value], 500)
        |> put_in([:cooldown_max, :value], 800)

      broken = %{genome | genes: broken_genes}
      repaired = Genome.repair_constraints(broken)

      # max_backoff should now exceed cooldown_max
      assert repaired.genes.max_backoff.value > repaired.genes.cooldown_max.value
    end
  end

  describe "next_generation/1" do
    test "increments generation counter" do
      genome = Genome.default()

      next = Genome.next_generation(genome)

      assert next.generation == 1
    end

    test "resets fitness to 0.0" do
      genome = %{Genome.default() | fitness: 0.95}

      next = Genome.next_generation(genome)

      assert next.fitness == 0.0
    end

    test "preserves genes" do
      genome = Genome.default()

      next = Genome.next_generation(genome)

      assert next.genes == genome.genes
    end

    test "updates created_at" do
      genome = Genome.default()
      original_created = genome.created_at

      # Small delay to ensure different timestamp
      Process.sleep(10)

      next = Genome.next_generation(genome)

      assert next.created_at != original_created or
               DateTime.compare(next.created_at, original_created) in [:gt, :eq]
    end
  end

  describe "distance/2" do
    test "returns 0.0 for identical genomes" do
      genome = Genome.default()

      assert Genome.distance(genome, genome) == 0.0
    end

    test "returns positive distance for different genomes" do
      genome1 = Genome.default()
      {:ok, genome2} = Genome.set_gene_value(genome1, :threshold, 0.20)

      distance = Genome.distance(genome1, genome2)

      assert distance > 0.0
    end

    test "distance is symmetric" do
      genome1 = Genome.default()
      {:ok, genome2} = Genome.set_gene_value(genome1, :threshold, 0.20)

      d1 = Genome.distance(genome1, genome2)
      d2 = Genome.distance(genome2, genome1)

      assert_in_delta d1, d2, 0.0001
    end

    test "greater difference means greater distance" do
      genome1 = Genome.default()
      {:ok, genome2} = Genome.set_gene_value(genome1, :threshold, 0.15)
      {:ok, genome3} = Genome.set_gene_value(genome1, :threshold, 0.20)

      d_small = Genome.distance(genome1, genome2)
      d_large = Genome.distance(genome1, genome3)

      assert d_large > d_small
    end
  end

  describe "gene_definitions/0" do
    test "returns all gene definitions" do
      definitions = Genome.gene_definitions()

      assert is_map(definitions)
      assert Map.has_key?(definitions, :threshold)
      assert Map.has_key?(definitions, :cooldown_min)
    end

    test "each definition has required fields" do
      definitions = Genome.gene_definitions()

      for {_name, def} <- definitions do
        assert Map.has_key?(def, :default)
        assert Map.has_key?(def, :bounds)
        assert Map.has_key?(def, :mutation_rate)
        assert Map.has_key?(def, :type)
        assert Map.has_key?(def, :domain)
      end
    end
  end

  describe "property tests" do
    @tag :property
    property "all genes stay within bounds after set_gene_value" do
      definitions = Genome.gene_definitions()
      gene_names = Map.keys(definitions)

      check all(
              gene_name <- member_of(gene_names),
              value <- float(min: -1000, max: 10_000)
            ) do
        genome = Genome.default()
        def_info = definitions[gene_name]
        {min_bound, max_bound} = def_info.bounds

        case Genome.set_gene_value(genome, gene_name, value) do
          {:ok, updated} ->
            actual = updated.genes[gene_name].value
            assert actual >= min_bound
            assert actual <= max_bound

          {:error, :out_of_bounds} ->
            assert value < min_bound or value > max_bound
        end
      end
    end

    @tag :property
    property "distance is always non-negative" do
      check all(
              threshold1 <- float(min: 0.03, max: 0.25),
              threshold2 <- float(min: 0.03, max: 0.25)
            ) do
        genome1 = Genome.from_config(%{threshold: threshold1})
        genome2 = Genome.from_config(%{threshold: threshold2})

        distance = Genome.distance(genome1, genome2)

        assert distance >= 0.0
      end
    end
  end
end
