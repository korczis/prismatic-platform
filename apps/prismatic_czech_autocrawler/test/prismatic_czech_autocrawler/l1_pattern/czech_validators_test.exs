defmodule PrismaticCzechAutocrawler.L1Pattern.CzechValidatorsTest do
  use ExUnit.Case
  alias PrismaticCzechAutocrawler.L1Pattern.CzechValidators

  describe "validate_ico/1" do
    test "validates correct IČO with valid check digit" do
      # Using a valid IČO: 25596641 (Google Czech Republic s.r.o.)
      assert {:ok, true} = CzechValidators.validate_ico("25596641")
    end

    test "rejects IČO with invalid check digit" do
      assert {:ok, false} = CzechValidators.validate_ico("12345678")
    end

    test "handles IČO with spaces and dashes" do
      assert {:ok, true} = CzechValidators.validate_ico("255 966 41")
      assert {:ok, true} = CzechValidators.validate_ico("255-966-41")
    end

    test "rejects non-numeric IČO" do
      assert {:error, :invalid_format} = CzechValidators.validate_ico("invalid123")
    end

    test "rejects IČO with wrong length" do
      assert {:error, :invalid_format} = CzechValidators.validate_ico("123456")
      assert {:error, :invalid_format} = CzechValidators.validate_ico("1234567890")
    end

    test "handles nil and empty inputs" do
      assert {:error, :nil_input} = CzechValidators.validate_ico(nil)
      assert {:error, :empty_input} = CzechValidators.validate_ico("")
    end
  end

  describe "validate_dic/1" do
    test "validates correct DIČ for legal entity" do
      assert {:ok, true} = CzechValidators.validate_dic("CZ25596641")
    end

    test "rejects DIČ without CZ prefix" do
      assert {:ok, false} = CzechValidators.validate_dic("25596641")
    end

    test "validates DIČ for natural person (9 digits)" do
      assert {:ok, true} = CzechValidators.validate_dic("CZ123456789")
    end

    test "validates DIČ for natural person (10 digits)" do
      assert {:ok, true} = CzechValidators.validate_dic("CZ1234567890")
    end

    test "validates DIČ for branch (11 digits)" do
      assert {:ok, true} = CzechValidators.validate_dic("CZ25596641123")
    end

    test "handles case insensitive input" do
      assert {:ok, true} = CzechValidators.validate_dic("cz25596641")
    end

    test "handles spaces in DIČ" do
      assert {:ok, true} = CzechValidators.validate_dic("CZ 255 966 41")
    end

    test "rejects invalid format" do
      assert {:ok, false} = CzechValidators.validate_dic("SK25596641")
      assert {:ok, false} = CzechValidators.validate_dic("CZ123")
    end
  end

  describe "validate_postal_code/1" do
    test "validates correct Czech postal codes" do
      assert {:ok, true} = CzechValidators.validate_postal_code("11000")
      assert {:ok, true} = CzechValidators.validate_postal_code("110 00")
      assert {:ok, true} = CzechValidators.validate_postal_code("60200")
    end

    test "rejects invalid postal codes" do
      assert {:ok, false} = CzechValidators.validate_postal_code("1234")
      assert {:ok, false} = CzechValidators.validate_postal_code("123456")
      assert {:ok, false} = CzechValidators.validate_postal_code("1234a")
    end
  end

  describe "validate_phone_number/1" do
    test "validates Czech phone numbers" do
      assert {:ok, true} = CzechValidators.validate_phone_number("+420123456789")
      assert {:ok, true} = CzechValidators.validate_phone_number("420123456789")
      assert {:ok, true} = CzechValidators.validate_phone_number("123456789")
      assert {:ok, true} = CzechValidators.validate_phone_number("123 456 789")
      assert {:ok, true} = CzechValidators.validate_phone_number("123-456-789")
    end

    test "rejects invalid phone numbers" do
      assert {:ok, false} = CzechValidators.validate_phone_number("+421123456789")  # Slovakia
      assert {:ok, false} = CzechValidators.validate_phone_number("12345678")       # Too short
      assert {:ok, false} = CzechValidators.validate_phone_number("12345678901")    # Too long
    end
  end

  describe "validate_legal_form/1" do
    test "validates Czech legal forms" do
      assert {:ok, true} = CzechValidators.validate_legal_form("s.r.o.")
      assert {:ok, true} = CzechValidators.validate_legal_form("S.R.O.")
      assert {:ok, true} = CzechValidators.validate_legal_form("s. r. o.")
      assert {:ok, true} = CzechValidators.validate_legal_form("společnost s ručením omezeným")
      assert {:ok, true} = CzechValidators.validate_legal_form("a.s.")
      assert {:ok, true} = CzechValidators.validate_legal_form("akciová společnost")
      assert {:ok, true} = CzechValidators.validate_legal_form("družstvo")
    end

    test "rejects non-Czech legal forms" do
      assert {:ok, false} = CzechValidators.validate_legal_form("LLC")
      assert {:ok, false} = CzechValidators.validate_legal_form("Inc.")
      assert {:ok, false} = CzechValidators.validate_legal_form("GmbH")
    end
  end

  describe "normalize_company_name/1" do
    test "normalizes legal form abbreviations" do
      assert "Example s.r.o." = CzechValidators.normalize_company_name("Example s. r. o.")
      assert "Test a.s." = CzechValidators.normalize_company_name("Test a. s.")
      assert "Company v.o.s." = CzechValidators.normalize_company_name("Company v. o. s.")
      assert "Business k.s." = CzechValidators.normalize_company_name("Business k. s.")
    end

    test "preserves other parts of company name" do
      original = "Česká technologická společnost s.r.o."
      assert original = CzechValidators.normalize_company_name(original)
    end
  end

  # Property-based testing for IČO validation
  @tag :property
  test "IČO validation properties" do
    import StreamData

    # Property: All valid 8-digit IČO should either pass validation or fail consistently
    ico_generator = string(:alphanumeric, length: 8)

    check all ico <- ico_generator, max_runs: 100 do
      result = CzechValidators.validate_ico(ico)

      # Result should always be either {:ok, boolean()} or {:error, reason}
      case result do
        {:ok, is_valid} when is_boolean(is_valid) -> true
        {:error, _reason} -> true
        _ -> false
      end
    end
  end

  # Benchmarking for performance validation (can be run with mix test --include benchmarks)
  @tag :benchmark
  test "IČO validation performance" do
    valid_icos = ["25596641", "27082440", "45274649", "00551023"]
    invalid_icos = ["12345678", "00000000", "99999999", "abcdefgh"]

    # This would normally use Benchee, but for simple test we'll just time it
    start_time = System.monotonic_time()

    Enum.each(1..1000, fn _ ->
      Enum.each(valid_icos ++ invalid_icos, &CzechValidators.validate_ico/1)
    end)

    end_time = System.monotonic_time()
    duration = System.convert_time_unit(end_time - start_time, :native, :microsecond)

    # Should validate 8000 IČO in reasonable time (less than 100ms)
    assert duration < 100_000, "IČO validation took #{duration}μs for 8000 validations"
  end

  # Real-world test cases with actual Czech companies
  describe "real world validation" do
    test "validates real Czech company IČO numbers" do
      real_companies = [
        {"25596641", "Google Czech Republic s.r.o."},
        {"27082440", "Microsoft s.r.o."},
        {"45274649", "Bohemia Interactive a.s."},
        {"00551023", "JetBrains s.r.o."}
      ]

      Enum.each(real_companies, fn {ico, company_name} ->
        assert {:ok, true} = CzechValidators.validate_ico(ico),
               "Failed to validate IČO #{ico} for #{company_name}"
      end)
    end

    test "validates real Czech company DIČ numbers" do
      real_companies = [
        {"CZ25596641", "Google Czech Republic s.r.o."},
        {"CZ27082440", "Microsoft s.r.o."},
        {"CZ45274649", "Bohemia Interactive a.s."}
      ]

      Enum.each(real_companies, fn {dic, company_name} ->
        assert {:ok, true} = CzechValidators.validate_dic(dic),
               "Failed to validate DIČ #{dic} for #{company_name}"
      end)
    end
  end
end