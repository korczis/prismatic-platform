defmodule PrismaticWeb.API.SessionJSON do
  @moduledoc """
  JSON rendering for session API endpoints.
  """

  @doc """
  Renders session information for the show endpoint.
  """
  @spec show(term()) :: term()
  def show(%{user: user, guest: guest_flag, session_active: session_active}) do
    %{
      user: render_user(user),
      guest: guest_flag,
      session_active: session_active,
      timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Renders guest session creation response.
  """
  @spec guest_created(term()) :: term()
  def guest_created(%{user: user, guest: guest_flag, message: message}) do
    %{
      user: render_user(user),
      guest: guest_flag,
      message: message,
      timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Renders session destruction response.
  """
  @spec destroyed(term()) :: term()
  def destroyed(%{message: message, guest: guest_flag}) do
    %{
      message: message,
      guest: guest_flag,
      session_active: false,
      timestamp: DateTime.utc_now()
    }
  end

  # Private helper functions

  defp render_user(user) do
    %{
      id: user.id,
      email: user.email,
      confirmed_at: user.confirmed_at,
      guest: user.email == "guest@prismatic.local"
    }
  end
end
