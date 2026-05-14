defmodule PrismaticIssueIntel.Application do
  @moduledoc """
  IINTEL application supervisor.

  ## 🇨🇿 Shrnutí

  Spouští `EtsOwner` jako stabilního vlastníka ETS tabulek pro
  Phase-5 feedback/pattern-history modul. Bez něj by tabulky patřily
  ad-hoc volajícímu procesu a po jeho pádu by tiše zanikly.

  ## English (technical body)

  Single child: `PrismaticIssueIntel.EtsOwner` — a permanent GenServer
  that creates and owns the `:iintel_feedback` and `:iintel_pattern_history`
  ETS tables on boot. Restart strategy is `:one_for_one`; the owner
  re-creates lost tables on restart.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      PrismaticIssueIntel.EtsOwner
    ]

    opts = [strategy: :one_for_one, name: PrismaticIssueIntel.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
