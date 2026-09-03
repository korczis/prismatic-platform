defmodule Prismatic.Registries.CuzkClienttest do
  @moduledoc """
  Regression coverage for the ČÚZK bot-protection honesty fix.

  `search_by_owner/1` (and, verified separately, `search_by_address/1` and
  every other function in this module, since they all share
  `nahlizenidokn.cuzk.cz`) used to follow the site's redirect
  (`redirect: true`) straight into a Radware Bot Manager CAPTCHA challenge
  page and hand back whatever that page's status/body implied -- typically
  something that looks like a normal empty/not-found result. That silently
  hides "we never actually reached ČÚZK" behind "no properties found",
  which is exactly the kind of misleading due-diligence result this fix
  exists to eliminate. `make_request/2` now disables auto-redirect,
  inspects the `Location` header itself, and returns
  `{:error, :not_publicly_searchable}` when it points at the bot-protection
  vendor host.

  These tests hit the real nahlizenidokn.cuzk.cz host and are tagged
  `:live_network`, excluded from the default `mix test` run. Run
  explicitly with:

      mix test test/prismatic/registries/cuzk_client_test.exs --include live_network
  """

  use ExUnit.Case, async: true
  doctest Prismatic.Registries.CuzkClient

  alias Prismatic.Registries.CuzkClient

  describe "bot-protection honesty (regression)" do
    @tag :live_network
    test "search_by_owner/1 reports :not_publicly_searchable instead of a misleading empty/not-found result" do
      assert {:error, :not_publicly_searchable} = CuzkClient.search_by_owner("Jan Novák")
    end

    @tag :live_network
    test "search_by_address/1 hits the same bot-protection gate and is equally honest about it" do
      assert {:error, :not_publicly_searchable} =
               CuzkClient.search_by_address("Katlářská", "Brno")
    end
  end
end
