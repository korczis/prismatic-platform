defmodule PrismaticBrowser.Sources.InfoSoudCzTest do
  @moduledoc """
  Regression for GitLab #2124: `InfoSoudCz.search_proceedings/2` was a stub that
  returned `{:ok, []}` without opening a page, and
  `PrismaticBrowser.search_legal_proceedings/1` wrapped it as `{:ok, {:ok, []}}`
  through the browser pool: "no court proceedings" for a source never read.
  Both now answer `{:error, :not_implemented}`; the facade's test is
  `PrismaticBrowserTest`. No browser is needed.
  """
  use ExUnit.Case, async: true

  alias PrismaticBrowser.Sources.InfoSoudCz

  doctest InfoSoudCz

  test "a person search is :not_implemented, never an empty list" do
    opts = [first_name: "Jan", last_name: "Novák", dob: "1980-01-01"]

    assert InfoSoudCz.search_proceedings(nil, opts) == {:error, :not_implemented}
  end
end
