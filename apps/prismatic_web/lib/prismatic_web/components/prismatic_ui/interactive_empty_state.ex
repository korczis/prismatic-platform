# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Pure function component
defmodule PrismaticWeb.Components.PrismaticUI.InteractiveEmptyState do
  @moduledoc """
  Informative empty state explaining *why* a widget is empty and *what*
  needs to happen to fill it.

  Renders:
    * the missing source reason
    * the adapter module expected
    * the contract the adapter must satisfy
    * the next implementation hook (CTA-style text)
  """
  use Phoenix.Component

  attr :reason, :string, required: true
  attr :expected_adapter, :string, default: nil
  attr :required_contract, :string, default: nil
  attr :next_hook, :string, default: nil
  attr :class, :string, default: nil
  attr :rest, :global

  @doc "Renders an actionable empty state."
  def interactive_empty_state(assigns) do
    ~H"""
    <div
      data-prismatic-empty-state
      class={[
        "flex h-full flex-col gap-3 rounded-xl border border-dashed border-slate-800/80 bg-slate-950/40 p-4",
        @class
      ]}
      {@rest}
    >
      <div class="flex items-center gap-2">
        <span class="inline-flex h-1.5 w-1.5 rounded-full bg-amber-400" />
        <span class="text-[10px] font-mono uppercase tracking-[0.22em] text-amber-300">
          no signal · adapter required
        </span>
      </div>
      <p class="text-sm text-slate-300">{@reason}</p>

      <dl class="grid grid-cols-1 gap-2 sm:grid-cols-2 text-[11px] font-mono">
        <div :if={@expected_adapter} class="flex flex-col gap-0.5">
          <dt class="text-slate-500 uppercase tracking-[0.18em]">expected adapter</dt>
          <dd class="text-cyan-300 break-words">{@expected_adapter}</dd>
        </div>
        <div :if={@required_contract} class="flex flex-col gap-0.5">
          <dt class="text-slate-500 uppercase tracking-[0.18em]">required contract</dt>
          <dd class="text-violet-300 break-words">{@required_contract}</dd>
        </div>
      </dl>

      <p :if={@next_hook} class="rounded-md border border-amber-500/30 bg-amber-500/5 p-2 text-[11px] text-amber-200">
        next · {@next_hook}
      </p>
    </div>
    """
  end
end
