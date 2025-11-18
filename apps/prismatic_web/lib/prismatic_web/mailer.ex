defmodule PrismaticWeb.Mailer do
  @moduledoc """
  Simple mailer stub for development. In production, integrate with your email service.
  """

  @spec deliver(term()) :: term()
  def deliver(email) do
    {:ok, email}
  end
end
