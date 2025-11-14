defmodule PrismaticStorageMeilisearch.Test.TestData do
  @moduledoc """
  Shared test data and fixtures for Meilisearch adapter tests.

  Provides reusable document structures and test scenarios.
  """

  @doc """
  Simple test document with basic fields.
  """
  @spec simple_document() :: map()
  def simple_document do
    %{
      title: "Test Document",
      content: "Test content for search",
      category: "testing",
      created_at: "2024-01-15T10:00:00Z"
    }
  end

  @doc """
  Product document with common e-commerce fields.
  """
  @spec product_document() :: map()
  def product_document do
    %{
      name: "Blue Widget Pro",
      description: "Professional-grade blue widget for enterprise use",
      category: "widgets",
      subcategory: "professional",
      price: 199.99,
      currency: "USD",
      in_stock: true,
      quantity: 150,
      tags: ["professional", "blue", "premium", "enterprise"],
      rating: 4.8,
      reviews_count: 127,
      brand: "WidgetCo",
      sku: "WGT-PRO-BLU-001"
    }
  end

  @doc """
  Set of documents for search testing.
  """
  @spec search_documents() :: list(map())
  def search_documents do
    [
      %{
        id: "search_doc_1",
        title: "Blue Widget",
        category: "widgets",
        price: 29.99,
        in_stock: true
      },
      %{
        id: "search_doc_2",
        title: "Red Widget",
        category: "widgets",
        price: 19.99,
        in_stock: true
      },
      %{
        id: "search_doc_3",
        title: "Blue Gadget",
        category: "gadgets",
        price: 39.99,
        in_stock: false
      },
      %{
        id: "search_doc_4",
        title: "Green Tool",
        category: "tools",
        price: 49.99,
        in_stock: true
      },
      %{
        id: "search_doc_5",
        title: "Blue Premium Widget",
        category: "widgets",
        price: 99.99,
        in_stock: true
      }
    ]
  end

  @doc """
  Test struct for struct conversion testing.
  """
  defmodule TestStruct do
    @moduledoc false
    defstruct [:id, :name, :value, :metadata, :tags]

    @type t :: %__MODULE__{
            id: String.t(),
            name: String.t(),
            value: term(),
            metadata: map(),
            tags: list(String.t())
          }
  end

  @doc """
  Instance of TestStruct for testing.
  """
  @spec test_struct() :: TestStruct.t()
  def test_struct do
    %TestStruct{
      id: "struct_test_1",
      name: "Test Struct Document",
      value: 42,
      metadata: %{
        type: "test",
        version: "1.0",
        tags: ["test", "struct", "example"]
      },
      tags: ["testing", "struct", "conversion"]
    }
  end

  @doc """
  Large document for stress testing.
  """
  @spec large_document() :: map()
  def large_document do
    %{
      title: "Large Document",
      content:
        String.duplicate("Lorem ipsum dolor sit amet, consectetur adipiscing elit. ", 10_000),
      metadata: %{
        size: "large",
        generated: true,
        word_count: 10_000
      },
      tags: Enum.map(1..100, &"tag_#{&1}")
    }
  end

  @doc """
  Document with Unicode and emoji content.
  """
  @spec unicode_document() :: map()
  def unicode_document do
    %{
      title: "Unicode Test 测试",
      content: "こんにちは世界 Hello World مرحبا بالعالم",
      emoji: "🚀🎉✨💡🌟⭐",
      languages: ["English", "中文", "日本語", "한국어", "العربية"],
      special_chars: "àáâãäå èéêë ìíîï òóôõö ùúûü ýÿ ñ ç"
    }
  end

  @doc """
  Document with deeply nested structure.
  """
  @spec nested_document() :: map()
  def nested_document do
    %{
      id: "nested_test",
      level1: %{
        field1: "value1",
        level2: %{
          field2: "value2",
          level3: %{
            field3: "value3",
            level4: %{
              field4: "value4",
              level5: %{
                field5: "deep_value",
                data: [1, 2, 3, 4, 5]
              }
            }
          }
        }
      },
      metadata: %{
        depth: 5,
        structure: "nested"
      }
    }
  end

  @doc """
  Document with various data types.
  """
  @spec mixed_types_document() :: map()
  def mixed_types_document do
    %{
      string_field: "string value",
      integer_field: 42,
      float_field: 3.14159,
      boolean_true: true,
      boolean_false: false,
      null_field: nil,
      empty_string: "",
      zero_value: 0,
      list_field: [1, 2, 3, "four", 5.0],
      map_field: %{nested: "value", count: 10},
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  @doc """
  Empty document (only has fields added by adapter).
  """
  @spec empty_document() :: map()
  def empty_document do
    %{}
  end

  @doc """
  Batch of documents for batch operation testing.
  """
  @spec batch_documents(non_neg_integer()) :: list(map())
  def batch_documents(count \\ 10) do
    Enum.map(1..count, fn i ->
      %{
        id: "batch_doc_#{i}",
        title: "Batch Document #{i}",
        index: i,
        category: Enum.random(["widgets", "gadgets", "tools"]),
        value: :rand.uniform(100)
      }
    end)
  end

  @doc """
  Sample Meilisearch search response.
  """
  @spec sample_search_response(list(map())) :: map()
  def sample_search_response(hits \\ []) do
    %{
      "hits" => hits,
      "estimatedTotalHits" => length(hits),
      "processingTimeMs" => :rand.uniform(10),
      "query" => "",
      "limit" => 20,
      "offset" => 0,
      "facetDistribution" => %{},
      "exhaustiveFacetsCount" => true,
      "exhaustiveNbHits" => true
    }
  end

  @doc """
  Sample Meilisearch error response.
  """
  @spec sample_error_response(String.t()) :: map()
  def sample_error_response(message \\ "An error occurred") do
    %{
      "message" => message,
      "code" => "internal",
      "type" => "internal",
      "link" => "https://docs.meilisearch.com/errors#internal"
    }
  end
end
