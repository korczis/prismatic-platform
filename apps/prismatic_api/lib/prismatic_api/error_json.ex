defmodule PrismaticApi.ErrorJSON do
  @moduledoc false

  @doc false
  @spec render(String.t(), map()) :: map()
  def render(template, _assigns) do
    %{ok: false, error: Phoenix.Controller.status_message_from_template(template)}
  end
end
