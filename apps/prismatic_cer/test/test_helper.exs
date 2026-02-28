# Start test environment
ExUnit.start()

# Ensure all required cache tables are created for testing
# This is needed for the 7-source ownership system
defmodule PrismaticCer.TestHelper do
  @moduledoc false

  def ensure_cache_tables do
    # CER module caches
    ensure_table(:cer_cache)
    ensure_table(:cer_screening)
    ensure_table(:cer_vetting)
    ensure_table(:cer_risk)
    ensure_table(:cer_monitoring)
    ensure_table(:cer_ownership)

    # OSINT adapter caches (required for 7-source system)
    ensure_table(:or_cache)
    ensure_table(:justice_cache)
    ensure_table(:ares_cache)
    ensure_table(:cnb_cache)
    ensure_table(:isir_cache)
    ensure_table(:ebr_cache)
    ensure_table(:tax_authority_cache)

    :ok
  end

  defp ensure_table(name) do
    case :ets.whereis(name) do
      :undefined ->
        :ets.new(name, [:named_table, :public, :set])
      _tid ->
        # Table already exists
        :ok
    end
  rescue
    ArgumentError ->
      # Table might exist but not be accessible
      :ok
  end
end

# Create cache tables before running tests
PrismaticCer.TestHelper.ensure_cache_tables()
