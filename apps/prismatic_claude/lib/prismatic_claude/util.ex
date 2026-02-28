defmodule PrismaticClaude.Util do
  @moduledoc false
  @spec sha256(term()) :: term()
  def sha256(bin) when is_binary(bin) do
    :crypto.hash(:sha256, bin) |> Base.encode16(case: :lower)
  end

  # pragmatic fallback, dokud nebude uuid7 lib
  def uuid7, do: PrismaticClaude.UuidV4.uuid4()

  @spec slug(list()) :: term()
  def slug(s),
    do: s |> String.downcase() |> String.replace(~r/[^a-z0-9]+/u, "-") |> String.trim("-")
end
