defmodule PrismaticConversations.Repo do
  @moduledoc """
  Repository accessor for the conversations domain.

  Follows `PrismaticDd.Repo`'s pattern: no dedicated Ecto.Repo process,
  delegates to the platform's single PostgreSQL source of truth
  (`Prismatic.Repo`), overridable via application config for testing.
  """

  @spec repo() :: module()
  def repo do
    Application.get_env(:prismatic_conversations, :repo, Prismatic.Repo)
  end
end
