defmodule PrismaticOsintCzechLegalTest do
  @moduledoc """
  The root module's tests (GitLab #2123). The old test called `PrismaticOsintCzechLegal.hello/0`,
  which does not exist, and the doctests of `lookup_ico/1` asked ARES over the network and
  compared its answer with `"..."` placeholders, so all four failed on every run. Those
  examples are plain code now; the doctest of `source_urls/1` runs offline.
  """
  use ExUnit.Case, async: true

  doctest PrismaticOsintCzechLegal

  test "source_urls/1 links every source to the IČO" do
    urls = PrismaticOsintCzechLegal.source_urls("27074358")

    assert Map.keys(urls) |> Enum.sort() == [:ares, :firmy, :justice, :podnikatel]
    assert Enum.all?(Map.values(urls), &String.contains?(&1, "27074358"))
  end
end
