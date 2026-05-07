defmodule PrismaticStorageEts.Test.StorageFactory do
  @moduledoc """
  Factory for generating realistic test data for storage adapter testing.
  Simplified version for ETS adapter tests that doesn't require Faker or ExMachina.
  """

  @doc """
  Generates a batch of data items for bulk operation testing.
  """
  def batch_data(attrs \\ %{}) do
    count = Keyword.get(attrs, :count, 100)
    type = Keyword.get(attrs, :type, :mixed)

    items =
      case type do
        :users ->
          Enum.map(1..count, fn i ->
            %{
              key: "user_#{i}",
              value: %{
                id: i,
                name: "User #{i}",
                email: "user#{i}@example.com",
                preferences: %{
                  theme: Enum.random(["light", "dark"]),
                  language: Enum.random(["en", "cs", "de"])
                }
              }
            }
          end)

        :osint ->
          Enum.map(1..count, fn i ->
            %{
              key: "osint_#{i}",
              value: %{
                target: %{identifier: "target#{i}@example.com", type: "email"},
                sources: [%{name: "source_#{i}", confidence: 0.85}],
                metadata: %{investigation_id: "inv_#{i}"}
              }
            }
          end)

        :analytics ->
          Enum.map(1..count, fn i ->
            %{
              key: "metrics_#{i}",
              value: %{
                timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
                metrics: %{
                  active_users: Enum.random(100..5000),
                  api_requests: Enum.random(1000..50_000)
                }
              }
            }
          end)

        _ ->
          # Mixed or default
          users =
            Enum.map(1..div(count, 3), fn i ->
              %{key: "user_#{i}", value: %{id: i, name: "User #{i}"}}
            end)

          osint =
            Enum.map(1..div(count, 3), fn i ->
              %{key: "osint_#{i}", value: %{target: "target#{i}@example.com"}}
            end)

          metrics =
            Enum.map(1..div(count, 3), fn i ->
              %{key: "metrics_#{i}", value: %{count: i}}
            end)

          (users ++ osint ++ metrics) |> Enum.shuffle()
      end

    Enum.map(items, fn item ->
      {item.key, item.value}
    end)
  end

  @doc """
  Generates a simple key-value pair for basic storage testing.
  """
  def key_value(attrs \\ %{}) do
    sequence = System.unique_integer([:positive])
    key = Keyword.get(attrs, :key, "test_#{sequence}")

    value =
      Keyword.get(attrs, :value, %{
        message: "Test value #{sequence}",
        timestamp: DateTime.utc_now()
      })

    %{key: key, value: value}
  end
end
