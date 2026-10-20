defmodule PrismaticWeb.CzechRegistriesLiveCuzkTest do
  @moduledoc """
  The ČÚZK tab of `CzechRegistriesLive` (GitLab #2124).

    * The tab split the query on spaces and commas, used the first word as the
      street and the first longer word as the city, or `"Brno"` when there was
      none. An owner name such as `"Jan Novák"` was sent as street `"Jan"` in
      city `"Novák"`, and a query of separators only answered `{:ok, []}`:
      "0 found" for a search that was never sent. `cuzk_address/1` now accepts
      only `"street, city"` and the tab sends nothing for anything else.
    * For an address the tab called `CuzkClient.search_by_address/2`, which
      reads any 200 page with selectors never verified against a real result
      page, so an unread page was "0 found". The host answers every request
      with a bot-protection challenge, so `search_cuzk/1` now reports ČÚZK as
      not searched and sends nothing.
    * `format_error/1` showed ČÚZK's `:not_publicly_searchable` as "An
      unexpected error occurred". It now says the registry was not searched.
  """
  use ExUnit.Case, async: true

  alias PrismaticWeb.CzechRegistriesLive

  doctest CzechRegistriesLive

  describe "cuzk_address/1" do
    test "reads \"street, city\" as an address" do
      assert CzechRegistriesLive.cuzk_address("Katlářská 123, Brno") ==
               {:ok, {"Katlářská 123", "Brno"}}

      assert CzechRegistriesLive.cuzk_address("  Na Příkopě 1 ,  Praha 1 ") ==
               {:ok, {"Na Příkopě 1", "Praha 1"}}
    end

    test "an owner name is not an address and no city is assumed" do
      assert CzechRegistriesLive.cuzk_address("Jan Novák") == {:error, :address_required}
      assert CzechRegistriesLive.cuzk_address("Katlářská") == {:error, :address_required}
    end

    test "a query without content is invalid input, never an empty result" do
      for query <- ["", " ", ",", " , ", "Katlářská,", ", Brno"] do
        assert CzechRegistriesLive.cuzk_address(query) == {:error, :address_required},
               "query #{inspect(query)}"
      end
    end
  end

  describe "search_cuzk/1" do
    # CuzkClient.search_by_address/2 read any 200 page with unverified
    # selectors, so a page it could not read was "0 found".
    test "an address is reported as not searched, never as an empty result" do
      assert CzechRegistriesLive.search_cuzk("Katlářská 123, Brno") ==
               {:error, :not_publicly_searchable}
    end

    test "a query that is not an address asks for one" do
      assert CzechRegistriesLive.search_cuzk("Jan Novák") == {:error, :address_required}
      assert CzechRegistriesLive.search_cuzk(" , ") == {:error, :address_required}
    end
  end

  describe "the ČÚZK search message" do
    test "an address shows that ČÚZK was not searched, not a result list" do
      socket = %Phoenix.LiveView.Socket{
        assigns: %{__changed__: %{}, results: nil, error: nil, loading: true}
      }

      assert {:noreply, socket} =
               CzechRegistriesLive.handle_info(
                 {:perform_search, "cuzk", "Katlářská 123, Brno"},
                 socket
               )

      assert socket.assigns.error == CzechRegistriesLive.format_error(:not_publicly_searchable)
      assert socket.assigns.results == nil
      assert socket.assigns.loading == false
    end
  end

  describe "format_error/1" do
    test "ČÚZK's :not_publicly_searchable says the registry was not searched" do
      message = CzechRegistriesLive.format_error(:not_publicly_searchable)

      assert message =~ "ČÚZK was not searched"
      refute message == CzechRegistriesLive.format_error(:something_unexpected)
    end

    test "an invalid ČÚZK query says what to enter and that nothing was sent" do
      message = CzechRegistriesLive.format_error(:address_required)

      assert message =~ ~s("street, city")
      assert message =~ "no search was sent"
    end

    test "an unimplemented lookup says the registry was not checked" do
      assert CzechRegistriesLive.format_error(:not_implemented) =~ "not checked"
    end

    test "an unknown reason still falls back to the generic message" do
      assert CzechRegistriesLive.format_error(:something_unexpected) ==
               "An unexpected error occurred"
    end
  end
end
