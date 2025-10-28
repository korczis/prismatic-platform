defmodule Prismatic.Util.CSV do
  @moduledoc """
  CSV wrapper contract. Decide backend later.
  """

  @spec dump!(Enumerable.t()) :: iodata()
  def dump!(_rows) do
    raise "Util.CSV.dump!/1 NOT IMPLEMENTED"
  end

  @spec load!(iodata()) :: list(list(String.t()))
  def load!(_io) do
    raise "Util.CSV.load!/1 NOT IMPLEMENTED"
  end
end