defmodule Prismatic.OSINT.CzechProviders.ProviderSpecsCompleteTest do
  @moduledoc """
  Regression for GitLab #2124: ProviderSpecsComplete listed InfoSoud at
  `https://infosoud.justice.cz` as Tier 1 provider #10. That host answers
  `301` to an Angular application shell with no party-name search
  (`test/fixtures/infosoud/README.md`). The entry is removed, and the tier
  sizes are what the functions report, not a number written in the docs.
  """
  use ExUnit.Case, async: true

  alias Prismatic.OSINT.CzechProviders.ProviderSpecsComplete

  defp infosoud?(provider) do
    [Map.get(provider, :base_url), Map.get(provider, :api_endpoint)]
    |> Enum.any?(&(is_binary(&1) and String.contains?(&1, "infosoud.justice.cz")))
  end

  test "get_first_100_providers/0 lists no provider on infosoud.justice.cz" do
    providers = ProviderSpecsComplete.get_first_100_providers()

    # Positive control: the list is read, and its neighbouring court provider is in it.
    assert Enum.any?(providers, &(&1.id == "nsoud_cz"))
    refute Enum.any?(providers, &infosoud?/1)
    refute Enum.any?(providers, &(&1.id == "infosoud_justice_cz"))
  end

  test "get_tier/1 has no InfoSoud in Tier 1" do
    tier_1 = ProviderSpecsComplete.get_tier(1)

    assert Enum.any?(tier_1, &(&1.id == "ares_gov_cz"))
    refute Enum.any?(tier_1, &infosoud?/1)
  end

  test "get_provider_statistics/0 and validate_all_providers/0 count the lists as they are" do
    providers = ProviderSpecsComplete.get_first_100_providers()

    assert ProviderSpecsComplete.get_provider_statistics().total_count == length(providers)

    case ProviderSpecsComplete.validate_all_providers() do
      {:ok, summary} ->
        assert summary.total_providers == length(providers)
        assert summary.tier_1_count == length(ProviderSpecsComplete.get_tier(1))

      {:error, errors} ->
        flunk("provider specs do not validate: #{inspect(errors)}")
    end
  end
end
