# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Test fixtures — synthetic test data.
defmodule PrismaticTest.Fixtures do
  @moduledoc """
  Test data fixtures for Prismatic Platform tests.

  This module provides factory functions for creating test data.
  """

  @doc """
  Generates a unique key for testing.

  ## Examples

      iex> key = PrismaticTest.Fixtures.unique_key()
      iex> is_binary(key) and byte_size(key) > 0
      true
  """
  def unique_key(prefix \\ "test_key") do
    "#{prefix}_#{System.unique_integer([:positive, :monotonic])}"
  end

  @doc """
  Generates test value data.

  ## Examples

      iex> value = PrismaticTest.Fixtures.test_value()
      iex> is_binary(value)
      true
  """
  def test_value(content \\ "test_value") do
    "#{content}_#{System.unique_integer([:positive, :monotonic])}"
  end

  @doc """
  Generates a batch of test key-value pairs.

  ## Examples

      iex> items = PrismaticTest.Fixtures.test_batch(3)
      iex> length(items)
      3
      iex> Enum.all?(items, fn {k, v} -> is_binary(k) and is_binary(v) end)
      true
  """
  def test_batch(count, key_prefix \\ "batch_key", value_prefix \\ "batch_value") do
    # `1..count` with an explicit step. Without `//1` the range is implicitly
    # DESCENDING when count < 1, so test_batch(0) built `1..0` = [1, 0] and
    # returned TWO items for a request of none.
    Enum.map(1..count//1, fn i ->
      {
        "#{key_prefix}_#{i}_#{System.unique_integer([:positive, :monotonic])}",
        "#{value_prefix}_#{i}_#{System.unique_integer([:positive, :monotonic])}"
      }
    end)
  end

  @doc """
  Generates user test data.

  ## Examples

      iex> user = PrismaticTest.Fixtures.user_fixture()
      iex> is_map(user) and Map.has_key?(user, :name)
      true
  """
  def user_fixture(attrs \\ %{}) do
    id = System.unique_integer([:positive, :monotonic])

    defaults = %{
      id: id,
      name: "Test User #{id}",
      email: "user#{id}@test.com",
      age: Enum.random(18..80),
      status: Enum.random(["active", "inactive", "pending"])
    }

    Map.merge(defaults, attrs)
  end

  @doc """
  Generates product test data.

  ## Examples

      iex> product = PrismaticTest.Fixtures.product_fixture()
      iex> is_map(product) and Map.has_key?(product, :name)
      true
  """
  def product_fixture(attrs \\ %{}) do
    id = System.unique_integer([:positive, :monotonic])

    defaults = %{
      id: id,
      name: "Test Product #{id}",
      sku: "SKU-#{id}",
      price: Enum.random(100..10_000) / 100,
      category: Enum.random(["electronics", "books", "clothing", "food"]),
      stock: Enum.random(0..1000)
    }

    Map.merge(defaults, attrs)
  end

  @doc """
  Seeds a storage adapter with test data.

  ## Examples

      adapter = PrismaticStorageEts.new()
      :ok = PrismaticTest.Fixtures.seed_adapter(adapter, :users, 10)
  """
  def seed_adapter(adapter, :users, count) do
    users = Enum.map(1..count, fn _ -> user_fixture() end)

    for user <- users do
      key = "user:#{user.id}"
      :ok = adapter.__struct__.put(adapter, key, user)
    end

    :ok
  end

  def seed_adapter(adapter, :products, count) do
    products = Enum.map(1..count, fn _ -> product_fixture() end)

    for product <- products do
      key = "product:#{product.id}"
      :ok = adapter.__struct__.put(adapter, key, product)
    end

    :ok
  end

  def seed_adapter(_adapter, data_type, _count) do
    {:error, {:unsupported_data_type, data_type}}
  end

  @doc """
  Generates query test data matching various patterns.
  """
  def query_test_data do
    [
      # Active users
      {"user:1", %{name: "Alice", age: 25, status: "active"}},
      {"user:2", %{name: "Bob", age: 30, status: "active"}},
      {"user:3", %{name: "Charlie", age: 35, status: "inactive"}},

      # Products
      {"product:1", %{name: "Laptop", price: 999.99, category: "electronics"}},
      {"product:2", %{name: "Book", price: 19.99, category: "books"}},
      {"product:3", %{name: "Shirt", price: 29.99, category: "clothing"}}
    ]
  end

  @doc """
  Seeds query test data into an adapter.
  """
  def seed_query_data(adapter) do
    data = query_test_data()

    for {key, value} <- data do
      :ok = adapter.__struct__.put(adapter, key, value)
    end

    :ok
  end

  @doc """
  Generates search-optimized product fixtures for Meilisearch testing.

  ## Examples

      iex> product = PrismaticTest.Fixtures.search_product_fixture()
      iex> Map.has_key?(product, :id)
      true
      iex> Map.has_key?(product, :searchable_text)
      true
  """
  def search_product_fixture(attrs \\ %{}) do
    id = System.unique_integer([:positive, :monotonic])

    defaults = %{
      id: "product_#{id}",
      name: "Product #{id}",
      description: "High-quality product with excellent features and performance",
      category: Enum.random(["electronics", "books", "clothing", "food", "toys"]),
      brand: Enum.random(["BrandX", "BrandY", "BrandZ", "Generic"]),
      price: Enum.random(1000..50_000) / 100,
      stock: Enum.random(0..500),
      rating: Enum.random(10..50) / 10,
      tags:
        Enum.take_random(
          ["new", "sale", "bestseller", "premium", "eco-friendly"],
          Enum.random(1..3)
        ),
      in_stock: Enum.random([true, false]),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(),
      searchable_text: ""
    }

    merged = Map.merge(defaults, attrs)

    # Generate searchable_text if not provided
    searchable_text =
      if Map.get(attrs, :searchable_text) do
        attrs.searchable_text
      else
        "#{merged.name} #{merged.description} #{merged.category} #{merged.brand} #{Enum.join(merged.tags, " ")}"
      end

    Map.put(merged, :searchable_text, searchable_text)
  end

  @doc """
  Generates article/document fixtures optimized for full-text search.

  ## Examples

      iex> article = PrismaticTest.Fixtures.search_article_fixture()
      iex> Map.has_key?(article, :title)
      true
      iex> Map.has_key?(article, :content)
      true
  """
  def search_article_fixture(attrs \\ %{}) do
    id = System.unique_integer([:positive, :monotonic])

    defaults = %{
      id: "article_#{id}",
      title: "Article Title #{id}",
      content: """
      This is a comprehensive article about various topics including technology,
      innovation, and development. It contains relevant keywords and phrases
      that make it suitable for full-text search testing.
      """,
      author: "Author #{Enum.random(1..10)}",
      category: Enum.random(["technology", "business", "science", "health", "entertainment"]),
      tags:
        Enum.take_random(["tutorial", "guide", "news", "review", "analysis"], Enum.random(1..4)),
      published_at:
        DateTime.utc_now()
        |> DateTime.truncate(:second)
        |> DateTime.add(-Enum.random(1..365), :day)
        |> DateTime.to_unix(),
      view_count: Enum.random(0..10_000),
      is_featured: Enum.random([true, false])
    }

    Map.merge(defaults, attrs)
  end

  @doc """
  Generates location-based fixtures for geosearch testing.

  ## Examples

      iex> location = PrismaticTest.Fixtures.search_location_fixture()
      iex> Map.has_key?(location, :_geo)
      true
  """
  def search_location_fixture(attrs \\ %{}) do
    id = System.unique_integer([:positive, :monotonic])

    # Major city coordinates for realistic geo data
    cities = [
      {"Paris", 48.8566, 2.3522},
      {"London", 51.5074, -0.1278},
      {"New York", 40.7128, -74.0060},
      {"Tokyo", 35.6762, 139.6503},
      {"Sydney", -33.8688, 151.2093},
      {"Berlin", 52.5200, 13.4050},
      {"San Francisco", 37.7749, -122.4194}
    ]

    {city, lat, lng} = Enum.random(cities)

    defaults = %{
      id: "location_#{id}",
      name: "Place #{id} in #{city}",
      type: Enum.random(["restaurant", "hotel", "museum", "store", "office"]),
      address: "#{Enum.random(1..999)} Main St, #{city}",
      _geo: %{
        lat: lat + (:rand.uniform() - 0.5) * 0.1,
        lng: lng + (:rand.uniform() - 0.5) * 0.1
      },
      rating: Enum.random(10..50) / 10,
      price_range: Enum.random(1..4)
    }

    Map.merge(defaults, attrs)
  end

  @doc """
  Generates a collection of search test data with specific characteristics.

  ## Options

    * `:count` - Number of items to generate (default: 10)
    * `:type` - Type of fixtures (:products, :articles, :locations)
    * `:category` - Force all items to specific category
    * `:brand` - Force all items to specific brand (products only)

  ## Examples

      iex> products = PrismaticTest.Fixtures.search_collection(count: 5, type: :products)
      iex> length(products)
      5

      iex> electronics = PrismaticTest.Fixtures.search_collection(count: 3, type: :products, category: "electronics")
      iex> Enum.all?(electronics, fn p -> p.category == "electronics" end)
      true
  """
  def search_collection(opts \\ []) do
    count = Keyword.get(opts, :count, 10)
    type = Keyword.get(opts, :type, :products)
    category = Keyword.get(opts, :category)
    brand = Keyword.get(opts, :brand)

    fixture_fn =
      case type do
        :products -> &search_product_fixture/1
        :articles -> &search_article_fixture/1
        :locations -> &search_location_fixture/1
      end

    base_attrs = %{}
    base_attrs = if category, do: Map.put(base_attrs, :category, category), else: base_attrs
    base_attrs = if brand, do: Map.put(base_attrs, :brand, brand), else: base_attrs

    Enum.map(1..count, fn _ -> fixture_fn.(base_attrs) end)
  end

  @doc """
  Seeds a search adapter with a realistic test dataset.

  ## Options

    * `:products` - Number of products to seed (default: 20)
    * `:articles` - Number of articles to seed (default: 15)
    * `:locations` - Number of locations to seed (default: 10)

  ## Examples

  Illustrative, not an `iex>` doctest: the helper is defined in a different module
  and would need a live backend. As an `iex>` block it could not compile, and the
  failure took the whole `PrismaticTest.Fixtures` test module down with it.

      adapter = PrismaticTest.MeilisearchHelpers.meilisearch_adapter()
      PrismaticTest.Fixtures.seed_search_data(adapter, products: 50, articles: 30)
      #=> :ok
  """
  def seed_search_data(adapter, opts \\ []) do
    product_count = Keyword.get(opts, :products, 20)
    article_count = Keyword.get(opts, :articles, 15)
    location_count = Keyword.get(opts, :locations, 10)

    # Seed products
    products = search_collection(count: product_count, type: :products)

    for product <- products do
      adapter.__struct__.put(adapter, product.id, product)
    end

    # Seed articles
    articles = search_collection(count: article_count, type: :articles)

    for article <- articles do
      adapter.__struct__.put(adapter, article.id, article)
    end

    # Seed locations
    locations = search_collection(count: location_count, type: :locations)

    for location <- locations do
      adapter.__struct__.put(adapter, location.id, location)
    end

    :ok
  end

  @doc """
  Generates graph node fixtures for KuzuDB testing.

  ## Examples

      iex> node = PrismaticTest.Fixtures.graph_node_fixture()
      iex> Map.has_key?(node, :id)
      true
      iex> Map.has_key?(node, :label)
      true
  """
  def graph_node_fixture(attrs \\ %{}) do
    id = System.unique_integer([:positive, :monotonic])

    defaults = %{
      id: "node_#{id}",
      label: Enum.random(["Person", "Company", "Product", "Location", "Event"]),
      properties: %{
        name: "Entity #{id}",
        created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()
      }
    }

    Map.merge(defaults, attrs)
  end

  @doc """
  Generates person node fixtures for social graph testing.

  ## Examples

      iex> person = PrismaticTest.Fixtures.graph_person_fixture()
      iex> person.label
      "Person"
      iex> Map.has_key?(person.properties, :name)
      true
  """
  def graph_person_fixture(attrs \\ %{}) do
    id = System.unique_integer([:positive, :monotonic])

    defaults = %{
      id: "person_#{id}",
      label: "Person",
      properties: %{
        name: Enum.random(["Alice", "Bob", "Charlie", "Diana", "Eve", "Frank", "Grace", "Henry"]),
        age: Enum.random(18..80),
        email: "user#{id}@example.com",
        city: Enum.random(["New York", "London", "Paris", "Tokyo", "Berlin"]),
        occupation: Enum.random(["Engineer", "Designer", "Manager", "Analyst", "Developer"]),
        interests:
          Enum.take_random(["coding", "music", "sports", "reading", "travel"], Enum.random(2..4))
      }
    }

    Map.merge(defaults, attrs)
  end

  @doc """
  Generates company node fixtures for business graph testing.

  ## Examples

      iex> company = PrismaticTest.Fixtures.graph_company_fixture()
      iex> company.label
      "Company"
  """
  def graph_company_fixture(attrs \\ %{}) do
    id = System.unique_integer([:positive, :monotonic])

    defaults = %{
      id: "company_#{id}",
      label: "Company",
      properties: %{
        name: "Company #{id}",
        industry: Enum.random(["Technology", "Finance", "Healthcare", "Retail", "Manufacturing"]),
        size: Enum.random(["startup", "small", "medium", "large", "enterprise"]),
        founded: Enum.random(1990..2023),
        revenue: Enum.random(1_000_000..100_000_000),
        employees: Enum.random(10..10_000)
      }
    }

    Map.merge(defaults, attrs)
  end

  @doc """
  Generates relationship fixtures for graph testing.

  ## Examples

      iex> rel = PrismaticTest.Fixtures.graph_relationship_fixture("node_1", "node_2")
      iex> rel.from
      "node_1"
      iex> rel.to
      "node_2"
  """
  def graph_relationship_fixture(from_id, to_id, attrs \\ %{}) do
    defaults = %{
      from: from_id,
      to: to_id,
      type: Enum.random(["KNOWS", "WORKS_AT", "MANAGES", "COLLABORATES_WITH", "REPORTS_TO"]),
      properties: %{
        since: Enum.random(2015..2023),
        # 0.5 to 1.0
        strength: :rand.uniform() * 0.5 + 0.5,
        created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()
      }
    }

    Map.merge(defaults, attrs)
  end

  @doc """
  Generates a social graph structure for testing.

  Creates a realistic social network with people, companies, and relationships.

  ## Options

    * `:people` - Number of people to create (default: 10)
    * `:companies` - Number of companies to create (default: 3)
    * `:friendship_probability` - Probability of friendship between people (default: 0.3)
    * `:employment_probability` - Probability of employment relationship (default: 0.8)

  ## Examples

      iex> graph = PrismaticTest.Fixtures.graph_social_network_fixture(people: 5, companies: 2)
      iex> Map.has_key?(graph, :nodes)
      true
      iex> Map.has_key?(graph, :relationships)
      true
  """
  def graph_social_network_fixture(opts \\ []) do
    people_count = Keyword.get(opts, :people, 10)
    company_count = Keyword.get(opts, :companies, 3)
    friendship_prob = Keyword.get(opts, :friendship_probability, 0.3)
    employment_prob = Keyword.get(opts, :employment_probability, 0.8)

    # Create people nodes
    people =
      Enum.map(1..people_count, fn _ ->
        graph_person_fixture()
      end)

    # Create company nodes
    companies =
      Enum.map(1..company_count, fn _ ->
        graph_company_fixture()
      end)

    # Create friendship relationships (random)
    friendships =
      for p1 <- people,
          p2 <- people,
          p1.id < p2.id,
          :rand.uniform() < friendship_prob do
        graph_relationship_fixture(p1.id, p2.id, %{
          type: "KNOWS",
          properties: %{
            since: Enum.random(2010..2023),
            closeness: :rand.uniform()
          }
        })
      end

    # Create employment relationships
    employments =
      for person <- people,
          company <- companies,
          :rand.uniform() < employment_prob do
        graph_relationship_fixture(person.id, company.id, %{
          type: "WORKS_AT",
          properties: %{
            since: Enum.random(2015..2023),
            position: Enum.random(["Engineer", "Manager", "Analyst", "Director"])
          }
        })
      end
      # Ensure each person has at most one job
      |> Enum.take(people_count)

    # Create management relationships within companies
    managements =
      companies
      |> Enum.flat_map(fn company ->
        # Get employees of this company
        employees =
          employments
          |> Enum.filter(fn emp -> emp.to == company.id end)
          |> Enum.map(& &1.from)

        # Create random management hierarchy
        if Enum.count(employees) >= 2 do
          [manager | reports] = employees

          Enum.map(reports, fn report ->
            graph_relationship_fixture(report, manager, %{
              type: "REPORTS_TO",
              properties: %{since: Enum.random(2016..2023)}
            })
          end)
        else
          []
        end
      end)

    %{
      nodes: people ++ companies,
      relationships: friendships ++ employments ++ managements,
      metadata: %{
        people_count: Enum.count(people),
        company_count: Enum.count(companies),
        friendship_count: Enum.count(friendships),
        employment_count: Enum.count(employments),
        management_count: Enum.count(managements)
      }
    }
  end

  @doc """
  Generates a hierarchical graph structure (tree) for testing.

  ## Options

    * `:depth` - Tree depth (default: 3)
    * `:branching_factor` - Children per node (default: 3)
    * `:node_type` - Node label type (default: "Category")

  ## Examples

      iex> tree = PrismaticTest.Fixtures.graph_tree_fixture(depth: 2, branching_factor: 2)
      iex> Map.has_key?(tree, :nodes)
      true
      iex> Map.has_key?(tree, :root_id)
      true
  """
  def graph_tree_fixture(opts \\ []) do
    depth = Keyword.get(opts, :depth, 3)
    branching_factor = Keyword.get(opts, :branching_factor, 3)
    node_type = Keyword.get(opts, :node_type, "Category")

    # Generate tree structure
    {nodes, relationships, _} = build_tree(node_type, depth, branching_factor, 0, nil)

    root_id = List.first(nodes).id

    %{
      nodes: nodes,
      relationships: relationships,
      root_id: root_id,
      metadata: %{
        depth: depth,
        branching_factor: branching_factor,
        total_nodes: Enum.count(nodes)
      }
    }
  end

  defp build_tree(_label, 0, _branching, _counter, _parent_id), do: {[], [], 0}

  defp build_tree(label, depth, branching, counter, parent_id) do
    # Create current node
    node_id = "node_#{counter}"

    node = %{
      id: node_id,
      label: label,
      properties: %{
        name: "#{label} #{counter}",
        level: depth,
        path_length: (parent_id && 1) || 0
      }
    }

    # Create relationship to parent if exists
    parent_rel =
      if parent_id do
        [
          %{
            from: node_id,
            to: parent_id,
            type: "CHILD_OF",
            properties: %{}
          }
        ]
      else
        []
      end

    # Recursively create children
    {child_nodes, child_rels, next_counter} =
      Enum.reduce(1..branching, {[], [], counter + 1}, fn _, {nodes_acc, rels_acc, cnt} ->
        {new_nodes, new_rels, new_cnt} = build_tree(label, depth - 1, branching, cnt, node_id)
        {nodes_acc ++ new_nodes, rels_acc ++ new_rels, new_cnt}
      end)

    {[node | child_nodes], parent_rel ++ child_rels, next_counter}
  end

  @doc """
  Seeds a graph database with a complete test dataset.

  ## Options

    * `:social_network` - Include social network (default: true)
    * `:hierarchies` - Include organizational hierarchies (default: true)
    * `:people` - Number of people in social network (default: 20)
    * `:companies` - Number of companies (default: 5)

  ## Examples

  Illustrative, not an `iex>` doctest: the helper is defined in a different module
  and would need a live backend. As an `iex>` block it could not compile, and the
  failure took the whole `PrismaticTest.Fixtures` test module down with it.

      adapter = PrismaticTest.KuzudbHelpers.kuzudb_connection()
      PrismaticTest.Fixtures.seed_graph_data(adapter, people: 30, companies: 10)
      #=> :ok
  """
  def seed_graph_data(_adapter, opts \\ []) do
    include_social = Keyword.get(opts, :social_network, true)
    include_hierarchies = Keyword.get(opts, :hierarchies, true)

    if include_social do
      social_graph =
        graph_social_network_fixture(
          people: Keyword.get(opts, :people, 20),
          companies: Keyword.get(opts, :companies, 5)
        )

      # Seed nodes
      Enum.each(social_graph.nodes, fn _node ->
        nil
        # Implementation depends on adapter interface
        # adapter.create_node(node.label, node.properties)
      end)

      # Seed relationships
      Enum.each(social_graph.relationships, fn _rel ->
        nil
        # adapter.create_relationship(rel.from, rel.to, rel.type, rel.properties)
      end)
    end

    if include_hierarchies do
      tree = graph_tree_fixture(depth: 3, branching_factor: 3)

      Enum.each(tree.nodes, fn _node ->
        nil
        # adapter.create_node(node.label, node.properties)
      end)

      Enum.each(tree.relationships, fn _rel ->
        nil
        # adapter.create_relationship(rel.from, rel.to, rel.type, rel.properties)
      end)
    end

    :ok
  end
end
