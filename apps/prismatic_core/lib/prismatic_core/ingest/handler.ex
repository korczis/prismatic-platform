defmodule PrismaticCore.Ingest.Handler do
  @moduledoc """
  Behaviour implemented by each leg of the unified data triad fan-out.

  Three handlers fan out from a single envelope:
    * Postgres (ground truth) — mandatory, hard-fails the fan-out.
    * Kuzu (graph relations)  — optional, may return `:degraded` when the backend is down.
    * Meilisearch (retrieval) — optional, soft-fails to keep the write path fast.

  Handlers are synchronous and must be idempotent: `PrismaticCore.Ingest.Fanout` may retry
  them, and envelope IDs are deterministic per domain record.

  The behaviour carries a `criticality/0` callback so `Fanout` knows whether a non-`:ok`
  result from this handler should halt the fan-out (`:hard`) or be logged and continued
  (`:soft`).
  """

  alias PrismaticCore.Ingest.Envelope

  @type result :: :ok | :degraded | {:error, term()}
  @type criticality :: :hard | :soft

  @callback handle(Envelope.t()) :: result()
  @callback criticality() :: criticality()
  @callback name() :: atom()
end
