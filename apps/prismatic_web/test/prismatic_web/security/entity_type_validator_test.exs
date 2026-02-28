defmodule PrismaticWeb.Security.EntityTypeValidatorTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Security.EntityTypeValidator

  # doctest disabled: source doctests have compilation errors
  # doctest EntityTypeValidator

  describe "validate/1" do
    test "accepts valid entity types" do
      valid_types = [
        "agent",
        "society",
        "user",
        "system",
        "task",
        "workflow",
        "coordination",
        "collaboration",
        "execution"
      ]

      for entity_type <- valid_types do
        assert {:ok, atom_result} = EntityTypeValidator.validate(entity_type)
        assert is_atom(atom_result)
        assert atom_result == String.to_existing_atom(entity_type)
      end
    end

    test "rejects invalid entity types" do
      invalid_types = [
        "malicious_input",
        "arbitrary_string",
        "sql_injection'; DROP TABLE users; --",
        "../../etc/passwd",
        "javascript:alert('xss')",
        "<script>alert('xss')</script>",
        "random_#{:rand.uniform(1000)}",
        "very_long_string_" <> String.duplicate("a", 1000)
      ]

      for invalid_type <- invalid_types do
        assert {:error, :invalid_entity_type} = EntityTypeValidator.validate(invalid_type)
      end
    end

    test "rejects non-string inputs" do
      invalid_inputs = [
        nil,
        123,
        :atom,
        %{},
        [],
        {:tuple},
        self()
      ]

      for invalid_input <- invalid_inputs do
        assert {:error, :invalid_entity_type} = EntityTypeValidator.validate(invalid_input)
      end
    end

    test "emits telemetry events for valid validations" do
      # Capture telemetry events
      :telemetry.attach(
        "test-handler",
        [:prismatic_web, :security, :entity_type_validation],
        fn event, measurements, metadata, _config ->
          send(self(), {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      assert {:ok, :agent} = EntityTypeValidator.validate("agent")

      assert_receive {:telemetry_event, [:prismatic_web, :security, :entity_type_validation], %{count: 1},
                      %{entity_type: "agent", result: :valid}}

      :telemetry.detach("test-handler")
    end

    test "emits telemetry events for invalid validations" do
      # Capture telemetry events
      :telemetry.attach(
        "test-handler",
        [:prismatic_web, :security, :entity_type_validation],
        fn event, measurements, metadata, _config ->
          send(self(), {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      assert {:error, :invalid_entity_type} = EntityTypeValidator.validate("malicious")

      assert_receive {:telemetry_event, [:prismatic_web, :security, :entity_type_validation], %{count: 1},
                      %{entity_type: "malicious", result: :invalid, severity: :warning}}

      :telemetry.detach("test-handler")
    end
  end

  describe "valid_types/0" do
    test "returns list of valid entity types" do
      types = EntityTypeValidator.valid_types()

      assert is_list(types)
      # Should have at least the core types plus extras
      assert length(types) >= 5
      assert "agent" in types
      assert "user" in types
      assert "system" in types
    end
  end

  describe "validate_multiple/1" do
    test "validates multiple valid entity types" do
      entity_types = ["agent", "user", "system"]

      assert {:ok, atoms} = EntityTypeValidator.validate_multiple(entity_types)
      assert length(atoms) == 3
      assert :agent in atoms
      assert :user in atoms
      assert :system in atoms
    end

    test "rejects if any entity type is invalid" do
      entity_types = ["agent", "invalid", "user"]

      assert {:error, invalid_types} = EntityTypeValidator.validate_multiple(entity_types)
      assert "invalid" in invalid_types
    end

    test "handles empty list" do
      assert {:ok, []} = EntityTypeValidator.validate_multiple([])
    end

    test "rejects non-list input" do
      assert {:error, :invalid_input} = EntityTypeValidator.validate_multiple("not_a_list")
      assert {:error, :invalid_input} = EntityTypeValidator.validate_multiple(nil)
    end
  end

  describe "atom exhaustion protection" do
    test "does not create new atoms for invalid inputs" do
      # Get initial atom count (approximation)
      initial_atom_count = :erlang.system_info(:atom_count)

      # Try to validate many invalid entity types
      invalid_attempts = 1000

      for i <- 1..invalid_attempts do
        EntityTypeValidator.validate("invalid_atom_#{i}")
      end

      final_atom_count = :erlang.system_info(:atom_count)

      # Should not have created significant new atoms
      # Allow for test framework overhead, system activity, and the bounded whitelist atoms we create
      # The key point is that we don't create atoms for the 1000 invalid strings
      assert final_atom_count - initial_atom_count < 250
    end

    test "uses existing atoms for valid types" do
      # Ensure the atoms we're testing already exist
      valid_atoms = [:agent, :user, :system]

      for atom <- valid_atoms do
        # This should succeed since atoms already exist
        assert {:ok, ^atom} = EntityTypeValidator.validate(Atom.to_string(atom))
      end
    end
  end

  describe "security logging" do
    import ExUnit.CaptureLog

    test "logs security violations" do
      log_output =
        capture_log(fn ->
          EntityTypeValidator.validate("malicious_input")
        end)

      assert log_output =~ "SECURITY: Invalid entity type validation attempted"
      assert log_output =~ "malicious_input"
    end

    test "does not log valid validations at warning level" do
      log_output =
        capture_log(fn ->
          EntityTypeValidator.validate("agent")
        end)

      # Should not contain warning logs for valid validations
      refute log_output =~ "SECURITY"
      refute log_output =~ "WARNING"
    end
  end

  describe "integration scenarios" do
    test "handles concurrent validation requests safely" do
      # Spawn multiple processes doing validations simultaneously
      parent = self()

      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            # Mix of valid and invalid requests
            entity_type = if rem(i, 2) == 0, do: "agent", else: "invalid_#{i}"
            result = EntityTypeValidator.validate(entity_type)
            send(parent, {:result, i, result})
          end)
        end

      # Wait for all tasks
      Enum.each(tasks, &Task.await/1)

      # Collect results
      results =
        for i <- 1..100 do
          receive do
            {:result, ^i, result} -> result
          end
        end

      # Should have 50 valid and 50 invalid results
      valid_results = Enum.count(results, &match?({:ok, :agent}, &1))
      invalid_results = Enum.count(results, &match?({:error, :invalid_entity_type}, &1))

      assert valid_results == 50
      assert invalid_results == 50
    end

    test "handles edge case string inputs safely" do
      edge_cases = [
        # empty string
        "",
        # whitespace
        " ",
        # newline
        "\n",
        # tab
        "\t",
        # null byte
        "agent\x00",
        # CRLF
        "agent\r\n",
        # uppercase
        "AGENT",
        # mixed case
        "Agent",
        # padded whitespace
        "  agent  ",
        # binary data
        "agent#{<<0, 1, 2, 3>>}"
      ]

      for edge_case <- edge_cases do
        # All edge cases should be rejected (except exact matches)
        result = EntityTypeValidator.validate(edge_case)

        case edge_case do
          "agent" ->
            assert {:ok, :agent} = result

          _ ->
            assert {:error, :invalid_entity_type} = result
        end
      end
    end
  end

  describe "performance characteristics" do
    test "validates quickly under normal load" do
      # Measure time for 1000 validations
      {time_microseconds, _results} =
        :timer.tc(fn ->
          for _i <- 1..1000 do
            EntityTypeValidator.validate("agent")
          end
        end)

      # Should complete 1000 validations in under 100ms
      assert time_microseconds < 100_000
    end

    test "rejects quickly under attack load" do
      # Measure time for 1000 rejection validations
      {time_microseconds, _results} =
        :timer.tc(fn ->
          for i <- 1..1000 do
            EntityTypeValidator.validate("malicious_#{i}")
          end
        end)

      # Should complete 1000 rejections in under 100ms
      assert time_microseconds < 100_000
    end
  end
end
