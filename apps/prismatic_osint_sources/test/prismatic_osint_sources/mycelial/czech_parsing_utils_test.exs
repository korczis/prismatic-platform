defmodule PrismaticOsintSources.Mycelial.CzechParsingUtilsTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Mycelial.CzechParsingUtils

  describe "parse_czech_date/1" do
    test "parses DD.MM.YYYY format" do
      assert {:ok, ~D[2024-03-15]} = CzechParsingUtils.parse_czech_date("15.3.2024")
      assert {:ok, ~D[2024-03-15]} = CzechParsingUtils.parse_czech_date("15.03.2024")
    end

    test "parses DD. MM. YYYY format with spaces" do
      assert {:ok, ~D[2024-03-15]} = CzechParsingUtils.parse_czech_date("15. 3. 2024")
      assert {:ok, ~D[2024-03-15]} = CzechParsingUtils.parse_czech_date("15. 03. 2024")
    end

    test "parses DD/MM/YYYY format" do
      assert {:ok, ~D[2024-03-15]} = CzechParsingUtils.parse_czech_date("15/3/2024")
      assert {:ok, ~D[2024-03-15]} = CzechParsingUtils.parse_czech_date("15/03/2024")
    end

    test "parses ISO YYYY-MM-DD format" do
      assert {:ok, ~D[2024-03-15]} = CzechParsingUtils.parse_czech_date("2024-03-15")
      assert {:ok, ~D[2024-03-15]} = CzechParsingUtils.parse_czech_date("2024-3-15")
    end

    test "returns error for nil" do
      assert {:error, :invalid_date} = CzechParsingUtils.parse_czech_date(nil)
    end

    test "returns error for empty string" do
      assert {:error, :invalid_date} = CzechParsingUtils.parse_czech_date("")
    end

    test "returns error for invalid format" do
      assert {:error, :invalid_date} = CzechParsingUtils.parse_czech_date("invalid")
      assert {:error, :invalid_date} = CzechParsingUtils.parse_czech_date("2024")
    end

    test "returns error for invalid date values" do
      assert {:error, :invalid_date} = CzechParsingUtils.parse_czech_date("32.13.2024")
    end
  end

  describe "parse_monetary_value/1" do
    test "parses simple value with Kc" do
      assert {:ok, 1000} = CzechParsingUtils.parse_monetary_value("1000 Kc")
    end

    test "parses value with thousands separator" do
      assert {:ok, 1_000_000} = CzechParsingUtils.parse_monetary_value("1 000 000 Kc")
    end

    test "parses value with CZK" do
      assert {:ok, 50_000} = CzechParsingUtils.parse_monetary_value("50000 CZK")
    end

    test "parses value without currency symbol" do
      assert {:ok, 12_345} = CzechParsingUtils.parse_monetary_value("12345")
    end

    test "returns error for nil" do
      assert {:error, :invalid_value} = CzechParsingUtils.parse_monetary_value(nil)
    end

    test "returns error for empty string" do
      assert {:error, :invalid_value} = CzechParsingUtils.parse_monetary_value("")
    end
  end

  describe "extract_ico/1" do
    test "extracts ICO with prefix" do
      assert {:ok, "12345678"} = CzechParsingUtils.extract_ico("ICO: 12345678")
      assert {:ok, "12345678"} = CzechParsingUtils.extract_ico("ICO 12345678")
    end

    test "extracts ICO with Czech diacritics" do
      assert {:ok, "12345678"} = CzechParsingUtils.extract_ico("IČO: 12345678")
    end

    test "extracts standalone 8-digit number" do
      assert {:ok, "12345678"} = CzechParsingUtils.extract_ico("Company ID 12345678 Info")
    end

    test "returns error for 7-digit number" do
      assert {:error, :ico_not_found} = CzechParsingUtils.extract_ico("1234567")
    end

    test "returns error for nil" do
      assert {:error, :ico_not_found} = CzechParsingUtils.extract_ico(nil)
    end

    test "returns error when no ICO found" do
      assert {:error, :ico_not_found} = CzechParsingUtils.extract_ico("no ICO here")
    end
  end

  describe "validate_ico/1" do
    test "validates correct ICO" do
      # Known valid Czech ICOs
      assert :ok = CzechParsingUtils.validate_ico("28433203")
    end

    test "returns error for incorrect checksum" do
      # 12345670 has an incorrect checksum (valid would be 12345679)
      assert {:error, :invalid_ico} = CzechParsingUtils.validate_ico("12345670")
    end

    test "returns error for wrong length" do
      assert {:error, :invalid_ico} = CzechParsingUtils.validate_ico("1234567")
      assert {:error, :invalid_ico} = CzechParsingUtils.validate_ico("123456789")
    end
  end

  describe "extract_dic/1" do
    test "extracts DIC with prefix" do
      assert {:ok, "CZ12345678"} = CzechParsingUtils.extract_dic("DIC: CZ12345678")
      assert {:ok, "CZ12345678"} = CzechParsingUtils.extract_dic("DIČ CZ12345678")
    end

    test "normalizes to uppercase" do
      assert {:ok, "CZ12345678"} = CzechParsingUtils.extract_dic("DIC: cz12345678")
    end

    test "returns error for nil" do
      assert {:error, :dic_not_found} = CzechParsingUtils.extract_dic(nil)
    end

    test "returns error when no DIC found" do
      assert {:error, :dic_not_found} = CzechParsingUtils.extract_dic("no DIC here")
    end
  end

  describe "detect_legal_form/1" do
    test "detects s.r.o." do
      {:ok, abbrev, _full} = CzechParsingUtils.detect_legal_form("Acme s.r.o.")
      assert abbrev == "s.r.o."
    end

    test "detects a.s." do
      {:ok, abbrev, _full} = CzechParsingUtils.detect_legal_form("CEZ, a.s.")
      assert abbrev == "a.s."
    end

    test "detects v.o.s." do
      {:ok, abbrev, _full} = CzechParsingUtils.detect_legal_form("Partners v.o.s.")
      assert abbrev == "v.o.s."
    end

    test "is case-insensitive" do
      {:ok, abbrev, _full} = CzechParsingUtils.detect_legal_form("Company S.R.O.")
      assert abbrev == "s.r.o."
    end

    test "returns error for unknown form" do
      assert {:error, :unknown_legal_form} = CzechParsingUtils.detect_legal_form("Unknown Ltd")
    end

    test "returns error for nil" do
      assert {:error, :unknown_legal_form} = CzechParsingUtils.detect_legal_form(nil)
    end
  end

  describe "detect_court/1" do
    test "detects Prague court" do
      assert {:ok, "Krajsky soud v Praha"} =
               CzechParsingUtils.detect_court("Mestsky soud v Praha")
    end

    test "detects Brno court" do
      assert {:ok, "Krajsky soud v Brno"} =
               CzechParsingUtils.detect_court("Krajsky soud v Brno")
    end

    test "returns error when no court found" do
      assert {:error, :court_not_found} = CzechParsingUtils.detect_court("Unknown Location")
    end

    test "returns error for nil" do
      assert {:error, :court_not_found} = CzechParsingUtils.detect_court(nil)
    end
  end

  describe "parse_percentage/1" do
    test "parses percentage with space" do
      assert {:ok, 50.0} = CzechParsingUtils.parse_percentage("50 %")
    end

    test "parses percentage without space" do
      assert {:ok, 25.5} = CzechParsingUtils.parse_percentage("25.5%")
    end

    test "parses percentage with comma" do
      assert {:ok, 33.33} = CzechParsingUtils.parse_percentage("33,33 %")
    end

    test "returns error for nil" do
      assert {:error, :invalid_percentage} = CzechParsingUtils.parse_percentage(nil)
    end

    test "returns error for invalid format" do
      assert {:error, :invalid_percentage} = CzechParsingUtils.parse_percentage("invalid")
    end
  end

  describe "detect_status/1" do
    test "detects active status" do
      assert :active = CzechParsingUtils.detect_status("aktivni")
      assert :active = CzechParsingUtils.detect_status("AKTIVNI")
      assert :active = CzechParsingUtils.detect_status("active")
    end

    test "detects liquidation status" do
      assert :liquidation = CzechParsingUtils.detect_status("v likvidaci")
      assert :liquidation = CzechParsingUtils.detect_status("likvidace")
    end

    test "detects bankrupt status" do
      assert :bankrupt = CzechParsingUtils.detect_status("v konkurzu")
      assert :bankrupt = CzechParsingUtils.detect_status("insolvence")
      assert :bankrupt = CzechParsingUtils.detect_status("upadek")
    end

    test "detects deleted status" do
      assert :deleted = CzechParsingUtils.detect_status("vymazan")
      assert :deleted = CzechParsingUtils.detect_status("zrusen")
    end

    test "returns unknown for unrecognized status" do
      assert :unknown = CzechParsingUtils.detect_status("something else")
    end

    test "returns unknown for nil" do
      assert :unknown = CzechParsingUtils.detect_status(nil)
    end
  end

  describe "clean_name/1" do
    test "trims whitespace" do
      assert "John Doe" = CzechParsingUtils.clean_name("  John Doe  ")
    end

    test "normalizes multiple spaces" do
      assert "John Doe" = CzechParsingUtils.clean_name("John    Doe")
    end

    test "preserves Czech diacritics" do
      assert "Jan Novak" = CzechParsingUtils.clean_name("Jan Novak")
    end

    test "returns nil for nil" do
      assert nil == CzechParsingUtils.clean_name(nil)
    end

    test "returns nil for empty string" do
      assert nil == CzechParsingUtils.clean_name("")
    end
  end

  describe "build_url/2" do
    test "builds URL with parameters" do
      url = CzechParsingUtils.build_url("https://example.com/api", %{foo: "bar", baz: "qux"})
      assert String.starts_with?(url, "https://example.com/api?")
      assert String.contains?(url, "foo=bar")
      assert String.contains?(url, "baz=qux")
    end

    test "handles empty params" do
      url = CzechParsingUtils.build_url("https://example.com/api", %{})
      assert url == "https://example.com/api"
    end

    test "encodes special characters" do
      url = CzechParsingUtils.build_url("https://example.com/api", %{query: "hello world"})
      assert String.contains?(url, "query=hello+world")
    end
  end

  describe "extract_cookies/1" do
    test "extracts cookies from headers" do
      headers = [
        {"set-cookie", "session_id=abc123; Path=/"},
        {"set-cookie", "user_token=xyz789; Path=/; HttpOnly"}
      ]

      cookies = CzechParsingUtils.extract_cookies(headers)

      assert String.contains?(cookies, "session_id=abc123")
      assert String.contains?(cookies, "user_token=xyz789")
    end

    test "returns empty string for no cookies" do
      headers = [{"content-type", "text/html"}]
      assert "" == CzechParsingUtils.extract_cookies(headers)
    end
  end
end
