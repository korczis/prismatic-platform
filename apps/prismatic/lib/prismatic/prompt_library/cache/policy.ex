defmodule Prismatic.PromptLibrary.Cache.Policy do
  @moduledoc """
  Declarative cache policy for a Prompt Library execution (the mission's
  `CachePolicy` shape).

  This is a **data-shape module only** for Phase 5: it defines the struct,
  its type, and conservative defaults. Actual enforcement — wiring `mode`,
  `layer`, `scope`, `sensitive` and the stale-while-revalidate window into the
  execution engine — happens in a later integration step, not here.

  ## Fields

    * `:mode` — how the caller interacts with the cache:
      * `:bypass` — ignore the cache entirely (no read, no write).
      * `:read_write` — normal behaviour: read on hit, write on miss (default).
      * `:read_only` — read hits, but never write new entries.
      * `:write_only` — never read, always compute, but populate the cache.
      * `:refresh` — force a recompute and overwrite the cached entry.
    * `:layer` — which cache layer(s) the policy applies to:
      * `:render` — the deterministic render cache only.
      * `:response` — the execution/provider-response cache only.
      * `:all` — every applicable layer (default).
    * `:ttl_ms` — optional TTL override in milliseconds (`nil` = layer default).
    * `:scope` — cache-key isolation scope:
      * `:request` — per-request (default, most conservative).
      * `:tenant` — shared within a tenant.
      * `:platform` — shared platform-wide.
    * `:sensitive` — how to treat prompts carrying sensitive variables:
      * `:deny` — never cache sensitive prompts (default).
      * `:encrypted_only` — cache only when safe encrypted caching is available.
    * `:stale_while_revalidate_ms` — optional window (ms) during which a stale
      entry may be served while a refresh happens in the background
      (`nil` = disabled).
  """

  @type mode :: :bypass | :read_write | :read_only | :write_only | :refresh
  @type layer :: :render | :response | :all
  @type scope :: :request | :tenant | :platform
  @type sensitive :: :deny | :encrypted_only

  @type t :: %__MODULE__{
          mode: mode(),
          layer: layer(),
          ttl_ms: pos_integer() | nil,
          scope: scope(),
          sensitive: sensitive(),
          stale_while_revalidate_ms: pos_integer() | nil
        }

  defstruct mode: :read_write,
            layer: :all,
            ttl_ms: nil,
            scope: :request,
            sensitive: :deny,
            stale_while_revalidate_ms: nil

  @doc """
  Returns the conservative default policy: read-write caching, all layers,
  per-request scope, sensitive prompts denied.

  ## Examples

      iex> Prismatic.PromptLibrary.Cache.Policy.default().mode
      :read_write

      iex> Prismatic.PromptLibrary.Cache.Policy.default().sensitive
      :deny
  """
  @spec default() :: t()
  def default, do: %__MODULE__{}
end
