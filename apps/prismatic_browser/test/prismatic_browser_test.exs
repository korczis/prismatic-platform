defmodule PrismaticBrowserTest do
  @moduledoc """
  Regression for GitLab #2124: `PrismaticBrowser.search_legal_proceedings/1`
  wrapped the InfoSoud stub through the browser pool as `{:ok, {:ok, []}}`:
  "no court proceedings" for a source never read. It now answers
  `{:error, :not_implemented}` itself and takes no browser session, so this
  test needs no browser. The other facade functions drive a pooled browser
  against live registries and are not covered here.
  """
  use ExUnit.Case, async: true

  doctest PrismaticBrowser, only: [search_legal_proceedings: 1]

  # Through the pool the answer was wrapped, `{:ok, inner}`, so a caller
  # matching `{:ok, proceedings}` read the stub's `{:ok, []}` as success.
  test "search_legal_proceedings/1 answers the error itself, not wrapped by the pool" do
    assert PrismaticBrowser.search_legal_proceedings(ico: "06853919") ==
             {:error, :not_implemented}

    assert PrismaticBrowser.search_legal_proceedings(first_name: "Jan", last_name: "Novák") ==
             {:error, :not_implemented}
  end
end
