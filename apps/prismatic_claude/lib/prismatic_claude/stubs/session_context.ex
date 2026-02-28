# Stub modules for PrismaticClaude.SessionContext.* to resolve compilation warnings

# NOTE: PrismaticClaude.SessionContext.PVMStorage is defined in lib/prismatic_claude/session_context/pvm_storage.ex
# We extend it with additional stub functions for get/1 and put/2

defmodule PrismaticClaude.SessionContext.Metadata do
  @moduledoc """
  Stub module for SessionContext.Metadata.

  This provides minimal __schema__/1 function to satisfy Ecto.Repo calls.
  """

  @compile {:autoload, false}

  def __schema__(:fields), do: [:id, :session_id, :agent_name, :started_at, :completed_at, :status, :metadata, :inserted_at, :updated_at]
  def __schema__(:primary_key), do: [:id]
  def __schema__(:source), do: "session_context_metadata"
  def __schema__(:query), do: nil
  def __schema__(:associations), do: []
  def __schema__(:embeds), do: []
  def __schema__(_), do: nil
end

defmodule SessionMetadata do
  @moduledoc """
  Alias for PrismaticClaude.SessionContext.Metadata.
  """

  @compile {:autoload, false}

  defdelegate __schema__(arg), to: PrismaticClaude.SessionContext.Metadata
end

# NOTE: PrismaticClaude.SessionContext.Storage is defined in lib/prismatic_claude/session_context/storage.ex
# NOTE: PrismaticClaude.SessionContext.IRGenerator is defined in lib/prismatic_claude/session_context/ir_generator.ex
