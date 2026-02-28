defmodule Chaos.ValidatorResilienceTest do
  @moduledoc """
  Chaos Resilience Tests for Support.AtomValidator

  Tests resilience of atom validation under chaos conditions:
  - Memory safety under massive invalid atom attack
  - Performance degradation with large whitelists
  - Error handling with malformed input
  - Concurrent validation from many processes

  ## Security Focus
  - Prevent atom table exhaustion attacks
  - Ensure bounded memory usage
  - Verify validation remains fast under stress
  - No atom leaks from invalid input

  ## No Flaky Tests
  - Uses deterministic atom counting
  - No Process.sleep calls
  - Explicit performance thresholds
  """

  use ExUnit.Case, async: false
  require Logger

  alias Support.AtomValidator

  describe "SCENARIO 1: Atom table exhaustion attack prevention" do
    test "massive invalid atom attempts don't create new atoms" do
      # GIVEN: System with current atom count
      initial_atom_count = :erlang.system_info(:atom_count)

      Logger.info("Initial atom count: #{initial_atom_count}")

      # WHEN: Attacker sends 10,000 invalid atom strings
      attack_strings =
        Enum.map(1..10_000, fn i ->
          "attack_atom_#{i}_#{:rand.uniform(1_000_000)}_#{System.unique_integer([:positive])}"
        end)

      whitelist = ~w(foo bar baz)a

      results =
        Enum.map(attack_strings, fn attack_string ->
          AtomValidator.validate_atom(attack_string, whitelist)
        end)

      # THEN: All validations fail safely
      assert Enum.all?(results, fn result -> match?({:error, _}, result) end)

      # CRITICAL: No new atoms created
      final_atom_count = :erlang.system_info(:atom_count)
      new_atoms = final_atom_count - initial_atom_count

      # Allow for minimal system atoms (< 10), but should be 0 from attack
      assert new_atoms < 10,
             "Expected no atoms created from attack, but #{new_atoms} new atoms found"

      Logger.info("""
      ATTACK DEFENSE METRICS:
      - Attack strings attempted: #{length(attack_strings)}
      - Validations failed: #{length(results)}
      - Initial atoms: #{initial_atom_count}
      - Final atoms: #{final_atom_count}
      - New atoms: #{new_atoms}
      - Status: #{if new_atoms < 10, do: "✓ DEFENDED", else: "✗ BREACHED"}
      """)
    end

    test "concurrent atom validation attacks don't create atoms" do
      # GIVEN: Current atom count
      initial_atom_count = :erlang.system_info(:atom_count)

      whitelist = ~w(valid1 valid2 valid3)a

      # WHEN: 50 concurrent processes each attempt 100 invalid atoms
      process_count = 50
      attempts_per_process = 100

      tasks =
        Enum.map(1..process_count, fn process_id ->
          Task.async(fn ->
            Enum.map(1..attempts_per_process, fn attempt ->
              attack_string = "concurrent_attack_#{process_id}_#{attempt}_#{:rand.uniform(1_000_000)}"
              AtomValidator.validate_atom(attack_string, whitelist)
            end)
          end)
        end)

      results = Task.await_many(tasks, 10_000)

      # THEN: All validations failed
      total_attempts = process_count * attempts_per_process
      all_results = List.flatten(results)
      assert length(all_results) == total_attempts
      assert Enum.all?(all_results, fn result -> match?({:error, _}, result) end)

      # No atoms created
      final_atom_count = :erlang.system_info(:atom_count)
      new_atoms = final_atom_count - initial_atom_count

      assert new_atoms < 10,
             "Expected no atoms from concurrent attack, but #{new_atoms} new atoms found"

      Logger.info("""
      CONCURRENT ATTACK DEFENSE:
      - Concurrent processes: #{process_count}
      - Attempts per process: #{attempts_per_process}
      - Total attempts: #{total_attempts}
      - New atoms created: #{new_atoms}
      - Status: ✓ DEFENDED
      """)
    end

    test "existing atom attack with valid atoms is safe" do
      # GIVEN: Whitelist with existing atoms
      whitelist = ~w(existing_safe_atom_1 existing_safe_atom_2 existing_safe_atom_3)a

      initial_atom_count = :erlang.system_info(:atom_count)

      # WHEN: Massive validation of atoms already in whitelist
      results =
        Enum.map(1..10_000, fn _ ->
          # Pick random atom from whitelist
          atom_string = Enum.random(["existing_safe_atom_1", "existing_safe_atom_2", "existing_safe_atom_3"])
          AtomValidator.validate_atom(atom_string, whitelist)
        end)

      # THEN: All validations succeed
      assert Enum.all?(results, fn result -> match?({:ok, _}, result) end)

      # No new atoms created (they already existed)
      final_atom_count = :erlang.system_info(:atom_count)
      new_atoms = final_atom_count - initial_atom_count

      assert new_atoms < 5, "Expected no new atoms from existing atom validation"

      Logger.info("Confirmed: Validation of existing atoms is safe and fast")
    end
  end

  describe "SCENARIO 2: Performance under large whitelist" do
    test "validation remains fast with large whitelist" do
      # GIVEN: Large whitelist (1000 atoms)
      large_whitelist = Enum.map(1..1000, fn i -> :"valid_atom_#{i}" end)

      # WHEN: Validate 1000 strings against large whitelist
      test_strings = Enum.map(1..1000, fn i -> "valid_atom_#{i}" end)

      start_time = System.monotonic_time(:microsecond)

      results =
        Enum.map(test_strings, fn str ->
          AtomValidator.validate_atom(str, large_whitelist)
        end)

      end_time = System.monotonic_time(:microsecond)
      duration_ms = (end_time - start_time) / 1000

      # THEN: All validations complete quickly
      success_count = Enum.count(results, fn result -> match?({:ok, _}, result) end)
      assert success_count == 1000, "Expected all validations to succeed"

      # Performance threshold: <100ms for 1000 validations
      assert duration_ms < 100, "Expected <100ms, got #{duration_ms}ms"

      avg_per_validation = duration_ms / 1000

      Logger.info("""
      LARGE WHITELIST PERFORMANCE:
      - Whitelist size: #{length(large_whitelist)}
      - Validations: #{length(test_strings)}
      - Total duration: #{Float.round(duration_ms, 2)}ms
      - Avg per validation: #{Float.round(avg_per_validation, 4)}ms
      - Threshold: <100ms total
      - Status: ✓ PASS
      """)
    end

    test "validation with misses remains performant" do
      # GIVEN: Large whitelist
      large_whitelist = Enum.map(1..1000, fn i -> :"valid_#{i}" end)

      # WHEN: Validate strings that don't match
      invalid_strings = Enum.map(1..1000, fn i -> "invalid_#{i}" end)

      start_time = System.monotonic_time(:microsecond)

      results =
        Enum.map(invalid_strings, fn str ->
          AtomValidator.validate_atom(str, large_whitelist)
        end)

      end_time = System.monotonic_time(:microsecond)
      duration_ms = (end_time - start_time) / 1000

      # THEN: All validations fail fast
      error_count = Enum.count(results, fn result -> match?({:error, _}, result) end)
      assert error_count == 1000, "Expected all validations to fail"

      # Should be even faster for misses (no atom creation attempt)
      assert duration_ms < 100, "Expected <100ms for misses, got #{duration_ms}ms"

      Logger.info("""
      MISS CASE PERFORMANCE:
      - Whitelist size: #{length(large_whitelist)}
      - Invalid attempts: #{length(invalid_strings)}
      - Duration: #{Float.round(duration_ms, 2)}ms
      - Status: ✓ FAST FAILURE
      """)
    end
  end

  describe "SCENARIO 3: Error handling with malformed input" do
    test "handles nil input gracefully" do
      whitelist = ~w(foo bar)a

      # These should raise FunctionClauseError due to guard clauses
      assert_raise FunctionClauseError, fn ->
        AtomValidator.validate_atom(nil, whitelist)
      end

      Logger.info("Confirmed: nil input rejected with clear error")
    end

    test "handles non-string, non-atom input gracefully" do
      whitelist = ~w(foo bar)a

      # Numbers, lists, maps should fail guard clauses
      assert_raise FunctionClauseError, fn ->
        AtomValidator.validate_atom(123, whitelist)
      end

      assert_raise FunctionClauseError, fn ->
        AtomValidator.validate_atom([1, 2, 3], whitelist)
      end

      assert_raise FunctionClauseError, fn ->
        AtomValidator.validate_atom(%{key: "value"}, whitelist)
      end

      Logger.info("Confirmed: Non-string/atom input rejected by type guards")
    end

    test "handles empty whitelist" do
      # GIVEN: Empty whitelist
      empty_whitelist = []

      # WHEN: Validate against empty whitelist
      result = AtomValidator.validate_atom("any_string", empty_whitelist)

      # THEN: Validation fails
      assert {:error, _reason} = result

      Logger.info("Confirmed: Empty whitelist rejects all inputs")
    end

    test "handles very long strings without creating atoms" do
      # GIVEN: Extremely long string (10KB)
      long_string = String.duplicate("a", 10_000)

      whitelist = ~w(short)a

      initial_atom_count = :erlang.system_info(:atom_count)

      # WHEN: Validate long string
      result = AtomValidator.validate_atom(long_string, whitelist)

      # THEN: Validation fails without creating atom
      assert {:error, _reason} = result

      final_atom_count = :erlang.system_info(:atom_count)
      assert final_atom_count - initial_atom_count < 5, "Should not create atom from long string"

      Logger.info("Confirmed: Long strings don't create atoms")
    end

    test "handles strings with special characters safely" do
      # GIVEN: Strings with special characters that might cause issues
      special_strings = [
        "atom-with-dash",
        "atom with spaces",
        "atom\nwith\nnewlines",
        "atom\twith\ttabs",
        "atom_with_emoji_🚀",
        "atom@with@at",
        "atom#with#hash",
        "<script>alert('xss')</script>",
        "'; DROP TABLE atoms; --"
      ]

      whitelist = ~w(safe_atom)a

      initial_atom_count = :erlang.system_info(:atom_count)

      # WHEN: Validate all special strings
      results =
        Enum.map(special_strings, fn str ->
          AtomValidator.validate_atom(str, whitelist)
        end)

      # THEN: All fail safely
      assert Enum.all?(results, fn result -> match?({:error, _}, result) end)

      final_atom_count = :erlang.system_info(:atom_count)
      new_atoms = final_atom_count - initial_atom_count

      assert new_atoms < 10, "Special characters should not create atoms"

      Logger.info("""
      SPECIAL CHARACTER SAFETY:
      - Test strings: #{length(special_strings)}
      - New atoms: #{new_atoms}
      - Status: ✓ SAFE
      """)
    end
  end

  describe "SCENARIO 4: Whitelist validation and safety" do
    test "validates whitelist correctness" do
      # GIVEN: Various whitelist configurations
      valid_whitelist = ~w(foo bar baz)a
      invalid_whitelist_strings = ["foo", "bar"]
      invalid_whitelist_mixed = [:foo, "bar"]
      invalid_whitelist_duplicates = ~w(foo bar foo)a

      # WHEN: Validate whitelists
      assert AtomValidator.valid_whitelist?(valid_whitelist) == true
      assert AtomValidator.valid_whitelist?(invalid_whitelist_strings) == false
      assert AtomValidator.valid_whitelist?(invalid_whitelist_mixed) == false
      assert AtomValidator.valid_whitelist?(invalid_whitelist_duplicates) == false

      Logger.info("Confirmed: Whitelist validation detects invalid configurations")
    end

    test "whitelist_from_strings creates atoms at compile time" do
      # GIVEN: List of strings
      strings = ["compile_time_1", "compile_time_2", "compile_time_3"]

      initial_atom_count = :erlang.system_info(:atom_count)

      # WHEN: Create whitelist from strings
      whitelist = AtomValidator.whitelist_from_strings(strings)

      final_atom_count = :erlang.system_info(:atom_count)

      # THEN: Atoms created at compile time (acceptable)
      assert is_list(whitelist)
      assert Enum.all?(whitelist, &is_atom/1)
      assert length(whitelist) == 3

      # Note: Atoms ARE created here, but that's intentional for compile-time whitelists
      new_atoms = final_atom_count - initial_atom_count
      assert new_atoms >= 3, "Expected atoms to be created for compile-time whitelist"

      Logger.info("""
      COMPILE-TIME WHITELIST:
      - Strings: #{length(strings)}
      - Atoms created: #{new_atoms}
      - Note: This is SAFE because it's controlled and compile-time
      """)
    end

    test "validate_atom! raises on invalid input" do
      whitelist = ~w(foo bar)a

      # WHEN: Validate with bang version
      assert AtomValidator.validate_atom!("foo", whitelist) == :foo

      # THEN: Invalid input raises
      assert_raise ArgumentError, fn ->
        AtomValidator.validate_atom!("invalid", whitelist)
      end

      Logger.info("Confirmed: Bang version raises on validation failure")
    end

    test "default fallback works correctly" do
      whitelist = ~w(foo bar baz)a

      # WHEN: Validate with default fallback
      assert AtomValidator.validate_atom("foo", whitelist, :bar) == :foo
      assert AtomValidator.validate_atom("invalid", whitelist, :bar) == :bar

      # THEN: Default must be in whitelist
      assert_raise ArgumentError, fn ->
        AtomValidator.validate_atom("foo", whitelist, :not_in_whitelist)
      end

      Logger.info("Confirmed: Default fallback provides safe failure mode")
    end
  end

  describe "SCENARIO 5: List validation resilience" do
    test "validates lists of atoms efficiently" do
      whitelist = ~w(a b c d e f g h i j)a

      # GIVEN: List of valid strings
      valid_list = ["a", "b", "c", "d", "e"]

      # WHEN: Validate list
      {:ok, result} = AtomValidator.validate_atom_list(valid_list, whitelist)

      # THEN: All converted successfully
      assert result == [:a, :b, :c, :d, :e]

      Logger.info("Confirmed: List validation succeeds for all valid inputs")
    end

    test "fails fast on first invalid atom in list" do
      whitelist = ~w(a b c)a

      # GIVEN: List with one invalid element
      mixed_list = ["a", "b", "invalid", "c"]

      # WHEN: Validate list
      {:error, reason} = AtomValidator.validate_atom_list(mixed_list, whitelist)

      # THEN: Returns first error
      assert reason =~ "invalid"

      Logger.info("Confirmed: List validation fails fast on first error")
    end

    test "list validation with default returns empty on failure" do
      whitelist = ~w(a b c)a

      # GIVEN: Invalid list
      invalid_list = ["a", "invalid", "c"]

      # WHEN: Validate with default
      result = AtomValidator.validate_atom_list(invalid_list, whitelist, [])

      # THEN: Returns default
      assert result == []

      Logger.info("Confirmed: List validation default fallback works")
    end

    test "handles large lists without memory issues" do
      whitelist = Enum.map(1..100, fn i -> :"item_#{i}" end)

      # GIVEN: Large list of valid strings
      large_list = Enum.map(1..100, fn i -> "item_#{i}" end)

      initial_memory = :erlang.memory(:total)

      # WHEN: Validate large list
      {:ok, result} = AtomValidator.validate_atom_list(large_list, whitelist)

      final_memory = :erlang.memory(:total)
      memory_increase_mb = (final_memory - initial_memory) / 1024 / 1024

      # THEN: All validated successfully
      assert length(result) == 100

      # Memory increase should be minimal (atoms already exist)
      assert memory_increase_mb < 1.0, "Expected <1MB memory increase, got #{memory_increase_mb}MB"

      Logger.info("""
      LARGE LIST VALIDATION:
      - List size: #{length(large_list)}
      - Memory increase: #{Float.round(memory_increase_mb, 3)}MB
      - Status: ✓ EFFICIENT
      """)
    end
  end

  describe "CHAOS RESILIENCE METRICS" do
    test "measures validation performance under stress" do
      # GIVEN: Stress test scenario
      whitelist = Enum.map(1..500, fn i -> :"valid_#{i}" end)

      attack_count = 5000
      attack_strings = Enum.map(1..attack_count, fn i -> "attack_#{:rand.uniform(1_000_000)}_#{i}" end)

      initial_atom_count = :erlang.system_info(:atom_count)
      initial_memory = :erlang.memory(:total)

      # WHEN: Massive validation attack
      start_time = System.monotonic_time(:millisecond)

      results =
        Enum.map(attack_strings, fn str ->
          AtomValidator.validate_atom(str, whitelist)
        end)

      end_time = System.monotonic_time(:millisecond)

      final_atom_count = :erlang.system_info(:atom_count)
      final_memory = :erlang.memory(:total)

      # THEN: Measure resilience metrics
      duration_ms = end_time - start_time
      new_atoms = final_atom_count - initial_atom_count
      memory_increase_mb = (final_memory - initial_memory) / 1024 / 1024
      throughput = attack_count / (duration_ms / 1000)

      error_count = Enum.count(results, fn result -> match?({:error, _}, result) end)

      Logger.info("""
      ════════════════════════════════════════════════════════════════
      CHAOS RESILIENCE METRICS - AtomValidator
      ════════════════════════════════════════════════════════════════
      Attack Parameters:
      - Attack size: #{attack_count} invalid atoms
      - Whitelist size: #{length(whitelist)} atoms

      Performance:
      - Duration: #{duration_ms}ms
      - Throughput: #{Float.round(throughput, 0)} validations/sec
      - Avg validation time: #{Float.round(duration_ms / attack_count, 4)}ms

      Security:
      - Errors returned: #{error_count} / #{attack_count}
      - New atoms created: #{new_atoms}
      - Memory increase: #{Float.round(memory_increase_mb, 3)}MB

      Verdict:
      - Atom safety: #{if new_atoms < 10, do: "✓ SAFE", else: "✗ BREACH"}
      - Performance: #{if duration_ms < 5000, do: "✓ FAST", else: "⚠ SLOW"}
      - Memory: #{if memory_increase_mb < 10, do: "✓ BOUNDED", else: "✗ LEAK"}

      Recovery Time: N/A (stateless, instant recovery)
      ════════════════════════════════════════════════════════════════
      """)

      # Assertions for CI
      assert new_atoms < 10, "CRITICAL: Atom leak detected"
      assert duration_ms < 5000, "Performance degradation detected"
      assert error_count == attack_count, "Not all attacks were blocked"
    end
  end
end
