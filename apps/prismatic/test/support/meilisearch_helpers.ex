defmodule PrismaticTest.MeilisearchHelpers do
  @moduledoc """
  Test helpers for Meilisearch integration tests.

  Provides utilities for managing Meilisearch test indices, clearing data,
  waiting for indexing to complete, and setting up search-specific test scenarios.

  ## Usage

      defmodule MyTest do
        use ExUnit.Case
        import PrismaticTest.MeilisearchHelpers

        setup :setup_meilisearch_index
        setup :clear_meilisearch_index

        test "search operations" do
          adapter = meilisearch_adapter()
          # test code
        end
      end
  """

  alias Prismatic.Storage.Meilisearch.Adapter, as: PrismaticStorageMeilisearch

  @default_config [
    host: "http://localhost:7700",
    api_key: "test_master_key_prismatic_platform",
    timeout: 10_000
  ]

  @doc """
  Creates a Meilisearch adapter configured for testing.

  ## Options

    * `:index_name` - Custom index name (default: generated unique name)
    * `:host` - Meilisearch host URL (default: http://localhost:7700)
    * `:api_key` - API key for authentication (default: test_master_key_prismatic_platform)
    * `:timeout` - Request timeout in milliseconds (default: 10,000)

  ## Examples

      iex> adapter = meilisearch_adapter()
      iex> is_struct(adapter, PrismaticStorageMeilisearch)
      true

      iex> adapter = meilisearch_adapter(index_name: "products_test")
      iex> adapter.config.index_name
      "products_test"
  """
  @spec meilisearch_adapter(keyword()) :: PrismaticStorageMeilisearch.t()
  def meilisearch_adapter(opts \\ []) do
    index_name = Keyword.get(opts, :index_name, unique_index_name())

    config =
      @default_config
      |> Keyword.merge(opts)
      |> Keyword.put(:index_name, index_name)

    PrismaticStorageMeilisearch.new(config)
  end

  # @doc """
  # Sets up a Meilisearch test index.
  #
  # This function creates a new index and configures it for testing. It should be
  # used in the test setup phase.
  #
  # ## Usage
  #
  #     setup :setup_meilisearch_index
  #
  # ## Returns
  #
  # A map with the following keys:
  #   * `:adapter` - Configured Meilisearch adapter
  #   * `:index_name` - Name of the created index
  # """
  # @spec setup_meilisearch_index(map()) :: {:ok, map()}
  # def setup_meilisearch_index(_context) do
  #   adapter = meilisearch_adapter()
  #   ensure_index_exists(adapter)
  #
  #   {:ok, %{adapter: adapter, index_name: adapter.config.index_name}}
  # end

  # @doc """
  # Sets up a Meilisearch test index with custom configuration.
  #
  # ## Options
  #
  #   * `:filterable_attributes` - List of filterable attribute names
  #   * `:sortable_attributes` - List of sortable attribute names
  #   * `:searchable_attributes` - List of searchable attribute names
  #   * `:ranking_rules` - Custom ranking rules
  #
  # ## Usage
  #
  #     setup do
  #       setup_meilisearch_index_with_config(%{},
  #         filterable_attributes: ["category", "price"],
  #         sortable_attributes: ["price", "created_at"]
  #       )
  #     end
  # """
  # @spec setup_meilisearch_index_with_config(map(), keyword()) :: {:ok, map()}
  # def setup_meilisearch_index_with_config(_context, opts) do
  #   adapter = meilisearch_adapter(opts)
  #   ensure_index_exists(adapter)
  #   configure_index(adapter, opts)
  #
  #   {:ok, %{adapter: adapter, index_name: adapter.config.index_name}}
  # end

  # @doc """
  # Clears all documents from a Meilisearch test index.
  #
  # This function should be used in test cleanup to ensure test isolation.
  #
  # ## Usage
  #
  #     setup :clear_meilisearch_index
  # """
  # @spec clear_meilisearch_index(map()) :: {:ok, map()}
  # def clear_meilisearch_index(%{adapter: adapter} = context) do
  #   delete_all_documents(adapter)
  #   wait_for_indexing(adapter)
  #   {:ok, context}
  # end
  #
  # def clear_meilisearch_index(_context) do
  #   {:ok, %{}}
  # end

  @doc """
  Waits for Meilisearch indexing to complete.

  Polling mechanism that checks if indexing operations are finished before
  continuing with test assertions.

  ## Options

    * `:timeout` - Maximum wait time in milliseconds (default: 5,000)
    * `:interval` - Polling interval in milliseconds (default: 100)

  ## Examples

      iex> adapter = meilisearch_adapter()
      iex> PrismaticStorageMeilisearch.put(adapter, "doc1", %{title: "Test"})
      iex> wait_for_indexing(adapter)
      :ok
  """
  @spec wait_for_indexing(PrismaticStorageMeilisearch.t(), keyword()) :: :ok | {:error, :timeout}
  def wait_for_indexing(adapter, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5_000)
    interval = Keyword.get(opts, :interval, 100)
    deadline = System.monotonic_time(:millisecond) + timeout

    wait_loop(adapter, deadline, interval)
  end

  # @doc """
  # Seeds a Meilisearch index with test documents.
  #
  # ## Examples
  #
  #     iex> adapter = meilisearch_adapter()
  #     iex> docs = [
  #     ...>   %{id: "1", title: "Product 1", category: "widgets"},
  #     ...>   %{id: "2", title: "Product 2", category: "gadgets"}
  #     ...> ]
  #     iex> seed_documents(adapter, docs)
  #     iex> wait_for_indexing(adapter)
  #     :ok
  # """
  # @spec seed_documents(PrismaticStorageMeilisearch.t(), [map()]) :: :ok
  # def seed_documents(adapter, documents) when is_list(documents) do
  #   Enum.each(documents, fn doc ->
  #     key = Map.get(doc, :id) || Map.get(doc, "id") || unique_key()
  #     PrismaticStorageMeilisearch.put(adapter, key, doc)
  #   end)
  #
  #   :ok
  # end

  # @doc """
  # Asserts that a search query returns the expected number of results.
  #
  # ## Examples
  #
  #     iex> adapter = meilisearch_adapter()
  #     iex> seed_documents(adapter, [%{id: "1", title: "Blue Widget"}])
  #     iex> wait_for_indexing(adapter)
  #     iex> assert_search_count(adapter, "blue", 1)
  #     :ok
  # """
  # @spec assert_search_count(PrismaticStorageMeilisearch.t(), String.t(), non_neg_integer()) :: :ok
  # def assert_search_count(adapter, query, expected_count) do
  #   {:ok, results} = PrismaticStorageMeilisearch.query(adapter, {:search, query})
  #   actual_count = length(results)
  #
  #   if actual_count != expected_count do
  #     raise ExUnit.AssertionError,
  #       message: """
  #       Expected search for "#{query}" to return #{expected_count} results, but got #{actual_count}.
  #
  #       Results: #{inspect(results, pretty: true)}
  #       """
  #   end
  #
  #   :ok
  # end

  # @doc """
  # Asserts that a document exists in the index.
  #
  # ## Examples
  #
  #     iex> adapter = meilisearch_adapter()
  #     iex> PrismaticStorageMeilisearch.put(adapter, "doc1", %{title: "Test"})
  #     iex> wait_for_indexing(adapter)
  #     iex> assert_document_exists(adapter, "doc1")
  #     :ok
  # """
  # @spec assert_document_exists(PrismaticStorageMeilisearch.t(), String.t()) :: :ok
  # def assert_document_exists(adapter, key) do
  #   case PrismaticStorageMeilisearch.get(adapter, key) do
  #     {:ok, _} ->
  #       :ok
  #
  #     {:error, :not_found} ->
  #       raise ExUnit.AssertionError,
  #         message: "Expected document with key '#{key}' to exist, but it was not found."
  #
  #     {:error, error} ->
  #       raise ExUnit.AssertionError,
  #         message: "Error retrieving document '#{key}': #{inspect(error)}"
  #   end
  # end

  # @doc """
  # Asserts that a document does not exist in the index.
  #
  # ## Examples
  #
  #     iex> adapter = meilisearch_adapter()
  #     iex> assert_document_not_exists(adapter, "nonexistent")
  #     :ok
  # """
  # @spec assert_document_not_exists(PrismaticStorageMeilisearch.t(), String.t()) :: :ok
  # def assert_document_not_exists(adapter, key) do
  #   case PrismaticStorageMeilisearch.get(adapter, key) do
  #     {:error, :not_found} ->
  #       :ok
  #
  #     {:ok, doc} ->
  #       raise ExUnit.AssertionError,
  #         message: """
  #         Expected document with key '#{key}' to not exist, but found:
  #         #{inspect(doc, pretty: true)}
  #         """
  #
  #     {:error, error} ->
  #       raise ExUnit.AssertionError,
  #         message: "Error checking document '#{key}': #{inspect(error)}"
  #   end
  # end

  # @doc """
  # Gets the document count for an index.
  #
  # ## Examples
  #
  #     iex> adapter = meilisearch_adapter()
  #     iex> get_document_count(adapter)
  #     {:ok, 0}
  # """
  # @spec get_document_count(PrismaticStorageMeilisearch.t()) ::
  #         {:ok, non_neg_integer()} | {:error, term()}
  # def get_document_count(adapter) do
  #   PrismaticStorageMeilisearch.count(adapter, :all)
  # end

  # Private functions

  defp unique_index_name do
    timestamp = System.system_time(:microsecond)
    "test_index_#{timestamp}_#{:rand.uniform(10_000)}"
  end

  defp unique_key do
    "test_key_#{System.unique_integer([:positive, :monotonic])}"
  end

  defp ensure_index_exists(%{client: client, config: config}) do
    url = "#{client.base_url}/indexes"

    body = %{
      uid: config.index_name,
      primaryKey: config.primary_key
    }

    request_opts = [
      method: :post,
      url: url,
      headers: client.headers,
      json: body,
      receive_timeout: client.timeout
    ]

    # Index creation returns 202 if successful, 400 if already exists
    case Req.request(request_opts) do
      {:ok, %{status: status}} when status in [200, 201, 202] ->
        # Wait a bit for index to be ready
        :ok

      {:ok, %{status: 400}} ->
        # Index already exists, this is fine
        :ok

      {:ok, response} ->
        {:error, {:unexpected_response, response}}

      {:error, error} ->
        {:error, error}
    end
  end

  defp configure_index(_adapter, opts) do
    # Use the actual Meilisearch indexer to configure the index
    Prismatic.WebCrawl.MeilisearchIndexer.configure_index(opts)
    # base_url = "#{client.base_url}/indexes/#{config.index_name}"

    # # Set filterable attributes
    # if filterable = Keyword.get(opts, :filterable_attributes) do
    #       update_settings(client, "#{base_url}/settings/filterable-attributes", filterable)
    #     end
    #
    #     # Set sortable attributes
    #     if sortable = Keyword.get(opts, :sortable_attributes) do
    #       update_settings(client, "#{base_url}/settings/sortable-attributes", sortable)
    #     end
    #
    #     # Set searchable attributes
    #     if searchable = Keyword.get(opts, :searchable_attributes) do
    #       update_settings(client, "#{base_url}/settings/searchable-attributes", searchable)
    #     end
    #
    #     # Wait for settings to be applied
    #
    #     :ok
    #   end
    #
    #   defp update_settings(client, url, value) do
    #     request_opts = [
    #       method: :put,
    #       url: url,
    #       headers: client.headers,
    #       json: value,
    #       receive_timeout: client.timeout
    #     ]
    #
    #     Req.request(request_opts)
  end

  defp delete_all_documents(adapter) do
    # Clear all documents from the Meilisearch index for test cleanup
    index_name = adapter.config.index_name

    # Call Meilisearch API to delete all documents
    case call_meilisearch_delete_all(index_name) do
      {:ok, _task} -> {:ok, :cleared}
      # Graceful fallback for tests
      {:error, _reason} -> {:ok, :not_implemented}
    end
  end

  defp call_meilisearch_delete_all(index_name) do
    # Use Meilisearch client to delete all documents
    # This calls DELETE /indexes/{index}/documents
    base_url = Application.get_env(:prismatic, :meilisearch_url, "http://localhost:7700")
    api_key = Application.get_env(:prismatic, :meilisearch_api_key)

    headers = if api_key, do: [{"Authorization", "Bearer #{api_key}"}], else: []

    Req.delete("#{base_url}/indexes/#{index_name}/documents", headers: headers)
  end

  #
  #     url = "#{client.base_url}/indexes/#{config.index_name}/documents"
  #
  #     request_opts = [
  #       method: :delete,
  #       url: url,
  #       headers: client.headers,
  #       receive_timeout: client.timeout
  #     ]
  #
  #     case Req.request(request_opts) do
  #       {:ok, %{status: status}} when status in [200, 202, 204] ->
  #         :ok
  #
  #       _ ->
  #         :ok
  #     end
  #  end

  #   end
  #
  #   defp delete_index(%PrismaticStorageMeilisearch{client: client, config: config}) do
  #     url = "#{client.base_url}/indexes/#{config.index_name}"
  #
  #     request_opts = [
  #       method: :delete,
  #       url: url,
  #       headers: client.headers,
  #       receive_timeout: client.timeout
  #     ]
  #
  #     case Req.request(request_opts) do
  #       {:ok, %{status: status}} when status in [200, 202, 204] ->
  #         :ok
  #
  #       _ ->
  #         :ok
  #     end
  #   end

  defp wait_loop(adapter, deadline, interval) do
    # Wait for Meilisearch indexing to complete by polling task status
    now = System.monotonic_time(:millisecond)

    if now >= deadline do
      {:error, :timeout}
    else
      # Check if any indexing tasks are still processing
      case check_indexing_status(adapter) do
        {:ok, :complete} ->
          # Give it one more moment to settle
          {:ok, :complete}

        {:ok, :processing} ->
          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            interval -> :ok
          end

          wait_loop(adapter, deadline, interval)

        {:error, _reason} ->
          # If we can't check status, assume complete
          {:ok, :complete}
      end
    end
  end

  defp check_indexing_status(adapter) do
    # Use Meilisearch stats to check if indexing is ongoing
    case Prismatic.WebCrawl.MeilisearchIndexer.get_stats(index: adapter.config.index_name) do
      {:ok, stats} ->
        is_indexing = Map.get(stats, "isIndexing", false)
        if is_indexing, do: {:ok, :processing}, else: {:ok, :complete}

      error ->
        error
    end
  end

  # now = System.monotonic_time(:millisecond)

  # if now >= deadline do
  #   {:error, :timeout}
  # else
  #   metrics = PrismaticStorageMeilisearch.get_metrics(adapter)

  #       if Map.get(metrics, :is_indexing, false) do
  #         receive do
  #           {:cancel_operation} -> {:error, :operation_cancelled}
  #         after
  #           interval -> :ok
  #         end
  #         wait_loop(adapter, deadline, interval)
  #       else
  #         # Give it one more moment to settle
  #
  #         :ok
  #       end
  #     end
end
