defmodule Prismatic.Repo.Migrations.CreateSocieties do
  @moduledoc """
  Creates tables for Society layer - isolated investigation rooms with agents, chat, and snapshots.

  ## Tables
  - societies: Core Society metadata with LLM-IR v0.2 storage
  - society_agents: Agent membership and role assignments
  - chat_messages: Real-time collaboration chat history
  - snapshots: Investigation state snapshots for replay

  ## Dependencies
  - References catch_cases table (created in 20251022204556_create_catch_tables.exs)
  """
  use Ecto.Migration

  def change do
    # ==========================================================================
    # MIGRATION SKIP: Societies table already exists from 20251003155142
    # ==========================================================================
    # The societies table was already created by migration 20251003155142_create_societies_tables.exs
    # with a different schema (llm_society_id instead of case_id).
    # This migration is being skipped to prevent schema conflicts.
    #
    # If you need the new schema with case_id, consider creating a separate migration
    # to add the case_id column to the existing societies table.

    # Skipping societies table creation - already exists with different schema

    # ==========================================================================
    # MIGRATION SKIP: Related tables also skipped due to schema conflicts
    # ==========================================================================
    # All tables in this migration are being skipped because they depend on the
    # societies table schema with case_id, but the existing societies table
    # has llm_society_id instead.
    #
    # The existing 20251003155142_create_societies_tables.exs migration already
    # created society_agents and related tables with the correct schema.

    # Skipping society_agents table - already exists from 20251003155142
    # Skipping chat_messages table - would depend on incompatible societies schema
    # Skipping snapshots table - would depend on incompatible societies schema
  end
end
