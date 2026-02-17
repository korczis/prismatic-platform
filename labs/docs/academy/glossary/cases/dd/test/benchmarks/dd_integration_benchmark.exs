defmodule Labs.Academy.DD.Integration.BenchmarkSuite do
  @moduledoc """
  Comprehensive benchmark suite for DD integration modules.

  Benchmarks cover:
  - Individual module performance (PowerGraphDDBridge, CaseEntityMapper, EvidenceChain)
  - End-to-end workflow performance
  - Scalability under load
  - Concurrency performance
  - Memory usage patterns
  """

  use Benchee

  alias Labs.Academy.DD.Integration.{PowerGraphDDBridge, CaseEntityMapper, EvidenceChain}
  alias Labs.Academy.DD.TestHelpers

  # Benchmark configuration
  @benchmark_config [
    time: 10,
    memory_time: 2,
    warmup: 2,
    parallel: 1,
    formatters: [
      Benchee.Formatters.HTML,
      Benchee.Formatters.Console
    ],
    html: %{
      file: "labs/docs/academy/glossary/cases/dd/test/benchmarks/results.html"
    }
  ]

  def run_all_benchmarks do
    IO.puts("🚀 Starting DD Integration Benchmark Suite")
    IO.puts("=" |> String.duplicate(60))

    # Setup
    setup_benchmark_environment()

    # Run all benchmark groups
    run_entity_case_creation_benchmarks()
    run_entity_mapping_benchmarks()
    run_evidence_chain_benchmarks()
    run_integration_workflow_benchmarks()
    run_scalability_benchmarks()
    run_concurrency_benchmarks()

    IO.puts("\n✅ All benchmarks completed!")
    IO.puts("📊 Results saved to: labs/docs/academy/glossary/cases/dd/test/benchmarks/results.html")
  end

  # Entity-Case Creation Benchmarks

  defp run_entity_case_creation_benchmarks do
    IO.puts("\n📈 Running Entity-Case Creation Benchmarks...")

    # Setup test data
    company_entity = TestHelpers.build_czech_company()
    person_entity = TestHelpers.build_person()
    high_risk_entity = TestHelpers.build_high_risk_entity()
    case_options = TestHelpers.build_case_options()

    Benchee.run(
      %{
        "create_case_from_company" => fn ->
          TestHelpers.clear_all_test_data()
          PowerGraphDDBridge.create_case_from_entity(company_entity, case_options)
        end,
        "create_case_from_person" => fn ->
          TestHelpers.clear_all_test_data()
          PowerGraphDDBridge.create_case_from_entity(person_entity, case_options)
        end,
        "create_case_from_high_risk_entity" => fn ->
          TestHelpers.clear_all_test_data()
          PowerGraphDDBridge.create_case_from_entity(high_risk_entity, case_options)
        end,
        "calculate_entity_risk_company" => fn ->
          PowerGraphDDBridge.calculate_entity_risk(company_entity)
        end,
        "calculate_entity_risk_person" => fn ->
          PowerGraphDDBridge.calculate_entity_risk(person_entity)
        end,
        "calculate_entity_risk_high_risk" => fn ->
          PowerGraphDDBridge.calculate_entity_risk(high_risk_entity)
        end
      },
      @benchmark_config
    )
  end

  # Entity Mapping Benchmarks

  defp run_entity_mapping_benchmarks do
    IO.puts("\n📈 Running Entity Mapping Benchmarks...")

    # Setup test data
    case_id = "benchmark_case_#{System.unique_integer([:positive])}"
    entity_ids = Enum.map(1..100, &"entity_#{&1}")

    Benchee.run(
      %{
        "single_entity_link" => fn ->
          TestHelpers.clear_all_test_data()
          entity_id = "single_entity_#{System.unique_integer([:positive])}"
          CaseEntityMapper.link_entity_to_case(case_id, entity_id, %{
            role: :related_party,
            confidence: 0.8
          })
        end,
        "batch_entity_link_10" => fn ->
          TestHelpers.clear_all_test_data()
          batch_entities = Enum.map(1..10, &"batch_entity_#{&1}")
          CaseEntityMapper.batch_link_entities(case_id, batch_entities, %{
            role: :related_party,
            confidence: 0.8
          })
        end,
        "batch_entity_link_100" => fn ->
          TestHelpers.clear_all_test_data()
          batch_entities = Enum.map(1..100, &"batch_entity_#{&1}")
          CaseEntityMapper.batch_link_entities(case_id, batch_entities, %{
            role: :related_party,
            confidence: 0.8
          })
        end,
        "get_case_entities_small" => fn ->
          # Setup: 10 entities
          TestHelpers.clear_all_test_data()
          Enum.each(1..10, fn i ->
            CaseEntityMapper.link_entity_to_case(case_id, "entity_#{i}", %{role: :related_party})
          end)
          CaseEntityMapper.get_case_entities(case_id)
        end,
        "get_case_entities_large" => fn ->
          # Setup: 100 entities
          TestHelpers.clear_all_test_data()
          {:ok, _count} = CaseEntityMapper.batch_link_entities(case_id, entity_ids, %{role: :related_party})
          CaseEntityMapper.get_case_entities(case_id)
        end,
        "get_case_entities_filtered" => fn ->
          # Setup: mixed roles
          TestHelpers.clear_all_test_data()
          roles = [:primary_subject, :related_party, :evidence_source, :witness]
          Enum.with_index(entity_ids) |> Enum.each(fn {entity_id, index} ->
            role = Enum.at(roles, rem(index, 4))
            CaseEntityMapper.link_entity_to_case(case_id, entity_id, %{role: role})
          end)
          CaseEntityMapper.get_case_entities(case_id, role: :related_party)
        end,
        "mapping_statistics" => fn ->
          # Setup: diverse mappings
          TestHelpers.clear_all_test_data()
          create_diverse_mapping_dataset(case_id)
          CaseEntityMapper.get_mapping_statistics()
        end,
        "validate_mapping_integrity" => fn ->
          # Setup: clean mappings
          TestHelpers.clear_all_test_data()
          create_diverse_mapping_dataset(case_id)
          CaseEntityMapper.validate_mapping_integrity()
        end
      },
      @benchmark_config
    )
  end

  # Evidence Chain Benchmarks

  defp run_evidence_chain_benchmarks do
    IO.puts("\n📈 Running Evidence Chain Benchmarks...")

    case_id = "evidence_case_#{System.unique_integer([:positive])}"

    Benchee.run(
      %{
        "add_single_evidence" => fn ->
          TestHelpers.clear_all_test_data()
          evidence_options = TestHelpers.build_evidence_options(:document)
          EvidenceChain.add_evidence(case_id, evidence_options)
        end,
        "add_evidence_chain_10" => fn ->
          TestHelpers.clear_all_test_data()
          Enum.each(0..9, fn i ->
            evidence_options = TestHelpers.build_evidence_options(:document, chain_position: i)
            EvidenceChain.add_evidence(case_id, evidence_options)
          end)
        end,
        "add_evidence_chain_100" => fn ->
          TestHelpers.clear_all_test_data()
          Enum.each(0..99, fn i ->
            evidence_type = [:document, :testimony, :photo, :digital_forensics] |> Enum.at(rem(i, 4))
            evidence_options = TestHelpers.build_evidence_options(evidence_type, chain_position: i)
            EvidenceChain.add_evidence(case_id, evidence_options)
          end)
        end,
        "get_case_evidence_small" => fn ->
          # Setup: 10 evidence items
          TestHelpers.clear_all_test_data()
          create_evidence_dataset(case_id, 10)
          EvidenceChain.get_case_evidence(case_id)
        end,
        "get_case_evidence_large" => fn ->
          # Setup: 100 evidence items
          TestHelpers.clear_all_test_data()
          create_evidence_dataset(case_id, 100)
          EvidenceChain.get_case_evidence(case_id)
        end,
        "get_evidence_filtered_type" => fn ->
          # Setup: diverse evidence types
          TestHelpers.clear_all_test_data()
          create_diverse_evidence_dataset(case_id)
          EvidenceChain.get_case_evidence(case_id, type: :document)
        end,
        "get_evidence_filtered_multi" => fn ->
          # Setup: diverse evidence
          TestHelpers.clear_all_test_data()
          create_diverse_evidence_dataset(case_id)
          EvidenceChain.get_case_evidence(case_id, type: :document, relevance: :high, requires_preservation: true)
        end,
        "validate_evidence_chain" => fn ->
          # Setup: valid evidence chain
          TestHelpers.clear_all_test_data()
          create_evidence_dataset(case_id, 50)
          EvidenceChain.validate_evidence_chain(case_id)
        end,
        "evidence_statistics" => fn ->
          # Setup: diverse evidence
          TestHelpers.clear_all_test_data()
          create_diverse_evidence_dataset(case_id)
          EvidenceChain.get_evidence_statistics(case_id)
        end
      },
      @benchmark_config
    )
  end

  # Integration Workflow Benchmarks

  defp run_integration_workflow_benchmarks do
    IO.puts("\n📈 Running Integration Workflow Benchmarks...")

    Benchee.run(
      %{
        "complete_case_workflow_simple" => fn ->
          TestHelpers.clear_all_test_data()
          entity = TestHelpers.build_czech_company()
          case_options = TestHelpers.build_case_options()

          {:ok, case_id} = PowerGraphDDBridge.create_case_from_entity(entity, case_options)

          # Add one additional evidence
          evidence_options = TestHelpers.build_evidence_options(:document, chain_position: 1)
          EvidenceChain.add_evidence(case_id, evidence_options)

          case_id
        end,
        "complete_case_workflow_complex" => fn ->
          TestHelpers.clear_all_test_data()
          entity = TestHelpers.build_high_risk_entity()
          case_options = TestHelpers.build_case_options(priority: :critical)

          {:ok, case_id} = PowerGraphDDBridge.create_case_from_entity(entity, case_options)

          # Add multiple related entities
          related_entities = ["related_1", "related_2", "related_3"]
          {:ok, _count} = CaseEntityMapper.batch_link_entities(case_id, related_entities, %{
            role: :related_party,
            confidence: 0.8
          })

          # Add comprehensive evidence chain
          evidence_types = [:document, :testimony, :digital_forensics, :photo]
          Enum.with_index(evidence_types, 1) |> Enum.each(fn {type, position} ->
            evidence_options = TestHelpers.build_evidence_options(type, chain_position: position)
            EvidenceChain.add_evidence(case_id, evidence_options)
          end)

          case_id
        end,
        "multi_entity_investigation" => fn ->
          TestHelpers.clear_all_test_data()

          # Create main entity case
          main_entity = TestHelpers.build_czech_company()
          {:ok, case_id} = PowerGraphDDBridge.create_case_from_entity(main_entity, TestHelpers.build_case_options())

          # Add 5 related entities of different types
          related_entities = [
            TestHelpers.build_person(),
            TestHelpers.build_czech_company(),
            TestHelpers.build_political_party(),
            TestHelpers.build_person(),
            TestHelpers.build_czech_company()
          ]

          Enum.each(related_entities, fn entity ->
            CaseEntityMapper.link_entity_to_case(case_id, entity.id, %{
              role: :related_party,
              confidence: 0.7
            })
          end)

          # Add evidence for each entity
          Enum.with_index(related_entities, 1) |> Enum.each(fn {entity, position} ->
            evidence_options = TestHelpers.build_evidence_options(:document, [
              chain_position: position,
              entity_id: entity.id,
              evidence_data: %{"related_entity" => entity.id}
            ])
            EvidenceChain.add_evidence(case_id, evidence_options)
          end)

          case_id
        end,
        "case_with_validation" => fn ->
          TestHelpers.clear_all_test_data()
          result = TestHelpers.create_complete_investigation([
            entity_type: :company,
            additional_evidence: [:document, :testimony, :digital_forensics],
            related_entities: [
              {:person, :related_party, 0.9},
              {:company, :evidence_source, 0.8}
            ]
          ])

          # Perform all validations
          EvidenceChain.validate_evidence_chain(result.case_id)
          CaseEntityMapper.validate_mapping_integrity()

          result.case_id
        end
      },
      @benchmark_config
    )
  end

  # Scalability Benchmarks

  defp run_scalability_benchmarks do
    IO.puts("\n📈 Running Scalability Benchmarks...")

    Benchee.run(
      %{
        "create_10_cases" => fn ->
          TestHelpers.clear_all_test_data()
          Enum.map(1..10, fn i ->
            entity = TestHelpers.build_czech_company(id: "scale_entity_#{i}")
            PowerGraphDDBridge.create_case_from_entity(entity, TestHelpers.build_case_options())
          end)
        end,
        "create_50_cases" => fn ->
          TestHelpers.clear_all_test_data()
          Enum.map(1..50, fn i ->
            entity = TestHelpers.build_czech_company(id: "scale_entity_#{i}")
            PowerGraphDDBridge.create_case_from_entity(entity, TestHelpers.build_case_options())
          end)
        end,
        "batch_operations_100" => fn ->
          TestHelpers.clear_all_test_data()
          case_id = "batch_case"

          # Batch link 100 entities
          entity_ids = Enum.map(1..100, &"batch_entity_#{&1}")
          {:ok, _count} = CaseEntityMapper.batch_link_entities(case_id, entity_ids, %{role: :related_party})

          # Add 100 evidence items
          Enum.each(0..99, fn i ->
            evidence_options = TestHelpers.build_evidence_options(:document, chain_position: i)
            EvidenceChain.add_evidence(case_id, evidence_options)
          end)

          case_id
        end,
        "large_dataset_queries" => fn ->
          # Setup: large dataset
          TestHelpers.clear_all_test_data()
          setup_large_dataset()

          # Perform various queries
          results = []

          # Query across multiple cases
          results = [CaseEntityMapper.get_mapping_statistics() | results]

          # Query specific case evidence
          results = [EvidenceChain.get_case_evidence("large_case_1") | results]

          # Validate integrity
          results = [CaseEntityMapper.validate_mapping_integrity() | results]
          results = [EvidenceChain.validate_evidence_chain("large_case_1") | results]

          results
        end
      },
      @benchmark_config
    )
  end

  # Concurrency Benchmarks

  defp run_concurrency_benchmarks do
    IO.puts("\n📈 Running Concurrency Benchmarks...")

    Benchee.run(
      %{
        "concurrent_case_creation_10" => fn ->
          TestHelpers.clear_all_test_data()
          TestHelpers.create_concurrent_cases(10, entity_type: :company)
        end,
        "concurrent_case_creation_20" => fn ->
          TestHelpers.clear_all_test_data()
          TestHelpers.create_concurrent_cases(20, entity_type: :company)
        end,
        "concurrent_entity_linking" => fn ->
          TestHelpers.clear_all_test_data()
          case_id = "concurrent_case"

          # Create 20 concurrent linking operations
          tasks = Enum.map(1..20, fn i ->
            Task.async(fn ->
              entity_id = "concurrent_entity_#{i}"
              CaseEntityMapper.link_entity_to_case(case_id, entity_id, %{
                role: :related_party,
                confidence: 0.8
              })
            end)
          end)

          Enum.map(tasks, &Task.await/1)
        end,
        "concurrent_evidence_addition" => fn ->
          TestHelpers.clear_all_test_data()
          case_id = "concurrent_evidence_case"

          # Create 20 concurrent evidence additions
          tasks = Enum.map(1..20, fn i ->
            Task.async(fn ->
              evidence_options = TestHelpers.build_evidence_options(:document, [
                chain_position: i,
                evidence_data: %{"concurrent_id" => i}
              ])
              EvidenceChain.add_evidence(case_id, evidence_options)
            end)
          end)

          Enum.map(tasks, &Task.await/1)
        end,
        "mixed_concurrent_operations" => fn ->
          TestHelpers.clear_all_test_data()

          # Mix of different concurrent operations
          tasks = [
            # Case creation tasks
            Task.async(fn ->
              entity = TestHelpers.build_czech_company(id: "concurrent_company_1")
              PowerGraphDDBridge.create_case_from_entity(entity, TestHelpers.build_case_options())
            end),
            Task.async(fn ->
              entity = TestHelpers.build_person(id: "concurrent_person_1")
              PowerGraphDDBridge.create_case_from_entity(entity, TestHelpers.build_case_options())
            end),

            # Entity linking tasks
            Task.async(fn ->
              CaseEntityMapper.link_entity_to_case("mixed_case", "mixed_entity_1", %{role: :related_party})
            end),
            Task.async(fn ->
              CaseEntityMapper.link_entity_to_case("mixed_case", "mixed_entity_2", %{role: :evidence_source})
            end),

            # Evidence addition tasks
            Task.async(fn ->
              evidence_options = TestHelpers.build_evidence_options(:document)
              EvidenceChain.add_evidence("mixed_case", evidence_options)
            end),
            Task.async(fn ->
              evidence_options = TestHelpers.build_evidence_options(:testimony)
              EvidenceChain.add_evidence("mixed_case", evidence_options)
            end),

            # Query tasks
            Task.async(fn ->
              CaseEntityMapper.get_mapping_statistics()
            end),
            Task.async(fn ->
              EvidenceChain.get_evidence_statistics("mixed_case")
            end)
          ]

          Enum.map(tasks, &Task.await(&1, 10_000))
        end
      },
      @benchmark_config
    )
  end

  # Helper functions

  defp setup_benchmark_environment do
    IO.puts("🔧 Setting up benchmark environment...")

    # Start required services
    TestHelpers.setup_clean_test_env()

    # Setup mocks for external dependencies
    setup_benchmark_mocks()

    IO.puts("✅ Environment ready")
  end

  defp setup_benchmark_mocks do
    # Mock IntakeCase for benchmarking
    :meck.new(PrismaticDD.IntakeCase, [:non_strict])
    :meck.expect(PrismaticDD.IntakeCase, :create_case, fn params ->
      case_id = "benchmark_case_#{System.unique_integer([:positive])}"
      {:ok, %{
        id: case_id,
        title: params[:title],
        status: :open,
        risk_level: params[:risk_level],
        created_at: DateTime.utc_now()
      }}
    end)

    # Mock PrismaticPowerGraph for entity retrieval
    :meck.new(PrismaticPowerGraph, [:non_strict])
    :meck.expect(PrismaticPowerGraph, :get_entity, fn entity_id ->
      {:ok, %PrismaticPowerGraph.Entity{
        id: entity_id,
        type: :company,
        canonical_name: "Benchmark Entity #{entity_id}",
        identifiers: %{"test_id" => entity_id},
        external: %{},
        metadata: %{},
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }}
    end)

    on_exit(fn ->
      :meck.unload(PrismaticDD.IntakeCase)
      :meck.unload(PrismaticPowerGraph)
    end)
  end

  defp create_diverse_mapping_dataset(base_case_id) do
    roles = [:primary_subject, :related_party, :evidence_source, :witness]
    link_types = [:manual, :automatic, :derived]

    # Create mappings with various roles and types
    Enum.each(1..50, fn i ->
      case_id = if rem(i, 5) == 0, do: "#{base_case_id}_alt_#{div(i, 5)}", else: base_case_id
      entity_id = "diverse_entity_#{i}"
      role = Enum.at(roles, rem(i, 4))
      link_type = Enum.at(link_types, rem(i, 3))
      confidence = 0.5 + rem(i, 5) * 0.1

      CaseEntityMapper.link_entity_to_case(case_id, entity_id, %{
        role: role,
        link_type: link_type,
        confidence: confidence
      })
    end)
  end

  defp create_evidence_dataset(case_id, count) do
    Enum.each(0..(count-1), fn i ->
      evidence_type = [:document, :testimony, :photo, :digital_forensics] |> Enum.at(rem(i, 4))
      evidence_options = TestHelpers.build_evidence_options(evidence_type, chain_position: i)
      EvidenceChain.add_evidence(case_id, evidence_options)
    end)
  end

  defp create_diverse_evidence_dataset(case_id) do
    evidence_types = [:entity_data, :document, :testimony, :digital_forensics, :financial_record, :communication, :photo, :video]
    relevance_levels = [:low, :medium, :high, :critical]

    Enum.each(0..49, fn i ->
      evidence_type = Enum.at(evidence_types, rem(i, 8))
      relevance = Enum.at(relevance_levels, rem(i, 4))
      requires_preservation = rem(i, 3) == 0

      evidence_options = TestHelpers.build_evidence_options(evidence_type, [
        chain_position: i,
        relevance: relevance,
        requires_preservation: requires_preservation,
        confidence: 0.4 + rem(i, 6) * 0.1
      ])

      EvidenceChain.add_evidence(case_id, evidence_options)
    end)
  end

  defp setup_large_dataset do
    # Create 10 cases with comprehensive data
    Enum.each(1..10, fn i ->
      case_id = "large_case_#{i}"

      # Create primary entity
      entity = TestHelpers.build_czech_company(id: "large_entity_#{i}")
      {:ok, ^case_id} = PowerGraphDDBridge.create_case_from_entity(entity, TestHelpers.build_case_options())

      # Add 20 related entities per case
      entity_ids = Enum.map(1..20, &"large_related_#{i}_#{&1}")
      {:ok, _count} = CaseEntityMapper.batch_link_entities(case_id, entity_ids, %{
        role: :related_party,
        confidence: 0.8
      })

      # Add 30 evidence items per case
      Enum.each(0..29, fn j ->
        evidence_type = [:document, :testimony, :photo, :digital_forensics] |> Enum.at(rem(j, 4))
        evidence_options = TestHelpers.build_evidence_options(evidence_type, [
          chain_position: j,
          evidence_data: %{"large_dataset" => true, "case_index" => i, "evidence_index" => j}
        ])
        EvidenceChain.add_evidence(case_id, evidence_options)
      end)
    end)
  end

  # Entry point for running benchmarks
  def run do
    run_all_benchmarks()
  end

  # Allow running individual benchmark groups
  def run_entity_creation, do: run_entity_case_creation_benchmarks()
  def run_mapping, do: run_entity_mapping_benchmarks()
  def run_evidence, do: run_evidence_chain_benchmarks()
  def run_integration, do: run_integration_workflow_benchmarks()
  def run_scalability, do: run_scalability_benchmarks()
  def run_concurrency, do: run_concurrency_benchmarks()
end

# Allow running from command line
if System.argv() |> List.first() == "run" do
  Labs.Academy.DD.Integration.BenchmarkSuite.run()
end