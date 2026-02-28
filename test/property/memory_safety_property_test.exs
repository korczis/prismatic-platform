defmodule PropertyTest.MemorySafetyPropertyTest do
  @moduledoc """
  Property-based tests for memory safety patterns.

  Tests critical memory safety invariants:
  - Whitelist map behavior with random inputs
  - String.to_existing_atom error handling
  - Atom table pollution prevention
  - Safe type conversion patterns

  ## Test Coverage

  - 12+ properties validated
  - Random input generation for edge cases
  - Error handling verification
  - Memory leak prevention validation
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # ============================================================================
  # Test Helpers - Safe Atom Conversion Module
  # ============================================================================

  defmodule SafeAtomConverter do
    @moduledoc """
    Test module demonstrating safe atom conversion patterns.
    """

    @allowed_atoms_whitelist %{
      "osint" => :osint,
      "nabla" => :nabla,
      "catch" => :catch,
      "societies" => :societies,
      "storage" => :storage,
      "web" => :web,
      "agents" => :agents,
      "pending" => :pending,
      "active" => :active,
      "completed" => :completed,
      "failed" => :failed,
      "cancelled" => :cancelled,
      "low" => :low,
      "normal" => :normal,
      "high" => :high,
      "critical" => :critical,
      "email" => :email,
      "phone" => :phone,
      "domain" => :domain,
      "ip" => :ip,
      "ico" => :ico,
      "url" => :url,
      "person" => :person
    }

    @doc """
    Safely converts a string to an atom using whitelist.
    Returns {:ok, atom} or {:error, :not_allowed}.
    """
    @spec safe_to_atom(String.t()) :: {:ok, atom()} | {:error, :not_allowed}
    def safe_to_atom(string) when is_binary(string) do
      case Map.get(@allowed_atoms_whitelist, string) do
        nil -> {:error, :not_allowed}
        atom -> {:ok, atom}
      end
    end

    def safe_to_atom(_), do: {:error, :invalid_input}

    @doc """
    Safely converts with default fallback.
    """
    @spec safe_to_atom_with_default(String.t(), atom()) :: atom()
    def safe_to_atom_with_default(string, default) when is_binary(string) and is_atom(default) do
      case safe_to_atom(string) do
        {:ok, atom} -> atom
        {:error, _} -> default
      end
    end

    @doc """
    Returns the whitelist for testing.
    """
    @spec whitelist() :: map()
    def whitelist, do: @allowed_atoms_whitelist

    @doc """
    Checks if a string is in the whitelist.
    """
    @spec allowed?(String.t()) :: boolean()
    def allowed?(string) when is_binary(string) do
      Map.has_key?(@allowed_atoms_whitelist, string)
    end

    def allowed?(_), do: false

    @doc """
    Safely converts using String.to_existing_atom with error handling.
    """
    @spec existing_atom(String.t()) :: {:ok, atom()} | {:error, :not_existing}
    def existing_atom(string) when is_binary(string) do
      {:ok, String.to_existing_atom(string)}
    rescue
      ArgumentError -> {:error, :not_existing}
    end
  end

  # ============================================================================
  # Generators
  # ============================================================================

  defp whitelisted_string_generator do
    member_of(Map.keys(SafeAtomConverter.whitelist()))
  end

  defp non_whitelisted_string_generator do
    gen all(
      base <- string(:alphanumeric, min_length: 5, max_length: 20),
      suffix <- integer(1..1000)
    ) do
      candidate = "#{base}_#{suffix}"
      # Ensure it's not accidentally in whitelist
      if SafeAtomConverter.allowed?(candidate), do: "#{candidate}_x", else: candidate
    end
  end

  defp random_string_generator do
    string(:printable, min_length: 1, max_length: 50)
  end

  defp invalid_input_generator do
    one_of([
      constant(nil),
      constant(123),
      constant(12.34),
      list_of(integer(), min_length: 1, max_length: 5),
      constant(%{}),
      constant({:tuple, "value"})
    ])
  end

  # ============================================================================
  # Whitelist Safety Properties
  # ============================================================================

  describe "whitelist safety properties" do
    property "whitelisted strings always convert successfully" do
      check all(string <- whitelisted_string_generator()) do
        result = SafeAtomConverter.safe_to_atom(string)

        assert {:ok, atom} = result
        assert is_atom(atom)
        assert atom == Map.get(SafeAtomConverter.whitelist(), string)
      end
    end

    property "non-whitelisted strings always return error" do
      check all(string <- non_whitelisted_string_generator()) do
        result = SafeAtomConverter.safe_to_atom(string)

        assert {:error, :not_allowed} = result
      end
    end

    property "invalid inputs always return error" do
      check all(input <- invalid_input_generator()) do
        result = SafeAtomConverter.safe_to_atom(input)

        assert {:error, :invalid_input} = result
      end
    end

    property "whitelist map is consistent with allowed? predicate" do
      check all(string <- random_string_generator()) do
        whitelist_result = Map.has_key?(SafeAtomConverter.whitelist(), string)
        allowed_result = SafeAtomConverter.allowed?(string)

        assert whitelist_result == allowed_result
      end
    end

    property "conversion is idempotent for whitelisted strings" do
      check all(string <- whitelisted_string_generator()) do
        {:ok, atom1} = SafeAtomConverter.safe_to_atom(string)
        {:ok, atom2} = SafeAtomConverter.safe_to_atom(string)

        assert atom1 == atom2
      end
    end
  end

  # ============================================================================
  # Default Value Properties
  # ============================================================================

  describe "default value properties" do
    property "whitelisted strings ignore default" do
      check all(
        string <- whitelisted_string_generator(),
        default <- member_of([:default, :fallback, :unknown])
      ) do
        result = SafeAtomConverter.safe_to_atom_with_default(string, default)

        assert result != default
        assert result == Map.get(SafeAtomConverter.whitelist(), string)
      end
    end

    property "non-whitelisted strings return default" do
      check all(
        string <- non_whitelisted_string_generator(),
        default <- member_of([:default, :fallback, :unknown])
      ) do
        result = SafeAtomConverter.safe_to_atom_with_default(string, default)

        assert result == default
      end
    end

    property "default is always an atom" do
      check all(
        string <- random_string_generator(),
        default <- member_of([:a, :b, :c, :default, :unknown])
      ) do
        result = SafeAtomConverter.safe_to_atom_with_default(string, default)

        assert is_atom(result)
      end
    end
  end

  # ============================================================================
  # Existing Atom Properties
  # ============================================================================

  describe "existing atom properties" do
    property "existing atoms are found successfully" do
      # Use atoms that definitely exist in the VM
      check all(atom_string <- member_of(["true", "false", "nil", "ok", "error"])) do
        result = SafeAtomConverter.existing_atom(atom_string)

        assert {:ok, atom} = result
        assert is_atom(atom)
      end
    end

    property "non-existing atoms return error without creating atom" do
      check all(
        prefix <- string(:alphanumeric, min_length: 10, max_length: 15),
        suffix <- integer(100_000..999_999)
      ) do
        # Create a string that is very unlikely to be an existing atom
        test_string = "non_existing_#{prefix}_#{suffix}_test"

        result = SafeAtomConverter.existing_atom(test_string)

        assert {:error, :not_existing} = result

        # Verify atom was NOT created (this is the key safety property)
        # We can't directly verify this, but we can verify the function didn't raise
      end
    end
  end

  # ============================================================================
  # Memory Leak Prevention Properties
  # ============================================================================

  describe "memory leak prevention properties" do
    property "random strings don't create new atoms via whitelist" do
      # Get initial atom count
      initial_count = :erlang.system_info(:atom_count)

      check all(
        strings <- list_of(random_string_generator(), min_length: 10, max_length: 50)
      ) do
        # Process all strings through safe conversion
        Enum.each(strings, &SafeAtomConverter.safe_to_atom/1)

        # Atom count should not have increased significantly
        # (some atoms may be created by test framework itself)
        final_count = :erlang.system_info(:atom_count)

        # Allow small increase for test framework overhead, but prevent large leaks
        assert final_count - initial_count < 100,
          "Potential atom leak: created #{final_count - initial_count} new atoms"
      end
    end

    property "whitelist has bounded size" do
      whitelist = SafeAtomConverter.whitelist()

      # Whitelist should be reasonably bounded
      assert map_size(whitelist) < 1000

      # All values should be atoms
      assert Enum.all?(Map.values(whitelist), &is_atom/1)

      # All keys should be strings
      assert Enum.all?(Map.keys(whitelist), &is_binary/1)
    end
  end

  # ============================================================================
  # Type Safety Properties
  # ============================================================================

  describe "type safety properties" do
    property "result types are always correct" do
      check all(input <- random_string_generator()) do
        result = SafeAtomConverter.safe_to_atom(input)

        case result do
          {:ok, atom} ->
            assert is_atom(atom)

          {:error, reason} ->
            assert reason in [:not_allowed, :invalid_input, :not_existing]
        end
      end
    end

    property "allowed? always returns boolean" do
      check all(input <- one_of([random_string_generator(), invalid_input_generator()])) do
        result = SafeAtomConverter.allowed?(input)

        assert is_boolean(result)
      end
    end
  end

  # ============================================================================
  # Boundary Properties
  # ============================================================================

  describe "boundary properties" do
    property "empty string is handled correctly" do
      result = SafeAtomConverter.safe_to_atom("")

      # Empty string should not be in whitelist
      assert {:error, :not_allowed} = result
    end

    property "very long strings are handled without crash" do
      check all(length <- integer(100..1000)) do
        long_string = String.duplicate("a", length)
        result = SafeAtomConverter.safe_to_atom(long_string)

        # Should return error, not crash
        assert {:error, :not_allowed} = result
      end
    end

    property "strings with special characters are handled" do
      check all(
        special <- member_of(["\n", "\t", "\r", " ", "\0", "\"", "'", "\\"])
      ) do
        result = SafeAtomConverter.safe_to_atom(special)

        # Should handle gracefully
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    property "unicode strings are handled" do
      check all(unicode <- string(:printable, min_length: 1, max_length: 20)) do
        result = SafeAtomConverter.safe_to_atom(unicode)

        # Should handle gracefully without crash
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end
end
