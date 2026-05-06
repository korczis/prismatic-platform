defmodule Prismatic.Blackboard.PubSub do
  @moduledoc """
  PubSub helper for Blackboard. Reuses the platform-wide `Prismatic.PubSub`
  Phoenix.PubSub instance — never creates a new one.

  Topic conventions:
    "blackboard:lobby"            -> board lifecycle (created, archived)
    "blackboard:\#{board_id}"     -> board-specific updates
    "blackboard:case:\#{case_id}" -> case-bound rollups
  """

  @pubsub Prismatic.PubSub

  @spec subscribe(Ecto.UUID.t() | String.t()) :: :ok | {:error, term()}
  def subscribe(board_id) when is_binary(board_id) do
    Phoenix.PubSub.subscribe(@pubsub, board_topic(board_id))
  end

  @spec subscribe_lobby() :: :ok | {:error, term()}
  def subscribe_lobby, do: Phoenix.PubSub.subscribe(@pubsub, "blackboard:lobby")

  @spec subscribe_case(String.t()) :: :ok | {:error, term()}
  def subscribe_case(case_id) when is_binary(case_id) do
    Phoenix.PubSub.subscribe(@pubsub, case_topic(case_id))
  end

  @spec unsubscribe(Ecto.UUID.t() | String.t()) :: :ok | {:error, term()}
  def unsubscribe(board_id) when is_binary(board_id) do
    Phoenix.PubSub.unsubscribe(@pubsub, board_topic(board_id))
  end

  @spec broadcast(Ecto.UUID.t() | String.t(), term()) :: :ok | {:error, term()}
  def broadcast(board_id, message) when is_binary(board_id) do
    Phoenix.PubSub.broadcast(@pubsub, board_topic(board_id), message)
  end

  @spec broadcast_lobby(term()) :: :ok | {:error, term()}
  def broadcast_lobby(message) do
    Phoenix.PubSub.broadcast(@pubsub, "blackboard:lobby", message)
  end

  @spec broadcast_case(String.t(), term()) :: :ok | {:error, term()}
  def broadcast_case(case_id, message) when is_binary(case_id) do
    Phoenix.PubSub.broadcast(@pubsub, case_topic(case_id), message)
  end

  @spec board_topic(Ecto.UUID.t() | String.t()) :: String.t()
  def board_topic(board_id) when is_binary(board_id), do: "blackboard:" <> board_id

  @spec case_topic(String.t()) :: String.t()
  def case_topic(case_id) when is_binary(case_id), do: "blackboard:case:" <> case_id
end
