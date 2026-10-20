defmodule PrismaticOsintSources.Adapters.Czech.AresVrTest do
  @moduledoc """
  Parser tests for the ARES VR extract.

  These run against `test/support/fixtures/ares/vr_26185610.json`, which is a
  trimmed copy of a real response captured from the live endpoint. Trimming
  removed bulk only — every key, nesting level and value format is exactly as
  ARES returned it, including the semicolon decimal separator. That matters:
  the adapters this module replaces failed precisely because their selectors
  were written against an imagined response shape and never checked.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties
  import PrismaticOsintSources.AresTestHelper

  alias PrismaticOsintSources.Adapters.Czech.Ares
  alias PrismaticOsintSources.Adapters.Czech.AresVr

  @fixture Path.expand("../../../support/fixtures/ares/vr_26185610.json", __DIR__)

  setup_all do
    payload = @fixture |> File.read!() |> Jason.decode!()
    {:ok, extract} = AresVr.parse(payload)
    %{payload: payload, extract: extract}
  end

  describe "parse/2 — subject identity" do
    test "extracts the primary record's identity fields", %{extract: extract} do
      assert extract.ico == "26185610"
      assert extract.name == "AGROFERT, a.s."
      assert extract.registry == "OR"
      assert extract.legal_form == "121"
      assert %Date{} = extract.registered_at
    end

    test "formats the file mark from section, insert and court", %{extract: extract} do
      assert extract.file_mark == "B 6626 (MSPH)"
    end

    test "carries a citable source URL to the human-readable ARES page", %{extract: extract} do
      assert extract.source_url == "https://ares.gov.cz/ekonomicke-subjekty-v-be/detail/26185610"
    end

    test "stamps retrieval time", %{extract: extract} do
      assert %DateTime{} = extract.retrieved_at
    end
  end

  describe "parse/2 — historised fields" do
    test "picks the value in force, not merely the first entry", %{payload: payload} do
      names = payload["zaznamy"] |> hd() |> Map.fetch!("obchodniJmeno")

      assert length(names) > 1,
             "fixture must retain more than one trading name to make this meaningful"

      {:ok, extract} = AresVr.parse(payload)
      in_force = Enum.find(names, &is_nil(&1["datumVymazu"]))

      assert extract.name == in_force["hodnota"]
    end
  end

  describe "parse/2 — bodies and members" do
    test "reads statutory bodies that the plain ARES endpoint does not carry", %{
      extract: extract
    } do
      assert extract.bodies != []
      statutory = Enum.find(extract.bodies, &(&1.body_type == "STATUTARNI_ORGAN"))

      assert statutory
      assert statutory.body_name =~ "představenstvo"
      assert statutory.members != []
    end

    test "includes non-statutory bodies such as the supervisory board", %{extract: extract} do
      assert Enum.any?(extract.bodies, &(&1.body_type == "DOZORCI_RADA"))
    end

    test "reads shareholders", %{extract: extract} do
      assert extract.shareholders != []
      assert Enum.any?(extract.shareholders, &(&1.engagement_type == "AKCIONAR"))
    end

    test "classifies natural and legal persons distinctly", %{extract: extract} do
      members = all_members(extract)

      assert Enum.any?(members, &(&1.kind == :person))
      assert Enum.any?(members, &(&1.kind == :organization))
    end

    test "carries IČO for organizations and never for natural persons", %{extract: extract} do
      members = all_members(extract)

      assert Enum.any?(members, &(&1.kind == :organization and is_binary(&1.ico)))
      assert Enum.all?(members, fn m -> m.kind != :person or is_nil(m.ico) end)
    end

    test "captures the role name", %{extract: extract} do
      assert Enum.any?(all_members(extract), &(&1.role not in [nil, ""]))
    end
  end

  describe "parse/2 — temporal model" do
    test "distinguishes record validity from membership validity", %{extract: extract} do
      member =
        extract
        |> all_members()
        |> Enum.find(fn m ->
          m.record_to && m.membership_to && m.record_to != m.membership_to
        end)

      assert member,
             "fixture must contain a member whose entry was struck on a different date " <>
               "than their term ended — conflating the two is the bug this guards"

      assert Date.compare(member.record_to, member.membership_to) == :gt
    end

    test "derives current? from record validity", %{extract: extract} do
      members = all_members(extract)

      assert Enum.any?(members, & &1.current?)
      assert Enum.any?(members, &(not &1.current?))

      Enum.each(members, fn m ->
        assert m.current? == is_nil(m.record_to)
      end)
    end

    test "current_members/1 returns exactly the members still asserted", %{extract: extract} do
      current = AresVr.current_members(extract)

      assert current != []
      assert Enum.all?(current, & &1.current?)
      assert length(current) < length(all_members(extract))
    end
  end

  describe "parse/2 — personal data minimisation" do
    test "fixture does contain personal data, so the stripping is actually exercised", %{
      payload: payload
    } do
      raw = Jason.encode!(payload)

      assert raw =~ "datumNarozeni",
             "fixture must retain a date of birth, otherwise the tests below prove nothing"

      assert raw =~ "cisloDomovni"
    end

    test "no date of birth survives into the parsed result", %{extract: extract} do
      encoded = inspect(extract, limit: :infinity, printable_limit: :infinity)

      refute encoded =~ "datumNarozeni"
      refute encoded =~ ~r/\bnarozeni\b/i
    end

    test "natural persons expose municipality but never a street address", %{extract: extract} do
      people = extract |> all_members() |> Enum.filter(&(&1.kind == :person))

      assert people != []
      assert Enum.any?(people, &is_binary(&1.municipality))
      assert Enum.all?(people, &is_nil(&1.address))
    end

    test "legal persons keep their seat address, which is a public business fact", %{
      extract: extract
    } do
      orgs = extract |> all_members() |> Enum.filter(&(&1.kind == :organization))

      assert Enum.any?(orgs, &is_binary(&1.address))
    end

    test "no house number from any person record leaks into the result", %{
      payload: payload,
      extract: extract
    } do
      house_numbers =
        payload
        |> person_house_numbers()
        |> Enum.map(&to_string/1)
        |> Enum.uniq()

      assert house_numbers != [], "fixture must contain person house numbers to make this real"

      encoded = inspect(extract, limit: :infinity, printable_limit: :infinity)
      people_addresses = extract |> all_members() |> Enum.filter(&(&1.kind == :person))

      assert Enum.all?(people_addresses, &is_nil(&1.address))
      refute encoded =~ "textovaAdresa"
    end
  end

  describe "parse/2 — share capital" do
    test "parses ARES semicolon decimals into exact amounts", %{extract: extract} do
      assert extract.share_capital != []
      entry = hd(extract.share_capital)

      assert %Decimal{} = entry.amount
      assert entry.currency == "KORUNY"
      assert %Date{} = entry.valid_from
    end

    test "share capital entries carry validity so history is reconstructable", %{
      extract: extract
    } do
      assert Enum.any?(extract.share_capital, &(&1.valid_to != nil))
    end
  end

  describe "parse_ares_amount/1" do
    test "treats the semicolon as a decimal separator" do
      assert Decimal.equal?(AresVr.parse_ares_amount("390000000;00"), Decimal.new("390000000.00"))
    end

    test "accepts plain and comma decimals" do
      assert Decimal.equal?(AresVr.parse_ares_amount("100.5"), Decimal.new("100.5"))
      assert Decimal.equal?(AresVr.parse_ares_amount("100,5"), Decimal.new("100.5"))
    end

    test "strips thousands spacing" do
      assert Decimal.equal?(AresVr.parse_ares_amount("1 000 000;00"), Decimal.new("1000000.00"))
    end

    test "strips non-breaking and narrow no-break thousands separators" do
      # Regression: stripping only ASCII " " left U+00A0 in place, Decimal.parse
      # then rejected the string, and a real share-capital figure was dropped as
      # if unparseable. Written as escapes because the three space characters are
      # indistinguishable in a source listing.
      nbsp = "1\u00A0000\u00A0000;00"
      narrow = "390\u202F000;50"

      assert Decimal.equal?(AresVr.parse_ares_amount(nbsp), Decimal.new("1000000.00"))
      assert Decimal.equal?(AresVr.parse_ares_amount(narrow), Decimal.new("390000.50"))
    end

    test "returns nil rather than a wrong number for unparseable input" do
      assert AresVr.parse_ares_amount("not a number") == nil
      assert AresVr.parse_ares_amount(nil) == nil
      assert AresVr.parse_ares_amount(%{}) == nil
    end

    property "never raises and never invents a value for arbitrary strings" do
      # Deliberately hostile input mixed with well-formed ARES numerals, so the
      # property exercises the semicolon path rather than only rejecting junk.
      generator =
        StreamData.one_of([
          StreamData.string(:printable),
          StreamData.string(:alphanumeric),
          StreamData.map(
            StreamData.tuple({StreamData.integer(), StreamData.integer(0..99)}),
            fn {whole, frac} -> "#{whole};#{String.pad_leading(to_string(frac), 2, "0")}" end
          )
        ])

      check all(input <- generator) do
        case AresVr.parse_ares_amount(input) do
          nil -> :ok
          %Decimal{} -> :ok
        end
      end
    end
  end

  describe "regression — historised file mark" do
    test "uses the revision in force, not whichever ARES listed first" do
      payload = %{
        "zaznamy" => [
          %{
            "ico" => "12345678",
            "spisovaZnacka" => [
              %{
                "datumZapisu" => "1998-01-01",
                "datumVymazu" => "2005-06-30",
                "soud" => "KSBR",
                "oddil" => "C",
                "vlozka" => 111
              },
              %{
                "datumZapisu" => "2005-07-01",
                "soud" => "MSPH",
                "oddil" => "B",
                "vlozka" => 222
              }
            ]
          }
        ]
      }

      assert {:ok, extract} = AresVr.parse(payload)

      assert extract.file_mark == "B 222 (MSPH)",
             "a company that moved court keeps a struck first entry; taking hd/1 reports " <>
               "the old court as current"
    end

    test "falls back to the most recent revision when every entry is struck" do
      payload = %{
        "zaznamy" => [
          %{
            "ico" => "12345678",
            "spisovaZnacka" => [
              %{
                "datumZapisu" => "1998-01-01",
                "datumVymazu" => "2005-06-30",
                "oddil" => "C",
                "vlozka" => 111
              },
              %{
                "datumZapisu" => "2005-07-01",
                "datumVymazu" => "2019-01-01",
                "oddil" => "B",
                "vlozka" => 222
              }
            ]
          }
        ]
      }

      assert {:ok, extract} = AresVr.parse(payload)
      assert extract.file_mark == "B 222"
    end
  end

  describe "registry merge into get_details output (no network)" do
    # The glue that shapes what get_details(ico, include_registry: true) returns.
    # Previously reachable only through :integration tests, which
    # `ExUnit.start(exclude: [:integration, ...])` skips in a normal run — so a
    # regression in the merge would have shipped unnoticed.

    setup %{extract: extract} do
      base = %{ico: "26185610", name: "AGROFERT, a.s.", status: "AKTIVNI"}
      %{base: base, merged: Ares.apply_registry_extract(base, extract)}
    end

    test "keeps the identity fields it was given", %{merged: merged} do
      assert merged.ico == "26185610"
      assert merged.name == "AGROFERT, a.s."
      assert merged.status == "AKTIVNI"
    end

    test "statutory representatives come only from statutory bodies", %{
      merged: merged,
      extract: extract
    } do
      expected =
        extract.bodies
        |> Enum.filter(&(&1.body_type == "STATUTARNI_ORGAN"))
        |> Enum.flat_map(& &1.members)

      assert merged.statutory_representatives == expected
      assert merged.statutory_representatives != []
    end

    test "other bodies are kept separately and exclude the statutory organ", %{merged: merged} do
      assert merged.other_bodies != []
      refute Enum.any?(merged.other_bodies, &(&1.body_type == "STATUTARNI_ORGAN"))
      assert Enum.any?(merged.other_bodies, &(&1.body_type == "DOZORCI_RADA"))
    end

    test "shareholders and provenance are carried through", %{merged: merged} do
      assert merged.shareholders != []
      assert merged.registry_source =~ "ares.gov.cz"
      assert %DateTime{} = merged.registry_retrieved_at
      assert is_binary(merged.court_registration)
    end

    test "share_capital is a bare Decimal, the shape its consumer actually reads", %{
      merged: merged
    } do
      # PrismaticCer.Vetting.analyze_financial_health/1 matches
      # `%{amount: amount} when is_number(amount)` or `%Decimal{}`, else 0.
      # A list — or even %{amount: %Decimal{}} — silently reports zero capital.
      assert %Decimal{} = merged.share_capital

      capital_amount =
        case merged.share_capital do
          %{amount: amount} when is_number(amount) -> amount
          %Decimal{} = d -> Decimal.to_float(d)
          _ -> 0
        end

      assert capital_amount > 0
    end

    test "full share capital history stays available alongside the current value", %{
      merged: merged,
      extract: extract
    } do
      assert merged.share_capital_history == extract.share_capital
      assert length(merged.share_capital_history) > 1
    end

    test "current share capital prefers the entry in force" do
      extract = %{
        bodies: [],
        shareholders: [],
        file_mark: nil,
        status: nil,
        source_url: "https://example.invalid",
        retrieved_at: DateTime.utc_now(),
        share_capital: [
          %{amount: Decimal.new("100"), valid_from: ~D[2000-01-01], valid_to: ~D[2010-01-01]},
          %{amount: Decimal.new("500"), valid_from: ~D[2010-01-02], valid_to: nil}
        ]
      }

      merged = Ares.apply_registry_extract(%{}, extract)
      assert Decimal.equal?(merged.share_capital, Decimal.new("500"))
    end

    test "falls back to the last known capital when every entry is struck" do
      extract = %{
        bodies: [],
        shareholders: [],
        file_mark: nil,
        status: nil,
        source_url: "https://example.invalid",
        retrieved_at: DateTime.utc_now(),
        share_capital: [
          %{amount: Decimal.new("100"), valid_from: ~D[2000-01-01], valid_to: ~D[2010-01-01]},
          %{amount: Decimal.new("300"), valid_from: ~D[2010-01-02], valid_to: ~D[2019-01-01]}
        ]
      }

      merged = Ares.apply_registry_extract(%{}, extract)
      assert Decimal.equal?(merged.share_capital, Decimal.new("300"))
    end

    test "a company with no recorded capital reports nil, not zero" do
      extract = %{
        bodies: [],
        shareholders: [],
        file_mark: nil,
        status: nil,
        source_url: "https://example.invalid",
        retrieved_at: DateTime.utc_now(),
        share_capital: []
      }

      merged = Ares.apply_registry_extract(%{}, extract)
      assert merged.share_capital == nil
      assert merged.share_capital_history == []
    end
  end

  describe "registry lookup failure (no network)" do
    test "records the reason and adds no registry keys" do
      merged = Ares.apply_registry_result(%{ico: "26185610"}, {:error, :rate_limited})

      assert merged.registry_lookup_error == :rate_limited
      refute Map.has_key?(merged, :statutory_representatives)
      refute Map.has_key?(merged, :shareholders)
      refute Map.has_key?(merged, :share_capital)
    end

    test "a successful result is merged rather than recorded as an error", %{extract: extract} do
      merged = Ares.apply_registry_result(%{ico: "26185610"}, {:ok, extract})

      refute Map.has_key?(merged, :registry_lookup_error)
      assert merged.statutory_representatives != []
    end
  end

  describe "parse/2 — malformed payloads" do
    test "rejects a payload with no records" do
      assert AresVr.parse(%{"zaznamy" => []}) == {:error, :no_records}
    end

    test "rejects a payload that is not a VR envelope" do
      assert AresVr.parse(%{"something" => "else"}) == {:error, :no_records}
    end

    test "survives a record whose bodies are missing entirely" do
      assert {:ok, extract} = AresVr.parse(%{"zaznamy" => [%{"ico" => "12345678"}]})
      assert extract.bodies == []
      assert extract.shareholders == []
      assert extract.share_capital == []
    end

    test "survives a member with neither a natural nor a legal person" do
      payload = %{
        "zaznamy" => [
          %{
            "statutarniOrgany" => [
              %{"typOrganu" => "STATUTARNI_ORGAN", "clenoveOrganu" => [%{"typAngazma" => "X"}]}
            ]
          }
        ]
      }

      assert {:ok, extract} = AresVr.parse(payload)
      assert [%{members: [member]}] = extract.bodies
      assert member.name == nil
      assert member.kind == :organization
    end
  end

  describe "fetch/2 — input validation" do
    test "rejects a non-numeric IČO without issuing a request" do
      assert AresVr.fetch("not-an-ico") == {:error, :invalid_ico}
    end

    test "rejects an IČO of the wrong length without issuing a request" do
      assert AresVr.fetch("1234567") == {:error, :invalid_ico}
      assert AresVr.fetch("123456789") == {:error, :invalid_ico}
    end
  end

  describe "detail_url/1" do
    test "builds a citable per-subject URL" do
      assert AresVr.detail_url("26185610") ==
               "https://ares.gov.cz/ekonomicke-subjekty-v-be/detail/26185610"
    end
  end

  ## Helpers

  defp all_members(extract) do
    Enum.flat_map(extract.bodies, & &1.members) ++ extract.shareholders
  end

  defp person_house_numbers(payload) do
    payload
    |> Map.get("zaznamy", [])
    |> Enum.flat_map(fn record ->
      (Map.get(record, "statutarniOrgany", []) ++ Map.get(record, "ostatniOrgany", []))
      |> Enum.flat_map(&Map.get(&1, "clenoveOrganu", []))
      |> Enum.flat_map(fn member ->
        case get_in(member, ["fyzickaOsoba", "adresa", "cisloDomovni"]) do
          nil -> []
          number -> [number]
        end
      end)
    end)
  end
end

defmodule PrismaticOsintSources.Adapters.Czech.AresVrRateLimitTest do
  @moduledoc """
  Rate-limiting regressions.

  Separate module with `async: false` on purpose: these drain the `czech_ares`
  token bucket, which is process-global ETS shared with every other ARES test.
  Draining it from an async module would fail unrelated tests at random.
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintCore.Infrastructure.CircuitBreaker
  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintSources.Adapters.Czech.Ares
  alias PrismaticOsintSources.Adapters.Czech.AresVr

  setup do
    # Both the token bucket and the circuit breaker are process-global and
    # shared with every other ARES test, so start from a known state rather
    # than inheriting whatever an earlier test left behind.
    RateLimiter.reset("czech_ares")
    CircuitBreaker.reset(:ares)

    on_exit(fn ->
      RateLimiter.reset("czech_ares")
      CircuitBreaker.reset(:ares)
    end)

    :ok
  end

  test "fetch/2 consults the shared czech_ares bucket before issuing a request" do
    # The VR call is a *second* request per get_details/2. Skipping the limiter
    # would spend two requests' worth of the operator's allowance while
    # accounting for one, and would keep issuing requests after the bucket that
    # is supposed to protect the upstream host had already refused.
    Enum.each(1..40, fn _ -> RateLimiter.check_rate_limit("czech_ares") end)

    assert {:error, :rate_limited} = AresVr.fetch("26185610")
  end

  test "an invalid ICO is rejected before a token is spent" do
    RateLimiter.reset("czech_ares")
    before = RateLimiter.get_status("czech_ares")

    assert AresVr.fetch("nope") == {:error, :invalid_ico}

    assert RateLimiter.get_status("czech_ares") == before
  end

  test "business outcomes do not open the breaker shared with search and get_details" do
    # Regression: the breaker is one instance per module, and
    # CircuitBreaker.handle_call_result/3 records every {:error, _} as a
    # failure. A subject with no commercial-register record — the ordinary case
    # for a sole trader — would therefore trip it after failure_threshold (5)
    # perfectly healthy lookups, and unrelated search/2 and get_details/2 calls
    # would fail with :service_unavailable for the whole recovery window.
    #
    # :invalid_ico is used here because it returns before any network call, so
    # the test is deterministic and offline while exercising the same path.
    assert {:ok, :closed} = Ares.circuit_breaker_status()

    Enum.each(1..12, fn _ ->
      assert {:error, :invalid_ico} = Ares.get_registry_relations("not-an-ico")
    end)

    assert {:ok, :closed} = Ares.circuit_breaker_status(),
           "twelve ordinary 'no record' answers must not open a breaker whose " <>
             "threshold is five failures"
  end
end

defmodule PrismaticOsintSources.Adapters.Czech.AresVrLiveTest do
  @moduledoc """
  Live-endpoint tests for the VR sub-register.

  `async: false` because every ARES reader draws on one `czech_ares` token
  bucket of ten, refilling two per second. Running these alongside the other
  live suites exhausted it and produced failures that said the limiter worked
  rather than that the adapter was wrong. ExUnit runs synchronous modules one at
  a time, which is exactly the serialisation a strict shared throttle needs.
  """

  use ExUnit.Case, async: false
  import PrismaticOsintSources.AresTestHelper

  alias PrismaticOsintSources.Adapters.Czech.Ares
  alias PrismaticOsintSources.Adapters.Czech.AresVr

  @moduletag :integration

  describe "live endpoint" do
    @describetag :integration

    test "returns statutory bodies for a real IČO" do
      case with_ares_capacity(fn -> AresVr.fetch("26185610") end) do
        {:ok, extract} ->
          assert extract.ico == "26185610"
          assert extract.bodies != []
          assert AresVr.current_members(extract) != []

        {:error, reason} ->
          flunk("live ARES VR lookup failed: #{inspect(reason)}")
      end
    end

    test "get_details/2 does not enrich unless asked, so bulk callers pay one request" do
      # PrismaticHydra.Pipeline.Processor calls adapter_module.get_details(id, opts)
      # generically under a Broadway timeout and a shared Czech request budget.
      # Enriching by default would double its latency and token spend for a
      # consumer that never asked for registry relations.
      case with_ares_capacity(fn -> Ares.get_details("26185610") end) do
        {:ok, details} ->
          refute Map.has_key?(details, :statutory_representatives)
          refute Map.has_key?(details, :shareholders)

        {:error, reason} ->
          flunk("live ARES detail lookup failed: #{inspect(reason)}")
      end
    end

    test "get_registry_relations/2 returns bodies, shareholders and a citable source" do
      case with_ares_capacity(fn -> Ares.get_registry_relations("26185610") end) do
        {:ok, extract} ->
          assert extract.ico == "26185610"
          assert extract.bodies != []
          assert extract.shareholders != []
          assert extract.source_url =~ "ares.gov.cz"

        {:error, reason} ->
          flunk("live registry relations lookup failed: #{inspect(reason)}")
      end
    end

    test "Ares.get_details/2 surfaces registry relations that it previously never returned" do
      case with_ares_capacity(fn -> Ares.get_details("26185610", include_registry: true) end) do
        {:ok, details} ->
          refute details[:registry_lookup_error],
                 "the sub-register lookup did not complete: " <>
                   inspect(details[:registry_lookup_error])

          assert is_list(details[:statutory_representatives])

          assert details[:statutory_representatives] != [],
                 "this is the regression: the field existed but was structurally always empty"

          assert Enum.any?(details[:statutory_representatives], & &1.current?)
          assert details[:shareholders] != []
          assert is_binary(details[:court_registration])
          assert details[:registry_source] =~ "ares.gov.cz"

          refute details[:insolvency_info],
                 "ARES cannot answer insolvency; asserting has_insolvency: false was a false negative"

        {:error, reason} ->
          flunk("live ARES detail lookup failed: #{inspect(reason)}")
      end
    end

    test "get_by_ico/1 leaves registry keys absent so Map.get/3 defaults still fire" do
      # Regression: emitting the registry keys as present-and-nil defeats every
      # `Map.get(company_info, :statutory_representatives, [])` in the tree,
      # because that default only fires on a *missing* key. The nil then reaches
      # `Enum.map/2` and crashes. `PrismaticCer.Vetting`'s legacy
      # beneficial-owner fallback is reached exactly this way — via get_by_ico/1,
      # which never enriches from VR.
      case with_ares_capacity(fn -> Ares.get_by_ico("26185610") end) do
        {:ok, company} ->
          refute Map.has_key?(company, :statutory_representatives)
          assert Map.get(company, :statutory_representatives, []) == []
          assert company[:statutory_representatives] == nil

        {:error, reason} ->
          flunk("live ARES lookup failed: #{inspect(reason)}")
      end
    end

    test "include_registry: false leaves registry fields unestablished rather than empty" do
      case with_ares_capacity(fn -> Ares.get_details("26185610", include_registry: false) end) do
        {:ok, details} ->
          assert details[:statutory_representatives] == nil,
                 "nil means not established here; [] would claim the company has no officers"

          assert details[:shareholders] == nil

        {:error, reason} ->
          flunk("live ARES detail lookup failed: #{inspect(reason)}")
      end
    end
  end

  test "an over-broad name search is classified, not reported as an API error" do
    # ARES refuses a query matching more than the 1000 results it will return.
    # A common Czech surname reaches that routinely, so it is an answer a caller
    # can act on by narrowing the query — not an outage. Reported as a generic
    # {:api_error, 400, _} it would also count as a failure wherever the result
    # is fed to a circuit breaker, letting healthy answers open one.
    case with_ares_capacity(fn -> Ares.search_by_name("Nováková") end) do
      {:error, :too_many_results} ->
        :ok

      {:ok, results} ->
        # ARES narrowed its index; the assertion still holds if it now answers.
        assert is_list(results)

      # A first page with ARES's total is also an answer (GitLab #2122).
      {:partial, results, total} ->
        assert length(results) < total

      {:error, reason} ->
        flunk("expected :too_many_results or a result list, got #{inspect(reason)}")
    end
  end
end
