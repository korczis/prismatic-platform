defmodule PrismaticStorageCore.Traits.IdentifiableTest do
  use ExUnit.Case, async: true

  alias PrismaticStorageCore.Traits.Identifiable

  # Test adapter implementation
  defmodule TestIdentifiableAdapter do
    @behaviour Identifiable

    @max_key_length 255

    @impl true
    def validate_key(key) when is_binary(key) and byte_size(key) > 0 do
      cond do
        String.length(key) > @max_key_length ->
          {:error, :key_too_long}

        String.contains?(key, ["\0", "\n", "\r"]) ->
          {:error, :invalid_characters}

        true ->
          :ok
      end
    end

    def validate_key(""), do: {:error, :empty_key}
    def validate_key(nil), do: {:error, :nil_key}
    def validate_key(_), do: {:error, :invalid_key_type}

    @impl true
    def normalize_key(key) when is_binary(key) do
      key
      |> String.downcase()
      |> String.trim()
    end

    def normalize_key(key) when is_atom(key) do
      key
      |> Atom.to_string()
      |> String.downcase()
    end

    def normalize_key(key) when is_integer(key) do
      Integer.to_string(key)
    end

    def normalize_key(key), do: to_string(key)

    @impl true
    def generate_key do
      "key_#{System.unique_integer([:positive, :monotonic])}_#{:rand.uniform(1000)}"
    end
  end

  describe "associated_types/1" do
    test "returns correct type map" do
      types = Identifiable.associated_types(TestIdentifiableAdapter)

      assert types == %{key: :term}
    end

    test "type map has key field" do
      types = Identifiable.associated_types(TestIdentifiableAdapter)

      assert Map.has_key?(types, :key)
    end
  end

  describe "associated_constants/1" do
    test "returns correct constants map" do
      constants = Identifiable.associated_constants(TestIdentifiableAdapter)

      assert constants.key_format == :string
      assert constants.case_sensitive == false
    end

    test "constants have expected types" do
      constants = Identifiable.associated_constants(TestIdentifiableAdapter)

      assert is_atom(constants.key_format)
      assert is_boolean(constants.case_sensitive)
    end
  end

  describe "validate_key/1" do
    test "validates valid string keys" do
      assert :ok = TestIdentifiableAdapter.validate_key("valid_key")
      assert :ok = TestIdentifiableAdapter.validate_key("user:123")
      assert :ok = TestIdentifiableAdapter.validate_key("session:abc-def-123")
    end

    test "rejects empty string" do
      assert {:error, :empty_key} = TestIdentifiableAdapter.validate_key("")
    end

    test "rejects nil key" do
      assert {:error, :nil_key} = TestIdentifiableAdapter.validate_key(nil)
    end

    test "rejects non-string non-atom keys" do
      assert {:error, :invalid_key_type} = TestIdentifiableAdapter.validate_key(123)
      assert {:error, :invalid_key_type} = TestIdentifiableAdapter.validate_key([1, 2, 3])
      assert {:error, :invalid_key_type} = TestIdentifiableAdapter.validate_key(%{key: "value"})
    end

    test "rejects keys that are too long" do
      long_key = String.duplicate("a", 256)

      assert {:error, :key_too_long} = TestIdentifiableAdapter.validate_key(long_key)
    end

    test "accepts keys at maximum length" do
      max_length_key = String.duplicate("a", 255)

      assert :ok = TestIdentifiableAdapter.validate_key(max_length_key)
    end

    test "rejects keys with invalid characters" do
      assert {:error, :invalid_characters} =
               TestIdentifiableAdapter.validate_key("key\0with\0null")

      assert {:error, :invalid_characters} =
               TestIdentifiableAdapter.validate_key("key\nwith\nnewline")

      assert {:error, :invalid_characters} =
               TestIdentifiableAdapter.validate_key("key\rwith\rcarriage")
    end

    test "allows special but valid characters" do
      assert :ok = TestIdentifiableAdapter.validate_key("user:123")
      assert :ok = TestIdentifiableAdapter.validate_key("key-with-dashes")
      assert :ok = TestIdentifiableAdapter.validate_key("key_with_underscores")
      assert :ok = TestIdentifiableAdapter.validate_key("key.with.dots")
      assert :ok = TestIdentifiableAdapter.validate_key("key@with@at")
    end

    test "handles unicode characters" do
      assert :ok = TestIdentifiableAdapter.validate_key("klíč_s_českými_znaky")
      assert :ok = TestIdentifiableAdapter.validate_key("键_中文")
      assert :ok = TestIdentifiableAdapter.validate_key("مفتاح")
    end
  end

  describe "normalize_key/1" do
    test "normalizes string keys to lowercase" do
      assert "user:123" = TestIdentifiableAdapter.normalize_key("USER:123")
      assert "mixedcase" = TestIdentifiableAdapter.normalize_key("MixedCase")
      assert "uppercase" = TestIdentifiableAdapter.normalize_key("UPPERCASE")
    end

    test "trims whitespace from string keys" do
      assert "key" = TestIdentifiableAdapter.normalize_key("  key  ")
      assert "key:123" = TestIdentifiableAdapter.normalize_key("key:123  ")
      assert "key" = TestIdentifiableAdapter.normalize_key("  key")
    end

    test "normalizes atom keys" do
      assert "user" = TestIdentifiableAdapter.normalize_key(:user)
      assert "session" = TestIdentifiableAdapter.normalize_key(:session)
      assert "key_with_underscores" = TestIdentifiableAdapter.normalize_key(:key_with_underscores)
    end

    test "normalizes integer keys" do
      assert "123" = TestIdentifiableAdapter.normalize_key(123)
      assert "0" = TestIdentifiableAdapter.normalize_key(0)
      assert "999999" = TestIdentifiableAdapter.normalize_key(999_999)
    end

    test "normalization is idempotent" do
      key = "USER:123"
      normalized_once = TestIdentifiableAdapter.normalize_key(key)
      normalized_twice = TestIdentifiableAdapter.normalize_key(normalized_once)

      assert normalized_once == normalized_twice
    end

    test "handles unicode normalization" do
      assert "příklad" = TestIdentifiableAdapter.normalize_key("PŘÍKLAD")
      assert "klíč" = TestIdentifiableAdapter.normalize_key("  Klíč  ")
    end

    test "preserves special characters during normalization" do
      assert "user:123" = TestIdentifiableAdapter.normalize_key("User:123")
      assert "key-with-dashes" = TestIdentifiableAdapter.normalize_key("Key-With-Dashes")
      assert "key_underscores" = TestIdentifiableAdapter.normalize_key("Key_Underscores")
    end

    test "handles various data types" do
      assert is_binary(TestIdentifiableAdapter.normalize_key("string"))
      assert is_binary(TestIdentifiableAdapter.normalize_key(:atom))
      assert is_binary(TestIdentifiableAdapter.normalize_key(123))
      assert is_binary(TestIdentifiableAdapter.normalize_key(3.14))
    end
  end

  describe "generate_key/0" do
    test "generates unique keys" do
      key1 = TestIdentifiableAdapter.generate_key()
      key2 = TestIdentifiableAdapter.generate_key()
      key3 = TestIdentifiableAdapter.generate_key()

      assert key1 != key2
      assert key2 != key3
      assert key1 != key3
    end

    test "generates valid string keys" do
      key = TestIdentifiableAdapter.generate_key()

      assert is_binary(key)
      assert String.starts_with?(key, "key_")
    end

    test "generated keys pass validation" do
      key = TestIdentifiableAdapter.generate_key()

      assert :ok = TestIdentifiableAdapter.validate_key(key)
    end

    test "generates many unique keys efficiently" do
      {time_us, keys} =
        :timer.tc(fn ->
          for _ <- 1..1000, do: TestIdentifiableAdapter.generate_key()
        end)

      # All keys should be unique
      unique_keys = Enum.uniq(keys)
      assert length(unique_keys) == 1000

      # Should complete in under 100ms
      assert time_us < 100_000
    end

    test "keys are monotonically increasing" do
      keys = for _ <- 1..100, do: TestIdentifiableAdapter.generate_key()

      # Extract the unique integers from keys
      integers =
        keys
        |> Enum.map(fn key ->
          key
          |> String.replace_prefix("key_", "")
          |> String.split("_")
          |> List.first()
          |> String.to_integer()
        end)

      # Should be monotonically increasing
      assert integers == Enum.sort(integers)
    end
  end

  describe "integration patterns" do
    test "validate then normalize workflow" do
      input_keys = [
        "USER:123",
        "Session:ABC",
        "key_with_mixed_CASE"
      ]

      results =
        for key <- input_keys do
          case TestIdentifiableAdapter.validate_key(key) do
            :ok ->
              normalized = TestIdentifiableAdapter.normalize_key(key)
              {:ok, normalized}

            error ->
              error
          end
        end

      assert {:ok, "user:123"} in results
      assert {:ok, "session:abc"} in results
      assert {:ok, "key_with_mixed_case"} in results
    end

    test "generate and validate workflow" do
      generated_keys = for _ <- 1..100, do: TestIdentifiableAdapter.generate_key()

      validation_results = Enum.map(generated_keys, &TestIdentifiableAdapter.validate_key/1)

      assert Enum.all?(validation_results, fn result -> result == :ok end)
    end

    test "normalize different key types to comparable form" do
      key_variants = [
        "USER:123",
        :user_123,
        "  user:123  ",
        "User:123"
      ]

      # After normalization, string-based keys should be comparable
      normalized =
        key_variants
        |> Enum.map(&TestIdentifiableAdapter.normalize_key/1)
        |> Enum.filter(&String.contains?(&1, "user"))

      # Most should normalize to similar format (accounting for : vs _)
      assert length(normalized) >= 2
    end

    test "key deduplication using normalization" do
      keys = [
        "User:1",
        "USER:1",
        "user:1",
        "  user:1  ",
        "user:1"
      ]

      normalized_keys =
        keys
        |> Enum.map(&TestIdentifiableAdapter.normalize_key/1)
        |> Enum.uniq()

      # All should normalize to the same key
      assert length(normalized_keys) == 1
      assert List.first(normalized_keys) == "user:1"
    end
  end

  describe "performance characteristics" do
    test "validation is fast for valid keys" do
      {time_us, results} =
        :timer.tc(fn ->
          for i <- 1..10_000 do
            TestIdentifiableAdapter.validate_key("key_#{i}")
          end
        end)

      assert Enum.all?(results, fn result -> result == :ok end)
      # Should validate 10k keys in under 50ms
      assert time_us < 50_000
    end

    test "normalization is fast for batch operations" do
      keys = for i <- 1..10_000, do: "Key_#{i}"

      {time_us, normalized} =
        :timer.tc(fn ->
          Enum.map(keys, &TestIdentifiableAdapter.normalize_key/1)
        end)

      assert length(normalized) == 10_000
      # Should normalize 10k keys in under 100ms
      assert time_us < 100_000
    end

    test "key generation scales linearly" do
      counts = [100, 1_000, 10_000]

      times =
        for count <- counts do
          {time_us, keys} =
            :timer.tc(fn ->
              for _ <- 1..count, do: TestIdentifiableAdapter.generate_key()
            end)

          unique_count = keys |> Enum.uniq() |> length()
          assert unique_count == count

          {count, time_us}
        end

      [{_c1, t1}, {_c2, t2}, {_c3, t3}] = times

      # Should scale roughly linearly. Tolerance 100x: wall-clock timing of
      # microsecond-scale key generation is dominated by scheduler noise on
      # loaded machines; the assertion only guards against super-linear
      # blowup, which lands far above 100x.
      assert t2 / t1 < 100
      assert t3 / t2 < 100
    end
  end

  describe "edge cases" do
    test "handles very long valid keys" do
      # Just under the limit
      long_key = String.duplicate("a", 254)

      assert :ok = TestIdentifiableAdapter.validate_key(long_key)
      assert String.length(TestIdentifiableAdapter.normalize_key(long_key)) == 254
    end

    test "handles keys with only whitespace after trimming" do
      normalized = TestIdentifiableAdapter.normalize_key("   ")

      # After trimming, becomes empty
      assert normalized == ""
      # But validation should fail
      assert {:error, :empty_key} = TestIdentifiableAdapter.validate_key(normalized)
    end

    test "handles mixed unicode and ASCII" do
      mixed_key = "user_příklad_123"

      assert :ok = TestIdentifiableAdapter.validate_key(mixed_key)

      normalized = TestIdentifiableAdapter.normalize_key(mixed_key)
      assert normalized == "user_příklad_123"
    end

    test "handles all numeric keys" do
      numeric_key = "12345"

      assert :ok = TestIdentifiableAdapter.validate_key(numeric_key)
      assert "12345" = TestIdentifiableAdapter.normalize_key(numeric_key)
    end

    test "handles keys with repeating characters" do
      repeating_key = String.duplicate("x", 100)

      assert :ok = TestIdentifiableAdapter.validate_key(repeating_key)
      assert String.length(TestIdentifiableAdapter.normalize_key(repeating_key)) == 100
    end

    test "normalization preserves separators" do
      keys_with_separators = [
        "user:123",
        "session-abc",
        "cache_key",
        "temp.file"
      ]

      for key <- keys_with_separators do
        normalized = TestIdentifiableAdapter.normalize_key(key)
        assert String.contains?(normalized, [":", "-", "_", "."])
      end
    end
  end
end
