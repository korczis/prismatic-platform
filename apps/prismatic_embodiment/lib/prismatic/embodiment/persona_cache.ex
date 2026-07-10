defmodule PrismaticEmbodiment.PersonaCache do
  @moduledoc """
  ETS hot cache layer for persona signatures.

  Provides sub-millisecond lookups via named ETS table with automatic TTL expiration.
  """

  @table :prismatic_embodiment_persona_cache
  @default_ttl_ms 60_000

  @type avatar_id :: integer()
  @type ttl_ms :: pos_integer()

  @spec get(avatar_id()) :: {:ok, PrismaticEmbodiment.PersonaSignature.t()} | :miss
  def get(avatar_id) do
    case :ets.lookup(@table, avatar_id) do
      [{^avatar_id, sig, :infinity}] ->
        {:ok, sig}

      [{^avatar_id, sig, expires_at}] when is_integer(expires_at) ->
        if System.monotonic_time(:millisecond) < expires_at do
          {:ok, sig}
        else
          :ets.delete(@table, avatar_id)
          :miss
        end

      [] ->
        :miss
    end
  end

  @spec put(avatar_id(), PrismaticEmbodiment.PersonaSignature.t(), ttl_ms() | :infinity) :: :ok
  def put(avatar_id, sig, ttl_ms \\ @default_ttl_ms) do
    expires_at =
      if ttl_ms == :infinity do
        :infinity
      else
        System.monotonic_time(:millisecond) + ttl_ms
      end

    :ets.insert(@table, {avatar_id, sig, expires_at})
    :ok
  end

  @spec invalidate(avatar_id()) :: :ok
  def invalidate(avatar_id) do
    :ets.delete(@table, avatar_id)
    :ok
  end

  @spec clear_expired() :: integer()
  def clear_expired do
    now = System.monotonic_time(:millisecond)
    pattern = {:"$1", :"$2", :"$3"}
    guards = [{:<, :"$3", {:const, now}}, {:"=/=", :"$3", {:const, :infinity}}]
    :ets.select_delete(@table, [{pattern, guards, [true]}])
  end
end
