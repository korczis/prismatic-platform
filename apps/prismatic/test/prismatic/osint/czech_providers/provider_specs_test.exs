defmodule Prismatic.OSINT.CzechProviders.ProviderSpecsTest do
  @moduledoc """
  Regression for GitLab #2124: ProviderSpecs carried InfoSoud at
  `https://infosoud.justice.cz` with the `:court_decisions` and `:case_search`
  capabilities. That host answers `301` to an Angular application shell with
  no party-name search (`test/fixtures/infosoud/README.md`), so
  `ProviderRegistry.execute_query/3` would route a court query to a page it
  cannot read. The entry is removed.
  """
  use ExUnit.Case, async: true

  alias Prismatic.OSINT.CzechProviders.ProviderSpecs

  defp infosoud?(provider) do
    [Map.get(provider, :base_url), Map.get(provider, :api_endpoint)]
    |> Enum.any?(&(is_binary(&1) and String.contains?(&1, "infosoud.justice.cz")))
  end

  test "get_all_providers/0 lists no provider on infosoud.justice.cz" do
    providers = ProviderSpecs.get_all_providers()

    # Positive control: the list is read, and its neighbouring court provider is in it.
    assert Enum.any?(providers, &(&1.id == "nsoud_cz"))
    refute Enum.any?(providers, &infosoud?/1)
    refute Enum.any?(providers, &(&1.id == "infosoud_justice_cz"))
  end

  test "get_providers_by_category/1 has no InfoSoud among the legal providers" do
    legal = ProviderSpecs.get_providers_by_category(:legal)

    assert Enum.any?(legal, &(&1.id == "nsoud_cz"))
    refute Enum.any?(legal, &infosoud?/1)
  end

  # InfoSoud was the provider of :court_decisions; a query for it must not be
  # routed to the dead host. Positive control: the Supreme Court's own
  # capability still finds its provider.
  test "get_providers_by_capability/1 routes no court query to infosoud.justice.cz" do
    refute Enum.any?(ProviderSpecs.get_providers_by_capability(:court_decisions), &infosoud?/1)
    refute Enum.any?(ProviderSpecs.get_providers_by_capability(:case_search), &infosoud?/1)

    assert Enum.any?(
             ProviderSpecs.get_providers_by_capability(:supreme_court_decisions),
             &(&1.id == "nsoud_cz")
           )
  end
end
