defmodule Prismatic.Blackboard.Policy do
  @moduledoc """
  Authorization boundary for Blackboard operations.

  An "actor" is a map with at minimum `:kind` (`:agent | :human | :system`).
  Humans usually carry `:role` (`:admin | :analyst | :viewer | :guest`).
  Agents and system actors implicitly satisfy any role-checked permission.

  This is intentionally minimal in v1 — full RBAC integration with
  `PrismaticWeb.Security.Authorization` happens at the controller/LiveView
  layer for HTTP-borne actors. Internal callers (agents, schedulers) hit
  this directly.
  """

  @type action ::
          :create_board
          | :read_board
          | :archive_board
          | :attach_case
          | :append_entry
          | :update_entry
          | :resolve_entry
          | :append_event
          | :create_snapshot
          | :detect_conflicts
          | :subscribe

  @type actor :: map()

  @spec authorize(actor(), action(), map()) :: :ok | {:error, :unauthorized}
  def authorize(actor, action, context \\ %{})

  def authorize(%{kind: :system}, _action, _context), do: :ok
  def authorize(%{kind: :agent}, _action, _context), do: :ok

  def authorize(%{kind: :human, role: role}, action, _context) do
    case allowed?(role, action) do
      true -> :ok
      false -> {:error, :unauthorized}
    end
  end

  def authorize(%{kind: :human}, action, _context) do
    # Human without explicit role defaults to :viewer
    case allowed?(:viewer, action) do
      true -> :ok
      false -> {:error, :unauthorized}
    end
  end

  def authorize(_unknown_actor, _action, _context), do: {:error, :unauthorized}

  defp allowed?(:admin, _action), do: true

  defp allowed?(:analyst, action) do
    action in [
      :read_board,
      :create_board,
      :append_entry,
      :update_entry,
      :resolve_entry,
      :append_event,
      :create_snapshot,
      :detect_conflicts,
      :subscribe,
      :attach_case
    ]
  end

  defp allowed?(:viewer, action) do
    action in [:read_board, :subscribe]
  end

  defp allowed?(:guest, _action), do: false
  defp allowed?(_other, _action), do: false

  @doc "Default actor used when a caller does not supply one (system writes)."
  @spec default_actor() :: actor()
  def default_actor, do: %{kind: :system, id: "prismatic.blackboard"}

  @doc """
  Normalize a partially-specified actor into a canonical map. Strings get
  converted to atoms ONLY for the bounded, internally-trusted `:kind` key.
  """
  @spec normalize(map() | nil) :: actor()
  def normalize(nil), do: default_actor()

  def normalize(%{kind: kind} = actor) when kind in [:agent, :human, :system], do: actor

  def normalize(%{"kind" => "agent"} = actor), do: convert_kind(actor, :agent)
  def normalize(%{"kind" => "human"} = actor), do: convert_kind(actor, :human)
  def normalize(%{"kind" => "system"} = actor), do: convert_kind(actor, :system)
  def normalize(_other), do: default_actor()

  defp convert_kind(actor, kind) do
    actor
    |> Map.delete("kind")
    |> Map.put(:kind, kind)
  end
end
