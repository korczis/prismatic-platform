defmodule PrismaticApi.Plugs.SerializerTest do
  use ExUnit.Case, async: true

  alias PrismaticApi.Plugs.Serializer

  defmodule TestStruct do
    defstruct [:name, :value, :__meta__]
  end

  describe "serialize/1 for primitives" do
    test "preserves integers" do
      assert 42 == Serializer.serialize(42)
    end

    test "preserves floats" do
      assert 3.14 == Serializer.serialize(3.14)
    end

    test "preserves strings" do
      assert "hello" == Serializer.serialize("hello")
    end

    test "preserves booleans" do
      assert true == Serializer.serialize(true)
      assert false == Serializer.serialize(false)
    end

    test "preserves nil" do
      assert nil == Serializer.serialize(nil)
    end
  end

  describe "serialize/1 for atoms" do
    test "converts atoms to strings" do
      assert "hello" == Serializer.serialize(:hello)
      assert "world" == Serializer.serialize(:world)
    end

    test "preserves boolean atoms" do
      assert true == Serializer.serialize(true)
      assert false == Serializer.serialize(false)
    end

    test "preserves nil atom" do
      assert nil == Serializer.serialize(nil)
    end
  end

  describe "serialize/1 for DateTime types" do
    test "converts DateTime to ISO8601" do
      dt = ~U[2026-01-31 12:00:00Z]
      assert "2026-01-31T12:00:00Z" == Serializer.serialize(dt)
    end

    test "converts NaiveDateTime to ISO8601" do
      ndt = ~N[2026-01-31 12:00:00]
      assert "2026-01-31T12:00:00" == Serializer.serialize(ndt)
    end

    test "converts Date to ISO8601" do
      date = ~D[2026-01-31]
      assert "2026-01-31" == Serializer.serialize(date)
    end

    test "converts Time to ISO8601" do
      time = ~T[12:30:00]
      assert "12:30:00" == Serializer.serialize(time)
    end
  end

  describe "serialize/1 for structs" do
    test "converts struct to map" do
      struct = %TestStruct{name: "test", value: 123}
      result = Serializer.serialize(struct)

      assert is_map(result)
      assert result["name"] == "test"
      assert result["value"] == 123
    end

    test "drops __meta__ field" do
      struct = %TestStruct{name: "test", value: 123, __meta__: %{source: "table"}}
      result = Serializer.serialize(struct)

      refute Map.has_key?(result, "__meta__")
      refute Map.has_key?(result, :__meta__)
    end

    test "converts URI to string" do
      uri = URI.parse("https://example.com/path")
      assert "https://example.com/path" == Serializer.serialize(uri)
    end
  end

  describe "serialize/1 for maps" do
    test "converts atom keys to strings" do
      map = %{name: "test", value: 123}
      result = Serializer.serialize(map)

      assert result["name"] == "test"
      assert result["value"] == 123
    end

    test "recursively serializes nested maps" do
      map = %{outer: %{inner: :value}}
      result = Serializer.serialize(map)

      assert result["outer"]["inner"] == "value"
    end

    test "serializes map values" do
      map = %{dt: ~U[2026-01-31 12:00:00Z], atom: :hello}
      result = Serializer.serialize(map)

      assert result["dt"] == "2026-01-31T12:00:00Z"
      assert result["atom"] == "hello"
    end
  end

  describe "serialize/1 for lists" do
    test "serializes list elements" do
      list = [:a, :b, :c]
      assert ["a", "b", "c"] == Serializer.serialize(list)
    end

    test "recursively serializes nested lists" do
      list = [[1, 2], [3, 4]]
      assert [[1, 2], [3, 4]] == Serializer.serialize(list)
    end

    test "converts keyword lists to maps" do
      kw = [name: "test", value: 123]
      result = Serializer.serialize(kw)

      assert is_map(result)
      assert result["name"] == "test"
      assert result["value"] == 123
    end

    test "preserves empty list" do
      assert [] == Serializer.serialize([])
    end
  end

  describe "serialize/1 for special types" do
    test "converts pid to inspect string" do
      pid = self()
      result = Serializer.serialize(pid)

      assert is_binary(result)
      assert String.starts_with?(result, "#PID<")
    end

    test "converts reference to inspect string" do
      ref = make_ref()
      result = Serializer.serialize(ref)

      assert is_binary(result)
      assert String.starts_with?(result, "#Reference<")
    end

    test "converts function to inspect string" do
      fun = fn x -> x + 1 end
      result = Serializer.serialize(fun)

      assert is_binary(result)
      assert String.contains?(result, "Function")
    end

    test "converts tuple to list" do
      tuple = {:a, :b, :c}
      result = Serializer.serialize(tuple)

      assert ["a", "b", "c"] == result
    end
  end

  describe "serialize/1 for binaries" do
    test "preserves valid UTF-8 strings" do
      assert "hello" == Serializer.serialize("hello")
    end

    test "base64 encodes invalid UTF-8 binaries" do
      binary = <<255, 254, 253>>
      result = Serializer.serialize(binary)

      assert is_binary(result)
      # Should be base64 encoded
      assert result == Base.encode64(binary)
    end
  end

  describe "serialize_result/1" do
    test "unwraps {:ok, value}" do
      assert {:ok, "test"} = Serializer.serialize_result({:ok, "test"})
    end

    test "converts :ok to {:ok, %{status: ok}}" do
      assert {:ok, %{status: "ok"}} = Serializer.serialize_result(:ok)
    end

    test "passes through {:error, reason}" do
      assert {:error, "reason"} = Serializer.serialize_result({:error, :reason})
    end

    test "wraps bare values in {:ok, _}" do
      assert {:ok, [1, 2, 3]} = Serializer.serialize_result([1, 2, 3])
      assert {:ok, %{"key" => "value"}} = Serializer.serialize_result(%{key: "value"})
    end

    test "serializes nested data in result" do
      value = {:ok, %TestStruct{name: "test", value: 123}}
      {:ok, result} = Serializer.serialize_result(value)

      assert result["name"] == "test"
    end
  end
end
