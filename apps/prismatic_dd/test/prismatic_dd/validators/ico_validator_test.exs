defmodule PrismaticDd.Validators.IcoValidatorTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Validators.IcoValidator

  describe "valid_checksum?/1" do
    # Known valid Czech ICOs
    test "validates known valid ICOs" do
      valid_icos = [
        "27074358",
        "25788001",
        "26168685"
      ]

      for ico <- valid_icos do
        assert IcoValidator.valid_checksum?(ico), "Expected #{ico} to be valid"
      end
    end

    test "rejects known invalid ICOs" do
      invalid_icos = [
        "12345678",
        "11111111",
        "99999999"
      ]

      for ico <- invalid_icos do
        refute IcoValidator.valid_checksum?(ico), "Expected #{ico} to be invalid"
      end
    end

    test "rejects nil" do
      refute IcoValidator.valid_checksum?(nil)
    end

    test "rejects empty string" do
      refute IcoValidator.valid_checksum?("")
    end

    test "rejects non-8-digit strings" do
      refute IcoValidator.valid_checksum?("1234567")
      refute IcoValidator.valid_checksum?("123456789")
      refute IcoValidator.valid_checksum?("abc")
    end

    test "rejects strings with non-digit characters" do
      refute IcoValidator.valid_checksum?("1234567a")
      refute IcoValidator.valid_checksum?("abcdefgh")
      refute IcoValidator.valid_checksum?("1234 567")
    end

    test "rejects all-zeros" do
      refute IcoValidator.valid_checksum?("00000000")
    end

    test "deterministic - same input always returns same result" do
      ico = "27074358"
      results = for _ <- 1..100, do: IcoValidator.valid_checksum?(ico)
      assert Enum.all?(results, & &1)
    end
  end
end
