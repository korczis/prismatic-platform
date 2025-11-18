defmodule PrismaticWeb.NotImplementedLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="mx-auto max-w-3xl p-6">
      <h1 class="text-2xl font-semibold">Not implemented yet</h1>
      <p class="mt-2 text-slate-500">
        This section is a placeholder. Track it in backlog and wire it when ready.
      </p>
    </div>
    """
  end
end
