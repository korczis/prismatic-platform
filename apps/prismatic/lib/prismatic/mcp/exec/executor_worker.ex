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

  alias Prismatic.Prompts.PromptQueue
  alias Prismatic.LLM.Client, as: LLMClient

  @type worker_id :: String.t()

  @type state :: %{
          worker_id: worker_id(),
          poll_interval: pos_integer(),
          max_retries: pos_integer(),
          running: boolean()
        }

  @default_poll_interval 1000
  @default_max_retries 3

  # Tento soubor bude postupně rozšiřován
end
