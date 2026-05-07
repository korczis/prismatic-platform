# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Redis storage test factory — synthetic data for adapter tests.
defmodule PrismaticStorageRedis.Test.StorageFactory do
  @moduledoc """
  Test data factory for storage adapter testing.

  Provides factory functions to generate test data for various storage scenarios:
  - User profiles
  - Analytics data
  - Session data
  - Cache entries
  - Batch data generation

  ## Usage

      # Generate single items
      user = StorageFactory.build(:user_profile)
      session = StorageFactory.build(:session)

      # Generate batch data
      items = StorageFactory.batch_data(count: 100, type: :analytics)

  """

  @doc """
  Builds a test data item of the specified type.

  ## Supported Types

  - `:user_profile` - User profile data with name, email, preferences
  - `:session` - Session data with token, user_id, metadata
  - `:analytics` - Analytics event data with timestamps
  - `:cache_entry` - Generic cache entry with value and metadata
  - `:task` - Task data with status and progress
  - `:users` - Alias for :user_profile (for compatibility)

  ## Examples

      user = StorageFactory.build(:user_profile)
      # => %{key: "user:user_123", value: %{name: "Test User 123", ...}}

      session = StorageFactory.build(:session)
      # => %{key: "session:sess_abc", value: %{user_id: "user_456", ...}}

  """
  @spec build(atom()) :: map()
  def build(:user_profile) do
    id = unique_id()
    %{
      key: "user:user_#{id}",
      value: %{
        id: "user_#{id}",
        name: "Test User #{id}",
        email: "user#{id}@test.com",
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        preferences: %{
          theme: Enum.random(["light", "dark", "auto"]),
          notifications: Enum.random([true, false]),
          language: Enum.random(["en", "cs", "de", "fr"])
        },
        metadata: %{
          source: "test_factory",
          version: "1.0.0"
        }
      }
    }
  end

  def build(:users), do: build(:user_profile)

  def build(:session) do
    id = unique_id()
    user_id = unique_id()
    %{
      key: "session:sess_#{id}",
      value: %{
        session_id: "sess_#{id}",
        user_id: "user_#{user_id}",
        token: generate_token(),
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        expires_at: DateTime.utc_now() |> DateTime.add(3600, :second) |> DateTime.truncate(:second),
        ip_address: "192.168.1.#{:rand.uniform(255)}",
        user_agent: "TestAgent/1.0",
        metadata: %{
          device: Enum.random(["desktop", "mobile", "tablet"]),
          browser: Enum.random(["chrome", "firefox", "safari"])
        }
      }
    }
  end

  def build(:analytics) do
    id = unique_id()
    %{
      key: "analytics:evt_#{id}",
      value: %{
        event_id: "evt_#{id}",
        event_type: Enum.random(["page_view", "click", "conversion", "signup"]),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        user_id: "user_#{unique_id()}",
        session_id: "sess_#{unique_id()}",
        properties: %{
          page: "/test/page/#{:rand.uniform(100)}",
          referrer: "https://test.com",
          duration_ms: :rand.uniform(10_000),
          value: :rand.uniform(1000) / 100
        }
      }
    }
  end

  def build(:cache_entry) do
    id = unique_id()
    %{
      key: "cache:cache_#{id}",
      value: %{
        data: "cached_data_#{id}",
        computed_at: DateTime.utc_now() |> DateTime.truncate(:second),
        ttl: :rand.uniform(3600),
        metadata: %{
          source: "computation",
          version: :rand.uniform(10)
        }
      }
    }
  end

  def build(:task) do
    id = unique_id()
    %{
      key: "task:task_#{id}",
      value: %{
        task_id: "task_#{id}",
        name: "Test Task #{id}",
        status: Enum.random([:pending, :running, :completed, :failed]),
        progress: :rand.uniform(100),
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second),
        metadata: %{
          priority: Enum.random([:low, :medium, :high]),
          retry_count: :rand.uniform(5) - 1
        }
      }
    }
  end

  def build(type) do
    raise ArgumentError, "Unknown factory type: #{inspect(type)}"
  end

  @doc """
  Generates a batch of test data items as {key, value} tuples.

  ## Options

  - `:count` - Number of items to generate (default: 10)
  - `:type` - Type of data to generate (default: :cache_entry)

  ## Examples

      items = StorageFactory.batch_data(count: 100, type: :analytics)
      # => [{"analytics:evt_1", %{...}}, {"analytics:evt_2", %{...}}, ...]

      users = StorageFactory.batch_data(count: 50, type: :user_profile)

  """
  @spec batch_data(keyword()) :: [{String.t(), map()}]
  def batch_data(opts \\ []) do
    count = Keyword.get(opts, :count, 10)
    type = Keyword.get(opts, :type, :cache_entry)

    Enum.map(1..count, fn _ ->
      item = build(type)
      {item.key, item.value}
    end)
  end

  @doc """
  Generates key-value pairs suitable for batch storage operations.

  ## Options

  - `:count` - Number of pairs to generate (default: 10)
  - `:type` - Type of data to generate (default: :cache_entry)
  - `:key_prefix` - Prefix for keys (default: "test")

  ## Examples

      pairs = StorageFactory.batch_pairs(count: 50, type: :user_profile)
      # => [{"test:user_123", %{...}}, {"test:user_456", %{...}}, ...]

  """
  @spec batch_pairs(keyword()) :: [{String.t(), map()}]
  def batch_pairs(opts \\ []) do
    count = Keyword.get(opts, :count, 10)
    type = Keyword.get(opts, :type, :cache_entry)
    prefix = Keyword.get(opts, :key_prefix, "test")

    Enum.map(1..count, fn i ->
      data = build(type)
      key = "#{prefix}:#{type}:#{i}_#{unique_id()}"
      {key, data}
    end)
  end

  @doc """
  Generates a unique test key.

  ## Examples

      key = StorageFactory.unique_key("user")
      # => "user:test_12345"

  """
  @spec unique_key(String.t()) :: String.t()
  def unique_key(prefix \\ "test") do
    "#{prefix}:test_#{unique_id()}"
  end

  # Private helpers

  defp unique_id do
    System.unique_integer([:positive, :monotonic])
  end

  defp generate_token do
    :crypto.strong_rand_bytes(32)
    |> Base.url_encode64(padding: false)
  end
end
