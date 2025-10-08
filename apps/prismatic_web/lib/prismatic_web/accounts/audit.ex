defmodule PrismaticWeb.Accounts.Audit do
  @moduledoc """
  Audit logging.
  """

  alias PrismaticWeb.Accounts.AuditEvent
  alias PrismaticWeb.Repo

  @doc """
  Logs an audit event asynchronously.
  """
  def log!(actor, action, subject, meta \\ %{}) do
    Task.async(fn ->
      %AuditEvent{}
      |> AuditEvent.changeset(%{
        actor_id: actor && actor.id,
        action: action,
        subject_type: subject_type(subject),
        subject_id: subject_id(subject),
        meta: meta
      })
      |> Repo.insert!()
    end)
  end

  defp subject_type(subject) do
    case subject do
      %PrismaticWeb.Accounts.User{} -> "user"
      %PrismaticWeb.Accounts.ApiToken{} -> "api_token"
      %PrismaticWeb.Accounts.Role{} -> "role"
      _ -> "unknown"
    end
  end

  defp subject_id(subject) do
    case subject do
      %{id: id} -> id
      _ -> nil
    end
  end
end
