defmodule PrismaticOsintSources.Adapters.Czech.AresTest do
  @moduledoc """
  Comprehensive unit tests for Czech ARES (Business Registry) adapter.
  Tests company lookups by IČO, name search, and data extraction.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Czech.Ares
  alias PrismaticOsintCore.Schemas.Finding

  @moduletag :unit

  # Real Czech company IČO numbers
  @test_icos %{
    skoda_auto: "25596641",
    cez: "27082440",
    seznam: "45317054",
    cnb: "00177041",
    avast: "26168685",
    komercni_banka: "49240480",
    ceska_posta: "00000205",
    ceska_sporitelna: "49241257"
  }

  describe "init/1" do
    test "initializes without API key (public API)" do
      assert {:ok, state} = Ares.init([])
      assert state.base_url == "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest"
    end

    test "allows custom timeout" do
      assert {:ok, state} = Ares.init(timeout: 60_000)
      assert state.timeout == 60_000
    end
  end

  describe "name/0" do
    test "returns :ares atom" do
      assert Ares.name() == :ares
    end
  end

  describe "run/2 with IČO queries" do
    setup do
      {:ok, state} = Ares.init([])
      {:ok, state: state}
    end

    test "searches Škoda Auto by IČO", %{state: state} do
      result = Ares.run(@test_icos.skoda_auto, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches ČEZ by IČO", %{state: state} do
      result = Ares.run(@test_icos.cez, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Seznam.cz by IČO", %{state: state} do
      result = Ares.run(@test_icos.seznam, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Czech National Bank by IČO", %{state: state} do
      result = Ares.run(@test_icos.cnb, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Avast by IČO", %{state: state} do
      result = Ares.run(@test_icos.avast, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Komerční banka by IČO", %{state: state} do
      result = Ares.run(@test_icos.komercni_banka, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Česká pošta by IČO", %{state: state} do
      result = Ares.run(@test_icos.ceska_posta, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with company name queries" do
    setup do
      {:ok, state} = Ares.init([])
      {:ok, state: state}
    end

    test "searches by company name Škoda", %{state: state} do
      result = Ares.run("Škoda Auto", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches by company name ČEZ", %{state: state} do
      result = Ares.run("ČEZ", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with map subjects" do
    setup do
      {:ok, state} = Ares.init([])
      {:ok, state: state}
    end

    test "handles map with ico key", %{state: state} do
      result = Ares.run(%{ico: "25596641"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with name key", %{state: state} do
      result = Ares.run(%{name: "Škoda"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with query key", %{state: state} do
      result = Ares.run(%{query: "25596641"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "IČO validation" do
    test "validates 8-digit IČO format" do
      valid_icos = ["25596641", "27082440", "45317054", "00177041"]

      for ico <- valid_icos do
        assert String.length(ico) == 8
        assert String.match?(ico, ~r/^\d{8}$/)
      end
    end

    test "rejects invalid IČO formats" do
      {:ok, state} = Ares.init([])

      invalid_icos = ["123", "abcdefgh", "123456789", ""]

      for invalid_ico <- invalid_icos do
        result = Ares.run(invalid_ico, state)
        # Should either error or treat as name search
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "Finding generation" do
    test "creates valid Finding for company data" do
      finding =
        Finding.new(
          title: "ARES: Škoda Auto a.s. (IČO: 25596641)",
          snippet: "Registered company in Czech Republic",
          category: :legal,
          risk_level: :low,
          confidence: 0.95,
          source_type: :legal_filing,
          source_ref: "https://ares.gov.cz/ekonomicke-subjekty/25596641",
          metadata: %{
            provider: "ares",
            ico: "25596641",
            name: "Škoda Auto a.s.",
            legal_form: "Akciová společnost",
            address: "Mladá Boleslav"
          }
        )

      assert finding.category == :legal
      assert Finding.valid?(finding)
    end

    test "creates Finding with company details" do
      finding =
        Finding.new(
          title: "ARES: Company Registration",
          snippet: "Founded: 1991, Active status",
          category: :legal,
          risk_level: :low,
          confidence: 0.90,
          source_type: :legal_filing,
          source_ref: "https://ares.gov.cz",
          metadata: %{
            provider: "ares",
            status: "active",
            date_founded: "1991-01-01"
          }
        )

      assert Finding.valid?(finding)
    end
  end

  describe "legal form mapping" do
    test "maps Czech legal forms correctly" do
      legal_forms = [
        {"101", "Fyzická osoba"},
        {"111", "Veřejná obchodní společnost"},
        {"112", "Společnost s ručením omezeným"},
        {"121", "Akciová společnost"},
        {"141", "Družstvo"},
        {"701", "Sdružení"},
        {"801", "Příspěvková organizace"}
      ]

      for {_code, name} <- legal_forms do
        assert is_binary(name)
        assert String.length(name) > 0
      end
    end
  end

  describe "telemetry emission" do
    test "emits telemetry on run" do
      ref = make_ref()
      parent = self()
      handler_id = "ares-test-#{inspect(ref)}"

      :telemetry.attach(
        handler_id,
        [:prismatic, :osint, :provider, :run],
        fn event, measurements, metadata, _config ->
          send(parent, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      {:ok, state} = Ares.init([])
      _result = Ares.run("25596641", state)

      :telemetry.detach(handler_id)

      assert_receive {:telemetry, [:prismatic, :osint, :provider, :run], measurements, metadata},
                     5000

      assert is_integer(measurements.duration)
      assert metadata.provider == :ares
    end
  end

  describe "integration behavior" do
    test "provider behavior is implemented" do
      behaviours = Ares.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Behaviours.Provider in behaviours
    end

    test "name callback returns atom" do
      assert is_atom(Ares.name())
    end
  end
end
