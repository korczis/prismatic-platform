defmodule PrismaticSafety.AtomSafetyTest do
  @moduledoc """
  Comprehensive regression tests for PrismaticSafety.AtomSafety.

  Tests the bounded atom conversion infrastructure that prevents
  unbounded String.to_atom/1 usage from exhausting the BEAM atom table.

  ## Test Coverage

  1. Allowlist domain correctness (every domain, every entry)
  2. Boundary enforcement (rejection of unknown strings)
  3. Safe atomize_keys recursive behavior
  4. Atom table exhaustion prevention (memory safety regression)
  5. API contract validation (return types, error tuples)
  6. Domain introspection (diagnostics, listing)
  7. Edge cases (nil, empty string, non-string input, unicode)
  """

  use ExUnit.Case, async: true

  alias PrismaticSafety.AtomSafety

  # ============================================================================
  # Domain Correctness Tests
  # ============================================================================

  describe "safe_to_atom/2 with valid inputs" do
    test "converts known runtime environment strings" do
      assert {:ok, :prod} = AtomSafety.safe_to_atom("prod", :runtime_env)
      assert {:ok, :dev} = AtomSafety.safe_to_atom("dev", :runtime_env)
      assert {:ok, :test} = AtomSafety.safe_to_atom("test", :runtime_env)
      assert {:ok, :staging} = AtomSafety.safe_to_atom("staging", :runtime_env)
    end

    test "converts known export format strings" do
      assert {:ok, :json} = AtomSafety.safe_to_atom("json", :export_formats)
      assert {:ok, :csv} = AtomSafety.safe_to_atom("csv", :export_formats)
      assert {:ok, :pdf} = AtomSafety.safe_to_atom("pdf", :export_formats)
      assert {:ok, :html} = AtomSafety.safe_to_atom("html", :export_formats)
      assert {:ok, :markdown} = AtomSafety.safe_to_atom("markdown", :export_formats)
      assert {:ok, :xml} = AtomSafety.safe_to_atom("xml", :export_formats)
    end

    test "converts known compliance framework strings" do
      assert {:ok, :nis2} = AtomSafety.safe_to_atom("nis2", :compliance_frameworks)
      assert {:ok, :zkb} = AtomSafety.safe_to_atom("zkb", :compliance_frameworks)
      assert {:ok, :gdpr} = AtomSafety.safe_to_atom("gdpr", :compliance_frameworks)
      assert {:ok, :iso27001} = AtomSafety.safe_to_atom("iso27001", :compliance_frameworks)
    end

    test "converts known asset type strings" do
      assert {:ok, :all} = AtomSafety.safe_to_atom("all", :asset_types)
      assert {:ok, :domain} = AtomSafety.safe_to_atom("domain", :asset_types)
      assert {:ok, :ip} = AtomSafety.safe_to_atom("ip", :asset_types)
      assert {:ok, :certificate} = AtomSafety.safe_to_atom("certificate", :asset_types)
    end

    test "converts known dashboard tab strings" do
      assert {:ok, :overview} = AtomSafety.safe_to_atom("overview", :dashboard_tabs)
      assert {:ok, :assets} = AtomSafety.safe_to_atom("assets", :dashboard_tabs)
      assert {:ok, :compliance} = AtomSafety.safe_to_atom("compliance", :dashboard_tabs)
      assert {:ok, :monitoring} = AtomSafety.safe_to_atom("monitoring", :dashboard_tabs)
    end

    test "converts known metric name strings" do
      assert {:ok, :quality_score} = AtomSafety.safe_to_atom("quality_score", :metric_names)
      assert {:ok, :test_coverage} = AtomSafety.safe_to_atom("test_coverage", :metric_names)
      assert {:ok, :memory_usage} = AtomSafety.safe_to_atom("memory_usage", :metric_names)
      assert {:ok, :atom_count} = AtomSafety.safe_to_atom("atom_count", :metric_names)
    end

    test "converts known evo parameter strings" do
      assert {:ok, :mutation_rate} =
               AtomSafety.safe_to_atom("mutation_rate", :evo_parameter_names)

      assert {:ok, :crossover_rate} =
               AtomSafety.safe_to_atom("crossover_rate", :evo_parameter_names)

      assert {:ok, :population_size} =
               AtomSafety.safe_to_atom("population_size", :evo_parameter_names)
    end

    test "converts known evil JSON key strings" do
      assert {:ok, :id} = AtomSafety.safe_to_atom("id", :evil_json_keys)
      assert {:ok, :name} = AtomSafety.safe_to_atom("name", :evil_json_keys)
      assert {:ok, :category} = AtomSafety.safe_to_atom("category", :evil_json_keys)
      assert {:ok, :description} = AtomSafety.safe_to_atom("description", :evil_json_keys)
      assert {:ok, :severity_weight} = AtomSafety.safe_to_atom("severity_weight", :evil_json_keys)
    end

    test "converts known OSINT adapter name strings" do
      assert {:ok, :ares} = AtomSafety.safe_to_atom("ares", :osint_adapter_names)
      assert {:ok, :cnb} = AtomSafety.safe_to_atom("cnb", :osint_adapter_names)
      assert {:ok, :court_cases} = AtomSafety.safe_to_atom("court_cases", :osint_adapter_names)

      assert {:ok, :commercial_register} =
               AtomSafety.safe_to_atom("commercial_register", :osint_adapter_names)
    end

    test "converts known knowledge domain strings" do
      assert {:ok, :general} = AtomSafety.safe_to_atom("general", :knowledge_domains)
      assert {:ok, :documentation} = AtomSafety.safe_to_atom("documentation", :knowledge_domains)
      assert {:ok, :security} = AtomSafety.safe_to_atom("security", :knowledge_domains)
    end

    test "converts known evaluator type strings" do
      assert {:ok, :performance} = AtomSafety.safe_to_atom("performance", :evaluator_types)

      assert {:ok, :risk_optimization} =
               AtomSafety.safe_to_atom("risk_optimization", :evaluator_types)

      assert {:ok, :multi_objective} =
               AtomSafety.safe_to_atom("multi_objective", :evaluator_types)
    end

    test "converts known sort field strings" do
      assert {:ok, :name} = AtomSafety.safe_to_atom("name", :sort_fields)
      assert {:ok, :status} = AtomSafety.safe_to_atom("status", :sort_fields)
      assert {:ok, :risk} = AtomSafety.safe_to_atom("risk", :sort_fields)
      assert {:ok, :score} = AtomSafety.safe_to_atom("score", :sort_fields)
    end

    test "converts known risk trend strings" do
      assert {:ok, :improving} = AtomSafety.safe_to_atom("improving", :risk_trends)
      assert {:ok, :stable} = AtomSafety.safe_to_atom("stable", :risk_trends)
      assert {:ok, :degrading} = AtomSafety.safe_to_atom("degrading", :risk_trends)
    end

    test "converts known platform name strings" do
      assert {:ok, :twitter} = AtomSafety.safe_to_atom("twitter", :platform_names)
      assert {:ok, :linkedin} = AtomSafety.safe_to_atom("linkedin", :platform_names)
      assert {:ok, :reddit} = AtomSafety.safe_to_atom("reddit", :platform_names)
    end

    test "converts known task format strings" do
      assert {:ok, :text} = AtomSafety.safe_to_atom("text", :task_formats)
      assert {:ok, :json} = AtomSafety.safe_to_atom("json", :task_formats)
      assert {:ok, :table} = AtomSafety.safe_to_atom("table", :task_formats)
    end
  end

  # ============================================================================
  # Boundary Enforcement Tests (Rejection of Unknown Strings)
  # ============================================================================

  describe "safe_to_atom/2 with invalid inputs" do
    test "rejects unknown strings in export_formats" do
      assert {:error, {:not_allowed, "yaml"}} = AtomSafety.safe_to_atom("yaml", :export_formats)
      assert {:error, {:not_allowed, "docx"}} = AtomSafety.safe_to_atom("docx", :export_formats)
    end

    test "rejects unknown strings in compliance_frameworks" do
      assert {:error, {:not_allowed, "hipaa"}} =
               AtomSafety.safe_to_atom("hipaa", :compliance_frameworks)

      assert {:error, {:not_allowed, "unknown_framework"}} =
               AtomSafety.safe_to_atom("unknown_framework", :compliance_frameworks)
    end

    test "rejects unknown strings in runtime_env" do
      assert {:error, {:not_allowed, "production"}} =
               AtomSafety.safe_to_atom("production", :runtime_env)

      assert {:error, {:not_allowed, "development"}} =
               AtomSafety.safe_to_atom("development", :runtime_env)
    end

    test "rejects unknown domain" do
      assert {:error, {:unknown_domain, :nonexistent_domain}} =
               AtomSafety.safe_to_atom("test", :nonexistent_domain)
    end

    test "rejects nil input" do
      assert {:error, {:not_allowed, "nil"}} = AtomSafety.safe_to_atom(nil, :export_formats)
    end

    test "rejects non-string input" do
      assert {:error, {:not_allowed, "non_string_input"}} =
               AtomSafety.safe_to_atom(123, :export_formats)

      assert {:error, {:not_allowed, "non_string_input"}} =
               AtomSafety.safe_to_atom(:atom, :export_formats)

      assert {:error, {:not_allowed, "non_string_input"}} =
               AtomSafety.safe_to_atom([], :export_formats)
    end

    test "rejects empty string" do
      assert {:error, {:not_allowed, ""}} = AtomSafety.safe_to_atom("", :export_formats)
    end

    test "rejects strings with injection attempts" do
      assert {:error, {:not_allowed, "json; DROP TABLE users"}} =
               AtomSafety.safe_to_atom("json; DROP TABLE users", :export_formats)

      assert {:error, {:not_allowed, "<script>alert(1)</script>"}} =
               AtomSafety.safe_to_atom("<script>alert(1)</script>", :export_formats)
    end

    test "rejects very long strings without crashing" do
      long_string = String.duplicate("a", 10_000)

      assert {:error, {:not_allowed, ^long_string}} =
               AtomSafety.safe_to_atom(long_string, :export_formats)
    end

    test "rejects unicode strings not in allowlist" do
      assert {:error, {:not_allowed, _}} =
               AtomSafety.safe_to_atom("json", :export_formats)
               |> then(fn _ ->
                 AtomSafety.safe_to_atom("jsn", :export_formats)
               end)
    end
  end

  # ============================================================================
  # safe_to_atom!/3 (with default) Tests
  # ============================================================================

  describe "safe_to_atom!/3 returns correct value or default" do
    test "returns atom for valid input" do
      assert :json == AtomSafety.safe_to_atom!("json", :export_formats, :fallback)
      assert :nis2 == AtomSafety.safe_to_atom!("nis2", :compliance_frameworks, :unknown)
      assert :overview == AtomSafety.safe_to_atom!("overview", :dashboard_tabs, :default)
    end

    test "returns default for invalid input" do
      assert :json == AtomSafety.safe_to_atom!("invalid", :export_formats, :json)
      assert :unknown == AtomSafety.safe_to_atom!("hipaa", :compliance_frameworks, :unknown)
      assert :overview == AtomSafety.safe_to_atom!("nonexistent_tab", :dashboard_tabs, :overview)
    end

    test "returns default for nil input" do
      assert :json == AtomSafety.safe_to_atom!(nil, :export_formats, :json)
    end

    test "returns default for unknown domain" do
      assert :fallback == AtomSafety.safe_to_atom!("test", :nonexistent, :fallback)
    end
  end

  # ============================================================================
  # safe_to_atoms/2 (list conversion) Tests
  # ============================================================================

  describe "safe_to_atoms/2 converts list of strings" do
    test "converts all valid strings" do
      assert [:nis2, :zkb] = AtomSafety.safe_to_atoms(["nis2", "zkb"], :compliance_frameworks)
    end

    test "filters out invalid strings" do
      result = AtomSafety.safe_to_atoms(["nis2", "invalid", "zkb"], :compliance_frameworks)
      assert [:nis2, :zkb] = result
    end

    test "returns empty list for all invalid strings" do
      assert [] = AtomSafety.safe_to_atoms(["invalid1", "invalid2"], :compliance_frameworks)
    end

    test "returns empty list for empty input" do
      assert [] = AtomSafety.safe_to_atoms([], :compliance_frameworks)
    end
  end

  # ============================================================================
  # safe_atomize_keys/2 Tests
  # ============================================================================

  describe "safe_atomize_keys/2" do
    test "atomizes known keys from evil JSON domain" do
      input = %{"id" => "test", "name" => "test_name", "category" => "bias"}
      result = AtomSafety.safe_atomize_keys(input, :evil_json_keys)

      assert %{id: "test", name: "test_name", category: "bias"} = result
    end

    test "preserves unknown keys as strings" do
      input = %{"id" => "test", "unknown_field" => "value"}
      result = AtomSafety.safe_atomize_keys(input, :evil_json_keys)

      assert result[:id] == "test"
      assert result["unknown_field"] == "value"
    end

    test "recursively processes nested maps" do
      input = %{
        "id" => "outer",
        "linguistic_markers" => %{
          "name" => "inner_name",
          "nested_unknown" => "preserved"
        }
      }

      result = AtomSafety.safe_atomize_keys(input, :evil_json_keys)

      assert result[:id] == "outer"
      inner = result[:linguistic_markers]
      assert inner[:name] == "inner_name"
      assert inner["nested_unknown"] == "preserved"
    end

    test "processes lists within maps" do
      input = %{
        "id" => "test",
        "exploitation_vectors" => [
          %{"name" => "vector1"},
          %{"name" => "vector2"}
        ]
      }

      result = AtomSafety.safe_atomize_keys(input, :evil_json_keys)

      assert result[:id] == "test"
      [first, second] = result[:exploitation_vectors]
      assert first[:name] == "vector1"
      assert second[:name] == "vector2"
    end

    test "handles empty map" do
      assert %{} = AtomSafety.safe_atomize_keys(%{}, :evil_json_keys)
    end

    test "handles non-map input gracefully" do
      assert "string" = AtomSafety.safe_atomize_keys("string", :evil_json_keys)
      assert 42 = AtomSafety.safe_atomize_keys(42, :evil_json_keys)
      assert nil == AtomSafety.safe_atomize_keys(nil, :evil_json_keys)
    end

    test "handles unknown domain by returning map unchanged" do
      input = %{"key" => "value"}
      assert ^input = AtomSafety.safe_atomize_keys(input, :nonexistent_domain)
    end
  end

  # ============================================================================
  # Domain Introspection Tests
  # ============================================================================

  describe "domains/0" do
    test "returns list of all registered domains" do
      domains = AtomSafety.domains()
      assert is_list(domains)
      assert :export_formats in domains
      assert :compliance_frameworks in domains
      assert :asset_types in domains
      assert :dashboard_tabs in domains
      assert :metric_names in domains
      assert :evo_parameter_names in domains
      assert :evil_json_keys in domains
      assert :osint_adapter_names in domains
      assert :knowledge_domains in domains
      assert :runtime_env in domains
      assert :sort_fields in domains
      assert :risk_trends in domains
      assert :evaluator_types in domains
      assert :platform_names in domains
      assert :task_formats in domains
    end
  end

  describe "get_allowlist/1" do
    test "returns allowlist for known domain" do
      assert {:ok, allowlist} = AtomSafety.get_allowlist(:export_formats)
      assert is_map(allowlist)
      assert Map.has_key?(allowlist, "json")
    end

    test "returns error for unknown domain" do
      assert {:error, {:unknown_domain, :fake}} = AtomSafety.get_allowlist(:fake)
    end
  end

  describe "allowed?/2" do
    test "returns true for allowed strings" do
      assert AtomSafety.allowed?("json", :export_formats)
      assert AtomSafety.allowed?("nis2", :compliance_frameworks)
      assert AtomSafety.allowed?("overview", :dashboard_tabs)
    end

    test "returns false for disallowed strings" do
      refute AtomSafety.allowed?("yaml", :export_formats)
      refute AtomSafety.allowed?("hipaa", :compliance_frameworks)
      refute AtomSafety.allowed?("nonexistent", :dashboard_tabs)
    end
  end

  describe "total_registered_atoms/0" do
    test "returns positive integer" do
      total = AtomSafety.total_registered_atoms()
      assert is_integer(total)
      assert total > 0
    end

    test "total is bounded (under 1000)" do
      # The allowlist system should never have more than 1000 entries total
      # This ensures bounded atom creation
      assert AtomSafety.total_registered_atoms() < 1000
    end
  end

  describe "atom_table_diagnostics/0" do
    test "returns complete diagnostics map" do
      diag = AtomSafety.atom_table_diagnostics()

      assert is_integer(diag.atom_count)
      assert is_integer(diag.atom_limit)
      assert is_float(diag.usage_ratio)
      assert is_integer(diag.registered_allowlist_atoms)
      assert diag.status in [:healthy, :warning, :critical, :emergency]
    end

    test "atom count is less than limit" do
      diag = AtomSafety.atom_table_diagnostics()
      assert diag.atom_count < diag.atom_limit
    end

    test "usage ratio is between 0 and 1" do
      diag = AtomSafety.atom_table_diagnostics()
      assert diag.usage_ratio >= 0.0
      assert diag.usage_ratio <= 1.0
    end

    test "registered atoms match total_registered_atoms/0" do
      diag = AtomSafety.atom_table_diagnostics()
      assert diag.registered_allowlist_atoms == AtomSafety.total_registered_atoms()
    end
  end

  # ============================================================================
  # Memory Safety Regression Tests
  # ============================================================================

  describe "memory safety - atom table exhaustion prevention" do
    test "processing 10,000 random strings does not create new atoms" do
      initial_count = :erlang.system_info(:atom_count)

      # Simulate an attacker sending 10,000 unique strings
      for i <- 1..10_000 do
        AtomSafety.safe_to_atom("attacker_payload_#{i}", :export_formats)
      end

      final_count = :erlang.system_info(:atom_count)

      # Allow small overhead for test framework itself, but no atom leak
      # The key invariant: we should NOT have created 10,000 new atoms
      assert final_count - initial_count < 50,
             "ATOM TABLE LEAK DETECTED: Created #{final_count - initial_count} new atoms " <>
               "from 10,000 invalid inputs. Expected near-zero growth."
    end

    test "processing 10,000 random strings through safe_to_atom! does not create atoms" do
      initial_count = :erlang.system_info(:atom_count)

      for i <- 1..10_000 do
        AtomSafety.safe_to_atom!("dynamic_param_#{i}", :dashboard_tabs, :overview)
      end

      final_count = :erlang.system_info(:atom_count)

      assert final_count - initial_count < 50,
             "ATOM TABLE LEAK DETECTED: Created #{final_count - initial_count} new atoms " <>
               "from safe_to_atom!/3 with 10,000 invalid inputs."
    end

    test "processing 10,000 maps through safe_atomize_keys does not create atoms" do
      initial_count = :erlang.system_info(:atom_count)

      for i <- 1..10_000 do
        AtomSafety.safe_atomize_keys(
          %{"attacker_key_#{i}" => "value", "id" => "known"},
          :evil_json_keys
        )
      end

      final_count = :erlang.system_info(:atom_count)

      assert final_count - initial_count < 50,
             "ATOM TABLE LEAK DETECTED: Created #{final_count - initial_count} new atoms " <>
               "from safe_atomize_keys with 10,000 unknown keys."
    end

    test "safe_to_atoms/2 does not create atoms from invalid list items" do
      initial_count = :erlang.system_info(:atom_count)

      invalid_list = Enum.map(1..5_000, &"malicious_framework_#{&1}")
      AtomSafety.safe_to_atoms(invalid_list, :compliance_frameworks)

      final_count = :erlang.system_info(:atom_count)

      assert final_count - initial_count < 50,
             "ATOM TABLE LEAK DETECTED: Created #{final_count - initial_count} new atoms " <>
               "from safe_to_atoms with 5,000 invalid inputs."
    end
  end

  # ============================================================================
  # Allowlist Completeness & Consistency Tests
  # ============================================================================

  describe "allowlist structural integrity" do
    test "all allowlists have string keys and atom values" do
      for {domain, allowlist} <- AtomSafety.allowlists() do
        for {key, value} <- allowlist do
          assert is_binary(key),
                 "Domain #{domain}: key #{inspect(key)} is not a string"

          assert is_atom(value),
                 "Domain #{domain}: value #{inspect(value)} for key #{inspect(key)} is not an atom"
        end
      end
    end

    test "all allowlists have unique values (no duplicate atoms within domain)" do
      for {domain, allowlist} <- AtomSafety.allowlists() do
        values = Map.values(allowlist)
        unique_values = Enum.uniq(values)

        assert length(values) == length(unique_values),
               "Domain #{domain}: has duplicate atom values: #{inspect(values -- unique_values)}"
      end
    end

    test "no single domain exceeds 100 entries" do
      for {domain, allowlist} <- AtomSafety.allowlists() do
        assert map_size(allowlist) <= 100,
               "Domain #{domain}: has #{map_size(allowlist)} entries, exceeding 100-entry limit"
      end
    end

    test "every domain has at least one entry" do
      for {domain, allowlist} <- AtomSafety.allowlists() do
        assert map_size(allowlist) > 0,
               "Domain #{domain}: is empty"
      end
    end
  end

  # ============================================================================
  # Cross-Domain Isolation Tests
  # ============================================================================

  describe "cross-domain isolation" do
    test "same string can map to same atom in different domains" do
      # "performance" exists in both metric_names and evaluator_types
      assert {:ok, :performance} = AtomSafety.safe_to_atom("performance", :metric_names)
      assert {:ok, :performance} = AtomSafety.safe_to_atom("performance", :evaluator_types)
    end

    test "domain-specific string is rejected in wrong domain" do
      # "mutation_rate" is in evo_parameter_names but not in export_formats
      assert {:ok, :mutation_rate} =
               AtomSafety.safe_to_atom("mutation_rate", :evo_parameter_names)

      assert {:error, {:not_allowed, "mutation_rate"}} =
               AtomSafety.safe_to_atom("mutation_rate", :export_formats)
    end
  end

  # ============================================================================
  # Concurrency Safety Tests
  # ============================================================================

  describe "concurrent access safety" do
    test "concurrent safe_to_atom calls produce consistent results" do
      tasks =
        for _ <- 1..100 do
          Task.async(fn ->
            AtomSafety.safe_to_atom("json", :export_formats)
          end)
        end

      results = Task.await_many(tasks, 5_000)

      assert Enum.all?(results, fn result ->
               result == {:ok, :json}
             end)
    end

    test "concurrent mixed valid/invalid calls do not create atoms" do
      initial_count = :erlang.system_info(:atom_count)

      tasks =
        for i <- 1..1_000 do
          Task.async(fn ->
            if rem(i, 2) == 0 do
              AtomSafety.safe_to_atom("json", :export_formats)
            else
              AtomSafety.safe_to_atom("invalid_#{i}", :export_formats)
            end
          end)
        end

      Task.await_many(tasks, 10_000)

      final_count = :erlang.system_info(:atom_count)

      assert final_count - initial_count < 50,
             "Concurrent access created #{final_count - initial_count} unexpected atoms"
    end
  end
end
