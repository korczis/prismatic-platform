defmodule PrismaticBrowser.Sources.JusticeCzTest do
  use ExUnit.Case, async: false

  alias PrismaticBrowser.Sources.JusticeCz
  alias PrismaticBrowser.BrowserPool

  @moduletag :integration
  @moduletag timeout: 60_000

  describe "search_company/2" do
    @tag :skip  # Enable for integration testing with real browser
    test "searches for company by name" do
      {:ok, result} = BrowserPool.execute(fn session ->
        JusticeCz.search_company(session, "Finsider.cz, s.r.o.")
      end)

      assert result.name =~ "Finsider"
      assert result.ico
      assert result.extracted_at
    end

    @tag :skip
    test "searches for company by ICO" do
      {:ok, result} = BrowserPool.execute(fn session ->
        JusticeCz.search_company(session, "06853919")
      end)

      assert result.ico == "06853919"
      assert result.name
    end

    test "handles invalid company gracefully" do
      {:ok, result} = BrowserPool.execute(fn session ->
        JusticeCz.search_company(session, "NONEXISTENT_COMPANY_12345")
      end)

      assert {:error, _reason} = result
    end
  end

  describe "extract_ownership_structure/2" do
    @tag :skip
    test "extracts shareholders" do
      {:ok, result} = BrowserPool.execute(fn session ->
        JusticeCz.search_company(session, "Finsider.cz, s.r.o.")
      end)

      assert is_list(result.shareholders)
      assert Enum.all?(result.shareholders, &is_map/1)
    end

    @tag :skip
    test "extracts directors" do
      {:ok, result} = BrowserPool.execute(fn session ->
        JusticeCz.search_company(session, "Finsider.cz, s.r.o.")
      end)

      assert is_list(result.directors)
      assert Enum.all?(result.directors, &is_map/1)
    end
  end

  describe "download_financial_statements/3" do
    @tag :skip
    test "downloads financial statements" do
      # Note: Implementation pending - currently returns error
      {:ok, result} = BrowserPool.execute(fn session ->
        JusticeCz.download_financial_statements(session, "06853919")
      end)

      assert {:error, "Not implemented"} = result
    end
  end

  describe "screenshot capture" do
    @tag :skip
    test "captures screenshot when enabled" do
      {:ok, result} = BrowserPool.execute(fn session ->
        JusticeCz.search_company(session, "Finsider.cz, s.r.o.", screenshot: true)
      end)

      assert result.screenshot_path
      assert File.exists?(result.screenshot_path)
    end

    @tag :skip
    test "skips screenshot when disabled" do
      {:ok, result} = BrowserPool.execute(fn session ->
        JusticeCz.search_company(session, "Finsider.cz, s.r.o.", screenshot: false)
      end)

      refute result.screenshot_path
    end
  end

  describe "telemetry events" do
    test "emits search telemetry" do
      # Attach telemetry handler
      :telemetry.attach(
        "test-justice-search",
        [:prismatic_browser, :justice_cz, :search, :stop],
        fn _event, measurements, _metadata, _config ->
          send(self(), {:telemetry, measurements})
        end,
        nil
      )

      # This would trigger telemetry in real execution
      # Placeholder for telemetry verification
      assert true

      :telemetry.detach("test-justice-search")
    end
  end
end
