defmodule Prismatic.Formal.ProofGeneratorPropertyTest do
  @moduledoc """
  ARCHER SUPREME Property-Based Test Suite for Prismatic.Formal.ProofGenerator

  Mission: 100% Formal Functionality Testing with LEGENDARY Property Coverage
  Classification: SUPREME TACTICAL AUTHORITY
  Date: 2025-12-14

  This test suite provides comprehensive property-based testing using StreamData:
  - Proof generation invariants
  - Pattern soundness properties
  - Cross-domain safety guarantees
  - ETS cache consistency
  - Lean4 syntax validity
  - Concurrent operation safety

  Approach: NO MOCKS, NO STUBS - Real ETS integration, real GenServer state
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias Prismatic.Formal.ProofGenerator

  @moduletag :formal_verification
  @moduletag :property_test
  @moduletag timeout: 180_000

  @ets_table :formal_proofs

  # ============================================================================
  # Setup - Clean State for Each Test
  # ============================================================================

  setup do
    restart_proof_generator()
    {:ok, []}
  end

  # ============================================================================
  # Generators
  # ============================================================================

  @doc "Generator for valid invariant names"
  def invariant_name_gen do
    gen all(
          prefix <- member_of(["quality", "credo", "dialyzer", "compile", "test", "lint"]),
          suffix <- string(:alphanumeric, min_length: 1, max_length: 10)
        ) do
      :"#{prefix}_#{suffix}"
    end
  end

  @doc "Generator for valid agent IDs"
  def agent_id_gen do
    gen all(
          role <- member_of(["osint", "legal", "financial", "security", "intel", "analyst"]),
          type <- member_of(["commander", "specialist", "agent", "operator", "sentinel"]),
          suffix <- string(:alphanumeric, min_length: 1, max_length: 8)
        ) do
      "#{role}-#{type}-#{suffix}"
    end
  end

  @doc "Generator for pipeline names"
  def pipeline_name_gen do
    member_of([
      :epistemic_run,
      :osint_collection,
      :data_enrichment,
      :validation_pipeline,
      :report_generation,
      :quality_assurance
    ])
  end

  @doc "Generator for domain lists"
  def domain_list_gen do
    gen all(
          count <- integer(2..5),
          domains <-
            uniq_list_of(
              member_of([:osint, :legal, :financial, :storage, :web, :agents, :mcp, :ir]),
              length: count
            )
        ) do
      domains
    end
  end

  @doc "Generator for safety properties"
  def safety_property_gen do
    member_of([:no_deadlock, :bounded_execution, :memory_safety, :termination, :fairness])
  end

  @doc "Generator for function specs (termination proofs)"
  def function_spec_gen do
    gen all(
          name <- string(:alphanumeric, min_length: 3, max_length: 15),
          param_count <- integer(0..3),
          params <- list_of(param_gen(), length: param_count)
        ) do
      %{
        name: name,
        params: params,
        body: "recursive computation"
      }
    end
  end

  defp param_gen do
    gen all(
          name <- string(:alphanumeric, min_length: 1, max_length: 10),
          type <- member_of(["Nat", "Int", "Bool", "List", "String"])
        ) do
      {name, type}
    end
  end

  @doc "Generator for threshold values"
  def threshold_gen do
    integer(0..100)
  end

  @doc "Generator for isolation levels"
  def isolation_level_gen do
    member_of([:strict, :relaxed, :custom])
  end

  # ============================================================================
  # Property Tests - Proof ID Uniqueness
  # ============================================================================

  describe "property: proof ID uniqueness" do
    property "all generated proofs have unique IDs across multiple generations" do
      check all(
              count <- integer(2..15),
              invariant_names <- uniq_list_of(invariant_name_gen(), length: count)
            ) do
        restart_proof_generator()

        proofs =
          invariant_names
          |> Enum.map(fn name ->
            {:ok, proof} = ProofGenerator.generate_quality_invariant(name)
            proof
          end)

        ids = Enum.map(proofs, & &1.id)

        assert length(ids) == length(Enum.uniq(ids)),
               "Duplicate IDs found: #{inspect(ids -- Enum.uniq(ids))}"
      end
    end

    property "IDs are unique across different proof types" do
      check all(
              inv_name <- invariant_name_gen(),
              agent_id <- agent_id_gen(),
              pipeline <- pipeline_name_gen()
            ) do
        restart_proof_generator()

        {:ok, inv_proof} = ProofGenerator.generate_quality_invariant(inv_name)
        {:ok, agent_proof} = ProofGenerator.generate_agent_safety(agent_id)
        {:ok, pipe_proof} = ProofGenerator.generate_pipeline_invariant(pipeline)

        ids = [inv_proof.id, agent_proof.id, pipe_proof.id]
        assert length(ids) == length(Enum.uniq(ids))
      end
    end

    property "proof IDs match expected format" do
      check all(name <- invariant_name_gen()) do
        restart_proof_generator()

        {:ok, proof} = ProofGenerator.generate_quality_invariant(name)

        # ID format: proof-{timestamp}-{random_hex}
        assert String.match?(proof.id, ~r/^proof-\d+-[a-f0-9]+$/),
               "ID #{proof.id} does not match expected format"
      end
    end
  end

  # ============================================================================
  # Property Tests - Proof Category Consistency
  # ============================================================================

  describe "property: proof category consistency" do
    property "quality invariants always have :invariant category" do
      check all(
              name <- invariant_name_gen(),
              threshold <- threshold_gen()
            ) do
        restart_proof_generator()

        {:ok, proof} = ProofGenerator.generate_quality_invariant(name, threshold: threshold)

        assert proof.category == :invariant
        assert String.starts_with?(proof.name, "quality_invariant_")
      end
    end

    property "agent safety proofs always have :safety category" do
      check all(
              agent_id <- agent_id_gen(),
              properties <- list_of(safety_property_gen(), min_length: 1, max_length: 3)
            ) do
        restart_proof_generator()

        {:ok, proof} = ProofGenerator.generate_agent_safety(agent_id, properties: properties)

        assert proof.category == :safety
        assert String.starts_with?(proof.name, "agent_safety_")
        assert proof.metadata.safety_properties == properties
      end
    end

    property "pipeline invariants always have :invariant category" do
      check all(
              pipeline <- pipeline_name_gen(),
              step_count <- integer(1..5)
            ) do
        restart_proof_generator()

        steps = Enum.map(1..step_count, &:"step_#{&1}")
        {:ok, proof} = ProofGenerator.generate_pipeline_invariant(pipeline, steps: steps)

        assert proof.category == :invariant
        assert String.starts_with?(proof.name, "pipeline_invariant_")
        assert proof.metadata.steps == steps
      end
    end

    property "cross-domain proofs always have :safety category" do
      check all(
              domains <- domain_list_gen(),
              property <- member_of([:isolation, :consistency, :data_separation])
            ) do
        restart_proof_generator()

        {:ok, proof} = ProofGenerator.generate_cross_domain_safety(domains, property)

        assert proof.category == :safety
        assert String.contains?(proof.name, "cross_domain")
        assert proof.metadata.domains == domains
        assert proof.metadata.property == property
      end
    end

    property "termination proofs always have :termination category" do
      check all(func_spec <- function_spec_gen()) do
        restart_proof_generator()

        {:ok, proof} = ProofGenerator.generate_termination_proof(func_spec)

        assert proof.category == :termination
        assert String.starts_with?(proof.name, "termination_")
        assert proof.target == func_spec.name
      end
    end
  end

  # ============================================================================
  # Property Tests - Lean4 Code Soundness
  # ============================================================================

  describe "property: Lean4 code structural soundness" do
    property "generated code has balanced delimiters" do
      check all(name <- invariant_name_gen()) do
        restart_proof_generator()

        {:ok, proof} = ProofGenerator.generate_quality_invariant(name)
        code = proof.lean4_code

        assert balanced?(code, "(", ")")
        assert balanced?(code, "{", "}")
        assert balanced?(code, "[", "]")
      end
    end

    property "all proofs contain required Lean4 structural elements" do
      check all(
              gen_type <- member_of([:quality, :agent, :pipeline]),
              name <- invariant_name_gen(),
              agent_id <- agent_id_gen()
            ) do
        restart_proof_generator()

        {:ok, proof} =
          case gen_type do
            :quality -> ProofGenerator.generate_quality_invariant(name)
            :agent -> ProofGenerator.generate_agent_safety(agent_id)
            :pipeline -> ProofGenerator.generate_pipeline_invariant(name)
          end

        code = proof.lean4_code

        # All Lean4 code must have these elements
        assert String.contains?(code, "namespace"),
               "Missing namespace in #{gen_type} proof"

        assert String.contains?(code, "end"),
               "Missing end statement in #{gen_type} proof"

        assert String.contains?(code, "theorem") or String.contains?(code, "def"),
               "Missing theorem/def in #{gen_type} proof"
      end
    end

    property "agent proofs contain all specified safety property theorems" do
      check all(
              agent_id <- agent_id_gen(),
              properties <- uniq_list_of(safety_property_gen(), min_length: 1, max_length: 3)
            ) do
        restart_proof_generator()

        {:ok, proof} = ProofGenerator.generate_agent_safety(agent_id, properties: properties)
        code = proof.lean4_code

        for property <- properties do
          expected_theorem = "#{property}_proof"

          assert String.contains?(code, expected_theorem),
                 "Missing theorem #{expected_theorem} for property #{property}"
        end
      end
    end

    property "pipeline proofs contain step order definitions" do
      check all(
              pipeline <- pipeline_name_gen(),
              step_count <- integer(2..6)
            ) do
        restart_proof_generator()

        steps = Enum.map(1..step_count, &:"step_#{&1}")
        {:ok, proof} = ProofGenerator.generate_pipeline_invariant(pipeline, steps: steps)
        code = proof.lean4_code

        assert String.contains?(code, "def step_order"),
               "Missing step_order definition"

        for i <- 0..(step_count - 1) do
          assert String.contains?(code, "step#{i}"),
                 "Missing step#{i} in step definitions"
        end
      end
    end

    property "cross-domain proofs define all specified domains" do
      check all(domains <- domain_list_gen()) do
        restart_proof_generator()

        {:ok, proof} = ProofGenerator.generate_cross_domain_safety(domains, :isolation)
        code = proof.lean4_code

        for domain <- domains do
          assert String.contains?(code, "| #{domain}"),
                 "Missing domain #{domain} in Domain inductive type"
        end
      end
    end
  end

  # ============================================================================
  # Property Tests - Metadata Preservation
  # ============================================================================

  describe "property: metadata preservation" do
    property "threshold metadata is preserved in quality proofs" do
      check all(
              name <- invariant_name_gen(),
              threshold <- threshold_gen()
            ) do
        restart_proof_generator()

        {:ok, proof} = ProofGenerator.generate_quality_invariant(name, threshold: threshold)

        assert proof.metadata.threshold == threshold
        assert String.contains?(proof.lean4_code, "Threshold: #{threshold}")
      end
    end

    property "domain metadata is preserved in quality proofs" do
      check all(
              name <- invariant_name_gen(),
              domain <- member_of([:storage, :web, :agents, :llm])
            ) do
        restart_proof_generator()

        {:ok, proof} = ProofGenerator.generate_quality_invariant(name, domain: domain)

        assert proof.metadata.domain == domain
        assert String.contains?(proof.lean4_code, "Domain: #{domain}")
      end
    end

    property "isolation level is preserved in cross-domain proofs" do
      check all(
              domains <- domain_list_gen(),
              level <- isolation_level_gen()
            ) do
        restart_proof_generator()

        {:ok, proof} =
          ProofGenerator.generate_cross_domain_safety(
            domains,
            :isolation,
            isolation_level: level
          )

        assert proof.metadata.isolation_level == level
        assert String.contains?(proof.lean4_code, to_string(level))
      end
    end

    property "ranking function is preserved in termination proofs" do
      check all(
              func_spec <- function_spec_gen(),
              ranking <- member_of([:default, :sum, :lexicographic])
            ) do
        restart_proof_generator()

        {:ok, proof} =
          ProofGenerator.generate_termination_proof(func_spec, ranking_function: ranking)

        assert proof.metadata.ranking_function == ranking
      end
    end
  end

  # ============================================================================
  # Property Tests - ETS Cache Consistency
  # ============================================================================

  describe "property: ETS cache consistency" do
    property "all generated proofs are immediately available in ETS" do
      check all(
              count <- integer(1..10),
              names <- uniq_list_of(invariant_name_gen(), length: count)
            ) do
        restart_proof_generator()

        proofs =
          Enum.map(names, fn name ->
            {:ok, proof} = ProofGenerator.generate_quality_invariant(name)
            proof
          end)

        for proof <- proofs do
          case :ets.lookup(@ets_table, proof.id) do
            [{_, cached}] ->
              assert cached.id == proof.id
              assert cached.lean4_code == proof.lean4_code
              assert cached.category == proof.category

            [] ->
              flunk("Proof #{proof.id} not found in ETS")
          end
        end
      end
    end

    property "ETS entry count matches GenServer proof count" do
      check all(count <- integer(1..15)) do
        restart_proof_generator()

        Enum.each(1..count, fn i ->
          ProofGenerator.generate_quality_invariant(:"ets_count_test_#{i}")
        end)

        {:ok, proofs} = ProofGenerator.get_proofs()
        ets_count = :ets.info(@ets_table, :size)

        assert length(proofs) == ets_count,
               "Mismatch: GenServer has #{length(proofs)}, ETS has #{ets_count}"
      end
    end

    property "verification updates are reflected in ETS" do
      check all(name <- invariant_name_gen()) do
        restart_proof_generator()

        {:ok, proof} = ProofGenerator.generate_quality_invariant(name)

        # Before verification
        [{_, before}] = :ets.lookup(@ets_table, proof.id)
        assert before.status == :pending

        # After verification
        ProofGenerator.verify_proof(proof.id)
        [{_, after_verify}] = :ets.lookup(@ets_table, proof.id)

        assert after_verify.status in [:verified, :failed]
      end
    end
  end

  # ============================================================================
  # Property Tests - Stats Accuracy
  # ============================================================================

  describe "property: statistics accuracy" do
    property "proof count matches actual number of proofs" do
      check all(count <- integer(1..12)) do
        restart_proof_generator()

        Enum.each(1..count, fn i ->
          ProofGenerator.generate_quality_invariant(:"stats_test_#{i}")
        end)

        {:ok, stats} = ProofGenerator.get_stats()
        {:ok, proofs} = ProofGenerator.get_proofs()

        assert stats.proof_count == count
        assert stats.proof_count == length(proofs)
        assert stats.metrics.proofs_generated == count
      end
    end

    property "category counts are accurate" do
      check all(
              inv_count <- integer(1..5),
              agent_count <- integer(1..5)
            ) do
        restart_proof_generator()

        Enum.each(1..inv_count, fn i ->
          ProofGenerator.generate_quality_invariant(:"cat_inv_#{i}")
        end)

        Enum.each(1..agent_count, fn i ->
          ProofGenerator.generate_agent_safety("cat-agent-#{i}")
        end)

        {:ok, stats} = ProofGenerator.get_stats()

        assert Map.get(stats.proofs_by_category, :invariant, 0) == inv_count
        assert Map.get(stats.proofs_by_category, :safety, 0) == agent_count
      end
    end

    property "verification rate is always between 0 and 1" do
      check all(
              gen_count <- integer(1..10),
              verify_ratio <- float(min: 0.0, max: 1.0)
            ) do
        restart_proof_generator()

        proofs =
          Enum.map(1..gen_count, fn i ->
            {:ok, proof} = ProofGenerator.generate_quality_invariant(:"rate_test_#{i}")
            proof
          end)

        verify_count = round(gen_count * verify_ratio)

        proofs
        |> Enum.take(verify_count)
        |> Enum.each(fn proof ->
          ProofGenerator.verify_proof(proof.id)
        end)

        {:ok, stats} = ProofGenerator.get_stats()

        assert stats.verification_rate >= 0.0
        assert stats.verification_rate <= 1.0
      end
    end
  end

  # ============================================================================
  # Property Tests - Proof Status Transitions
  # ============================================================================

  describe "property: proof status transitions" do
    property "initial status is always :pending" do
      check all(
              gen_type <- member_of([:quality, :agent, :pipeline, :termination]),
              name <- invariant_name_gen(),
              agent_id <- agent_id_gen()
            ) do
        restart_proof_generator()

        {:ok, proof} =
          case gen_type do
            :quality -> ProofGenerator.generate_quality_invariant(name)
            :agent -> ProofGenerator.generate_agent_safety(agent_id)
            :pipeline -> ProofGenerator.generate_pipeline_invariant(name)
            :termination -> ProofGenerator.generate_termination_proof(%{name: "func", params: []})
          end

        assert proof.status == :pending
        assert proof.verified_at == nil
      end
    end

    property "verification transitions to valid terminal state" do
      check all(name <- invariant_name_gen()) do
        restart_proof_generator()

        {:ok, proof} = ProofGenerator.generate_quality_invariant(name)

        result = ProofGenerator.verify_proof(proof.id)
        {:ok, updated} = ProofGenerator.get_proof(proof.id)

        case result do
          {:ok, :verified} ->
            assert updated.status == :verified
            assert %DateTime{} = updated.verified_at

          {:error, :incomplete_proof} ->
            assert updated.status == :failed
        end

        # Status is terminal
        assert updated.status in [:verified, :failed]
      end
    end
  end

  # ============================================================================
  # Property Tests - Concurrent Safety
  # ============================================================================

  describe "property: concurrent operation safety" do
    property "concurrent proof generation produces unique IDs" do
      check all(count <- integer(5..20)) do
        restart_proof_generator()

        tasks =
          Enum.map(1..count, fn i ->
            Task.async(fn ->
              ProofGenerator.generate_quality_invariant(
                :"concurrent_#{i}_#{:rand.uniform(10000)}"
              )
            end)
          end)

        results = Task.await_many(tasks, 10_000)

        # All should succeed
        assert Enum.all?(results, &match?({:ok, _}, &1))

        # All IDs unique
        ids = Enum.map(results, fn {:ok, proof} -> proof.id end)
        assert length(ids) == length(Enum.uniq(ids))
      end
    end

    property "concurrent reads and writes don't corrupt state" do
      check all(
              write_count <- integer(5..15),
              read_count <- integer(5..15)
            ) do
        restart_proof_generator()

        # Pre-populate some proofs
        Enum.each(1..5, fn i ->
          ProofGenerator.generate_quality_invariant(:"prepop_#{i}")
        end)

        # Concurrent writes
        write_tasks =
          Enum.map(1..write_count, fn i ->
            Task.async(fn ->
              ProofGenerator.generate_quality_invariant(:"write_#{i}_#{:rand.uniform(10000)}")
            end)
          end)

        # Concurrent reads
        read_tasks =
          Enum.map(1..read_count, fn _ ->
            Task.async(fn ->
              ProofGenerator.get_proofs()
            end)
          end)

        # Wait for all
        write_results = Task.await_many(write_tasks, 10_000)
        read_results = Task.await_many(read_tasks, 10_000)

        # All writes succeed
        assert Enum.all?(write_results, &match?({:ok, _}, &1))

        # All reads succeed
        assert Enum.all?(read_results, &match?({:ok, _}, &1))

        # Final state is consistent
        {:ok, final_proofs} = ProofGenerator.get_proofs()
        ets_count = :ets.info(@ets_table, :size)
        assert length(final_proofs) == ets_count
      end
    end
  end

  # ============================================================================
  # Property Tests - Proof Retrieval
  # ============================================================================

  describe "property: proof retrieval correctness" do
    property "get_proof returns exact proof that was generated" do
      check all(name <- invariant_name_gen(), threshold <- threshold_gen()) do
        restart_proof_generator()

        {:ok, created} = ProofGenerator.generate_quality_invariant(name, threshold: threshold)
        {:ok, retrieved} = ProofGenerator.get_proof(created.id)

        assert created.id == retrieved.id
        assert created.name == retrieved.name
        assert created.lean4_code == retrieved.lean4_code
        assert created.metadata == retrieved.metadata
      end
    end

    property "category filter returns only matching proofs" do
      check all(
              inv_names <- uniq_list_of(invariant_name_gen(), min_length: 1, max_length: 5),
              agent_ids <- uniq_list_of(agent_id_gen(), min_length: 1, max_length: 5)
            ) do
        restart_proof_generator()

        Enum.each(inv_names, &ProofGenerator.generate_quality_invariant(&1))
        Enum.each(agent_ids, &ProofGenerator.generate_agent_safety(&1))

        {:ok, invariants} = ProofGenerator.get_proofs(category: :invariant)
        {:ok, safety} = ProofGenerator.get_proofs(category: :safety)

        assert Enum.all?(invariants, &(&1.category == :invariant))
        assert Enum.all?(safety, &(&1.category == :safety))
        assert length(invariants) == length(inv_names)
        assert length(safety) == length(agent_ids)
      end
    end

    property "status filter returns only matching proofs" do
      check all(count <- integer(2..8)) do
        restart_proof_generator()

        proofs =
          Enum.map(1..count, fn i ->
            {:ok, proof} = ProofGenerator.generate_quality_invariant(:"status_filter_#{i}")
            proof
          end)

        # Verify half
        verify_count = div(count, 2)

        proofs
        |> Enum.take(verify_count)
        |> Enum.each(&ProofGenerator.verify_proof(&1.id))

        {:ok, pending} = ProofGenerator.get_proofs(status: :pending)
        {:ok, verified} = ProofGenerator.get_proofs(status: :verified)
        {:ok, failed} = ProofGenerator.get_proofs(status: :failed)

        assert Enum.all?(pending, &(&1.status == :pending))
        assert Enum.all?(verified, &(&1.status == :verified))
        assert Enum.all?(failed, &(&1.status == :failed))

        # Total should match
        assert length(pending) + length(verified) + length(failed) == count
      end
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp restart_proof_generator do
    case GenServer.whereis(ProofGenerator) do
      nil ->
        :ok

      pid ->
        GenServer.stop(pid, :normal, 5000)
        Process.sleep(50)
    end

    if :ets.whereis(@ets_table) != :undefined do
      :ets.delete(@ets_table)
    end

    {:ok, _} = ProofGenerator.start_link([])
    Process.sleep(50)
  end

  defp balanced?(string, open, close) do
    open_count = string |> String.graphemes() |> Enum.count(&(&1 == open))
    close_count = string |> String.graphemes() |> Enum.count(&(&1 == close))
    open_count == close_count
  end
end
