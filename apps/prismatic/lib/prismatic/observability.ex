defmodule Prismatic.Observability do
  @moduledoc """
  Top-level entrypoint for the Prismatic Platform observability stack.

  Thin facade — see:

    * `Prismatic.Observability.Formatter` — Logger formatter
    * `Prismatic.Observability.Metadata` — async-safe propagation
    * `Prismatic.Observability.Defaults` — canonical metadata key list
    * `Prismatic.Observability.LogEvent` — persisted event schema
    * `Prismatic.Observability.Writer` — Postgres + PubSub sink
    * `Prismatic.Observability.FileSink` — dev filesystem multiplex
    * `Prismatic.Observability.LoggerHandler` — `:logger` bridge
    * `Prismatic.Observability.AutohealBridge` — query API for autoheal
  """

  defdelegate format(level, message, timestamp, metadata),
    to: Prismatic.Observability.Formatter

  defdelegate default_metadata, to: Prismatic.Observability.Defaults, as: :metadata_keys
  defdelegate with_metadata(extra, fun), to: Prismatic.Observability.Metadata
  defdelegate task_async(fun), to: Prismatic.Observability.Metadata
end
