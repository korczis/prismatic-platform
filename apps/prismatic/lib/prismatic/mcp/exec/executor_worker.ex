defmodule Prismatic.MCP.Exec.ExecutorWorker do
  @moduledoc """
  GenServer pro zpracování durable prompt queue.

  Zodpovědnosti:
  - Polling durable queue pro nové položky
  - Vykonání LLM požadavků přes klienty
  - Aktualizace stavu v queue (succeeded/failed)
  - Integrace s Blackboard pro tracking

  ## Konfigurace

      config :prismatic, :executor_worker,
        poll_interval_ms: 1000,
        max_retries: 3
  """

  use GenServer
  require Logger

  @vsn "1.0.0"

  # Tento soubor bude postupně rozšiřován
end
