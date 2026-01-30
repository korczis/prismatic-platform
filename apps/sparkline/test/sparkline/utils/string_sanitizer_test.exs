defmodule Sparkline.Utils.StringSanitizerTest do
  use ExUnit.Case, async: true

  alias Sparkline.Utils.StringSanitizer

  describe "sanitize_utf8/1" do
    test "preserves valid UTF-8 strings" do
      assert "hello world" = StringSanitizer.sanitize_utf8("hello world")
      assert "emoji 🚀 test" = StringSanitizer.sanitize_utf8("emoji 🚀 test")
      assert "中文字符" = StringSanitizer.sanitize_utf8("中文字符")
    end

    test "replaces invalid UTF-8 sequences" do
      # Invalid UTF-8 sequence that causes Jason.EncodeError
      invalid = <<0xF0, 0x28, 0x8C, 0x28>>
      result = StringSanitizer.sanitize_utf8(invalid)
      # Result should be valid UTF-8 now
      assert String.valid?(result)

      # Another problematic sequence
      invalid2 = <<0xFF, 0xFE>>
      result = StringSanitizer.sanitize_utf8(invalid2)
      assert String.contains?(result, "�")
    end

    test "handles mixed valid and invalid sequences" do
      # Build a string with valid and invalid parts
      # <<0xF0>> alone is invalid but Elixir keeps it as is
      mixed = "valid " <> <<0xF0>> <> " more valid"
      result = StringSanitizer.sanitize_utf8(mixed)
      # The exact output depends on how the invalid byte is handled
      # Unicode module may stop at first invalid byte
      assert String.contains?(result, "valid")
      # Result should be valid UTF-8
      assert String.valid?(result)
    end

    test "handles nil and non-string values" do
      assert nil == StringSanitizer.sanitize_utf8(nil)
      assert 123 == StringSanitizer.sanitize_utf8(123)
      assert :atom == StringSanitizer.sanitize_utf8(:atom)
    end
  end

  describe "sanitize_data/1" do
    test "recursively sanitizes maps" do
      data = %{
        valid: "hello",
        invalid: <<0xF0, 0x28>>,
        nested: %{
          emoji: "🚀",
          bad: <<0xFF>>
        }
      }

      result = StringSanitizer.sanitize_data(data)

      assert result.valid == "hello"
      # After sanitization, invalid bytes should be replaced
      assert String.valid?(result.invalid)
      assert result.nested.emoji == "🚀"
      assert String.valid?(result.nested.bad)
    end

    test "sanitizes lists" do
      data = ["valid", <<0xF0>>, "emoji 🚀", <<0x28, 0x8C>>]
      result = StringSanitizer.sanitize_data(data)

      # All strings in result should be valid UTF-8
      assert Enum.all?(result, fn item ->
               (is_binary(item) && String.valid?(item)) || !is_binary(item)
             end)
    end

    test "handles complex nested structures" do
      data = %{
        users: [
          %{name: "John", bio: <<0xF0>> <> " developer"},
          %{name: "Jane", bio: "emoji user 🚀"}
        ],
        metadata: %{
          tags: ["valid", <<0xFF>>, "tag"],
          count: 42
        }
      }

      result = StringSanitizer.sanitize_data(data)

      # Check that all strings in result are valid UTF-8
      assert String.valid?(hd(result.users).bio)
      assert Enum.at(result.users, 1).bio == "emoji user 🚀"
      assert String.valid?(Enum.at(result.metadata.tags, 1))
      assert result.metadata.count == 42
    end

    test "preserves structs and special types" do
      datetime = DateTime.utc_now()

      data = %{
        timestamp: datetime,
        decimal: Decimal.new("10.50"),
        atom: :test,
        boolean: true
      }

      result = StringSanitizer.sanitize_data(data)

      assert result.timestamp == datetime
      assert result.decimal == Decimal.new("10.50")
      assert result.atom == :test
      assert result.boolean == true
    end
  end

  describe "valid_utf8?/1" do
    test "correctly identifies valid UTF-8" do
      assert StringSanitizer.valid_utf8?("hello world")
      assert StringSanitizer.valid_utf8?("emoji 🚀 test")
      assert StringSanitizer.valid_utf8?("中文")
    end

    test "correctly identifies invalid UTF-8" do
      refute StringSanitizer.valid_utf8?(<<0xF0, 0x28, 0x8C, 0x28>>)
      refute StringSanitizer.valid_utf8?(<<0xFF, 0xFE>>)
      refute StringSanitizer.valid_utf8?(<<0xF0>>)
    end

    test "handles non-string values" do
      refute StringSanitizer.valid_utf8?(nil)
      refute StringSanitizer.valid_utf8?(123)
      refute StringSanitizer.valid_utf8?(:atom)
    end
  end
end
