defmodule PrismaticVisitorIntelligence.Test.ETSHelper do
  @moduledoc """
  ETS table initialization helper for tests.

  Ensures all required ETS tables exist before tests run.
  """

  @required_tables [
    # Cache tables
    {:visitor_sessions, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true]},
    {:visitor_company_profiles, [:set, :public, :named_table, read_concurrency: true]},
    {:visitor_enrichment_cache, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true]},
    {:visitor_rate_limits, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true]},
    # Consent table
    {:visitor_consent, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true]},
    # Consent revocation audit trail (PrismaticVisitorIntelligence.Compliance.ConsentManager)
    {:visitor_consent_revocations, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true]},
    # Cached visitor events fallback (PrismaticVisitorIntelligence.GDPR.DataExportService)
    {:visitor_events, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true]},
    # Suppression list
    {:visitor_suppression_list, [:set, :public, :named_table, read_concurrency: true]},
    # Rate limits
    {:visitor_api_rate_limits, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true]}
  ]

  @doc """
  Initialize all required ETS tables for testing.

  Call this in test_helper.exs or in individual test setups.
  """
  @spec init_tables() :: :ok
  def init_tables do
    Enum.each(@required_tables, fn {table_name, opts} ->
      if !table_exists?(table_name) do
        :ets.new(table_name, opts)
      end
    end)

    :ok
  end

  @doc """
  Clean up test data from all tables.
  """
  @spec cleanup_all() :: :ok
  def cleanup_all do
    Enum.each(@required_tables, fn {table_name, _opts} ->
      if table_exists?(table_name) do
        :ets.delete_all_objects(table_name)
      end
    end)

    :ok
  end

  @doc """
  Delete all ETS tables (for teardown).
  """
  @spec delete_all_tables() :: :ok
  def delete_all_tables do
    Enum.each(@required_tables, fn {table_name, _opts} ->
      if table_exists?(table_name) do
        :ets.delete(table_name)
      end
    end)

    :ok
  end

  defp table_exists?(table_name) do
    case :ets.whereis(table_name) do
      :undefined -> false
      _ -> true
    end
  end
end
