defmodule Prismatic.Dev.Cache.Trust do
  @moduledoc """
  Validation trust levels shared by artifact manifests and result records.

  Ordering (weakest first):

      LOCAL_UNVERIFIED < LOCAL_VALIDATED < CI_VALIDATED < MAIN_BASELINE < RELEASE_VALIDATED

  A record satisfies a requirement when its level ranks at or above it.
  """

  @levels ~w(LOCAL_UNVERIFIED LOCAL_VALIDATED CI_VALIDATED MAIN_BASELINE RELEASE_VALIDATED)
  @ranks @levels |> Enum.with_index() |> Map.new()

  @typedoc "A validation trust level."
  @type level :: String.t()

  @doc "All levels, weakest first."
  @spec levels() :: [level()]
  def levels, do: @levels

  @doc """
  Whether `level` is a known trust level.

  ## Examples

      iex> Prismatic.Dev.Cache.Trust.valid?("CI_VALIDATED")
      true
      iex> Prismatic.Dev.Cache.Trust.valid?("TRUST_ME")
      false
  """
  @spec valid?(term()) :: boolean()
  def valid?(level), do: Map.has_key?(@ranks, level)

  @doc """
  Numeric rank of a level (0 = weakest); unknown levels rank below everything.

  ## Examples

      iex> Prismatic.Dev.Cache.Trust.rank("MAIN_BASELINE")
      3
      iex> Prismatic.Dev.Cache.Trust.rank("bogus")
      -1
  """
  @spec rank(term()) :: integer()
  def rank(level), do: Map.get(@ranks, level, -1)

  @doc """
  Whether `actual` ranks at or above `required`. Unknown levels never satisfy.

  ## Examples

      iex> Prismatic.Dev.Cache.Trust.satisfies?("CI_VALIDATED", "LOCAL_VALIDATED")
      true
      iex> Prismatic.Dev.Cache.Trust.satisfies?("LOCAL_VALIDATED", "CI_VALIDATED")
      false
  """
  @spec satisfies?(term(), term()) :: boolean()
  def satisfies?(actual, required) do
    valid?(actual) and valid?(required) and rank(actual) >= rank(required)
  end
end
