defmodule Benchmarks.Helpers.DataGenerator do
  @moduledoc """
  Reusable data generators for performance benchmarks.

  Provides consistent, realistic test data across all benchmark suites.
  """

  @doc """
  Generate random binary data of specified size.

  ## Examples

      iex> data = DataGenerator.generate_binary(1024)
      iex> byte_size(data)
      1024
  """
  @spec generate_binary(pos_integer()) :: binary()
  def generate_binary(size_bytes) do
    :crypto.strong_rand_bytes(size_bytes)
  end

  @doc """
  Generate random string of specified length.
  """
  @spec generate_string(pos_integer()) :: String.t()
  def generate_string(length) do
    length
    |> :crypto.strong_rand_bytes()
    |> Base.encode64()
    |> binary_part(0, length)
  end

  @doc """
  Generate random email address.
  """
  @spec generate_email() :: String.t()
  def generate_email do
    "user_#{:rand.uniform(1_000_000)}@benchmark-#{:rand.uniform(100)}.test"
  end

  @doc """
  Generate random UUID v4.
  """
  @spec generate_uuid() :: String.t()
  def generate_uuid do
    UUID.uuid4()
  end

  @doc """
  Generate random entity map for storage benchmarks.

  ## Options

    * `:size` - Size category: `:small`, `:medium`, `:large` (default: `:medium`)
    * `:type` - Entity type: `:investigation`, `:case`, `:agent`, `:osint` (default: `:investigation`)
  """
  @spec generate_entity(keyword()) :: map()
  def generate_entity(opts \\ []) do
    size = Keyword.get(opts, :size, :medium)
    type = Keyword.get(opts, :type, :investigation)

    base_entity = %{
      id: generate_uuid(),
      type: type,
      name: generate_string(20),
      email: generate_email(),
      status: Enum.random([:active, :pending, :completed, :archived]),
      priority: Enum.random([:low, :medium, :high, :critical]),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    case size do
      :small ->
        base_entity

      :medium ->
        Map.merge(base_entity, %{
          metadata: %{
            source: "benchmark",
            tags: ["test", "benchmark"],
            version: 1
          },
          description: generate_string(100)
        })

      :large ->
        Map.merge(base_entity, %{
          metadata: %{
            source: "benchmark",
            tags: Enum.map(1..10, fn i -> "tag_#{i}" end),
            version: 1,
            custom_fields: generate_map(10)
          },
          description: generate_string(500),
          relationships: generate_list_of_maps(5, 3),
          attachments: generate_list_of_maps(3, 5)
        })
    end
  end

  @doc """
  Generate batch of entities.
  """
  @spec generate_entity_batch(pos_integer(), keyword()) :: list(map())
  def generate_entity_batch(count, opts \\ []) do
    Enum.map(1..count, fn _ -> generate_entity(opts) end)
  end

  @doc """
  Generate OSINT result map.
  """
  @spec generate_osint_result(keyword()) :: map()
  def generate_osint_result(opts \\ []) do
    confidence = Keyword.get(opts, :confidence, :rand.uniform() * 100)

    %{
      id: generate_uuid(),
      source: Enum.random(["linkedin", "facebook", "twitter", "github", "company_registry"]),
      confidence_score: confidence,
      data: %{
        name: generate_string(30),
        profile_url: "https://example.com/profile/#{:rand.uniform(10000)}",
        connections: :rand.uniform(500),
        activity_score: :rand.uniform() * 100
      },
      collected_at: DateTime.utc_now() |> DateTime.truncate(:second),
      agent_id: "osint_agent_#{:rand.uniform(10)}"
    }
  end

  @doc """
  Generate investigation case data.
  """
  @spec generate_investigation_case(keyword()) :: map()
  def generate_investigation_case(opts \\ []) do
    %{
      id: generate_uuid(),
      identifier: generate_email(),
      identifier_type: :email,
      priority: Keyword.get(opts, :priority, :normal),
      status: Keyword.get(opts, :status, :active),
      metadata: %{
        tags: ["benchmark", "test"],
        created_by: "benchmark_suite"
      },
      inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Generate detection threat data.
  """
  @spec generate_threat_indicators(pos_integer()) :: list(String.t())
  def generate_threat_indicators(count) do
    Enum.map(1..count, fn i ->
      case rem(i, 4) do
        0 -> "#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
        1 -> "malicious-domain-#{i}.com"
        2 -> "threat-file-#{i}.exe"
        3 -> "suspicious-email-#{i}@example.com"
      end
    end)
  end

  ## Private Helpers

  @spec generate_map(pos_integer()) :: map()
  defp generate_map(field_count) do
    1..field_count
    |> Enum.map(fn i -> {"field_#{i}", generate_string(20)} end)
    |> Map.new()
  end

  @spec generate_list_of_maps(pos_integer(), pos_integer()) :: list(map())
  defp generate_list_of_maps(count, fields_per_map) do
    Enum.map(1..count, fn _ -> generate_map(fields_per_map) end)
  end
end
