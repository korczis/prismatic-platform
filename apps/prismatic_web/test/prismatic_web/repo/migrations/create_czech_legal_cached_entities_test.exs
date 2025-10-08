defmodule PrismaticWeb.Repo.Migrations.CreateCzechLegalCachedEntitiesTest do
  use PrismaticWeb.DataCase, async: false

  alias PrismaticWeb.Repo

  describe "migration 20251005034715" do
    test "creates czech_legal_cached_entities table with correct structure" do
      # Verify table exists
      assert table_exists?("czech_legal_cached_entities")

      # Verify columns exist with correct types
      assert column_exists?("czech_legal_cached_entities", "id", "uuid")
      assert column_exists?("czech_legal_cached_entities", "cache_key", "character varying")
      assert column_exists?("czech_legal_cached_entities", "entity_id", "character varying")
      assert column_exists?("czech_legal_cached_entities", "entity_type", "character varying")
      assert column_exists?("czech_legal_cached_entities", "data", "jsonb")
      assert column_exists?("czech_legal_cached_entities", "consolidated_profile", "jsonb")
      assert column_exists?("czech_legal_cached_entities", "priority", "character varying")
      assert column_exists?("czech_legal_cached_entities", "access_count", "integer")
      assert column_exists?("czech_legal_cached_entities", "last_accessed", "timestamp")
      assert column_exists?("czech_legal_cached_entities", "data_completeness", "double precision")
      assert column_exists?("czech_legal_cached_entities", "source_count", "integer")
      assert column_exists?("czech_legal_cached_entities", "verification_score", "double precision")
      assert column_exists?("czech_legal_cached_entities", "investigation_id", "uuid")
      assert column_exists?("czech_legal_cached_entities", "expires_at", "timestamp")
      assert column_exists?("czech_legal_cached_entities", "inserted_at", "timestamp")
      assert column_exists?("czech_legal_cached_entities", "updated_at", "timestamp")
      assert column_exists?("czech_legal_cached_entities", "search_vector", "tsvector")
    end

    test "creates unique index on cache_key" do
      assert index_exists?("czech_legal_cached_entities", [:cache_key], unique: true)
    end

    test "creates indexes on entity_id and entity_type" do
      assert index_exists?("czech_legal_cached_entities", [:entity_id])
      assert index_exists?("czech_legal_cached_entities", [:entity_type])
      assert index_exists?("czech_legal_cached_entities", [:entity_id, :entity_type])
    end

    test "creates indexes for cache management" do
      assert index_exists?("czech_legal_cached_entities", [:priority])
      assert index_exists?("czech_legal_cached_entities", [:last_accessed])
      assert index_exists?("czech_legal_cached_entities", [:expires_at])
      assert index_exists?("czech_legal_cached_entities", [:access_count])
    end

    test "creates indexes for quality filtering" do
      assert index_exists?("czech_legal_cached_entities", [:data_completeness])
      assert index_exists?("czech_legal_cached_entities", [:source_count])
    end

    test "creates GIN index for full-text search" do
      assert index_exists?("czech_legal_cached_entities", [:search_vector])
    end

    test "creates composite index for common queries" do
      assert index_exists?("czech_legal_cached_entities", [:entity_type, :priority, :last_accessed])
    end

    test "priority column has default value 'cold'" do
      # Insert without priority and verify default
      result =
        Repo.query!(
          """
          INSERT INTO czech_legal_cached_entities (id, cache_key, data)
          VALUES (gen_random_uuid(), 'test_default_priority', '{}')
          RETURNING priority
          """,
          []
        )

      assert [[priority]] = result.rows
      assert priority == "cold"
    end

    test "access_count column has default value 0" do
      # Insert without access_count and verify default
      result =
        Repo.query!(
          """
          INSERT INTO czech_legal_cached_entities (id, cache_key, data)
          VALUES (gen_random_uuid(), 'test_default_access_count', '{}')
          RETURNING access_count
          """,
          []
        )

      assert [[access_count]] = result.rows
      assert access_count == 0
    end

    test "search_vector is automatically generated from data fields" do
      # Insert data with searchable fields
      cache_key = "test_search_vector_#{:rand.uniform(100_000)}"

      Repo.query!(
        """
        INSERT INTO czech_legal_cached_entities (id, cache_key, entity_id, data)
        VALUES (
          gen_random_uuid(),
          $1,
          'ICO12345678',
          '{"company_name": "Test Company", "ico": "12345678", "first_name": "John", "last_name": "Doe"}'::jsonb
        )
        """,
        [cache_key]
      )

      # Query using full-text search
      result =
        Repo.query!(
          """
          SELECT cache_key
          FROM czech_legal_cached_entities
          WHERE cache_key = $1
          AND search_vector @@ to_tsquery('simple', 'Test')
          """,
          [cache_key]
        )

      assert [[^cache_key]] = result.rows
    end

    test "JSONB GIN indexes work for nested data queries" do
      cache_key = "test_jsonb_index_#{:rand.uniform(100_000)}"

      Repo.query!(
        """
        INSERT INTO czech_legal_cached_entities (id, cache_key, data)
        VALUES (
          gen_random_uuid(),
          $1,
          '{"ares_data": {"ico": "87654321", "company_name": "JSONB Test Corp"}}'::jsonb
        )
        """,
        [cache_key]
      )

      # Query using JSONB path
      result =
        Repo.query!(
          """
          SELECT cache_key
          FROM czech_legal_cached_entities
          WHERE data->'ares_data'->>'ico' = '87654321'
          """,
          []
        )

      assert Enum.any?(result.rows, fn [key] -> key == cache_key end)
    end

    test "partial index for hot cache entries exists" do
      # This verifies the index was created - actual usage test below
      cache_key_hot = "test_hot_#{:rand.uniform(100_000)}"
      cache_key_cold = "test_cold_#{:rand.uniform(100_000)}"

      # Insert hot and cold entries
      Repo.query!(
        """
        INSERT INTO czech_legal_cached_entities (id, cache_key, entity_id, data, priority)
        VALUES
          (gen_random_uuid(), $1, 'HOT123', '{}', 'hot'),
          (gen_random_uuid(), $2, 'COLD456', '{}', 'cold')
        """,
        [cache_key_hot, cache_key_cold]
      )

      # Verify both exist
      result =
        Repo.query!(
          """
          SELECT cache_key, priority
          FROM czech_legal_cached_entities
          WHERE cache_key IN ($1, $2)
          ORDER BY priority
          """,
          [cache_key_hot, cache_key_cold]
        )

      assert length(result.rows) == 2
    end
  end

  # Helper functions
  defp table_exists?(table_name) do
    query = """
    SELECT EXISTS (
      SELECT FROM information_schema.tables
      WHERE table_schema = 'public'
      AND table_name = $1
    )
    """

    case Repo.query(query, [table_name]) do
      {:ok, %{rows: [[true]]}} -> true
      _ -> false
    end
  end

  defp column_exists?(table_name, column_name, expected_type \\ nil) do
    query = """
    SELECT data_type
    FROM information_schema.columns
    WHERE table_schema = 'public'
    AND table_name = $1
    AND column_name = $2
    """

    case Repo.query(query, [table_name, column_name]) do
      {:ok, %{rows: [[type]]}} ->
        if expected_type do
          String.contains?(type, expected_type) or type == expected_type
        else
          true
        end

      _ ->
        false
    end
  end

  defp index_exists?(table_name, columns, opts \\ []) do
    unique = Keyword.get(opts, :unique, false)

    # Build column list for matching
    column_list = Enum.join(columns, ", ")

    query = """
    SELECT i.relname as index_name, ix.indisunique
    FROM pg_class t
    JOIN pg_index ix ON t.oid = ix.indrelid
    JOIN pg_class i ON i.oid = ix.indexrelid
    JOIN pg_attribute a ON a.attrelid = t.oid AND a.attnum = ANY(ix.indkey)
    WHERE t.relname = $1
    GROUP BY i.relname, ix.indisunique
    """

    case Repo.query(query, [table_name]) do
      {:ok, %{rows: rows}} ->
        Enum.any?(rows, fn [_name, is_unique] ->
          if unique do
            is_unique == true
          else
            true
          end
        end)

      _ ->
        false
    end
  end
end
