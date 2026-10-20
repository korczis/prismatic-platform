defmodule PrismaticOsintSources.Adapters.Czech.DphUnverifiedTest do
  @moduledoc """
  Regression tests for GitLab #2122: `Dph` reads ADIS endpoints whose answers were never
  captured (a probe on 2026-10-20 found a redirect chain ending in `500`, see the module
  doc). `search/2` turned a 404 and any answer that is not a JSON object into `{:ok, []}`,
  which reads as "this DIČ is not a VAT payer". Both are now errors.

  The mapping also turned keys it did not find into negatives: `vat_registered: false`,
  `unreliable_payer: false`, `check_unreliable/1` `unreliable: false` for any object, and
  `bank_accounts: []` (cached for an hour) when the account lookup failed. A JSON array
  raised in `check_unreliable/1` and `get_details/2`. Unstated is now `nil` or an error.

  The answers below are not captures: they are the shapes an endpoint that does not exist
  can produce, served through the adapter's `:dph_req_options` seam without a socket.
  """
  use ExUnit.Case, async: false

  # `search/2` checks the adapter's token bucket; a refusal there is the limiter working.
  import PrismaticOsintSources.AresTestHelper, only: [with_ares_capacity: 1]

  alias PrismaticOsintSources.Adapters.Czech.Dph

  defp answer_with(status, body), do: answer_by_endpoint(fn _endpoint -> {status, body} end)

  # `answer.(endpoint)` gives `{status, body}` for the ADIS endpoint asked (`"DphSub"`,
  # `"DphNes"` or `"DphZuc"`).
  defp answer_by_endpoint(answer) do
    adapter = fn request ->
      {status, body} = answer.(request.url.path |> String.split("/") |> List.last())
      {request, Req.Response.new(status: status, body: body)}
    end

    previous = Application.fetch_env(:prismatic_osint_sources, :dph_req_options)
    Application.put_env(:prismatic_osint_sources, :dph_req_options, adapter: adapter)

    on_exit(fn ->
      case previous do
        {:ok, value} -> Application.put_env(:prismatic_osint_sources, :dph_req_options, value)
        :error -> Application.delete_env(:prismatic_osint_sources, :dph_req_options)
      end
    end)
  end

  # A breaker opened by another suite's live calls would answer :circuit_open instead. The
  # reset is a cast; the status call after it returns once the breaker has processed it.
  setup do
    Dph.reset_circuit_breaker()
    {:ok, _status} = Dph.circuit_breaker_status()
    :ok
  end

  defp search(dic), do: with_ares_capacity(fn -> Dph.search(dic) end)

  # The account lookup draws its own token from the adapter's bucket; a refusal there is
  # the limiter working, reported as `bank_accounts_error: :rate_limited` and not cached, so
  # the lookup is asked again.
  defp details_with_accounts(dic, attempts \\ 12) do
    case with_ares_capacity(fn -> Dph.get_details(dic) end) do
      {:ok, %{bank_accounts_error: :rate_limited}} when attempts > 1 ->
        Process.sleep(1_000)
        details_with_accounts(dic, attempts - 1)

      other ->
        other
    end
  end

  @tag :capture_log
  test "a 404 is an error, not an empty result" do
    answer_with(404, "")

    assert search("CZ00177041") == {:error, :not_found}
  end

  @tag :capture_log
  test "an answer that is not a JSON object is an error, not an empty result" do
    answer_with(200, ~s([]))

    assert {:error, {:unexpected_response, "[]"}} = search("CZ00177041")
  end

  test "a JSON object is one result, and a flag it does not state is unknown, not false" do
    answer_with(200, ~s({"nazev":"Škoda Auto a.s."}))

    assert {:ok, [result]} = search("CZ00177041")
    assert result.source_id == "CZ00177041"
    assert result.title == "Škoda Auto a.s."
    assert result.data.vat_registered == nil
    assert result.data.unreliable_payer == nil
    assert result.data.status == "unknown"
  end

  test "positive control: flags the answer states are mapped as stated" do
    answer_with(200, ~s({"nazev":"X","platceDph":true,"nespolehlivyPlatce":false}))

    assert {:ok, [result]} = search("CZ00177041")
    assert result.data.vat_registered == true
    assert result.data.unreliable_payer == false
  end

  describe "check_unreliable/1" do
    @tag :capture_log
    test "an object stating neither flag is an error, not a reliable payer" do
      answer_with(200, ~s({"kod":"CHYBA"}))

      assert {:error, {:unexpected_response, _}} =
               with_ares_capacity(fn -> Dph.check_unreliable("CZ00177041") end)
    end

    @tag :capture_log
    test "a JSON array is an error, not an exception" do
      answer_with(200, ~s([]))

      assert {:error, {:unexpected_response, "[]"}} =
               with_ares_capacity(fn -> Dph.check_unreliable("CZ00177041") end)
    end

    test "positive control: a stated flag is the answer" do
      answer_with(200, ~s({"nespolehlivy":false}))

      assert {:ok, %{unreliable: false}} =
               with_ares_capacity(fn -> Dph.check_unreliable("CZ00177041") end)
    end
  end

  describe "get_bank_accounts/1" do
    @tag :capture_log
    test "an object without an account list is an error, not no accounts" do
      answer_with(200, ~s({"nazev":"X"}))

      assert {:error, {:unexpected_response, _}} =
               with_ares_capacity(fn -> Dph.get_bank_accounts("CZ00177041") end)
    end

    test "positive control: a stated list is read" do
      answer_with(200, ~s({"ucty":[{"cisloUctu":"123","kodBanky":"0100"}]}))

      assert {:ok, [%{account_number: "123", bank_code: "0100"}]} =
               with_ares_capacity(fn -> Dph.get_bank_accounts("CZ00177041") end)
    end
  end

  describe "get_details/2" do
    @tag :capture_log
    test "a JSON array is an error, not a CaseClauseError" do
      answer_with(200, ~s([]))

      assert {:error, {:unexpected_response, "[]"}} =
               with_ares_capacity(fn -> Dph.get_details("CZ27082440") end)
    end

    @tag :capture_log
    test "a failed account lookup is unknown accounts, and the entity is not cached" do
      answer_by_endpoint(fn
        "DphSub" -> {200, ~s({"nazev":"X","platceDph":true})}
        # A 404, not a 500: Req retries a 500 for longer than the breaker's call timeout.
        "DphZuc" -> {404, ""}
      end)

      assert {:ok, entity} = details_with_accounts("CZ45274649")
      assert entity.bank_accounts == nil
      assert entity.bank_accounts_error == :not_found

      # DphZuc recovers: the next lookup reads the accounts instead of a cached [].
      answer_by_endpoint(fn
        "DphSub" -> {200, ~s({"nazev":"X","platceDph":true})}
        "DphZuc" -> {200, ~s({"ucty":[{"cisloUctu":"123"}]})}
      end)

      assert {:ok, entity} = details_with_accounts("CZ45274649")
      assert [%{account_number: "123"}] = entity.bank_accounts
      assert entity.bank_accounts_error == nil
    end

    test "accounts not asked for are unknown, cached apart from an entity read with them" do
      answer_by_endpoint(fn
        "DphSub" -> {200, ~s({"nazev":"X","platceDph":true})}
        "DphZuc" -> {200, ~s({"ucty":[{"cisloUctu":"123"}]})}
      end)

      without = fn -> Dph.get_details("CZ63998530", include_bank_accounts: false) end
      assert {:ok, entity} = with_ares_capacity(without)
      assert entity.bank_accounts == nil
      assert entity.bank_accounts_error == nil
      assert entity.vat_registered == true

      # ADIS stops answering: the entity read without accounts is served from the cache,
      # and it does not answer a lookup that wants the accounts.
      answer_with(404, "")
      assert {:ok, ^entity} = with_ares_capacity(without)

      assert {:error, :not_found} =
               with_ares_capacity(fn -> Dph.get_details("CZ63998530") end)
    end

    test "an entity whose answer states no flag has status unknown, not inactive" do
      answer_by_endpoint(fn
        "DphSub" -> {200, ~s({"nazev":"X"})}
        "DphZuc" -> {200, ~s({"ucty":[]})}
      end)

      assert {:ok, entity} = details_with_accounts("CZ25596641")
      assert entity.status == "unknown"
      assert entity.vat_registered == nil
      assert entity.unreliable_payer == nil
      assert entity.bank_accounts == []
    end
  end
end
