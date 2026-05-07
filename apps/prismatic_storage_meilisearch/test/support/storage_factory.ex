# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Meilisearch storage test factory — synthetic data.
defmodule PrismaticStorageMeilisearch.Test.StorageFactory do
  @moduledoc """
  Test data factory for storage adapter testing.

  Generates realistic test data for various storage scenarios:
  - OSINT investigation data
  - Complex nested documents
  - Mixed data types
  - Batch data generation

  Inspired by ExMachina but specialized for Prismatic Storage testing.
  """

  @doc """
  Builds a single test data item.

  ## Types

  - `:osint_data` - OSINT investigation record
  - `:complex_document` - Nested document with multiple fields
  - `:simple_kv` - Simple key-value pair
  - `:search_document` - Document optimized for search testing

  ## Examples

      osint = StorageFactory.build(:osint_data)
      # => %{key: "osint_...", value: %{...}}

  """
  @spec build(atom()) :: map()
  def build(type) when is_atom(type) do
    case type do
      :osint_data -> build_osint_data()
      :complex_document -> build_complex_document()
      :simple_kv -> build_simple_kv()
      :search_document -> build_search_document()
      _ -> raise ArgumentError, "Unknown factory type: #{inspect(type)}"
    end
  end

  @doc """
  Builds a list of test data items.

  ## Examples

      docs = StorageFactory.build_list(10, :complex_document)
      # => [%{key: "doc_1", value: %{...}}, ...]

  """
  @spec build_list(pos_integer(), atom()) :: [map()]
  def build_list(count, type) when is_integer(count) and count > 0 and is_atom(type) do
    for i <- 1..count do
      item = build(type)
      # Make keys unique by appending index
      Map.update!(item, :key, fn key -> "#{key}_#{i}" end)
    end
  end

  @doc """
  Generates batch data for performance testing.

  ## Options

  - `:count` - Number of items to generate (default: 100)
  - `:type` - Type of data to generate (default: :mixed)

  ## Examples

      batch = StorageFactory.batch_data(count: 1000, type: :osint_data)
      # => [{key, value}, {key, value}, ...]

  """
  @spec batch_data(keyword()) :: [{String.t(), map()}]
  def batch_data(opts \\ []) do
    count = Keyword.get(opts, :count, 100)
    type = Keyword.get(opts, :type, :mixed)

    case type do
      :mixed ->
        types = [:osint_data, :complex_document, :search_document]

        for i <- 1..count do
          selected_type = Enum.random(types)
          item = build(selected_type)
          key = "#{item.key}_#{i}"
          {key, item.value}
        end

      specific_type ->
        for i <- 1..count do
          item = build(specific_type)
          key = "#{item.key}_#{i}"
          {key, item.value}
        end
    end
  end

  # Private factory functions

  defp build_osint_data do
    %{
      key: "osint_#{unique_id()}",
      value: %{
        source: "test_source",
        target_identifier: "test@example.com",
        collected_at: DateTime.utc_now() |> DateTime.truncate(:second),
        data: %{
          email_breaches: ["LinkedIn 2021", "Adobe 2013"],
          social_profiles: [
            %{platform: "LinkedIn", url: "https://linkedin.com/in/test"},
            %{platform: "Twitter", url: "https://twitter.com/test"}
          ],
          domain_info: %{
            registrar: "GoDaddy",
            created_date: "2015-03-15",
            nameservers: ["ns1.example.com", "ns2.example.com"]
          }
        },
        confidence: 0.85,
        metadata: %{
          agent: "email-intelligence-specialist",
          run_id: "run_#{unique_id()}",
          version: "1.0.0"
        }
      }
    }
  end

  defp build_complex_document do
    %{
      key: "doc_#{unique_id()}",
      value: %{
        title: "Test Document #{:rand.uniform(10000)}",
        content:
          "This is a test document with searchable content about #{Enum.random(["finance", "technology", "healthcare", "real estate"])}",
        category: Enum.random(["investigation", "analysis", "report", "evidence"]),
        tags: Enum.take_random(["urgent", "confidential", "financial", "legal", "osint"], 3),
        priority: Enum.random([:low, :normal, :high, :critical]),
        confidence: :rand.uniform() * 0.5 + 0.5,
        metadata: %{
          author: "test_user_#{:rand.uniform(100)}",
          created_at: DateTime.utc_now() |> DateTime.truncate(:second),
          source_url: "https://example.com/doc/#{unique_id()}",
          version: :rand.uniform(10),
          reviewed: Enum.random([true, false])
        },
        nested_data: %{
          level1: %{
            level2: %{
              level3: %{
                deep_value: "nested_#{unique_id()}",
                deep_number: :rand.uniform(1000)
              }
            }
          }
        }
      }
    }
  end

  defp build_simple_kv do
    %{
      key: "test_#{unique_id()}",
      value: "test_value_#{unique_id()}"
    }
  end

  defp build_search_document do
    topics = [
      "Financial Investigation Report",
      "Corporate Intelligence Brief",
      "Property Analysis Document",
      "Legal Document Review",
      "OSINT Collection Report",
      "Risk Assessment Summary"
    ]

    contents = [
      "Money laundering through offshore accounts detected in multiple jurisdictions",
      "Suspicious transactions involving shell companies and cryptocurrency exchanges",
      "Real estate investments and property valuations across European markets",
      "Court proceedings and legal documentation review for compliance purposes",
      "Open source intelligence gathering from social media and public records",
      "Comprehensive risk scoring based on financial and behavioral patterns"
    ]

    %{
      key: "search_doc_#{unique_id()}",
      value: %{
        title: Enum.random(topics),
        content: Enum.random(contents),
        category: Enum.random(["finance", "corporate", "property", "legal", "osint", "risk"]),
        tags:
          Enum.take_random(
            ["investigation", "intelligence", "analysis", "compliance", "fraud", "aml"],
            3
          ),
        score: :rand.uniform(100),
        published_at: DateTime.utc_now() |> DateTime.truncate(:second),
        searchable_text:
          "#{Enum.random(topics)} #{Enum.random(contents)} keywords intelligence analysis"
      }
    }
  end

  # Helper functions

  defp unique_id do
    :crypto.strong_rand_bytes(8)
    |> Base.encode16(case: :lower)
  end
end
