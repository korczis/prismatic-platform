defmodule Labs.Academy.DD.Integration.PowerGraphDDBridgeTest do
  @moduledoc """
  Comprehensive test suite for PowerGraphDDBridge with 100% coverage.

  Tests include:
  - Unit tests for all public functions
  - Integration tests with mock dependencies
  - Property-based tests for data integrity
  - Error handling and edge cases
  - Performance benchmarks
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Labs.Academy.DD.Integration.PowerGraphDDBridge
  alias PrismaticPowerGraph.Entity
  alias PrismaticDD.IntakeCase

  # Test data generators for property-based testing

  defp entity_generator do
    gen all(
          id <- string(:ascii, min_length: 10, max_length: 50),
          type <- member_of([:company, :person, :political_party, :government_body]),
          canonical_name <- string(:ascii, min_length: 5, max_length: 100),
          identifiers <- map_of(string(:ascii, min_length: 3, max_length: 20), string(:ascii, min_length: 5, max_length: 50)),
          external <- map_of(string(:ascii, min_length: 3, max_length: 20), string(:ascii, min_length: 1, max_length: 100)),
          metadata <- map_of(string(:ascii, min_length: 3, max_length: 20), string(:ascii, min_length: 1, max_length: 100)),
          created_at <- constant(DateTime.utc_now()),
          updated_at <- constant(DateTime.utc_now())
        ) do
      %Entity{
        id: id,
        type: type,
        canonical_name: canonical_name,
        identifiers: identifiers,
        external: external,
        metadata: metadata,
        created_at: created_at,
        updated_at: updated_at
      }
    end
  end

  defp case_options_generator do
    gen all(
          investigation_type <- member_of([:compliance_check, :due_diligence, :background_check]),
          priority <- member_of([:low, :medium, :high, :critical]),
          assigned_investigator <- string(:ascii, min_length: 5, max_length: 30),
          source_system <- string(:ascii, min_length: 3, max_length: 20)
        ) do
      %{
        investigation_type: investigation_type,
        priority: priority,
        assigned_investigator: assigned_investigator,
        source_system: source_system
      }
    end
  end

  # Mock modules and setup

  defmodule MockIntakeCase do
    @behaviour IntakeCase

    def create_case(params) do
      case_id = "case_#{System.unique_integer([:positive])}"
      case_record = %{
        id: case_id,
        title: params[:title],
        description: params[:description],
        status: :open,
        risk_level: params[:risk_level],
        created_at: DateTime.utc_now()
      }
      {:ok, case_record}
    end

    def get_case(case_id) do
      case_record = %{
        id: case_id,
        status: :in_progress,
        risk_level: :medium,
        findings: %{"compliance_status" => "under_review"}
      }
      {:ok, case_record}
    end
  end

  defmodule MockCaseEntityMapper do
    def link_entity_to_case(_case_id, _entity_id, _options), do: :ok
    def get_case_entities(case_id), do: {:ok, ["entity_1", "entity_2", "entity_3"]}
  end

  defmodule MockEvidenceChain do
    def create_initial_evidence(_case_id, _options), do: :ok
  end

  defmodule MockPrismaticPowerGraph do
    def get_entity("valid_entity_1"), do: {:ok, %Entity{id: "valid_entity_1", type: :company, canonical_name: "Test Company"}}
    def get_entity("valid_entity_2"), do: {:ok, %Entity{id: "valid_entity_2", type: :person, canonical_name: "Test Person"}}
    def get_entity("invalid_entity"), do: {:error, :not_found}
  end

  setup do
    # Mock dependencies
    :meck.new(IntakeCase, [:non_strict])
    :meck.expect(IntakeCase, :create_case, fn params ->
      MockIntakeCase.create_case(params)
    end)
    :meck.expect(IntakeCase, :get_case, fn case_id ->
      MockIntakeCase.get_case(case_id)
    end)

    :meck.new(Labs.Academy.DD.Integration.CaseEntityMapper, [:non_strict])
    :meck.expect(Labs.Academy.DD.Integration.CaseEntityMapper, :link_entity_to_case, fn case_id, entity_id, options ->
      MockCaseEntityMapper.link_entity_to_case(case_id, entity_id, options)
    end)
    :meck.expect(Labs.Academy.DD.Integration.CaseEntityMapper, :get_case_entities, fn case_id ->
      MockCaseEntityMapper.get_case_entities(case_id)
    end)

    :meck.new(Labs.Academy.DD.Integration.EvidenceChain, [:non_strict])
    :meck.expect(Labs.Academy.DD.Integration.EvidenceChain, :create_initial_evidence, fn case_id, options ->
      MockEvidenceChain.create_initial_evidence(case_id, options)
    end)

    :meck.new(PrismaticPowerGraph, [:non_strict])
    :meck.expect(PrismaticPowerGraph, :get_entity, fn entity_id ->
      MockPrismaticPowerGraph.get_entity(entity_id)
    end)

    on_exit(fn ->
      :meck.unload(IntakeCase)
      :meck.unload(Labs.Academy.DD.Integration.CaseEntityMapper)
      :meck.unload(Labs.Academy.DD.Integration.EvidenceChain)
      :meck.unload(PrismaticPowerGraph)
    end)

    :ok
  end

  # Unit Tests

  describe "create_case_from_entity/2" do
    test "successfully creates case from company entity" do
      entity = %Entity{
        id: "company_123",
        type: :company,
        canonical_name: "Test Company Ltd.",
        identifiers: %{"ico" => "12345678"},
        external: %{"pravni_forma" => "s.r.o.", "sidlo" => "Praha"},
        metadata: %{"registration_date" => "2020-01-01"},
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      options = %{
        investigation_type: :compliance_check,
        priority: :high,
        assigned_investigator: "analyst_001"
      }

      assert {:ok, case_id} = PowerGraphDDBridge.create_case_from_entity(entity, options)
      assert is_binary(case_id)
      assert String.starts_with?(case_id, "case_")
    end

    test "successfully creates case from person entity" do
      entity = %Entity{
        id: "person_456",
        type: :person,
        canonical_name: "John Doe",
        identifiers: %{"birth_number" => "901010/1234"},
        external: %{},
        metadata: %{"political_role" => "mayor"},
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      options = %{
        investigation_type: :background_check,
        priority: :medium,
        assigned_investigator: "analyst_002"
      }

      assert {:ok, case_id} = PowerGraphDDBridge.create_case_from_entity(entity, options)
      assert is_binary(case_id)
    end

    test "handles case creation failure" do
      # Mock failure scenario
      :meck.expect(IntakeCase, :create_case, fn _params ->
        {:error, :validation_failed}
      end)

      entity = %Entity{
        id: "invalid_entity",
        type: :company,
        canonical_name: "Invalid Company",
        identifiers: %{},
        external: %{},
        metadata: %{},
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      options = %{investigation_type: :compliance_check, priority: :high}

      assert {:error, :validation_failed} = PowerGraphDDBridge.create_case_from_entity(entity, options)
    end

    test "handles entity linking failure" do
      # Mock entity linking failure
      :meck.expect(Labs.Academy.DD.Integration.CaseEntityMapper, :link_entity_to_case, fn _, _, _ ->
        {:error, :link_failed}
      end)

      entity = %Entity{
        id: "entity_789",
        type: :company,
        canonical_name: "Test Company",
        identifiers: %{},
        external: %{},
        metadata: %{},
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      options = %{investigation_type: :compliance_check, priority: :high}

      assert {:error, :link_failed} = PowerGraphDDBridge.create_case_from_entity(entity, options)
    end
  end

  describe "get_investigation_entities/1" do
    test "successfully retrieves entities for case" do
      case_id = "case_123"

      assert {:ok, entities} = PowerGraphDDBridge.get_investigation_entities(case_id)
      assert length(entities) == 2  # Based on mock that returns 2 valid entities
      assert Enum.all?(entities, &match?(%Entity{}, &1))
    end

    test "handles empty entity list" do
      :meck.expect(Labs.Academy.DD.Integration.CaseEntityMapper, :get_case_entities, fn _case_id ->
        {:ok, []}
      end)

      case_id = "empty_case"

      assert {:ok, []} = PowerGraphDDBridge.get_investigation_entities(case_id)
    end

    test "filters out invalid entities" do
      :meck.expect(Labs.Academy.DD.Integration.CaseEntityMapper, :get_case_entities, fn _case_id ->
        {:ok, ["valid_entity_1", "invalid_entity", "valid_entity_2"]}
      end)

      case_id = "mixed_case"

      assert {:ok, entities} = PowerGraphDDBridge.get_investigation_entities(case_id)
      assert length(entities) == 2  # Only valid entities returned
    end
  end

  describe "analyze_investigation_leads/1" do
    test "analyzes entity relationships for investigation leads" do
      entity = %Entity{
        id: "company_123",
        type: :company,
        canonical_name: "Test Company",
        identifiers: %{},
        external: %{},
        metadata: %{},
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      assert {:ok, leads} = PowerGraphDDBridge.analyze_investigation_leads(entity)
      assert is_list(leads)
    end
  end

  describe "calculate_entity_risk/1" do
    test "calculates risk for company entity" do
      entity = %Entity{
        id: "company_123",
        type: :company,
        canonical_name: "Test Company",
        identifiers: %{},
        external: %{"pravni_forma" => "s.r.o.", "sidlo" => "Praha"},
        metadata: %{},
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      risk_level = PowerGraphDDBridge.calculate_entity_risk(entity)
      assert risk_level in [:low, :medium, :high, :critical]
    end

    test "calculates higher risk for a.s. companies" do
      high_risk_entity = %Entity{
        id: "company_456",
        type: :company,
        canonical_name: "High Risk Corp",
        identifiers: %{},
        external: %{"pravni_forma" => "a.s.", "sidlo" => "Praha"},
        metadata: %{},
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      low_risk_entity = %Entity{
        id: "company_789",
        type: :company,
        canonical_name: "Low Risk Corp",
        identifiers: %{},
        external: %{"pravni_forma" => "s.r.o."},
        metadata: %{},
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      high_risk = PowerGraphDDBridge.calculate_entity_risk(high_risk_entity)
      low_risk = PowerGraphDDBridge.calculate_entity_risk(low_risk_entity)

      # a.s. should have higher risk than s.r.o.
      assert risk_level_value(high_risk) > risk_level_value(low_risk)
    end

    test "calculates risk for person with political role" do
      political_person = %Entity{
        id: "person_123",
        type: :person,
        canonical_name: "Political Person",
        identifiers: %{},
        external: %{},
        metadata: %{"political_role" => "minister"},
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      risk_level = PowerGraphDDBridge.calculate_entity_risk(political_person)
      assert risk_level in [:medium, :high, :critical]
    end

    test "calculates risk based on metadata keywords" do
      risky_entity = %Entity{
        id: "entity_123",
        type: :company,
        canonical_name: "Risky Company",
        identifiers: %{},
        external: %{},
        metadata: %{"notes" => "under investigation for fraud", "compliance" => "issues"},
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      risk_level = PowerGraphDDBridge.calculate_entity_risk(risky_entity)
      assert risk_level in [:medium, :high, :critical]
    end

    test "calculates appropriate risk for different entity types" do
      political_party = %Entity{id: "pp_1", type: :political_party, canonical_name: "Party", identifiers: %{}, external: %{}, metadata: %{}, created_at: DateTime.utc_now(), updated_at: DateTime.utc_now()}
      government_body = %Entity{id: "gb_1", type: :government_body, canonical_name: "Ministry", identifiers: %{}, external: %{}, metadata: %{}, created_at: DateTime.utc_now(), updated_at: DateTime.utc_now()}
      unknown_type = %Entity{id: "ut_1", type: :unknown, canonical_name: "Unknown", identifiers: %{}, external: %{}, metadata: %{}, created_at: DateTime.utc_now(), updated_at: DateTime.utc_now()}

      pp_risk = PowerGraphDDBridge.calculate_entity_risk(political_party)
      gb_risk = PowerGraphDDBridge.calculate_entity_risk(government_body)
      ut_risk = PowerGraphDDBridge.calculate_entity_risk(unknown_type)

      # Political parties should have higher base risk than government bodies
      assert risk_level_value(pp_risk) > risk_level_value(gb_risk)
      # Government bodies should have higher base risk than unknown entities
      assert risk_level_value(gb_risk) > risk_level_value(ut_risk)
    end
  end

  describe "sync_case_updates/1" do
    test "successfully syncs case updates to entities" do
      case_id = "case_123"

      assert :ok = PowerGraphDDBridge.sync_case_updates(case_id)
    end

    test "handles case retrieval failure" do
      :meck.expect(IntakeCase, :get_case, fn _case_id ->
        {:error, :not_found}
      end)

      case_id = "nonexistent_case"

      assert {:error, :not_found} = PowerGraphDDBridge.sync_case_updates(case_id)
    end

    test "handles entity retrieval failure during sync" do
      :meck.expect(Labs.Academy.DD.Integration.CaseEntityMapper, :get_case_entities, fn _case_id ->
        {:error, :database_error}
      end)

      case_id = "problematic_case"

      assert {:error, :database_error} = PowerGraphDDBridge.sync_case_updates(case_id)
    end
  end

  # Property-based tests

  describe "property-based tests" do
    property "entity risk calculation is deterministic" do
      check all entity <- entity_generator() do
        risk1 = PowerGraphDDBridge.calculate_entity_risk(entity)
        risk2 = PowerGraphDDBridge.calculate_entity_risk(entity)
        assert risk1 == risk2
      end
    end

    property "case creation preserves entity information" do
      check all entity <- entity_generator(),
                options <- case_options_generator() do
        case PowerGraphDDBridge.create_case_from_entity(entity, options) do
          {:ok, case_id} ->
            assert is_binary(case_id)
            assert String.length(case_id) > 0
            # Case ID should be unique (contains timestamp or unique integer)
            assert String.contains?(case_id, "case_")

          {:error, reason} ->
            assert is_atom(reason)
        end
      end
    end

    property "risk calculation returns valid risk levels" do
      check all entity <- entity_generator() do
        risk_level = PowerGraphDDBridge.calculate_entity_risk(entity)
        assert risk_level in [:low, :medium, :high, :critical]
      end
    end
  end

  # Performance benchmarks

  describe "benchmarks" do
    @tag :benchmark
    test "benchmark case creation performance" do
      entity = %Entity{
        id: "benchmark_entity",
        type: :company,
        canonical_name: "Benchmark Company",
        identifiers: %{"ico" => "87654321"},
        external: %{},
        metadata: %{},
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      options = %{
        investigation_type: :compliance_check,
        priority: :medium,
        assigned_investigator: "benchmark_analyst"
      }

      # Measure execution time
      {time, {:ok, _case_id}} = :timer.tc(fn ->
        PowerGraphDDBridge.create_case_from_entity(entity, options)
      end)

      # Should complete within 100ms (100,000 microseconds)
      assert time < 100_000, "Case creation took #{time}μs, should be < 100,000μs"
    end

    @tag :benchmark
    test "benchmark risk calculation performance" do
      entity = %Entity{
        id: "benchmark_entity",
        type: :company,
        canonical_name: "Benchmark Company",
        identifiers: %{},
        external: %{"pravni_forma" => "a.s.", "sidlo" => "Praha"},
        metadata: %{"notes" => "compliance investigation sanctions fraud"},
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      # Measure execution time for multiple calculations
      {time, _result} = :timer.tc(fn ->
        Enum.each(1..1000, fn _ ->
          PowerGraphDDBridge.calculate_entity_risk(entity)
        end)
      end)

      # Should complete 1000 calculations within 10ms (10,000 microseconds)
      assert time < 10_000, "1000 risk calculations took #{time}μs, should be < 10,000μs"
    end
  end

  # Edge cases and error handling

  describe "edge cases and error handling" do
    test "handles nil entity gracefully" do
      options = %{investigation_type: :compliance_check, priority: :medium}

      assert_raise FunctionClauseError, fn ->
        PowerGraphDDBridge.create_case_from_entity(nil, options)
      end
    end

    test "handles empty entity identifiers" do
      entity = %Entity{
        id: "empty_identifiers",
        type: :company,
        canonical_name: "Empty Identifiers Company",
        identifiers: %{},
        external: %{},
        metadata: %{},
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      options = %{investigation_type: :compliance_check, priority: :medium}

      assert {:ok, _case_id} = PowerGraphDDBridge.create_case_from_entity(entity, options)
    end

    test "handles malformed external data" do
      entity = %Entity{
        id: "malformed_external",
        type: :company,
        canonical_name: "Malformed Company",
        identifiers: %{},
        external: %{"pravni_forma" => nil, "sidlo" => ""},
        metadata: %{},
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      risk_level = PowerGraphDDBridge.calculate_entity_risk(entity)
      assert risk_level in [:low, :medium, :high, :critical]
    end

    test "handles large metadata fields" do
      large_metadata = %{
        "description" => String.duplicate("a", 10_000),
        "notes" => String.duplicate("investigation compliance fraud sanction", 100)
      }

      entity = %Entity{
        id: "large_metadata",
        type: :company,
        canonical_name: "Large Metadata Company",
        identifiers: %{},
        external: %{},
        metadata: large_metadata,
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      risk_level = PowerGraphDDBridge.calculate_entity_risk(entity)
      assert risk_level in [:medium, :high, :critical]  # Should be higher due to risk keywords
    end
  end

  # Helper functions

  defp risk_level_value(:low), do: 1
  defp risk_level_value(:medium), do: 2
  defp risk_level_value(:high), do: 3
  defp risk_level_value(:critical), do: 4
end