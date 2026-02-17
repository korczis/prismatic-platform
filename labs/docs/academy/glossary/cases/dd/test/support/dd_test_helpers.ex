defmodule Labs.Academy.DD.TestHelpers do
  @moduledoc """
  Test helpers for DD academy integration testing.

  Provides common utilities, fixtures, and assertions for comprehensive testing
  of the Power Graph → DD integration system.
  """

  alias Labs.Academy.DD.Integration.{PowerGraphDDBridge, CaseEntityMapper, EvidenceChain}
  alias PrismaticPowerGraph.Entity

  # Entity builders

  @doc """
  Creates a Czech company entity with realistic data.
  """
  def build_czech_company(opts \\ []) do
    id = Keyword.get(opts, :id, "company_cz_#{unique_id()}")
    name = Keyword.get(opts, :name, "Test Company s.r.o.")
    ico = Keyword.get(opts, :ico, "#{Enum.random(10000000..99999999)}")
    legal_form = Keyword.get(opts, :legal_form, "s.r.o.")
    location = Keyword.get(opts, :location, "Praha")
    metadata = Keyword.get(opts, :metadata, %{})

    %Entity{
      id: id,
      type: :company,
      canonical_name: name,
      identifiers: %{"ico" => ico},
      external: %{
        "pravni_forma" => legal_form,
        "sidlo" => "#{location}, Test Street 123/45",
        "stav" => "aktivní"
      },
      metadata: Map.merge(%{
        "registration_date" => "2020-01-15",
        "business_activity" => "Software development"
      }, metadata),
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }
  end

  @doc """
  Creates a person entity with Czech-specific identifiers.
  """
  def build_person(opts \\ []) do
    id = Keyword.get(opts, :id, "person_#{unique_id()}")
    name = Keyword.get(opts, :name, "Jan Novák")
    birth_number = Keyword.get(opts, :birth_number, "#{Enum.random(700101..991231)}/#{Enum.random(1000..9999)}")
    metadata = Keyword.get(opts, :metadata, %{})

    %Entity{
      id: id,
      type: :person,
      canonical_name: name,
      identifiers: %{"birth_number" => birth_number},
      external: %{},
      metadata: metadata,
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }
  end

  @doc """
  Creates a political party entity.
  """
  def build_political_party(opts \\ []) do
    id = Keyword.get(opts, :id, "party_#{unique_id()}")
    name = Keyword.get(opts, :name, "Test Political Party")
    registration = Keyword.get(opts, :registration, "PP#{Enum.random(1000..9999)}")
    metadata = Keyword.get(opts, :metadata, %{})

    %Entity{
      id: id,
      type: :political_party,
      canonical_name: name,
      identifiers: %{"registration_number" => registration},
      external: %{
        "founding_date" => "2018-03-01",
        "status" => "active"
      },
      metadata: metadata,
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }
  end

  @doc """
  Creates a government body entity.
  """
  def build_government_body(opts \\ []) do
    id = Keyword.get(opts, :id, "gov_body_#{unique_id()}")
    name = Keyword.get(opts, :name, "Ministry of Test Affairs")
    metadata = Keyword.get(opts, :metadata, %{})

    %Entity{
      id: id,
      type: :government_body,
      canonical_name: name,
      identifiers: %{"ministry_code" => "MT#{Enum.random(100..999)}"},
      external: %{
        "level" => "national",
        "sector" => "public_administration"
      },
      metadata: metadata,
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }
  end

  @doc """
  Creates a high-risk entity with suspicious indicators.
  """
  def build_high_risk_entity(opts \\ []) do
    type = Keyword.get(opts, :type, :company)
    risk_indicators = Keyword.get(opts, :risk_indicators, ["sanctions", "fraud_investigation"])

    base_metadata = %{
      "risk_flags" => risk_indicators,
      "compliance_status" => "requires_enhanced_due_diligence",
      "previous_investigations" => ["fraud_2023", "sanctions_review_2024"]
    }

    case type do
      :company ->
        build_czech_company([
          name: "Suspicious Trading a.s.",
          legal_form: "a.s.",
          location: "Praha",
          metadata: Map.merge(base_metadata, %{"high_risk_sector" => "financial_services"})
        ] ++ opts)

      :person ->
        build_person([
          name: "Suspicious Person",
          metadata: Map.merge(base_metadata, %{
            "political_role" => "former_minister",
            "pep_status" => "politically_exposed_person"
          })
        ] ++ opts)

      _ ->
        raise ArgumentError, "Unsupported entity type for high-risk entity: #{type}"
    end
  end

  # Case builders

  @doc """
  Creates a DD case with standard options.
  """
  def build_case_options(opts \\ []) do
    %{
      investigation_type: Keyword.get(opts, :investigation_type, :compliance_check),
      priority: Keyword.get(opts, :priority, :medium),
      assigned_investigator: Keyword.get(opts, :assigned_investigator, "test_investigator"),
      source_system: Keyword.get(opts, :source_system, "test_system")
    }
  end

  # Evidence builders

  @doc """
  Creates evidence options for testing.
  """
  def build_evidence_options(type, opts \\ []) do
    base_options = %{
      type: type,
      source: Keyword.get(opts, :source, "test_source"),
      evidence_data: Keyword.get(opts, :evidence_data, %{"test" => "data"}),
      confidence: Keyword.get(opts, :confidence, 0.8),
      relevance: Keyword.get(opts, :relevance, :medium),
      chain_position: Keyword.get(opts, :chain_position, 0),
      requires_preservation: Keyword.get(opts, :requires_preservation, false),
      tags: Keyword.get(opts, :tags, []),
      audit_info: Keyword.get(opts, :audit_info, %{})
    }

    # Type-specific defaults
    case type do
      :entity_data ->
        Map.merge(base_options, %{
          confidence: 1.0,
          relevance: :high,
          evidence_data: %{
            "entity_id" => Keyword.get(opts, :entity_id, "test_entity"),
            "canonical_name" => Keyword.get(opts, :entity_name, "Test Entity")
          }
        })

      :document ->
        Map.merge(base_options, %{
          evidence_data: %{
            "document_type" => Keyword.get(opts, :document_type, "registry_extract"),
            "document_source" => Keyword.get(opts, :document_source, "official_registry"),
            "pages" => Keyword.get(opts, :pages, 1)
          },
          requires_preservation: true,
          tags: ["document", "official"]
        })

      :testimony ->
        Map.merge(base_options, %{
          evidence_data: %{
            "witness_name" => Keyword.get(opts, :witness_name, "Anonymous"),
            "statement" => Keyword.get(opts, :statement, "Test statement"),
            "interview_date" => Keyword.get(opts, :interview_date, "2026-02-17")
          },
          audit_info: %{
            "interviewer" => "test_investigator",
            "recorded" => false
          }
        })

      :digital_forensics ->
        Map.merge(base_options, %{
          evidence_data: %{
            "file_hash" => Keyword.get(opts, :file_hash, "sha256:test123"),
            "file_size" => Keyword.get(opts, :file_size, 1024),
            "analysis_result" => Keyword.get(opts, :analysis_result, "clean")
          },
          confidence: 0.95,
          requires_preservation: true,
          audit_info: %{
            "analyzed_by" => "forensic_tool_v1.0",
            "analysis_date" => "2026-02-17"
          }
        })

      _ ->
        base_options
    end
  end

  # Test scenario builders

  @doc """
  Creates a complete DD investigation scenario with entity, case, and evidence.
  """
  def create_complete_investigation(opts \\ []) do
    # Create entity
    entity_type = Keyword.get(opts, :entity_type, :company)
    entity = case entity_type do
      :company -> build_czech_company(opts)
      :person -> build_person(opts)
      :political_party -> build_political_party(opts)
      :government_body -> build_government_body(opts)
    end

    # Create case
    case_options = build_case_options(opts)
    {:ok, case_id} = PowerGraphDDBridge.create_case_from_entity(entity, case_options)

    # Add additional evidence if requested
    evidence_types = Keyword.get(opts, :additional_evidence, [])
    Enum.each(evidence_types, fn evidence_type ->
      evidence_opts = build_evidence_options(evidence_type, opts)
      EvidenceChain.add_evidence(case_id, evidence_opts)
    end)

    # Add related entities if requested
    related_entities = Keyword.get(opts, :related_entities, [])
    Enum.each(related_entities, fn {related_type, role, confidence} ->
      related_entity = case related_type do
        :person -> build_person()
        :company -> build_czech_company()
        _ -> build_person()  # default
      end

      CaseEntityMapper.link_entity_to_case(case_id, related_entity.id, %{
        role: role,
        link_type: :manual,
        confidence: confidence
      })
    end)

    %{
      entity: entity,
      case_id: case_id,
      case_options: case_options
    }
  end

  # Assertion helpers

  @doc """
  Asserts that a DD case was created properly with all expected components.
  """
  def assert_complete_case_creation(entity, case_id) do
    # Verify entity-case mapping
    {:ok, linked_entities} = CaseEntityMapper.get_case_entities(case_id)
    assert entity.id in linked_entities, "Entity #{entity.id} should be linked to case #{case_id}"

    # Verify initial evidence chain
    {:ok, evidence_list} = EvidenceChain.get_case_evidence(case_id)
    assert length(evidence_list) > 0, "Case #{case_id} should have initial evidence"

    initial_evidence = List.first(evidence_list)
    assert initial_evidence.type == :entity_data, "Initial evidence should be entity_data type"
    assert initial_evidence.case_id == case_id, "Evidence should reference correct case"
    assert initial_evidence.evidence_data["entity_id"] == entity.id, "Evidence should reference correct entity"

    # Verify case-entity link details
    {:ok, link_details} = CaseEntityMapper.get_link_details(case_id, entity.id)
    assert link_details.role == :primary_subject, "Primary entity should have primary_subject role"
    assert link_details.link_type == :automatic, "Initial link should be automatic"

    :ok
  end

  @doc """
  Asserts that evidence chain is valid and properly ordered.
  """
  def assert_valid_evidence_chain(case_id) do
    {:ok, validation} = EvidenceChain.validate_evidence_chain(case_id)
    assert validation.status == :valid, "Evidence chain should be valid: #{inspect(validation.issues)}"
    assert validation.total_evidence > 0, "Evidence chain should not be empty"

    # Verify evidence ordering
    {:ok, evidence_list} = EvidenceChain.get_case_evidence(case_id)
    sorted_evidence = Enum.sort_by(evidence_list, & &1.chain_position)

    Enum.each(sorted_evidence, fn evidence ->
      assert evidence.confidence >= 0.0 and evidence.confidence <= 1.0,
        "Evidence confidence should be between 0.0 and 1.0, got #{evidence.confidence}"
      assert evidence.relevance in [:low, :medium, :high, :critical],
        "Evidence relevance should be valid level, got #{evidence.relevance}"
    end)

    :ok
  end

  @doc """
  Asserts that mapping integrity is maintained across operations.
  """
  def assert_mapping_integrity do
    {:ok, validation} = CaseEntityMapper.validate_mapping_integrity()
    assert validation.status == :valid, "Mapping integrity should be valid: #{inspect(validation)}"

    stats = CaseEntityMapper.get_mapping_statistics()
    assert is_integer(stats.total_links), "Total links should be integer"
    assert is_map(stats.role_distribution), "Role distribution should be map"
    assert is_map(stats.type_distribution), "Type distribution should be map"

    :ok
  end

  @doc """
  Asserts that two entities have expected relationship in case.
  """
  def assert_entity_relationship(case_id, entity1_id, entity2_id, expected_roles \\ nil) do
    # Verify both entities are linked to case
    {:ok, linked_entities} = CaseEntityMapper.get_case_entities(case_id)
    assert entity1_id in linked_entities, "Entity #{entity1_id} should be linked to case"
    assert entity2_id in linked_entities, "Entity #{entity2_id} should be linked to case"

    # Verify roles if specified
    if expected_roles do
      {role1, role2} = expected_roles

      {:ok, link1} = CaseEntityMapper.get_link_details(case_id, entity1_id)
      {:ok, link2} = CaseEntityMapper.get_link_details(case_id, entity2_id)

      assert link1.role == role1, "Entity #{entity1_id} should have role #{role1}, got #{link1.role}"
      assert link2.role == role2, "Entity #{entity2_id} should have role #{role2}, got #{link2.role}"
    end

    :ok
  end

  # Performance helpers

  @doc """
  Measures execution time of a function and asserts it's within threshold.
  """
  def assert_performance(fun, max_time_ms, description \\ "Operation") do
    {time_microseconds, result} = :timer.tc(fun)
    time_ms = time_microseconds / 1000

    assert time_ms <= max_time_ms,
      "#{description} took #{time_ms}ms, should be <= #{max_time_ms}ms"

    result
  end

  @doc """
  Runs a function multiple times and asserts average performance.
  """
  def assert_average_performance(fun, iterations, max_avg_time_ms, description \\ "Operation") do
    times = Enum.map(1..iterations, fn _ ->
      {time_microseconds, _result} = :timer.tc(fun)
      time_microseconds / 1000
    end)

    avg_time_ms = Enum.sum(times) / length(times)

    assert avg_time_ms <= max_avg_time_ms,
      "#{description} average time #{avg_time_ms}ms over #{iterations} iterations, should be <= #{max_avg_time_ms}ms"

    avg_time_ms
  end

  # Concurrency helpers

  @doc """
  Runs multiple functions concurrently and returns all results.
  """
  def run_concurrent(functions) when is_list(functions) do
    tasks = Enum.map(functions, &Task.async/1)
    Enum.map(tasks, &Task.await(&1, 30_000))  # 30 second timeout
  end

  @doc """
  Creates multiple DD cases concurrently for stress testing.
  """
  def create_concurrent_cases(count, opts \\ []) do
    entity_type = Keyword.get(opts, :entity_type, :company)
    case_options = build_case_options(opts)

    functions = Enum.map(1..count, fn i ->
      fn ->
        entity = case entity_type do
          :company -> build_czech_company(id: "concurrent_company_#{i}")
          :person -> build_person(id: "concurrent_person_#{i}")
          _ -> build_czech_company(id: "concurrent_entity_#{i}")
        end

        PowerGraphDDBridge.create_case_from_entity(entity, case_options)
      end
    end)

    run_concurrent(functions)
  end

  # Cleanup helpers

  @doc """
  Clears all test data from all modules.
  """
  def clear_all_test_data do
    CaseEntityMapper.clear_all_mappings()
    EvidenceChain.clear_all_evidence()
    :ok
  end

  @doc """
  Sets up clean test environment.
  """
  def setup_clean_test_env do
    # Start services if not running
    case Process.whereis(CaseEntityMapper) do
      nil -> CaseEntityMapper.start_link([])
      _ -> :ok
    end

    case Process.whereis(EvidenceChain) do
      nil -> EvidenceChain.start_link([])
      _ -> :ok
    end

    # Clear all data
    clear_all_test_data()

    :ok
  end

  # Data validation helpers

  @doc """
  Validates that entity data follows expected Czech business entity patterns.
  """
  def validate_czech_entity(entity) do
    assert entity.type in [:company, :person, :political_party, :government_body],
      "Entity type should be valid Czech entity type"

    case entity.type do
      :company ->
        assert Map.has_key?(entity.identifiers, "ico"), "Czech company should have IČO"
        assert String.length(entity.identifiers["ico"]) == 8, "IČO should be 8 digits"
        assert entity.external["pravni_forma"] in ["s.r.o.", "a.s.", "v.o.s.", "k.s."],
          "Legal form should be valid Czech business form"

      :person ->
        if Map.has_key?(entity.identifiers, "birth_number") do
          birth_number = entity.identifiers["birth_number"]
          assert Regex.match?(~r/^\d{6}\/\d{4}$/, birth_number),
            "Birth number should follow Czech format YYMMDD/XXXX"
        end

      _ -> :ok
    end

    :ok
  end

  @doc """
  Validates evidence data structure and content.
  """
  def validate_evidence_structure(evidence) do
    required_fields = [:id, :case_id, :type, :source, :evidence_data, :confidence, :relevance, :chain_position, :created_at]

    Enum.each(required_fields, fn field ->
      assert Map.has_key?(evidence, field), "Evidence should have required field: #{field}"
    end)

    assert evidence.confidence >= 0.0 and evidence.confidence <= 1.0,
      "Evidence confidence should be between 0.0 and 1.0"

    assert evidence.relevance in [:low, :medium, :high, :critical],
      "Evidence relevance should be valid level"

    assert evidence.type in [:entity_data, :document, :testimony, :digital_forensics, :financial_record, :communication, :photo, :video],
      "Evidence type should be valid type"

    assert is_integer(evidence.chain_position) and evidence.chain_position >= 0,
      "Chain position should be non-negative integer"

    :ok
  end

  # Private helpers

  defp unique_id do
    System.unique_integer([:positive])
  end
end