defmodule PrismaticCer.VettingLookupShapesTest do
  @moduledoc """
  `Vetting.sources_not_checked/2` judges the unreliable-payer and Commercial Register lookups
  by the shape their producers return (GitLab #2105). A success shape it did not expect would
  make every vetting review required with `compliant: false`; an error shape it did not expect
  would read an unread register as clean. These tests feed it what the real producers return,
  offline:

  - `TaxAuthority.check_unreliable_payer/2` runs unmodified against a register list primed in
    `:cer_cache` (the cache it reads before any download); its answer goes through
    `Vetting.tax_compliance_from_result/1`, the mapping the `:tax_compliance` lookup uses.
  - `CommercialRegister.get_details/2` answers a subjektId from its ETS cache (`:or_cache`); the
    `:commercial_register` lookup value is that answer unchanged.

  `async: false`: both caches are shared named tables.
  """
  use ExUnit.Case, async: false

  alias PrismaticCer.{Cache, TaxAuthority, Vetting}
  alias PrismaticOsintSources.Adapters.Czech.CommercialRegister

  @listed_ico "27074358"
  @clean_ico "25596641"
  @list_key "unreliable_payer_list"

  # Every lookup answered clean, in the shapes the lookups produce.
  defp clean_vetting_data(overrides) do
    Map.merge(
      %{
        insolvency: %{has_insolvency: false, proceedings: []},
        legal_status: %{active: true, in_liquidation: false},
        company_info: %{legal_form: %{code: "112", name: "Společnost s ručením omezeným"}},
        court_cases: Vetting.court_cases_from_result({:ok, []}),
        executions: Vetting.executions_from_result({:ok, []}),
        commercial_register: {:ok, %{company_id: "1", company_name: "Test s.r.o."}},
        sanctions: %{
          has_sanctions_hit: false,
          confidence: :none,
          requires_review: false,
          errors: []
        },
        tax_compliance: %{is_unreliable_payer: false, status: :not_listed},
        # The score-only lookups answered too (#2120: an absent one is not checked).
        beneficial_owners: %{verified: true, owners: []},
        financial_health: %{capital_adequate: true},
        subsidiaries: %{subsidiaries: [], total: 0},
        # An s.r.o.: UboIntelligence answers without consulting Hlídač státu (#2120).
        ubo_intelligence: {:ok, %{intelligence_available: false, hlidac_statu_consulted: false}}
      },
      overrides
    )
  end

  describe "unreliable-payer register: real TaxAuthority answers" do
    setup do
      per_ico_keys = Enum.map([@listed_ico, @clean_ico], &"unreliable_payer:#{&1}")
      previous_list = Cache.get(:cer_cache, @list_key)

      Enum.each(per_ico_keys, &Cache.delete(:cer_cache, &1))

      Cache.put(:cer_cache, @list_key, [
        %{ico: @listed_ico, listing_date: ~D[2024-01-02], reason_code: "R1"}
      ])

      on_exit(fn ->
        Enum.each(per_ico_keys, &Cache.delete(:cer_cache, &1))

        case previous_list do
          {:ok, list} -> Cache.put(:cer_cache, @list_key, list)
          :miss -> Cache.delete(:cer_cache, @list_key)
        end
      end)
    end

    test "a read register, listed or not, is checked and carries no :error key" do
      for {ico, status, factor} <- [{@clean_ico, :not_listed, 0.0}, {@listed_ico, :listed, 0.8}] do
        answer = TaxAuthority.check_unreliable_payer(ico)
        assert {:ok, %{status: ^status}} = answer

        tax = Vetting.tax_compliance_from_result(answer)
        refute Map.has_key?(tax, :error)

        data = clean_vetting_data(%{tax_compliance: tax})
        assert Vetting.sources_not_checked(data, :comprehensive) == []

        assert {:ok, risk} = Vetting.calculate_risk(data, :comprehensive)
        assert risk.sources_not_checked == []
        assert risk.factors.tax_compliance == factor
      end
    end

    test "error: nil on a read register is not a failure" do
      tax =
        @clean_ico
        |> TaxAuthority.check_unreliable_payer()
        |> Vetting.tax_compliance_from_result()
        |> Map.put(:error, nil)

      data = clean_vetting_data(%{tax_compliance: tax})

      assert Vetting.sources_not_checked(data, :comprehensive) == []
      assert {:ok, %{compliant: true}} = Vetting.calculate_risk(data, :comprehensive)
    end

    test "a failed lookup is not checked, whatever its reason, even nil" do
      assert {:error, :invalid_ico} = answer = TaxAuthority.check_unreliable_payer("not-an-ico")

      for result <- [answer, {:error, nil}] do
        data = clean_vetting_data(%{tax_compliance: Vetting.tax_compliance_from_result(result)})

        assert Vetting.sources_not_checked(data, :comprehensive) == [
                 :tax_authority_unreliable_payer
               ]

        assert {:ok, %{compliant: false, review_required: true}} =
                 Vetting.calculate_risk(data, :comprehensive)
      end
    end
  end

  describe "Commercial Register: real get_details answers" do
    setup do
      :ok = CommercialRegister.init()
      subjekt_id = "TEST-2105-#{System.unique_integer([:positive])}"
      cache_key = "detail:#{subjekt_id}"

      # The keys `CommercialRegister` parses a detail page into.
      details = %{
        company_id: subjekt_id,
        company_name: "Testovaci Spolecnost s.r.o.",
        ico: "12345678",
        dic: nil,
        legal_form: "Společnost s ručením omezeným",
        registration_date: ~D[2001-02-03],
        registration_court: "Městský soud v Praze",
        registered_office: "Praha 1",
        business_activities: "Not specified",
        share_capital: nil,
        statutory_body: %{executives: []},
        shareholders: [],
        other_facts: [],
        status: "active",
        fetched_at: DateTime.utc_now() |> DateTime.truncate(:second),
        source_url: "https://or.justice.cz/ias/ui/rejstrik-firma.vysledky?subjektId=#{subjekt_id}"
      }

      :ets.insert(:or_cache, {cache_key, details, System.monotonic_time(:millisecond)})

      on_exit(fn ->
        if :ets.whereis(:or_cache) != :undefined, do: :ets.delete(:or_cache, cache_key)
      end)

      %{subjekt_id: subjekt_id}
    end

    test "a read register is checked", %{subjekt_id: subjekt_id} do
      answer = CommercialRegister.get_details(subjekt_id)
      assert {:ok, %{company_id: ^subjekt_id}} = answer

      data = clean_vetting_data(%{commercial_register: answer})

      assert Vetting.sources_not_checked(data, :comprehensive) == []
      assert {:ok, %{compliant: true}} = Vetting.calculate_risk(data, :comprehensive)
    end

    test "a failed lookup is not checked" do
      assert {:error, :invalid_source_id} = answer = CommercialRegister.get_details("")

      data = clean_vetting_data(%{commercial_register: answer})

      assert Vetting.sources_not_checked(data, :comprehensive) == [:commercial_register]
      assert {:ok, %{compliant: false}} = Vetting.calculate_risk(data, :comprehensive)
    end

    # The lookup cannot return these; if it ever did, they must not read as a checked register.
    test "an answer that is not {:ok, details} is not checked", %{subjekt_id: subjekt_id} do
      {:ok, details} = CommercialRegister.get_details(subjekt_id)

      for value <- [{:ok, nil}, details] do
        data = clean_vetting_data(%{commercial_register: value})
        assert Vetting.sources_not_checked(data, :comprehensive) == [:commercial_register]
      end
    end
  end
end
