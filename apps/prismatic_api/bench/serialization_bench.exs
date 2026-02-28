# Benchmark for serialization performance
#
# Run with: mix run apps/prismatic_api/bench/serialization_bench.exs
#
# This benchmark measures:
# - Simple value serialization
# - Complex nested structure serialization
# - Date/Time serialization
# - Large collection serialization

Application.ensure_all_started(:prismatic_api)

alias PrismaticApi.Plugs.Serializer

IO.puts("\n=== PrismaticApi Serialization Benchmarks ===\n")

# Test data
simple_map = %{id: "123", name: "Test", active: true}

nested_map = %{
  user: %{
    id: "user-123",
    name: "John Doe",
    email: "john@example.com",
    roles: [:admin, :user]
  },
  metadata: %{
    created_at: DateTime.utc_now(),
    updated_at: NaiveDateTime.utc_now(),
    tags: ["important", "verified"]
  },
  settings: %{
    theme: :dark,
    notifications: true,
    preferences: %{
      language: :en,
      timezone: "UTC"
    }
  }
}

large_list = Enum.map(1..1000, fn i ->
  %{
    id: "item-#{i}",
    value: :rand.uniform(1000),
    created_at: DateTime.utc_now(),
    tags: [:tag_a, :tag_b]
  }
end)

ok_error_result = {:ok, nested_map}
error_result = {:error, :not_found}

datetime_value = DateTime.utc_now()
naive_datetime = NaiveDateTime.utc_now()
date_value = Date.utc_today()
time_value = Time.utc_now()

keyword_list = [name: "test", count: 42, active: true]
tuple_value = {:ok, "data", 123, :extra}
mapset_value = MapSet.new([1, 2, 3, 4, 5])

# Complex struct
uri_struct = %URI{scheme: "https", host: "example.com", path: "/api/v1", port: 443}

IO.puts("Test data sizes:")
IO.puts("- simple_map: #{map_size(simple_map)} keys")
IO.puts("- nested_map: #{map_size(nested_map)} top-level keys")
IO.puts("- large_list: #{length(large_list)} items")
IO.puts("")

Benchee.run(
  %{
    "serialize_simple_map" => fn ->
      Serializer.serialize(simple_map)
    end,
    "serialize_nested_map" => fn ->
      Serializer.serialize(nested_map)
    end,
    "serialize_large_list" => fn ->
      Serializer.serialize(large_list)
    end,
    "serialize_ok_result" => fn ->
      Serializer.serialize_result(ok_error_result)
    end,
    "serialize_error_result" => fn ->
      Serializer.serialize_result(error_result)
    end,
    "serialize_datetime" => fn ->
      Serializer.serialize(datetime_value)
    end,
    "serialize_naive_datetime" => fn ->
      Serializer.serialize(naive_datetime)
    end,
    "serialize_date" => fn ->
      Serializer.serialize(date_value)
    end,
    "serialize_time" => fn ->
      Serializer.serialize(time_value)
    end,
    "serialize_keyword" => fn ->
      Serializer.serialize(keyword_list)
    end,
    "serialize_tuple" => fn ->
      Serializer.serialize(tuple_value)
    end,
    "serialize_mapset" => fn ->
      Serializer.serialize(mapset_value)
    end,
    "serialize_struct" => fn ->
      Serializer.serialize(uri_struct)
    end,
    "serialize_atom" => fn ->
      Serializer.serialize(:test_atom)
    end,
    "serialize_pid" => fn ->
      Serializer.serialize(self())
    end
  },
  time: 5,
  memory_time: 2,
  warmup: 2,
  formatters: [
    Benchee.Formatters.Console
  ]
)

IO.puts("\n=== Performance Targets ===")
IO.puts("- serialize_simple_map: < 10us")
IO.puts("- serialize_nested_map: < 50us")
IO.puts("- serialize_large_list (1000 items): < 5ms")
IO.puts("- serialize_datetime: < 5us")
IO.puts("")
