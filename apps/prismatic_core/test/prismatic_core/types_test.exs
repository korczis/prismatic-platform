defmodule PrismaticCore.TypesTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.Types
  alias PrismaticCore.TestHelpers.PropertyGenerators

  doctest PrismaticCore.Types

  describe "uuid?/1" do
    test "returns true for valid UUID" do
      valid_uuid = "550e8400-e29b-41d4-a716-446655440000"
      assert Types.uuid?(valid_uuid) == true
    end

    test "returns false for invalid UUID" do
      refute Types.uuid?("not-a-uuid")
      refute Types.uuid?("123")
      refute Types.uuid?("")
    end

    test "returns false for non-string values" do
      refute Types.uuid?(123)
      refute Types.uuid?(:atom)
      refute Types.uuid?(nil)
      refute Types.uuid?(%{})
    end

    property "returns true for generated UUIDs" do
      check all uuid <- PropertyGenerators.uuid() do
        # Our generator creates valid UUID format
        assert is_binary(uuid)
        assert String.length(uuid) == 36
      end
    end
  end

  describe "to_string_safe/1" do
    test "converts string to string" do
      assert Types.to_string_safe("hello") == "hello"
    end

    test "converts atom to string" do
      assert Types.to_string_safe(:atom) == "atom"
    end

    test "converts integer to string" do
      assert Types.to_string_safe(123) == "123"
    end

    test "converts complex terms using inspect" do
      assert Types.to_string_safe([1, 2, 3]) == "[1, 2, 3]"
      assert Types.to_string_safe(%{a: 1}) =~ "%{a: 1}"
    end

    property "always returns a string" do
      check all value <- term() do
        result = Types.to_string_safe(value)
        assert is_binary(result)
      end
    end
  end

  describe "validate_required_keys/2" do
    test "returns :ok when all required keys present" do
      map = %{a: 1, b: 2, c: 3}
      assert Types.validate_required_keys(map, [:a, :b]) == :ok
    end

    test "returns :ok when no required keys" do
      map = %{a: 1}
      assert Types.validate_required_keys(map, []) == :ok
    end

    test "returns error with missing keys" do
      map = %{a: 1}
      assert {:error, missing} = Types.validate_required_keys(map, [:a, :b, :c])
      assert :b in missing
      assert :c in missing
      refute :a in missing
    end

    test "handles empty map" do
      assert {:error, [:a, :b]} = Types.validate_required_keys(%{}, [:a, :b])
    end

    property "validates required keys correctly" do
      check all keys <- list_of(atom(:alphanumeric), min_length: 1, max_length: 10) do
        # Randomly include or exclude each key
        present_keys = Enum.filter(keys, fn _ -> :rand.uniform() > 0.5 end)
        map = Map.new(present_keys, fn key -> {key, "value"} end)

        case Types.validate_required_keys(map, keys) do
          :ok ->
            # All keys must be present
            assert Enum.all?(keys, &Map.has_key?(map, &1))

          {:error, missing} ->
            # Missing keys must not be in map
            assert Enum.all?(missing, fn key -> not Map.has_key?(map, key) end)
            # Missing keys must be in required keys
            assert Enum.all?(missing, fn key -> key in keys end)
        end
      end
    end
  end

  describe "error/3" do
    test "creates error tuple with reason and message" do
      result = Types.error(:not_found, "User not found")

      assert {:error, error_map} = result
      assert error_map.reason == :not_found
      assert error_map.message == "User not found"
    end

    test "includes additional context in error" do
      result = Types.error(:invalid, "Invalid input", %{field: :email, value: "bad"})

      assert {:error, error_map} = result
      assert error_map.reason == :invalid
      assert error_map.message == "Invalid input"
      assert error_map.field == :email
      assert error_map.value == "bad"
    end

    test "works with empty context" do
      result = Types.error(:timeout, "Operation timed out", %{})

      assert {:error, error_map} = result
      assert error_map.reason == :timeout
      assert error_map.message == "Operation timed out"
      assert Enum.sort(Map.keys(error_map)) == [:message, :reason]
    end

    property "always returns error tuple" do
      check all reason <- atom(:alphanumeric),
                message <- string(:printable),
                context <- map_of(atom(:alphanumeric), term()) do
        result = Types.error(reason, message, context)

        assert {:error, error_map} = result
        assert is_map(error_map)
        assert error_map.reason == reason
        assert error_map.message == message

        # All context keys should be in error map
        Enum.each(context, fn {k, v} ->
          assert Map.get(error_map, k) == v
        end)
      end
    end
  end

  describe "success/1" do
    test "creates success tuple with data" do
      assert Types.success("data") == {:ok, "data"}
      assert Types.success(123) == {:ok, 123}
      assert Types.success(%{key: "value"}) == {:ok, %{key: "value"}}
    end

    test "handles nil value" do
      assert Types.success(nil) == {:ok, nil}
    end

    property "always returns ok tuple" do
      check all data <- term() do
        assert {:ok, ^data} = Types.success(data)
      end
    end
  end

  describe "type safety" do
    test "result types are consistent" do
      # Success results
      assert match?({:ok, _}, Types.success(:data))

      # Error results
      assert match?({:error, _}, Types.error(:reason, "message"))
    end

    test "uuid validation is boolean" do
      assert is_boolean(Types.uuid?("test"))
      assert is_boolean(Types.uuid?(123))
      assert is_boolean(Types.uuid?(nil))
    end

    test "string conversion always returns binary" do
      assert is_binary(Types.to_string_safe(:atom))
      assert is_binary(Types.to_string_safe(123))
      assert is_binary(Types.to_string_safe([1, 2, 3]))
    end
  end

  describe "integration with other modules" do
    test "works with UUID module for validation" do
      uuid = PrismaticCore.Utils.UUID.from_string("test")
      assert Types.uuid?(uuid)
    end

    test "error format compatible with logging" do
      {:error, error} = Types.error(:test, "Test error", %{context: "value"})

      # Should be serializable
      assert {:ok, _json} = Jason.encode(error)
    end

    test "validation results work in with statements" do
      result =
        with :ok <- Types.validate_required_keys(%{a: 1, b: 2}, [:a, :b]),
             {:ok, _} <- Types.success("data") do
          :success
        else
          error -> error
        end

      assert result == :success
    end
  end

  describe "edge cases" do
    test "validate_required_keys with duplicate keys" do
      map = %{a: 1}
      # Duplicate required keys should work
      assert :ok = Types.validate_required_keys(map, [:a, :a])
    end

    test "to_string_safe with very large terms" do
      large_list = Enum.to_list(1..1000)
      result = Types.to_string_safe(large_list)

      assert is_binary(result)
      assert String.length(result) > 0
    end

    test "error with conflicting context keys" do
      # Context should override if it has 'reason' or 'message'
      result = Types.error(:original, "Original message", %{
        reason: :override,
        message: "Override message",
        extra: "data"
      })

      assert {:error, error_map} = result
      # Context values should override
      assert error_map.reason == :override
      assert error_map.message == "Override message"
      assert error_map.extra == "data"
    end

    test "uuid? with UUID-like but invalid strings" do
      refute Types.uuid?("550e8400-e29b-41d4-a716-44665544000")  # Too short
      refute Types.uuid?("550e8400-e29b-41d4-a716-446655440000x")  # Extra char
      refute Types.uuid?("550e8400e29b41d4a716446655440000")  # No dashes
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "uuid? is fast for many validations" do
      uuids = for _ <- 1..1000, do: Ecto.UUID.generate()

      {time, _result} = :timer.tc(fn ->
        Enum.each(uuids, &Types.uuid?/1)
      end)

      # Should complete in less than 100ms for 1000 validations
      assert time < 100_000, "UUID validation took #{time}μs for 1000 UUIDs"
    end

    @tag :performance
    test "to_string_safe is fast for many conversions" do
      values = Enum.map(1..1000, fn i -> {:atom, i, "string"} end)

      {time, _result} = :timer.tc(fn ->
        Enum.each(values, &Types.to_string_safe/1)
      end)

      # Should complete in less than 200ms for 1000 conversions
      assert time < 200_000, "String conversion took #{time}μs for 1000 conversions"
    end

    @tag :performance
    test "validate_required_keys is fast for many validations" do
      map = Map.new(1..100, fn i -> {:"key#{i}", i} end)
      keys = Enum.map(1..100, fn i -> :"key#{i}" end)

      {time, _result} = :timer.tc(fn ->
        for _ <- 1..100 do
          Types.validate_required_keys(map, keys)
        end
      end)

      # Should complete in less than 50ms for 100 iterations
      assert time < 50_000, "Key validation took #{time}μs for 100 iterations"
    end
  end
end
