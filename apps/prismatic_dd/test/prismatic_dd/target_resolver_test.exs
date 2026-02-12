defmodule PrismaticDd.TargetResolverTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.TargetResolver

  describe "resolve/2" do
    test "resolves Czech ICO (8 digits) as company" do
      assert {:ok, target} = TargetResolver.resolve("12345678")
      assert target.type == :company
      assert target.query == "12345678"
      assert target.identifiers == %{"ico" => "12345678"}
      assert target.display_name =~ "12345678"
    end

    test "resolves email address" do
      assert {:ok, target} = TargetResolver.resolve("jan.novak@example.com")
      assert target.type == :email
      assert target.identifiers == %{"email" => "jan.novak@example.com"}
    end

    test "resolves domain name" do
      assert {:ok, target} = TargetResolver.resolve("example.com")
      assert target.type == :domain
      assert target.identifiers == %{"domain" => "example.com"}
    end

    test "resolves IP address v4" do
      assert {:ok, target} = TargetResolver.resolve("192.168.1.1")
      assert target.type == :ip
      assert target.display_name == "IP 192.168.1.1"
    end

    test "resolves company name with suffix" do
      assert {:ok, target} = TargetResolver.resolve("Acme Corp s.r.o.")
      assert target.type == :company
    end

    test "resolves free text as query" do
      assert {:ok, target} = TargetResolver.resolve("Jan Novak")
      assert target.type == :query
      assert target.query == "Jan Novak"
    end

    test "forced type overrides auto-detection" do
      assert {:ok, target} = TargetResolver.resolve("Jan Novak", type: :person)
      assert target.type == :person
    end

    test "extra identifiers are merged" do
      assert {:ok, target} =
               TargetResolver.resolve("Firma s.r.o.", identifiers: %{"ico" => "99999999"})

      assert target.identifiers == %{"ico" => "99999999"}
    end

    test "returns error for nil input" do
      assert {:error, :empty_input} = TargetResolver.resolve(nil)
    end

    test "returns error for empty string" do
      assert {:error, :empty_input} = TargetResolver.resolve("")
    end

    test "returns error for whitespace-only string" do
      assert {:error, :empty_input} = TargetResolver.resolve("   ")
    end

    test "trims whitespace from input" do
      assert {:ok, target} = TargetResolver.resolve("  12345678  ")
      assert target.query == "12345678"
      assert target.type == :company
    end
  end

  describe "detect_type/1" do
    test "detects ICO" do
      assert TargetResolver.detect_type("12345678") == :company
    end

    test "detects email" do
      assert TargetResolver.detect_type("user@example.com") == :email
    end

    test "detects domain" do
      assert TargetResolver.detect_type("example.com") == :domain
    end

    test "detects IP" do
      assert TargetResolver.detect_type("10.0.0.1") == :ip
    end
  end

  describe "entity_type_for/1" do
    test "maps company to company" do
      assert TargetResolver.entity_type_for(:company) == :company
    end

    test "maps person to person" do
      assert TargetResolver.entity_type_for(:person) == :person
    end

    test "maps domain to domain" do
      assert TargetResolver.entity_type_for(:domain) == :domain
    end

    test "maps email to person" do
      assert TargetResolver.entity_type_for(:email) == :person
    end

    test "maps ip to asset" do
      assert TargetResolver.entity_type_for(:ip) == :asset
    end
  end

  describe "available_types/0" do
    test "returns list of type tuples" do
      types = TargetResolver.available_types()
      assert is_list(types)
      assert length(types) > 0
      assert Enum.all?(types, fn {type, label} -> is_atom(type) and is_binary(label) end)
    end

    test "includes company and person types" do
      types = TargetResolver.available_types() |> Enum.map(&elem(&1, 0))
      assert :company in types
      assert :person in types
    end
  end
end
