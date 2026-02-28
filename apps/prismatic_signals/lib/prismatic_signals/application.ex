defmodule PrismaticSignals.Application do
  @moduledoc """
  OTP Application for Prismatic Signals - Real-time Signal Ingestion and DWT Integration.

  Provides real-time time-series signal ingestion, sliding window management,
  and integration bridge to the existing DWT/weak signals infrastructure in
  PrismaticBifurcation.

  ## Architecture

  ```
  [ External signal sources ]
              |
              v
  [ PrismaticSignals.ingest/4 ]
              |
              v
  [ StreamWorker (sliding window per context) ]
              |
              v
  [ Feature extraction + DWT bridge ]
              |
              v
  [ PrismaticBifurcation.Wavelet.WeakSignals ]
              |
              v
  [ Decision Integrity Layer ]
  ```

  ## Supervision Tree

  - Registry for context workers
  - Dynamic Supervisor for StreamWorkers
  - Metrics collector (optional)
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Registry for context-based workers
      {Registry, keys: :unique, name: PrismaticSignals.ContextRegistry},

      # Dynamic supervisor for stream workers
      {DynamicSupervisor,
       name: PrismaticSignals.StreamSupervisor,
       strategy: :one_for_one,
       max_children: 1000},

      # Metrics collector
      PrismaticSignals.MetricsCollector,

      # Task supervisor for async operations
      {Task.Supervisor, name: PrismaticSignals.TaskSupervisor}
    ]

    opts = [strategy: :one_for_one, name: PrismaticSignals.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
