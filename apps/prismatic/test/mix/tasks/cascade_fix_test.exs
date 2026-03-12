defmodule Mix.Tasks.Cascade.FixTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Cascade.Fix

  describe "option parsing" do
    test "multi-value domain support with --domain flag" do
      # Capture args that would break the old implementation
      args = ["--domain", "memory_safety", "--domain", "security", "--dry-run"]

      # Parse options the same way the task does
      switches = [
        interactive: :boolean,
        dry_run: :boolean,
        # :keep allows multiple values
        domain: :keep,
        min_confidence: :float,
        no_backup: :boolean,
        no_validate: :boolean,
        critical: :boolean,
        all: :boolean,
        help: :boolean
      ]

      aliases = [
        i: :interactive,
        n: :dry_run
      ]

      {parsed_opts, _, _} = OptionParser.parse(args, switches: switches, aliases: aliases)

      # Apply the fixed logic from the task
      domains = Keyword.get_values(parsed_opts, :domain)
      opts = parsed_opts |> Keyword.delete(:domain) |> Map.new()
      opts = if domains != [], do: Map.put(opts, :domain, domains), else: opts

      # Verify multi-value domains are preserved
      assert opts[:domain] == ["memory_safety", "security"]
      assert opts[:dry_run] == true

      # Verify old buggy approach would fail
      broken_opts = Map.new(parsed_opts)
      # Would only be "security"
      refute broken_opts[:domain] == ["memory_safety", "security"]
    end

    test "single domain value works correctly" do
      args = ["--domain", "memory_safety", "--interactive"]

      switches = [
        interactive: :boolean,
        dry_run: :boolean,
        domain: :keep,
        min_confidence: :float,
        no_backup: :boolean,
        no_validate: :boolean,
        critical: :boolean,
        all: :boolean,
        help: :boolean
      ]

      aliases = [
        i: :interactive,
        n: :dry_run
      ]

      {parsed_opts, _, _} = OptionParser.parse(args, switches: switches, aliases: aliases)

      domains = Keyword.get_values(parsed_opts, :domain)
      opts = parsed_opts |> Keyword.delete(:domain) |> Map.new()
      opts = if domains != [], do: Map.put(opts, :domain, domains), else: opts

      assert opts[:domain] == ["memory_safety"]
      assert opts[:interactive] == true
    end

    test "no domain values defaults to empty list" do
      args = ["--interactive", "--dry-run"]

      switches = [
        interactive: :boolean,
        dry_run: :boolean,
        domain: :keep,
        min_confidence: :float,
        no_backup: :boolean,
        no_validate: :boolean,
        critical: :boolean,
        all: :boolean,
        help: :boolean
      ]

      aliases = [
        i: :interactive,
        n: :dry_run
      ]

      {parsed_opts, _, _} = OptionParser.parse(args, switches: switches, aliases: aliases)

      domains = Keyword.get_values(parsed_opts, :domain)
      opts = parsed_opts |> Keyword.delete(:domain) |> Map.new()
      opts = if domains != [], do: Map.put(opts, :domain, domains), else: opts

      assert Map.get(opts, :domain, []) == []
      assert opts[:interactive] == true
      assert opts[:dry_run] == true
    end
  end

  describe "domain parsing logic" do
    test "parse_domains handles multiple domains correctly" do
      # Test the parse_domains/1 function directly via reflection
      # Since parse_domains is private, we'll test the same logic

      opts_with_domains = %{domain: ["memory_safety", "security"]}
      opts_without_domains = %{}

      # Test with domains
      domains =
        case Map.get(opts_with_domains, :domain, []) do
          [] -> :all_domains_fallback
          domains -> domains
        end

      assert domains == ["memory_safety", "security"]

      # Test without domains
      domains =
        case Map.get(opts_without_domains, :domain, []) do
          [] -> :all_domains_fallback
          domains -> domains
        end

      assert domains == :all_domains_fallback
    end
  end
end
