defmodule PrismaticBrowser.Sources.InfoSoudCz do
  @moduledoc """
  InfoSoud (Czech court proceedings) browser automation: **not implemented**.

  `search_proceedings/2` returns `{:error, :not_implemented}` and opens no page.

  It used to be a stub that returned `{:ok, []}` for every query, "no court
  proceedings" from a source it never opened (GitLab #2124), and it named
  `https://infosoud.justice.cz`, which answers `301` to
  `https://infosoud.gov.cz/InfoSoud` (captured 2026-10-18,
  `apps/prismatic/test/fixtures/infosoud/README.md`). That host is an Angular
  application that looks a proceeding up by **court plus case number**
  (spisová značka); it has no search by person or company, which is what the
  options of this function ask for.

  `{:error, :not_implemented}` is a source failure, not a clean result: callers
  must report court proceedings as not checked.
  """

  @doc """
  Legal proceedings of a person or company. Not implemented.

      iex> PrismaticBrowser.Sources.InfoSoudCz.search_proceedings(nil, ico: "06853919")
      {:error, :not_implemented}
  """
  @spec search_proceedings(term(), keyword()) :: {:error, :not_implemented}
  def search_proceedings(_session, opts) when is_list(opts) do
    # Nothing is logged: the options often carry a person's name and date of
    # birth, and the answer itself says the source was not checked.
    {:error, :not_implemented}
  end
end
