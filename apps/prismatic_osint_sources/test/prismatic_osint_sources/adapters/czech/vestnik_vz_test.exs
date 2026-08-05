defmodule PrismaticOsintSources.Adapters.Czech.VestnikVzTest do
  @moduledoc """
  Parser tests for the public procurement bulletin (VVZ) reader.

  Run against `test/support/fixtures/vvz/tender_Z2022-009997.json`, captured
  verbatim from `api.vvz.nipez.cz`. One tender, seven forms — the original
  notice, the award and five corrections — which is the shape that makes a
  procurement history legible and the reason `by_tender/2` exists.

  The module under test replaces one that invented tenders, including a
  citation-shaped link to a `zadavaci-dokumentace.pdf` that led nowhere.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Czech.VestnikVz

  @fixture Path.expand("../../../support/fixtures/vvz/tender_Z2022-009997.json", __DIR__)

  setup_all do
    payload = @fixture |> File.read!() |> Jason.decode!()
    {:ok, forms} = VestnikVz.parse(payload)
    %{payload: payload, forms: forms}
  end

  describe "parse/1 — a tender's forms" do
    test "reads every form published under one tender", %{forms: forms} do
      assert length(forms) == 7
      assert Enum.all?(forms, &(&1.tender_number == "Z2022-009997"))
    end

    test "reads the real title rather than a placeholder", %{forms: forms} do
      titles = forms |> Enum.map(& &1.title) |> Enum.reject(&is_nil/1)

      assert titles != []
      assert Enum.any?(titles, &(&1 =~ "RTG"))
      refute Enum.any?(titles, &(&1 =~ "P21V00000123"))
      refute Enum.any?(titles, &(&1 =~ "Winning Supplier"))
    end

    test "distinguishes the kinds of form a tender accumulates", %{forms: forms} do
      kinds = forms |> Enum.map(& &1.form_kind) |> Enum.uniq()

      assert "F02" in kinds, "the original notice"
      assert "F03" in kinds, "the award"
      assert "F14" in kinds, "a correction"
      assert Enum.any?(forms, &(&1.form_kind_label =~ "Oprava"))
    end

    test "each form carries its own number", %{forms: forms} do
      numbers = Enum.map(forms, & &1.form_number)

      assert Enum.all?(numbers, &is_binary/1)
      assert length(Enum.uniq(numbers)) == length(numbers)
      assert Enum.any?(numbers, &String.starts_with?(&1, "F"))
    end

    test "reads the contracting authority with its ICO", %{forms: forms} do
      authorities = forms |> Enum.flat_map(& &1.authorities) |> Enum.uniq()

      assert [%{ico: "00064211", name: name}] = authorities
      assert name =~ "Bulovka"
    end

    test "reads the cancellation flag as the register states it", %{forms: forms} do
      # The fixture holds both, which is what makes this assertion mean anything.
      assert Enum.any?(forms, & &1.cancelled?)
      assert Enum.any?(forms, &(not &1.cancelled?))
    end

    test "reads publication and receipt dates", %{forms: forms} do
      assert Enum.any?(forms, &match?(%Date{}, &1.published_at))
      assert Enum.any?(forms, &match?(%Date{}, &1.received_at))
    end

    test "carries a citable bulletin URL per form", %{forms: forms} do
      urls = Enum.map(forms, & &1.source_url)

      assert Enum.all?(urls, &String.starts_with?(&1, "https://vvz.nipez.cz/verejne-zakazky"))

      refute Enum.any?(urls, &(&1 =~ "zadavaci-dokumentace.pdf")),
             "the adapter this replaces produced a citation-shaped link to nothing"
    end

    test "stamps retrieval time", %{forms: forms} do
      assert Enum.all?(forms, &match?(%DateTime{}, &1.retrieved_at))
    end
  end

  describe "parse/1 — malformed payloads" do
    test "rejects anything that is not a list" do
      assert VestnikVz.parse(%{"not" => "a list"}) == {:error, :invalid_json}
      assert VestnikVz.parse(nil) == {:error, :invalid_json}
    end

    test "an empty result is an empty list, not an error" do
      assert {:ok, []} = VestnikVz.parse([])
    end

    test "survives a form carrying no data at all" do
      assert {:ok, [form]} = VestnikVz.parse([%{}])

      assert form.tender_number == nil
      assert form.authorities == []
      refute form.cancelled?
      assert form.source_url =~ "vvz.nipez.cz"
    end

    test "survives an entry that is not a map" do
      assert {:ok, [form]} = VestnikVz.parse(["nonsense"])
      assert form.form_number == nil
    end

    test "a malformed authority costs the caller that authority, not the page" do
      payload = [%{"data" => %{"zadavatele" => ["nonsense", nil, %{"ico" => "00064211"}]}}]

      assert {:ok, [form]} = VestnikVz.parse(payload)

      assert form.authorities == [
               %{ico: nil, name: nil},
               %{ico: nil, name: nil},
               %{ico: "00064211", name: nil}
             ]
    end
  end

  describe "request_timeout/0" do
    test "is published so a wrapping breaker can be given the same budget" do
      # The circuit breaker's window defaults to 5 s. Left at that, it would
      # kill any bulletin response slower than 5 s and record a deliberate
      # timeout as an upstream fault.
      assert VestnikVz.request_timeout() > 5_000
    end
  end

  describe "public_url/1" do
    test "builds a per-form URL" do
      assert VestnikVz.public_url("FsSwsMLt3e35CxTy52Fq1jeqmzXRYFik") ==
               "https://vvz.nipez.cz/verejne-zakazky/FsSwsMLt3e35CxTy52Fq1jeqmzXRYFik"
    end

    test "falls back to the index" do
      assert VestnikVz.public_url(nil) == "https://vvz.nipez.cz/verejne-zakazky"
    end
  end
end

defmodule PrismaticOsintSources.Adapters.Czech.VestnikVzLiveTest do
  @moduledoc """
  Live-endpoint tests for the procurement bulletin.

  `async: false`: these share a token bucket with the rest of the suite.

  The first test is the one that matters most. The search endpoint silently
  ignores filters it does not support, so an unsupported filter returns the same
  unfiltered page — which is how an adapter ends up reporting six authorities'
  tenders as one authority's. That behaviour is asserted here so a future change
  to the upstream, in either direction, is noticed.
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintSources.Adapters.Czech.VestnikVz

  @moduletag :integration

  test "a tender number returns every form published under it" do
    case VestnikVz.by_tender("Z2022-009997") do
      {:ok, forms} ->
        assert length(forms) > 1
        assert Enum.all?(forms, &(&1.tender_number == "Z2022-009997"))

      {:error, reason} ->
        flunk("live VVZ tender lookup failed: #{inspect(reason)}")
    end
  end

  test "a form number returns exactly that form" do
    case VestnikVz.by_form_number("F2022-015377") do
      {:ok, [form]} ->
        assert form.form_number == "F2022-015377"

      {:ok, other} ->
        flunk("expected one form, got #{length(other)}")

      {:error, reason} ->
        flunk("live VVZ form lookup failed: #{inspect(reason)}")
    end
  end

  test "the upstream still ignores an authority filter rather than honouring it" do
    # If this ever starts failing because the filter began working, that is good
    # news and the adapter should gain an authority search. Until then, offering
    # one would return unfiltered data dressed as a finding.
    with {:ok, unfiltered} <- VestnikVz.recent(),
         {:ok, filtered} <- fetch_with_authority_filter() do
      assert Enum.map(unfiltered, & &1.form_number) == Enum.map(filtered, & &1.form_number),
             "the authority filter now narrows the result; an authority search is possible"
    else
      {:error, reason} -> flunk("live VVZ request failed: #{inspect(reason)}")
    end
  end

  defp fetch_with_authority_filter do
    # Deliberately bypasses the module, which does not offer this filter.
    Req.get(
      url: "https://api.vvz.nipez.cz/api/submissions/search",
      params: [
        {"formGroup", "vz"},
        {"order[createdAt]", "desc"},
        {"data.zadavatele.ico", "00064211"}
      ],
      headers: [{"Accept", "application/json"}],
      receive_timeout: 20_000,
      retry: false
    )
    |> case do
      {:ok, %{status: 200, body: body}} when is_list(body) -> VestnikVz.parse(body)
      {:ok, %{status: status}} -> {:error, {:api_error, status, ""}}
      {:error, reason} -> {:error, {:request_failed, reason}}
    end
  end
end
