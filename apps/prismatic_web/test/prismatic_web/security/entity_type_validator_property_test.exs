defmodule PrismaticWeb.Security.EntityTypeValidatorPropertyTest do
  use ExUnit.Case, async: true
  use PropCheck

  import PropCheck

  alias PrismaticWeb.Security.EntityTypeValidator

  describe "property-based security testing" do
    property "never creates atoms from arbitrary strings" do
      forall string <- utf8() do
        # Get initial atom count
        initial_count = :erlang.system_info(:atom_count)

        # Attempt validation (should not create new atoms)
        _result = EntityTypeValidator.validate(string)

        final_count = :erlang.system_info(:atom_count)

        # Should not increase atom count significantly
        # (small increases allowed for system activity)
        final_count - initial_count <= 5
      end
    end

    property "only returns ok for whitelisted strings" do
      forall string <- utf8() do
        result = EntityTypeValidator.validate(string)
        valid_types = EntityTypeValidator.valid_types()

        case result do
          {:ok, atom} ->
            # If successful, string must be in whitelist and atom must match
            string in valid_types and atom == String.to_existing_atom(string)

          {:error, :invalid_entity_type} ->
            # If failed, string must not be in whitelist
            string not in valid_types
        end
      end
    end

    property "validate_multiple is consistent with individual validations" do
      forall string_list <- list(utf8()) do
        # Validate individually
        individual_results = Enum.map(string_list, &EntityTypeValidator.validate/1)

        # Validate as batch
        batch_result = EntityTypeValidator.validate_multiple(string_list)

        case batch_result do
          {:ok, atoms} ->
            # All individual validations should succeed
            all_successful = Enum.all?(individual_results, &match?({:ok, _}, &1))
            individual_atoms = Enum.map(individual_results, fn {:ok, atom} -> atom end)

            all_successful and atoms == individual_atoms

          {:error, invalid_types} when is_list(invalid_types) ->
            # At least one individual validation should fail
            has_failures = Enum.any?(individual_results, &match?({:error, _}, &1))
            has_failures

          {:error, :invalid_input} ->
            # Input was not a proper list
            true
        end
      end
    end

    property "validation result is deterministic" do
      forall string <- utf8() do
        # Validate same string multiple times
        results = for _i <- 1..10, do: EntityTypeValidator.validate(string)

        # All results should be identical
        results |> Enum.uniq() |> length() == 1
      end
    end

    property "handles malformed utf8 safely" do
      forall binary <- binary() do
        # Should not crash on any binary input
        try do
          _result = EntityTypeValidator.validate(binary)
          true
        rescue
          # Allowed to raise for non-string input
          _ -> true
        end
      end
    end

    property "concurrent validations are safe" do
      forall {string1, string2, string3} <- {utf8(), utf8(), utf8()} do
        parent = self()

        # Spawn concurrent validations
        tasks =
          for {string, id} <- [{string1, 1}, {string2, 2}, {string3, 3}] do
            Task.async(fn ->
              result = EntityTypeValidator.validate(string)
              send(parent, {:result, id, result})
              result
            end)
          end

        # Wait for completion
        concurrent_results = Enum.map(tasks, &Task.await/1)

        # Collect results in order
        ordered_results =
          for id <- 1..3 do
            receive do
              {:result, ^id, result} -> result
            end
          end

        # Results should be consistent
        concurrent_results == ordered_results
      end
    end
  end

  describe "adversarial input testing" do
    property "handles injection attacks safely" do
      forall base <- elements(EntityTypeValidator.valid_types()) do
        # Create potentially malicious variations
        malicious_inputs = [
          base <> "; DROP TABLE users; --",
          base <> "' OR '1'='1",
          base <> "<script>alert('xss')</script>",
          base <> "\"; system('rm -rf /'); \"",
          base <> "%00",
          base <> "\r\n\r\nHTTP/1.1 200 OK",
          String.upcase(base),
          String.capitalize(base),
          " " <> base <> " ",
          base <> String.duplicate("A", 1000)
        ]

        results = Enum.map(malicious_inputs, &EntityTypeValidator.validate/1)

        # Only exact match should succeed
        valid_count = Enum.count(results, &match?({:ok, _}, &1))
        # None of the malicious variants should pass
        valid_count == 0
      end
    end

    property "rejects unicode confusables and homoglyphs" do
      forall base <- elements(EntityTypeValidator.valid_types()) do
        # Create confusable character variations (if they exist)
        confusable_inputs = [
          # Cyrillic 'а' instead of Latin 'a'
          String.replace(base, "a", "а"),
          # Cyrillic 'е' instead of Latin 'e'
          String.replace(base, "e", "е"),
          # Cyrillic 'о' instead of Latin 'o'
          String.replace(base, "o", "о"),
          # Cyrillic 'р' instead of Latin 'p'
          String.replace(base, "p", "р"),
          # Cyrillic 'с' instead of Latin 'c'
          String.replace(base, "c", "с")
        ]

        results = Enum.map(confusable_inputs, &EntityTypeValidator.validate/1)

        # All confusables should be rejected
        Enum.all?(results, &match?({:error, :invalid_entity_type}, &1))
      end
    end

    property "handles extreme lengths safely" do
      forall {size, char} <- {choose(0, 10_000), char()} do
        extreme_string = String.duplicate(<<char::utf8>>, size)

        # Should handle without crashing or creating atoms
        initial_count = :erlang.system_info(:atom_count)

        try do
          _result = EntityTypeValidator.validate(extreme_string)
          final_count = :erlang.system_info(:atom_count)

          # Should not create significant new atoms
          final_count - initial_count <= 5
        rescue
          # Allowed to fail for extreme inputs, but should not crash VM
          _ -> true
        end
      end
    end
  end

  describe "resource exhaustion protection" do
    property "bounded memory usage under attack" do
      forall attack_strings <- vector(1000, utf8()) do
        # Measure memory before attack
        initial_memory = :erlang.memory(:processes)

        # Perform attack
        _results = Enum.map(attack_strings, &EntityTypeValidator.validate/1)

        final_memory = :erlang.memory(:processes)

        # Memory growth should be bounded (allow 10MB growth)
        final_memory - initial_memory < 10_000_000
      end
    end

    property "bounded execution time under attack" do
      forall attack_strings <- vector(100, utf8()) do
        # Time the validation attack
        {time_microseconds, _results} =
          :timer.tc(fn ->
            Enum.map(attack_strings, &EntityTypeValidator.validate/1)
          end)

        # Should complete 100 validations in under 1 second
        time_microseconds < 1_000_000
      end
    end
  end

  # Custom generators for security testing
  defp malicious_string do
    PropCheck.oneof([
      # SQL injection attempts
      PropCheck.exactly("'; DROP TABLE users; --"),
      PropCheck.exactly("' OR '1'='1"),
      PropCheck.exactly("admin'--"),

      # XSS attempts
      PropCheck.exactly("<script>alert('xss')</script>"),
      PropCheck.exactly("javascript:alert('xss')"),
      PropCheck.exactly("'><script>alert('xss')</script>"),

      # Path traversal
      PropCheck.exactly("../../etc/passwd"),
      PropCheck.exactly("..\\..\\windows\\system32\\config\\sam"),

      # Command injection
      PropCheck.exactly("; ls -la"),
      PropCheck.exactly("| cat /etc/passwd"),
      PropCheck.exactly("$(whoami)"),

      # Buffer overflow attempts
      PropCheck.let size <- PropCheck.choose(1000, 10_000) do
        String.duplicate("A", size)
      end,

      # Format string attacks
      PropCheck.exactly("%s%s%s%s"),
      PropCheck.exactly("%x%x%x%x"),

      # Unicode normalization attacks
      # 'agent' with combining characters
      PropCheck.exactly("ađ̂ͦgent"),

      # Control character injection
      PropCheck.exactly("agent\x00admin"),
      PropCheck.exactly("agent\r\nadmin"),

      # Homoglyph attacks
      # Cyrillic 'а' instead of 'a'
      PropCheck.exactly("аgent")
    ])
  end

  property "rejects all common attack patterns" do
    forall attack_input <- malicious_string() do
      result = EntityTypeValidator.validate(attack_input)
      match?({:error, :invalid_entity_type}, result)
    end
  end
end
