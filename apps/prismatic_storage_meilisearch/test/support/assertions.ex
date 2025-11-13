defmodule PrismaticStorageMeilisearch.Test.Assertions do
  @moduledoc """
  Custom assertions for Meilisearch adapter testing.

  Provides domain-specific assertion helpers for common test scenarios.
  """

  import ExUnit.Assertions

  @doc """
  Assert that a document has required Meilisearch structure.

  ## Examples

      assert_valid_document(%{"id" => "doc1", "title" => "Test"})
  """
  @spec assert_valid_document(map()) :: map()
  def assert_valid_document(doc) when is_map(doc) do
    assert Map.has_key?(doc, "id") or Map.has_key?(doc, :id),
           "Document must have an 'id' field"

    doc
  end

  @doc """
  Assert that a search response has valid Meilisearch structure.

  ## Examples

      assert_valid_search_response(%{"hits" => [], "estimatedTotalHits" => 0})
  """
  @spec assert_valid_search_response(map()) :: map()
  def assert_valid_search_response(response) when is_map(response) do
    assert Map.has_key?(response, "hits"), "Response must have 'hits' field"
    assert is_list(response["hits"]), "Hits must be a list"

    assert Map.has_key?(response, "estimatedTotalHits") or Map.has_key?(response, "totalHits"),
           "Response must have hit count field"

    response
  end

  @doc """
  Assert that an adapter is properly initialized.

  ## Examples

      assert_valid_adapter(%MeilisearchAdapter{url: "http://localhost:7700", index: "test"})
  """
  @spec assert_valid_adapter(struct()) :: struct()
  def assert_valid_adapter(%PrismaticStorageMeilisearch.Adapters.MeilisearchAdapter{} = adapter) do
    assert is_binary(adapter.url), "Adapter URL must be a string"
    assert is_binary(adapter.index), "Adapter index must be a string"
    assert String.starts_with?(adapter.url, "http"), "Adapter URL must be HTTP/HTTPS"

    adapter
  end

  @doc """
  Assert that two documents are equivalent (ignoring field order).

  ## Examples

      assert_documents_equal(%{id: "1", title: "Test"}, %{title: "Test", id: "1"})
  """
  @spec assert_documents_equal(map(), map()) :: :ok
  def assert_documents_equal(doc1, doc2) when is_map(doc1) and is_map(doc2) do
    # Convert to sorted keyword lists for comparison
    sorted1 = doc1 |> Enum.sort() |> Enum.into(%{})
    sorted2 = doc2 |> Enum.sort() |> Enum.into(%{})

    assert sorted1 == sorted2,
           """
           Documents are not equal:
           Expected: #{inspect(sorted1)}
           Got:      #{inspect(sorted2)}
           """
  end

  @doc """
  Assert that a list contains a document with matching fields.

  ## Examples

      assert_contains_document([%{id: "1"}, %{id: "2"}], %{id: "2"})
  """
  @spec assert_contains_document(list(map()), map()) :: :ok
  def assert_contains_document(documents, expected_fields) when is_list(documents) do
    found =
      Enum.any?(documents, fn doc ->
        Enum.all?(expected_fields, fn {key, value} ->
          Map.get(doc, key) == value or Map.get(doc, to_string(key)) == value
        end)
      end)

    assert found,
           """
           Document with fields #{inspect(expected_fields)} not found in:
           #{inspect(documents)}
           """
  end

  @doc """
  Assert that a result is a successful operation.

  ## Examples

      assert_success({:ok, %{id: "doc1"}})
  """
  @spec assert_success(term()) :: term()
  def assert_success({:ok, value}), do: value

  def assert_success(other) do
    flunk("Expected {:ok, _}, got: #{inspect(other)}")
  end

  @doc """
  Assert that a result is an error with specific reason.

  ## Examples

      assert_error({:error, :not_found}, :not_found)
  """
  @spec assert_error(term(), atom()) :: :ok
  def assert_error({:error, reason}, expected_reason) do
    assert reason == expected_reason,
           "Expected error reason #{inspect(expected_reason)}, got #{inspect(reason)}"
  end

  def assert_error(other, expected_reason) do
    flunk("Expected {:error, #{inspect(expected_reason)}}, got: #{inspect(other)}")
  end
end
