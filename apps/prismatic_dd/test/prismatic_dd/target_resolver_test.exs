defmodule PrismaticDd.TargetResolverTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.TargetResolver

  # ---------------------------------------------------------------------------
  # resolve/2 - empty / invalid input
  # ---------------------------------------------------------------------------
  describe "resolve/2 with empty or invalid input" do
    test "returns error for nil input" do
      assert {:error, :empty_input} = TargetResolver.resolve(nil)
    end

    test "returns error for empty string" do
      assert {:error, :empty_input} = TargetResolver.resolve("")
    end

    test "returns error for whitespace-only string" do
      assert {:error, :empty_input} = TargetResolver.resolve("   ")
    end

    test "returns error for tab-only string" do
      assert {:error, :empty_input} = TargetResolver.resolve("\t\t")
    end

    test "returns error for newline-only string" do
      assert {:error, :empty_input} = TargetResolver.resolve("\n\n")
    end

    test "returns error for mixed whitespace string" do
      assert {:error, :empty_input} = TargetResolver.resolve("  \t\n  ")
    end

    test "returns error for non-binary input (integer)" do
      assert {:error, :invalid_input} = TargetResolver.resolve(12_345_678)
    end

    test "returns error for non-binary input (atom)" do
      assert {:error, :invalid_input} = TargetResolver.resolve(:company)
    end

    test "returns error for non-binary input (list)" do
      assert {:error, :invalid_input} = TargetResolver.resolve([1, 2, 3])
    end

    test "returns error for non-binary input (map)" do
      assert {:error, :invalid_input} = TargetResolver.resolve(%{name: "test"})
    end
  end

  # ---------------------------------------------------------------------------
  # resolve/2 - auto-detection: Czech ICO (8 digits)
  # ---------------------------------------------------------------------------
  describe "resolve/2 auto-detects Czech ICO" do
    test "resolves 8-digit string as company with ICO identifier" do
      assert {:ok, target} = TargetResolver.resolve("12345678")
      assert target.type == :company
      assert target.query == "12345678"
      assert target.identifiers == %{"ico" => "12345678"}
    end

    test "sets display_name to 'Company ICO <ico>' for ICO" do
      assert {:ok, target} = TargetResolver.resolve("12345678")
      assert target.display_name == "Company ICO 12345678"
    end

    test "resolves all-zero ICO" do
      assert {:ok, target} = TargetResolver.resolve("00000000")
      assert target.type == :company
      assert target.identifiers == %{"ico" => "00000000"}
    end

    test "trims whitespace and still detects ICO" do
      assert {:ok, target} = TargetResolver.resolve("  12345678  ")
      assert target.query == "12345678"
      assert target.type == :company
      assert target.identifiers == %{"ico" => "12345678"}
    end

    test "7-digit string is NOT an ICO" do
      assert {:ok, target} = TargetResolver.resolve("1234567")
      assert target.type != :company
    end

    test "9-digit string is NOT an ICO" do
      assert {:ok, target} = TargetResolver.resolve("123456789")
      assert target.type != :company
    end

    test "8-char string with letters is NOT an ICO" do
      assert {:ok, target} = TargetResolver.resolve("1234567A")
      assert target.type != :company || target.identifiers["ico"] == nil
    end
  end

  # ---------------------------------------------------------------------------
  # resolve/2 - auto-detection: IP addresses
  # ---------------------------------------------------------------------------
  describe "resolve/2 auto-detects IP addresses" do
    test "resolves IPv4 address" do
      assert {:ok, target} = TargetResolver.resolve("192.168.1.1")
      assert target.type == :ip
      assert target.identifiers == %{}
    end

    test "display_name for IPv4 is 'IP <address>'" do
      assert {:ok, target} = TargetResolver.resolve("192.168.1.1")
      assert target.display_name == "IP 192.168.1.1"
    end

    test "resolves IPv4 loopback" do
      assert {:ok, target} = TargetResolver.resolve("127.0.0.1")
      assert target.type == :ip
    end

    test "resolves IPv4 broadcast" do
      assert {:ok, target} = TargetResolver.resolve("255.255.255.255")
      assert target.type == :ip
    end

    test "resolves IPv4 zero address" do
      assert {:ok, target} = TargetResolver.resolve("0.0.0.0")
      assert target.type == :ip
    end

    test "resolves IPv6 address" do
      assert {:ok, target} = TargetResolver.resolve("::1")
      assert target.type == :ip
    end

    test "resolves full IPv6 address" do
      assert {:ok, target} = TargetResolver.resolve("2001:0db8:85a3:0000:0000:8a2e:0370:7334")
      assert target.type == :ip
    end

    test "resolves abbreviated IPv6 address" do
      assert {:ok, target} = TargetResolver.resolve("fe80::1")
      assert target.type == :ip
    end

    test "display_name for IPv6 includes 'IP' prefix" do
      assert {:ok, target} = TargetResolver.resolve("::1")
      assert target.display_name == "IP ::1"
    end
  end

  # ---------------------------------------------------------------------------
  # resolve/2 - auto-detection: email addresses
  # ---------------------------------------------------------------------------
  describe "resolve/2 auto-detects email addresses" do
    test "resolves standard email" do
      assert {:ok, target} = TargetResolver.resolve("jan.novak@example.com")
      assert target.type == :email
      assert target.identifiers == %{"email" => "jan.novak@example.com"}
    end

    test "display_name for email is the email itself" do
      assert {:ok, target} = TargetResolver.resolve("user@test.org")
      assert target.display_name == "user@test.org"
    end

    test "resolves email with subdomain" do
      assert {:ok, target} = TargetResolver.resolve("user@mail.example.com")
      assert target.type == :email
    end

    test "resolves email with plus addressing" do
      assert {:ok, target} = TargetResolver.resolve("user+tag@example.com")
      assert target.type == :email
    end

    test "resolves email with dots in local part" do
      assert {:ok, target} = TargetResolver.resolve("first.last@example.com")
      assert target.type == :email
      assert target.identifiers["email"] == "first.last@example.com"
    end

    test "resolves email with hyphen in domain" do
      assert {:ok, target} = TargetResolver.resolve("user@my-domain.com")
      assert target.type == :email
    end
  end

  # ---------------------------------------------------------------------------
  # resolve/2 - auto-detection: domain names
  # ---------------------------------------------------------------------------
  describe "resolve/2 auto-detects domain names" do
    test "resolves standard .com domain" do
      assert {:ok, target} = TargetResolver.resolve("example.com")
      assert target.type == :domain
      assert target.identifiers == %{"domain" => "example.com"}
    end

    test "display_name for domain is the domain itself" do
      assert {:ok, target} = TargetResolver.resolve("example.com")
      assert target.display_name == "example.com"
    end

    test "resolves .cz domain" do
      assert {:ok, target} = TargetResolver.resolve("seznam.cz")
      assert target.type == :domain
    end

    test "resolves .org domain" do
      assert {:ok, target} = TargetResolver.resolve("wikipedia.org")
      assert target.type == :domain
    end

    test "resolves domain with hyphen" do
      assert {:ok, target} = TargetResolver.resolve("my-site.com")
      assert target.type == :domain
    end

    test "resolves domain with numbers" do
      assert {:ok, target} = TargetResolver.resolve("site123.com")
      assert target.type == :domain
    end

    test "single char subdomain resolves as domain" do
      # domain regex requires at least 1 char before dot
      assert {:ok, target} = TargetResolver.resolve("a.com")
      # Single char may not match the domain regex (requires 1-63 chars total)
      # The regex allows single char: [a-zA-Z0-9] followed by optional middle + optional end
      # "a.com" -> first char 'a', middle is empty, optional end char empty, then ".com"
      # This should match based on the regex
      assert target.type == :domain
    end
  end

  # ---------------------------------------------------------------------------
  # resolve/2 - auto-detection: company names (suffix heuristic)
  # ---------------------------------------------------------------------------
  describe "resolve/2 auto-detects company names by suffix" do
    @company_inputs [
      {"Firma s.r.o.", "s.r.o."},
      {"Velka Firma a.s.", "a.s."},
      {"Obchod v.o.s.", "v.o.s."},
      {"Podnik k.s.", "k.s."},
      {"Zivnostnik s.p.", "s.p."},
      {"Big Corp", "corp"},
      {"Acme Inc", "inc"},
      {"British Ltd", "ltd"},
      {"Deutsche GmbH", "gmbh"},
      {"Swiss AG", "ag"},
      {"Czech SRO", "sro"}
    ]

    for {input, suffix} <- @company_inputs do
      test "detects '#{input}' as company (suffix: #{suffix})" do
        assert {:ok, target} = TargetResolver.resolve(unquote(input))
        assert target.type == :company
        assert target.identifiers == %{}
      end
    end

    test "company name display_name is the input itself" do
      assert {:ok, target} = TargetResolver.resolve("Firma s.r.o.")
      assert target.display_name == "Firma s.r.o."
    end

    test "suffix detection is case-insensitive" do
      assert {:ok, target} = TargetResolver.resolve("FIRMA S.R.O.")
      assert target.type == :company

      assert {:ok, target2} = TargetResolver.resolve("big GMBH company")
      assert target2.type == :company
    end
  end

  # ---------------------------------------------------------------------------
  # resolve/2 - auto-detection: free-text query fallback
  # ---------------------------------------------------------------------------
  describe "resolve/2 falls back to query type" do
    test "plain name resolves as query" do
      assert {:ok, target} = TargetResolver.resolve("Jan Novak")
      assert target.type == :query
      assert target.query == "Jan Novak"
    end

    test "display_name for query is the input" do
      assert {:ok, target} = TargetResolver.resolve("Jan Novak")
      assert target.display_name == "Jan Novak"
    end

    test "random text resolves as query" do
      assert {:ok, target} = TargetResolver.resolve("some random search text")
      assert target.type == :query
    end

    test "single word resolves as query" do
      assert {:ok, target} = TargetResolver.resolve("hello")
      assert target.type == :query
    end

    test "short numeric string is detected as IP by inet" do
      # :inet.parse_address treats bare integers like "42" as valid IPv4 addresses
      assert {:ok, target} = TargetResolver.resolve("42")
      assert target.type == :ip
    end

    test "non-numeric, non-suffix text resolves as query" do
      assert {:ok, target} = TargetResolver.resolve("something unknown")
      assert target.type == :query
    end
  end

  # ---------------------------------------------------------------------------
  # resolve/2 - forced type override
  # ---------------------------------------------------------------------------
  describe "resolve/2 with forced :type option" do
    test "forces :person type on free text" do
      assert {:ok, target} = TargetResolver.resolve("Jan Novak", type: :person)
      assert target.type == :person
      assert target.query == "Jan Novak"
    end

    test "forces :person type even on ICO-like input" do
      assert {:ok, target} = TargetResolver.resolve("12345678", type: :person)
      assert target.type == :person
      # When forced to :person, detect_identifiers returns %{} for non-matching types
      assert target.identifiers == %{}
    end

    test "forces :company type on ICO input and extracts ICO identifier" do
      assert {:ok, target} = TargetResolver.resolve("12345678", type: :company)
      assert target.type == :company
      assert target.identifiers == %{"ico" => "12345678"}
    end

    test "forces :company type on non-ICO input with no ICO identifier" do
      assert {:ok, target} = TargetResolver.resolve("Some Name", type: :company)
      assert target.type == :company
      assert target.identifiers == %{}
    end

    test "forces :email type and extracts email identifier" do
      assert {:ok, target} = TargetResolver.resolve("user@test.com", type: :email)
      assert target.type == :email
      assert target.identifiers == %{"email" => "user@test.com"}
    end

    test "forces :email type on non-email input still sets email identifier" do
      assert {:ok, target} = TargetResolver.resolve("not-an-email", type: :email)
      assert target.type == :email
      # detect_identifiers for :email always sets the email key
      assert target.identifiers == %{"email" => "not-an-email"}
    end

    test "forces :domain type and extracts domain identifier" do
      assert {:ok, target} = TargetResolver.resolve("example.com", type: :domain)
      assert target.type == :domain
      assert target.identifiers == %{"domain" => "example.com"}
    end

    test "forces :domain type on non-domain input still sets domain identifier" do
      assert {:ok, target} = TargetResolver.resolve("not-a-domain", type: :domain)
      assert target.type == :domain
      assert target.identifiers == %{"domain" => "not-a-domain"}
    end

    test "forces :ip type with empty identifiers" do
      assert {:ok, target} = TargetResolver.resolve("192.168.1.1", type: :ip)
      assert target.type == :ip
      assert target.identifiers == %{}
    end

    test "forces :query type with empty identifiers" do
      assert {:ok, target} = TargetResolver.resolve("anything", type: :query)
      assert target.type == :query
      assert target.identifiers == %{}
    end
  end

  # ---------------------------------------------------------------------------
  # resolve/2 - extra :identifiers option
  # ---------------------------------------------------------------------------
  describe "resolve/2 with :identifiers option" do
    test "merges extra identifiers with auto-detected ones" do
      assert {:ok, target} =
               TargetResolver.resolve("12345678", identifiers: %{"custom" => "value"})

      assert target.type == :company
      assert target.identifiers == %{"ico" => "12345678", "custom" => "value"}
    end

    test "extra identifiers override auto-detected on key collision" do
      assert {:ok, target} =
               TargetResolver.resolve("12345678", identifiers: %{"ico" => "99999999"})

      # Map.merge(auto, extra) - extra overrides auto
      assert target.identifiers == %{"ico" => "99999999"}
    end

    test "extra identifiers on query type with no auto-detected" do
      assert {:ok, target} =
               TargetResolver.resolve("Jan Novak", identifiers: %{"ref" => "abc123"})

      assert target.type == :query
      assert target.identifiers == %{"ref" => "abc123"}
    end

    test "extra identifiers combined with forced type" do
      assert {:ok, target} =
               TargetResolver.resolve("Jan Novak",
                 type: :person,
                 identifiers: %{"dob" => "1990-01-01"}
               )

      assert target.type == :person
      assert target.identifiers == %{"dob" => "1990-01-01"}
    end

    test "empty extra identifiers do not affect result" do
      assert {:ok, target} = TargetResolver.resolve("12345678", identifiers: %{})
      assert target.identifiers == %{"ico" => "12345678"}
    end
  end

  # ---------------------------------------------------------------------------
  # resolve/2 - display_name construction
  # ---------------------------------------------------------------------------
  describe "resolve/2 display_name for each type" do
    test "company with ICO: 'Company ICO <ico>'" do
      assert {:ok, target} = TargetResolver.resolve("12345678")
      assert target.display_name == "Company ICO 12345678"
    end

    test "company with ICO from extra identifiers also uses ICO display" do
      assert {:ok, target} =
               TargetResolver.resolve("Firma s.r.o.", identifiers: %{"ico" => "87654321"})

      assert target.display_name == "Company ICO 87654321"
    end

    test "company without ICO: display_name is the input" do
      assert {:ok, target} = TargetResolver.resolve("Firma s.r.o.")
      assert target.display_name == "Firma s.r.o."
    end

    test "email: display_name is the email" do
      assert {:ok, target} = TargetResolver.resolve("test@example.com")
      assert target.display_name == "test@example.com"
    end

    test "domain: display_name is the domain" do
      assert {:ok, target} = TargetResolver.resolve("example.com")
      assert target.display_name == "example.com"
    end

    test "ip: display_name is 'IP <address>'" do
      assert {:ok, target} = TargetResolver.resolve("10.0.0.1")
      assert target.display_name == "IP 10.0.0.1"
    end

    test "query: display_name is the input" do
      assert {:ok, target} = TargetResolver.resolve("free text search")
      assert target.display_name == "free text search"
    end

    test "person (forced): display_name is the input" do
      assert {:ok, target} = TargetResolver.resolve("Jan Novak", type: :person)
      assert target.display_name == "Jan Novak"
    end
  end

  # ---------------------------------------------------------------------------
  # resolve/2 - return structure completeness
  # ---------------------------------------------------------------------------
  describe "resolve/2 returns complete target map" do
    test "all required keys are present" do
      assert {:ok, target} = TargetResolver.resolve("12345678")
      assert Map.has_key?(target, :type)
      assert Map.has_key?(target, :query)
      assert Map.has_key?(target, :identifiers)
      assert Map.has_key?(target, :display_name)
    end

    test "type is always an atom" do
      assert {:ok, target} = TargetResolver.resolve("anything")
      assert is_atom(target.type)
    end

    test "query is always a string" do
      assert {:ok, target} = TargetResolver.resolve("anything")
      assert is_binary(target.query)
    end

    test "identifiers is always a map" do
      assert {:ok, target} = TargetResolver.resolve("anything")
      assert is_map(target.identifiers)
    end

    test "display_name is always a string" do
      assert {:ok, target} = TargetResolver.resolve("anything")
      assert is_binary(target.display_name)
    end
  end

  # ---------------------------------------------------------------------------
  # resolve/2 - detection priority (IP before email/domain)
  # ---------------------------------------------------------------------------
  describe "resolve/2 detection priority" do
    test "IP detection takes priority over domain detection" do
      # "10.0.0.1" could naively match domain regex but should be detected as IP
      assert {:ok, target} = TargetResolver.resolve("10.0.0.1")
      assert target.type == :ip
    end

    test "ICO detection takes priority over everything" do
      # 8-digit number checked first
      assert {:ok, target} = TargetResolver.resolve("12345678")
      assert target.type == :company
    end

    test "email detection takes priority over domain" do
      # "user@example.com" - email should win over domain
      assert {:ok, target} = TargetResolver.resolve("user@example.com")
      assert target.type == :email
    end
  end

  # ---------------------------------------------------------------------------
  # detect_type/1
  # ---------------------------------------------------------------------------
  describe "detect_type/1" do
    test "detects ICO (8 digits)" do
      assert TargetResolver.detect_type("12345678") == :company
    end

    test "detects email" do
      assert TargetResolver.detect_type("user@example.com") == :email
    end

    test "detects domain" do
      assert TargetResolver.detect_type("example.com") == :domain
    end

    test "detects IPv4" do
      assert TargetResolver.detect_type("10.0.0.1") == :ip
    end

    test "detects IPv6" do
      assert TargetResolver.detect_type("::1") == :ip
    end

    test "detects company name by suffix" do
      assert TargetResolver.detect_type("Firma s.r.o.") == :company
    end

    test "falls back to query for unrecognized input" do
      assert TargetResolver.detect_type("random text") == :query
    end

    test "trims whitespace before detection" do
      assert TargetResolver.detect_type("  12345678  ") == :company
    end

    test "detects single name as query" do
      assert TargetResolver.detect_type("Jan Novak") == :query
    end
  end

  # ---------------------------------------------------------------------------
  # entity_type_for/1
  # ---------------------------------------------------------------------------
  describe "entity_type_for/1" do
    test "maps :company to :company" do
      assert TargetResolver.entity_type_for(:company) == :company
    end

    test "maps :person to :person" do
      assert TargetResolver.entity_type_for(:person) == :person
    end

    test "maps :domain to :domain" do
      assert TargetResolver.entity_type_for(:domain) == :domain
    end

    test "maps :ip to :asset" do
      assert TargetResolver.entity_type_for(:ip) == :asset
    end

    test "maps :email to :person" do
      assert TargetResolver.entity_type_for(:email) == :person
    end

    test "maps :query to :document" do
      assert TargetResolver.entity_type_for(:query) == :document
    end

    test "all target types have entity type mappings" do
      target_types = [:company, :person, :domain, :ip, :email, :query]

      for type <- target_types do
        result = TargetResolver.entity_type_for(type)
        assert is_atom(result), "entity_type_for(#{inspect(type)}) should return an atom"
      end
    end

    test "return values are valid entity types" do
      valid_entity_types = [:person, :company, :domain, :asset, :document]

      target_types = [:company, :person, :domain, :ip, :email, :query]

      for type <- target_types do
        result = TargetResolver.entity_type_for(type)
        assert result in valid_entity_types,
               "entity_type_for(#{inspect(type)}) returned #{inspect(result)}, expected one of #{inspect(valid_entity_types)}"
      end
    end
  end

  # ---------------------------------------------------------------------------
  # available_types/0
  # ---------------------------------------------------------------------------
  describe "available_types/0" do
    test "returns a non-empty list" do
      types = TargetResolver.available_types()
      assert is_list(types)
      assert length(types) > 0
    end

    test "returns exactly 6 types" do
      assert length(TargetResolver.available_types()) == 6
    end

    test "each element is a {atom, binary} tuple" do
      for {type, label} <- TargetResolver.available_types() do
        assert is_atom(type), "Expected atom, got #{inspect(type)}"
        assert is_binary(label), "Expected string label, got #{inspect(label)}"
      end
    end

    test "includes all expected target types" do
      type_atoms = TargetResolver.available_types() |> Enum.map(&elem(&1, 0))

      assert :company in type_atoms
      assert :person in type_atoms
      assert :domain in type_atoms
      assert :email in type_atoms
      assert :ip in type_atoms
      assert :query in type_atoms
    end

    test "labels are non-empty strings" do
      for {_type, label} <- TargetResolver.available_types() do
        assert String.length(label) > 0
      end
    end

    test "company label mentions ICO or name" do
      {_type, label} =
        Enum.find(TargetResolver.available_types(), fn {t, _} -> t == :company end)

      assert label =~ "ICO" or label =~ "name"
    end

    test "types are returned in a stable order" do
      first_call = TargetResolver.available_types()
      second_call = TargetResolver.available_types()
      assert first_call == second_call
    end
  end

  # ---------------------------------------------------------------------------
  # Edge cases and boundary conditions
  # ---------------------------------------------------------------------------
  describe "edge cases" do
    test "very long input is handled gracefully" do
      long_input = String.duplicate("a", 10_000)
      assert {:ok, target} = TargetResolver.resolve(long_input)
      assert target.type == :query
      assert target.query == long_input
    end

    test "unicode input is handled" do
      assert {:ok, target} = TargetResolver.resolve("Prihlasky")
      assert target.type == :query
    end

    test "czech characters in company name" do
      assert {:ok, target} = TargetResolver.resolve("Ceska s.r.o.")
      assert target.type == :company
    end

    test "input with special characters" do
      assert {:ok, target} = TargetResolver.resolve("test & company")
      assert target.type == :query
    end

    test "input with leading/trailing newlines is trimmed" do
      assert {:ok, target} = TargetResolver.resolve("\n12345678\n")
      assert target.query == "12345678"
      assert target.type == :company
    end

    test "domain-like string that is actually an IP is detected as IP" do
      # Ensure IP detection takes priority
      assert {:ok, target} = TargetResolver.resolve("1.2.3.4")
      assert target.type == :ip
    end

    test "8-digit string that starts with zero" do
      assert {:ok, target} = TargetResolver.resolve("00123456")
      assert target.type == :company
      assert target.identifiers == %{"ico" => "00123456"}
    end

    test "resolve with both :type and :identifiers options" do
      assert {:ok, target} =
               TargetResolver.resolve("Test Subject",
                 type: :person,
                 identifiers: %{"ssn" => "123456/7890", "role" => "director"}
               )

      assert target.type == :person
      assert target.identifiers == %{"ssn" => "123456/7890", "role" => "director"}
      assert target.query == "Test Subject"
    end

    test "forced company type on ICO merges extra identifiers" do
      assert {:ok, target} =
               TargetResolver.resolve("12345678",
                 type: :company,
                 identifiers: %{"name" => "Test Firm"}
               )

      assert target.type == :company
      # auto-detected ico + extra name
      assert target.identifiers == %{"ico" => "12345678", "name" => "Test Firm"}
    end

    test "email identifier from forced type merges with extra identifiers" do
      assert {:ok, target} =
               TargetResolver.resolve("user@test.com",
                 type: :email,
                 identifiers: %{"verified" => "true"}
               )

      assert target.identifiers == %{"email" => "user@test.com", "verified" => "true"}
    end
  end
end
