defmodule PrismaticIrPvm.Migrations.AddCustomerIdRegressionTest do
  @moduledoc """
  Regression test for migration 20251107180139_add_customer_id_to_subscriptions.exs

  This test ensures that the migration correctly adds the customer_id column
  without attempting to reference a non-existent billing_customers table.

  ## Bug History

  **2025-11-17**: Fixed PostgreSQL error 42P01 (undefined_table)
  - **Problem**: Migration attempted to add foreign key reference to non-existent billing_customers table
  - **Solution**: Changed from `references(:billing_customers, ...)` to regular `:binary_id` column
  - **File**: apps/prismatic_web/priv/repo/migrations/20251107180139_add_customer_id_to_subscriptions.exs

  ## Test Coverage

  This test verifies:
  1. Migration runs without errors
  2. customer_id column exists in subscriptions table
  3. customer_id is of type binary_id (uuid)
  4. customer_id index exists
  5. No foreign key constraint exists to billing_customers

  ## Related Files

  - Migration: apps/prismatic_web/priv/repo/migrations/20251107180139_add_customer_id_to_subscriptions.exs
  - Fix commit: "fix(migration): resolve billing_customers reference conflict"
  """

  use ExUnit.Case, async: false

  alias Ecto.Adapters.SQL

  @migration_version 20_251_107_180_139
  @subscriptions_table "subscriptions"

  describe "migration 20251107180139 (add_customer_id_to_subscriptions)" do
    test "customer_id column exists in subscriptions table" do
      # Query to check if customer_id column exists
      query = """
      SELECT column_name, data_type, is_nullable
      FROM information_schema.columns
      WHERE table_name = '#{@subscriptions_table}'
        AND column_name = 'customer_id'
      """

      case SQL.query(PrismaticIrPvm.Repo, query, []) do
        {:ok, %{rows: []}} ->
          flunk("customer_id column does not exist in #{@subscriptions_table} table")

        {:ok, %{rows: [[column_name, data_type, is_nullable]]}} ->
          assert column_name == "customer_id"
          assert data_type == "uuid", "Expected customer_id to be uuid type, got: #{data_type}"
          assert is_nullable == "YES", "Expected customer_id to be nullable"

        {:error, reason} ->
          flunk("Failed to query #{@subscriptions_table} table: #{inspect(reason)}")
      end
    end

    test "customer_id index exists" do
      # Query to check if index exists
      query = """
      SELECT indexname
      FROM pg_indexes
      WHERE tablename = '#{@subscriptions_table}'
        AND indexname = 'subscriptions_customer_id_index'
      """

      case SQL.query(PrismaticIrPvm.Repo, query, []) do
        {:ok, %{rows: []}} ->
          flunk("subscriptions_customer_id_index does not exist")

        {:ok, %{rows: [["subscriptions_customer_id_index"]]}} ->
          assert true

        {:error, reason} ->
          flunk("Failed to query indexes: #{inspect(reason)}")
      end
    end

    test "no foreign key constraint exists to billing_customers" do
      # Query to check for foreign key constraints
      query = """
      SELECT
        tc.constraint_name,
        kcu.column_name,
        ccu.table_name AS foreign_table_name
      FROM information_schema.table_constraints AS tc
      JOIN information_schema.key_column_usage AS kcu
        ON tc.constraint_name = kcu.constraint_name
        AND tc.table_schema = kcu.table_schema
      JOIN information_schema.constraint_column_usage AS ccu
        ON ccu.constraint_name = tc.constraint_name
        AND ccu.table_schema = tc.table_schema
      WHERE tc.constraint_type = 'FOREIGN KEY'
        AND tc.table_name = '#{@subscriptions_table}'
        AND kcu.column_name = 'customer_id'
      """

      case SQL.query(PrismaticIrPvm.Repo, query, []) do
        {:ok, %{rows: []}} ->
          # No foreign key exists - this is expected and correct
          assert true

        {:ok, %{rows: rows}} ->
          # Foreign key exists - check if it's to billing_customers (which is the bug)
          billing_customers_fk =
            Enum.find(rows, fn [_constraint, _column, table] ->
              table == "billing_customers"
            end)

          if billing_customers_fk do
            flunk(
              "Found unexpected foreign key to billing_customers table. " <>
                "This table doesn't exist and should not be referenced. " <>
                "Constraint: #{inspect(billing_customers_fk)}"
            )
          else
            # Foreign key exists but not to billing_customers - this is acceptable
            assert true
          end

        {:error, reason} ->
          flunk("Failed to query foreign keys: #{inspect(reason)}")
      end
    end

    test "migration version is recorded in schema_migrations" do
      # Verify the migration was actually run
      query = """
      SELECT version
      FROM schema_migrations
      WHERE version = #{@migration_version}
      """

      case SQL.query(PrismaticIrPvm.Repo, query, []) do
        {:ok, %{rows: []}} ->
          flunk("Migration #{@migration_version} was not recorded in schema_migrations")

        {:ok, %{rows: [[version]]}} ->
          assert version == @migration_version

        {:error, reason} ->
          flunk("Failed to query schema_migrations: #{inspect(reason)}")
      end
    end

    test "subscriptions table exists and is accessible" do
      # Basic sanity check that the subscriptions table exists
      query = """
      SELECT table_name
      FROM information_schema.tables
      WHERE table_name = '#{@subscriptions_table}'
      """

      case SQL.query(PrismaticIrPvm.Repo, query, []) do
        {:ok, %{rows: []}} ->
          flunk("#{@subscriptions_table} table does not exist")

        {:ok, %{rows: [[table_name]]}} ->
          assert table_name == @subscriptions_table

        {:error, reason} ->
          flunk("Failed to query tables: #{inspect(reason)}")
      end
    end
  end

  describe "data integrity after migration" do
    @tag :integration
    test "can insert and query records with customer_id" do
      # This test verifies that the customer_id column works correctly
      test_customer_id = Ecto.UUID.generate()

      # Note: This assumes subscriptions table has minimal required fields
      # Adjust the INSERT query based on actual table schema
      insert_query = """
      INSERT INTO #{@subscriptions_table} (id, customer_id, inserted_at, updated_at)
      VALUES ($1, $2, NOW(), NOW())
      RETURNING id, customer_id
      """

      subscription_id = Ecto.UUID.generate()

      case SQL.query(PrismaticIrPvm.Repo, insert_query, [subscription_id, test_customer_id]) do
        {:ok, %{rows: [[^subscription_id, ^test_customer_id]]}} ->
          # Successfully inserted and retrieved
          assert true

          # Clean up
          SQL.query(PrismaticIrPvm.Repo, "DELETE FROM #{@subscriptions_table} WHERE id = $1", [
            subscription_id
          ])

        {:error, %Postgrex.Error{postgres: %{code: :undefined_table}}} ->
          # subscriptions table doesn't exist in test database - skip this test
          IO.puts(
            "Skipping data integrity test - #{@subscriptions_table} table not found in test database"
          )

        {:error, %Postgrex.Error{postgres: %{code: :undefined_column}}} ->
          flunk("Required column missing in #{@subscriptions_table} table")

        {:error, reason} ->
          flunk("Failed to insert test data: #{inspect(reason)}")
      end
    end
  end
end
