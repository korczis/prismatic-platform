defmodule PrismaticClaude.UuidV4 do
  @moduledoc """
  Simple UUID v4 generation for Prismatic organism.

  Renamed from `UUID` to avoid collision with `elixir_uuid` dependency.
  """

  import Bitwise

  @doc """
  Generates a UUID v4 string.
  """
  @spec uuid4() :: term()
  def uuid4 do
    <<a::32, b::16, c::16, d::16, e::48>> = :crypto.strong_rand_bytes(16)

    # Set version (4) and variant bits
    c = (c &&& 0x0FFF) ||| 0x4000
    d = (d &&& 0x3FFF) ||| 0x8000

    <<a::32, b::16, c::16, d::16, e::48>>
    |> uuid_to_string()
  end

  defp uuid_to_string(<<a::32, b::16, c::16, d::16, e::48>>) do
    :io_lib.format("~8.16.0b-~4.16.0b-~4.16.0b-~4.16.0b-~12.16.0b", [a, b, c, d, e])
    |> :erlang.list_to_binary()
  end
end
