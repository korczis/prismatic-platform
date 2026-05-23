defmodule Prismatic.MCP.TypeSystemIntegrationTest do
  @moduledoc """
  Comprehensive integration test suite for the MCP type system.

  Tests the complete type safety pipeline including schema registry,
  parameter processing, coercion engine, error taxonomy, and result
  envelopes working together as an integrated system.

  Validates:
  - End-to-end parameter validation workflows
  - Type safety across all system boundaries
  - Error handling and recovery suggestions
  - Performance characteristics under load
  - Schema evolution scenarios
  - Integration with existing MCP tools
  """

  use ExUnit.Case, async: false

  alias Prismatic.MCP.{
    SchemaRegistry,
    ParameterProcessor,
    CoercionEngine,
    ErrorTaxonomy,
    ResultEnvelope
  }

  setup do
    # Initialize fresh state for each test
    SchemaRegistry.clear()
    ErrorTaxonomy.clear_metrics()

    # Start the schema registry if not already started
    case GenServer.whereis(SchemaRegistry) do
      nil ->
        {:ok, _pid} = SchemaRegistry.start_link()

      _ ->
        :ok
    end

    :ok
  end

  describe "Schema Registry Integration" do
    test "registers and retrieves schemas with full metadata" do
      schema = %{
        id: "test.integration",
        version: "1.0.0",
        json_schema: %{
          "type" => "object",
          "properties" => %{
            "name" => %{"type" => "string"},
            "count" => %{"type" => "integer", "minimum" => 0}
          },
          "required" => ["name"]
        },
        elixir_types: [name: :string, count: :integer],
        coercion_rules: [count: {:default, 0}],
        defaults: %{"count" => 0},
        backward_compatible: [],
        deprecation_warnings: [],
        metadata: %{author: "test", created: DateTime.utc_now()}
      }

      assert :ok = SchemaRegistry.register_schema(schema)
      assert {:ok, retrieved} = SchemaRegistry.get_schema("test.integration", :latest)
      assert retrieved.id == "test.integration"
      assert retrieved.version == "1.0.0"
    end

    test "detects breaking changes in schema evolution" do
      # Register initial schema
      v1_schema = %{
        id: "test.evolution",
        version: "1.0.0",
        json_schema: %{
          "type" => "object",
          "properties" => %{
            "name" => %{"type" => "string"}
          },
          "required" => ["name"]
        },
        elixir_types: [name: :string],
        coercion_rules: [],
        defaults: %{},
        backward_compatible: [],
        deprecation_warnings: [],
        metadata: %{}
      }

      assert :ok = SchemaRegistry.register_schema(v1_schema)

      # Try to register breaking change (remove required field)
      v2_breaking = %{
        id: "test.evolution",
        version: "2.0.0",
        json_schema: %{
          "type" => "object",
          "properties" => %{},
          "required" => []
        },
        elixir_types: [],
        coercion_rules: [],
        defaults: %{},
        backward_compatible: ["1.0.0"],
        deprecation_warnings: [],
        metadata: %{}
      }

      assert {:error, :breaking_change, reasons} =
               SchemaRegistry.validate_evolution("test.evolution", v2_breaking)

      assert is_list(reasons)
      assert length(reasons) > 0
    end

    test "provides comprehensive schema statistics" do
      # Register multiple schemas
      for i <- 1..5 do
        schema = %{
          id: "test.stats.#{i}",
          version: "1.0.0",
          json_schema: %{"type" => "object"},
          elixir_types: [],
          coercion_rules: [],
          defaults: %{},
          backward_compatible: [],
          deprecation_warnings: [],
          metadata: %{}
        }

        SchemaRegistry.register_schema(schema)
      end

      stats = SchemaRegistry.stats()
      assert stats.total_schemas == 5
      assert stats.total_versions == 5
      assert is_float(stats.cache_hit_rate)
      assert is_integer(stats.memory_usage_kb)
    end
  end

  describe "Parameter Processing Integration" do
    setup do
      # Register test schemas for parameter processing
      file_read_schema = %{
        id: "file.read",
        version: "1.1.0",
        json_schema: %{
          "type" => "object",
          "properties" => %{
            "path" => %{"type" => "string"},
            "encoding" => %{"type" => "string", "enum" => ["utf8", "binary"]},
            "max_size" => %{"type" => "integer", "minimum" => 1, "maximum" => 10_000_000}
          },
          "required" => ["path"]
        },
        elixir_types: [path: :string, encoding: :string, max_size: :integer],
        coercion_rules: [
          encoding: {:default, "utf8"},
          max_size: {:coerce, :integer}
        ],
        defaults: %{"encoding" => "utf8", "max_size" => 1_048_576},
        backward_compatible: ["1.0.0"],
        deprecation_warnings: [],
        metadata: %{}
      }

      SchemaRegistry.register_schema(file_read_schema)
      :ok
    end

    test "processes valid parameters with defaults and coercion" do
      raw_params = %{"path" => "/tmp/test.txt", "max_size" => "2048"}

      assert {:ok, processed} = ParameterProcessor.process_parameters("file.read", raw_params)

      assert processed["path"] == "/tmp/test.txt"
      # Applied default
      assert processed["encoding"] == "utf8"
      # Coerced from string
      assert processed["max_size"] == 2048
    end

    test "validates required fields and provides detailed errors" do
      # Missing required "path"
      raw_params = %{"encoding" => "utf8"}

      assert {:error, errors} = ParameterProcessor.process_parameters("file.read", raw_params)

      assert length(errors) == 1
      error = hd(errors)
      assert error.code == :missing_required
      assert error.field == "path"
      assert String.contains?(error.message, "path")
    end

    test "validates constraints and enum values" do
      raw_params = %{
        "path" => "/tmp/test.txt",
        "encoding" => "invalid_encoding",
        "max_size" => -1
      }

      assert {:error, errors} = ParameterProcessor.process_parameters("file.read", raw_params)

      # Should have enum violation and constraint violation
      assert length(errors) >= 2

      error_codes = Enum.map(errors, & &1.code)
      assert :enum_violation in error_codes
      assert :constraint_violation in error_codes
    end

    test "handles coercion failures gracefully" do
      raw_params = %{
        "path" => "/tmp/test.txt",
        "max_size" => "not_a_number"
      }

      assert {:error, errors} = ParameterProcessor.process_parameters("file.read", raw_params)

      assert length(errors) == 1
      error = hd(errors)
      assert error.code == :coercion_failed
      assert error.field == "max_size"
    end

    test "supports strict mode for extra field detection" do
      raw_params = %{
        "path" => "/tmp/test.txt",
        "unknown_field" => "value"
      }

      # Should pass in non-strict mode (default)
      assert {:ok, _processed} = ParameterProcessor.process_parameters("file.read", raw_params)

      # Should fail in strict mode
      assert {:error, errors} =
               ParameterProcessor.process_parameters("file.read", raw_params,
                 strict: true,
                 allow_extra_fields: false
               )

      assert length(errors) == 1
      error = hd(errors)
      assert error.code == :unknown_field
      assert error.field == "unknown_field"
    end
  end

  describe "Coercion Engine Integration" do
    test "performs safe string-to-boolean coercion" do
      test_cases = [
        {"true", true},
        {"false", false},
        {"1", true},
        {"0", false},
        {"yes", true},
        {"no", false},
        {"on", true},
        {"off", false}
      ]

      for {input, expected} <- test_cases do
        assert {:ok, result} = CoercionEngine.coerce_boolean(input)
        assert result == expected
      end
    end

    test "handles numeric coercion with precision awareness" do
      # Safe integer coercion
      assert {:ok, 42} = CoercionEngine.coerce_integer("42")
      assert {:ok, -123} = CoercionEngine.coerce_integer("-123")

      # Float to integer with precision check
      assert {:ok, 3} = CoercionEngine.coerce_integer(3.0)
      assert {:error, :precision_loss} = CoercionEngine.coerce_integer(3.14, strict: true)

      # Float coercion
      assert {:ok, 3.14} = CoercionEngine.coerce_number("3.14")
      assert {:ok, 42.0} = CoercionEngine.coerce_number(42)
    end

    test "performs list coercion with element type validation" do
      # JSON parsing
      assert {:ok, [1, 2, 3]} =
               CoercionEngine.coerce_list("[1,2,3]", :integer, json_objects: true)

      # Comma-separated parsing
      assert {:ok, ["a", "b", "c"]} = CoercionEngine.coerce_list("a,b,c", :string)

      # Single value wrapping
      assert {:ok, ["single"]} = CoercionEngine.coerce_list("single", :string, wrap_singles: true)
    end

    test "provides custom coercion functions" do
      custom_coercer = fn value, :custom_type ->
        {:ok, "custom_#{value}"}
      end

      assert {:ok, "custom_test"} =
               CoercionEngine.coerce_value("test", :custom_type, custom_coercer: custom_coercer)
    end

    test "handles coercion failures with detailed error codes" do
      assert {:error, :invalid_format} = CoercionEngine.coerce_integer("not_a_number")
      assert {:error, :invalid_format} = CoercionEngine.coerce_boolean("maybe")

      assert {:error, :string_too_long} =
               CoercionEngine.coerce_string(String.duplicate("x", 10_001))
    end
  end

  describe "Error Taxonomy Integration" do
    test "builds structured errors with rich context" do
      error =
        ErrorTaxonomy.build_error(
          "TYPE_MISMATCH",
          "Expected integer, got string",
          %{field: "count", expected_type: "integer", actual_type: "string"},
          context: %{tool: "test.tool", user_session: "session_123"}
        )

      assert error.code == "TYPE_MISMATCH"
      assert error.category == :validation
      assert error.severity == :error
      assert error.context.tool == "test.tool"
      assert error.context.user_session == "session_123"
      assert is_binary(error.error_id)
    end

    test "generates recovery suggestions based on error context" do
      timeout_error =
        ErrorTaxonomy.build_error(
          "TIMEOUT_EXCEEDED",
          "Operation timed out",
          %{timeout_ms: 30_000}
        )

      suggestion = ErrorTaxonomy.suggest_recovery(timeout_error)
      assert suggestion != nil
      assert is_binary(suggestion.description)
      assert is_boolean(suggestion.automated)
      assert is_float(suggestion.confidence)
      assert suggestion.confidence > 0.0 and suggestion.confidence <= 1.0
    end

    test "tracks error metrics and statistics" do
      # Generate some errors
      for i <- 1..5 do
        ErrorTaxonomy.build_error("TYPE_MISMATCH", "Error #{i}", %{})
      end

      for i <- 1..3 do
        ErrorTaxonomy.build_error("TIMEOUT_EXCEEDED", "Timeout #{i}", %{})
      end

      stats = ErrorTaxonomy.error_statistics()
      assert stats.total_errors == 8
      assert stats.errors_by_category.validation == 5
      assert stats.errors_by_category.timeout == 3
      assert is_list(stats.top_error_codes)
    end

    test "formats user-friendly error messages" do
      error =
        ErrorTaxonomy.build_error(
          "REQUIRED_FIELD_MISSING",
          "Field 'name' is required",
          %{field: "name"}
        )

      # Basic formatting
      message = ErrorTaxonomy.format_user_message(error)
      assert String.contains?(message, "Field 'name' is required")
      assert String.contains?(message, error.error_id)

      # Compact formatting
      compact_message =
        ErrorTaxonomy.format_user_message(error,
          include_error_id: false,
          include_recovery: false,
          technical_detail: :none
        )

      assert String.contains?(compact_message, "Field 'name' is required")
      refute String.contains?(compact_message, error.error_id)
    end
  end

  describe "Result Envelope Integration" do
    test "creates comprehensive success envelopes" do
      data = %{message: "Success", items: [1, 2, 3]}

      envelope =
        ResultEnvelope.new(:success, "test.tool", data,
          execution_duration_ms: 150,
          validation_duration_ms: 25,
          user_session_id: "session_123"
        )

      assert envelope.success == true
      assert envelope.tool == "test.tool"
      assert envelope.data == data
      assert envelope.errors == []
      assert envelope.metadata.audit_id != nil
      assert envelope.metadata.performance_metrics.execution_duration_ms == 150
      assert envelope.audit_trail.user_session_id == "session_123"
    end

    test "creates structured error envelopes" do
      errors = [
        %{code: "INVALID_INPUT", message: "Input validation failed", severity: :error},
        %{code: "CONSTRAINT_VIOLATION", message: "Value out of range", severity: :error}
      ]

      envelope = ResultEnvelope.new(:error, "test.tool", errors)

      assert envelope.success == false
      assert envelope.data == nil
      assert length(envelope.errors) == 2
      assert Enum.all?(envelope.errors, &Map.has_key?(&1, :code))
    end

    test "validates envelope structure" do
      valid_envelope = ResultEnvelope.new(:success, "test.tool", %{result: "ok"})
      assert :ok = ResultEnvelope.validate_envelope(valid_envelope)

      # Test invalid structure
      assert {:error, reasons} = ResultEnvelope.validate_envelope(%{invalid: true})
      assert is_list(reasons)
      assert length(reasons) > 0
    end

    test "serializes envelopes for transport" do
      envelope = ResultEnvelope.new(:success, "test.tool", %{value: 42})

      # Full serialization
      full_map = ResultEnvelope.to_map(envelope)
      assert full_map["success"] == true
      assert full_map["tool"] == "test.tool"
      assert full_map["data"]["value"] == 42
      assert Map.has_key?(full_map, "metadata")

      # Compact serialization
      compact_map = ResultEnvelope.to_map(envelope, compact: true)
      assert compact_map["success"] == true
      assert compact_map["data"]["value"] == 42
      refute Map.has_key?(compact_map, "metadata")
    end

    test "generates summaries for monitoring" do
      envelope =
        ResultEnvelope.new(:success, "test.tool", %{large_data: String.duplicate("x", 1000)})

      summary = ResultEnvelope.summary(envelope)
      assert summary.success == true
      assert summary.tool == "test.tool"
      assert summary.error_count == 0
      assert summary.warning_count == 0
      assert summary.data_size > 1000
      assert is_binary(summary.audit_id)
    end

    test "handles exception conversion" do
      exception = %RuntimeError{message: "Something went wrong"}

      envelope = ResultEnvelope.from_exception("test.tool", exception)

      assert envelope.success == false
      assert length(envelope.errors) == 1

      error = hd(envelope.errors)
      assert error.code == "TOOL_EXECUTION_FAILED"
      assert String.contains?(error.message, "Something went wrong")
    end
  end

  describe "End-to-End Integration" do
    setup do
      # Register a comprehensive test schema
      comprehensive_schema = %{
        id: "integration.test",
        version: "2.0.0",
        json_schema: %{
          "type" => "object",
          "properties" => %{
            "id" => %{"type" => "integer", "minimum" => 1},
            "name" => %{"type" => "string", "maxLength" => 100},
            "active" => %{"type" => "boolean"},
            "tags" => %{"type" => "array", "items" => %{"type" => "string"}},
            "config" => %{"type" => "object"},
            "priority" => %{"type" => "string", "enum" => ["low", "medium", "high", "critical"]}
          },
          "required" => ["id", "name"]
        },
        elixir_types: [
          id: :integer,
          name: :string,
          active: :boolean,
          tags: {:list, :string},
          config: :map,
          priority: :string
        ],
        coercion_rules: [
          active: {:coerce, :boolean},
          tags: {:wrap_singles, true},
          priority: {:default, "medium"}
        ],
        defaults: %{"active" => true, "priority" => "medium", "tags" => []},
        backward_compatible: ["1.0.0"],
        deprecation_warnings: [],
        metadata: %{}
      }

      SchemaRegistry.register_schema(comprehensive_schema)
      :ok
    end

    test "complete success workflow with all type system components" do
      # Raw input with mixed types requiring coercion
      raw_params = %{
        # String that should coerce to integer
        "id" => "123",
        "name" => "Test Item",
        # String that should coerce to boolean
        "active" => "yes",
        # Single string that should become list
        "tags" => "important"
      }

      # Process parameters through the complete pipeline
      assert {:ok, processed} =
               ParameterProcessor.process_parameters("integration.test", raw_params)

      # Verify coercion and defaults applied correctly
      assert processed["id"] == 123
      assert processed["name"] == "Test Item"
      assert processed["active"] == true
      assert processed["tags"] == ["important"]
      # Default applied
      assert processed["priority"] == "medium"

      # Create success envelope
      result_data = %{processed_item: processed, status: "created"}
      envelope = ResultEnvelope.new(:success, "integration.test", result_data)

      # Verify envelope structure
      assert envelope.success == true
      assert envelope.tool == "integration.test"
      assert envelope.data == result_data
      assert envelope.errors == []
      assert envelope.metadata != nil
      assert envelope.audit_trail != nil

      # Validate and serialize
      assert :ok = ResultEnvelope.validate_envelope(envelope)
      serialized = ResultEnvelope.to_map(envelope)
      assert serialized["success"] == true
      assert serialized["data"]["processed_item"]["id"] == 123
    end

    test "complete error workflow with structured error handling" do
      # Invalid input that should trigger multiple validation errors
      raw_params = %{
        # Exceeds maxLength
        "name" => String.duplicate("x", 150),
        # Invalid boolean
        "active" => "maybe",
        # Invalid enum value
        "priority" => "urgent",
        # Wrong type
        "config" => "not_an_object"
      }

      # Process parameters - should fail validation
      assert {:error, validation_errors} =
               ParameterProcessor.process_parameters("integration.test", raw_params)

      # Should have multiple validation errors
      assert length(validation_errors) >= 4

      error_codes = Enum.map(validation_errors, & &1.code)
      # Missing "id"
      assert :missing_required in error_codes
      # Name too long
      assert :constraint_violation in error_codes
      # Invalid boolean
      assert :coercion_failed in error_codes
      # Invalid priority
      assert :enum_violation in error_codes

      # Convert validation errors to structured errors
      structured_errors =
        Enum.map(validation_errors, fn error ->
          ErrorTaxonomy.build_error(
            Atom.to_string(error.code) |> String.upcase(),
            error.message,
            %{field: error.field, value: error.value}
          )
        end)

      # Create error envelope
      envelope = ResultEnvelope.new(:error, "integration.test", structured_errors)

      # Verify error envelope structure
      assert envelope.success == false
      assert envelope.data == nil
      assert length(envelope.errors) >= 4
      assert envelope.metadata != nil

      # Validate and serialize error envelope
      assert :ok = ResultEnvelope.validate_envelope(envelope)
      serialized = ResultEnvelope.to_map(envelope)
      assert serialized["success"] == false
      assert is_list(serialized["errors"])
      assert length(serialized["errors"]) >= 4
    end

    test "performance characteristics under moderate load" do
      # Test processing multiple requests to verify performance
      start_time = System.monotonic_time(:millisecond)

      results =
        for i <- 1..100 do
          params = %{
            "id" => to_string(i),
            "name" => "Item #{i}",
            "active" => if(rem(i, 2) == 0, do: "true", else: "false"),
            "tags" => ["tag_#{rem(i, 5)}"]
          }

          case ParameterProcessor.process_parameters("integration.test", params) do
            {:ok, processed} ->
              ResultEnvelope.new(:success, "integration.test", processed)

            {:error, errors} ->
              ResultEnvelope.new(:error, "integration.test", errors)
          end
        end

      end_time = System.monotonic_time(:millisecond)
      total_time = end_time - start_time

      # Verify all requests completed
      assert length(results) == 100

      # Verify performance is reasonable (adjust threshold as needed)
      # Should complete 100 requests in under 5 seconds
      assert total_time < 5000

      # Verify most requests succeeded (with valid input, should be 100%)
      success_count = Enum.count(results, & &1.success)
      assert success_count == 100

      # Average processing time should be reasonable
      avg_time_per_request = total_time / 100
      # Under 50ms average per request
      assert avg_time_per_request < 50
    end

    test "schema evolution compatibility" do
      # Register a new version of the schema with additional optional field
      v2_schema = %{
        id: "integration.test",
        version: "2.1.0",
        json_schema: %{
          "type" => "object",
          "properties" => %{
            "id" => %{"type" => "integer", "minimum" => 1},
            "name" => %{"type" => "string", "maxLength" => 100},
            "active" => %{"type" => "boolean"},
            "tags" => %{"type" => "array", "items" => %{"type" => "string"}},
            "config" => %{"type" => "object"},
            "priority" => %{"type" => "string", "enum" => ["low", "medium", "high", "critical"]},
            # New optional field
            "metadata" => %{"type" => "object"}
          },
          "required" => ["id", "name"]
        },
        elixir_types: [
          id: :integer,
          name: :string,
          active: :boolean,
          tags: {:list, :string},
          config: :map,
          priority: :string,
          metadata: :map
        ],
        coercion_rules: [
          active: {:coerce, :boolean},
          tags: {:wrap_singles, true},
          priority: {:default, "medium"}
        ],
        defaults: %{"active" => true, "priority" => "medium", "tags" => [], "metadata" => %{}},
        backward_compatible: ["2.0.0"],
        deprecation_warnings: [],
        metadata: %{}
      }

      # Should register successfully (backward compatible change)
      assert :ok = SchemaRegistry.register_schema(v2_schema)

      # Verify evolution validation passes
      assert :ok = SchemaRegistry.validate_evolution("integration.test", v2_schema)

      # Old parameters should still work with new schema
      old_params = %{"id" => "456", "name" => "Legacy Item"}

      assert {:ok, processed} =
               ParameterProcessor.process_parameters("integration.test", old_params)

      assert processed["id"] == 456
      # New default applied
      assert processed["metadata"] == %{}
    end
  end

  describe "Error Recovery and Resilience" do
    test "handles malformed schemas gracefully" do
      malformed_schema = %{
        id: "malformed.test",
        version: "1.0.0",
        json_schema: %{
          # Invalid JSON Schema
          "type" => "invalid_type",
          "properties" => "not_an_object"
        },
        elixir_types: [],
        coercion_rules: [],
        defaults: %{},
        backward_compatible: [],
        deprecation_warnings: [],
        metadata: %{}
      }

      # Should reject malformed schema
      assert {:error, reason} = SchemaRegistry.register_schema(malformed_schema)
      assert is_tuple(reason) or is_atom(reason)
    end

    test "degrades gracefully with missing schema" do
      # Try to process parameters for non-existent tool
      assert {:error, errors} = ParameterProcessor.process_parameters("nonexistent.tool", %{})

      assert length(errors) == 1
      error = hd(errors)
      assert error.code == :schema_not_found
      assert String.contains?(error.message, "nonexistent.tool")
    end

    test "handles coercion engine failures gracefully" do
      # Test with values that should trigger coercion failures
      problematic_values = [
        # Huge string to integer
        {String.duplicate("x", 100_000), :integer},
        # Atom to boolean
        {:complex_atom, :boolean},
        # List to string
        {[1, 2, 3], :string}
      ]

      for {value, target_type} <- problematic_values do
        result = CoercionEngine.coerce_value(value, target_type)
        assert match?({:error, _reason}, result)
      end
    end

    test "maintains system stability under error conditions" do
      # Generate many errors to test system resilience
      for i <- 1..50 do
        try do
          # Various operations that should fail
          ParameterProcessor.process_parameters("invalid.tool.#{i}", %{})
          CoercionEngine.coerce_value("invalid", :nonexistent_type)
          ErrorTaxonomy.build_error("UNKNOWN_CODE_#{i}", "Test error", %{})
        rescue
          # Ignore individual failures
          _ in [RuntimeError, ArgumentError, ErlangError] -> :ok
        catch
          # Ignore individual failures
          _ -> :ok
        end
      end

      # System should still be responsive
      assert {:ok, _schema} = SchemaRegistry.get_schema("integration.test", :latest)
      assert %{total_errors: count} = ErrorTaxonomy.error_statistics()
      assert is_integer(count)
    end
  end
end
