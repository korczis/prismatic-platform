defmodule Prismatic.AIBridge.ID do
  @moduledoc """
  UUID v4 generation for AI collaboration bus entities.

  Self-contained (depends only on `:crypto`) so the domain core has no external
  UUID dependency. Values are RFC 4122 version-4 lowercase strings.
  """

  @typedoc "An RFC 4122 version-4 UUID string."
  @type t :: <<_::288>>

  @doc """
  Generate a random UUID v4 string.

  ## Examples

      iex> id = Prismatic.AIBridge.ID.generate()
      iex> Prismatic.AIBridge.ID.valid?(id)
      true

      iex> String.length(Prismatic.AIBridge.ID.generate())
      36
  """
  @spec generate() :: t()
  def generate do
    <<u0::48, _::4, u1::12, _::2, u2::62>> = :crypto.strong_rand_bytes(16)

    <<a::32, b::16, c::16, d::16, e::48>> =
      <<u0::48, 4::4, u1::12, 2::2, u2::62>>

    :io_lib.format("~8.16.0b-~4.16.0b-~4.16.0b-~4.16.0b-~12.16.0b", [a, b, c, d, e])
    |> IO.iodata_to_binary()
  end

  @doc """
  Return `true` when `value` is a well-formed UUID v4 string.

  ## Examples

      iex> Prismatic.AIBridge.ID.valid?("not-a-uuid")
      false
  """
  @spec valid?(term()) :: boolean()
  def valid?(value) when is_binary(value) do
    Regex.match?(
      ~r/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/,
      value
    )
  end

  def valid?(_value), do: false
end
