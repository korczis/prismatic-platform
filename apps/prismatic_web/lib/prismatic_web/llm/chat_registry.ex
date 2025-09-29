defmodule PrismaticWeb.LLM.ChatRegistry do
  @moduledoc """
  Registry for managing chat sessions across the application.
  """

  def child_spec(_opts) do
    Registry.child_spec(
      keys: :unique,
      name: __MODULE__
    )
  end
end
