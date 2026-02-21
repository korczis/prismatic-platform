defmodule Mix.Tasks.Security.AuditTest do
  use ExUnit.Case, async: true

  @audit_option_spec [
    strict: [
      format: :string,
      output: :string,
      ci: :boolean,
      verbose: :boolean,
      json: :boolean,
      skip_deps: :boolean,
      skip_sobelow: :boolean
    ],
    aliases: [f: :format, o: :output, v: :verbose, j: :json]
  ]

  describe "option parsing" do
    test "accepts --format json flag" do
      {opts, _} = OptionParser.parse!(["--format", "json"], @audit_option_spec)
      assert opts[:format] == "json"
    end

    test "accepts --json shorthand flag" do
      {opts, _} = OptionParser.parse!(["--json"], @audit_option_spec)
      assert opts[:json] == true
    end

    test "accepts -j shorthand alias" do
      {opts, _} = OptionParser.parse!(["-j"], @audit_option_spec)
      assert opts[:json] == true
    end

    test "accepts --ci flag" do
      {opts, _} = OptionParser.parse!(["--ci"], @audit_option_spec)
      assert opts[:ci] == true
    end

    test "accepts skip flags" do
      {opts, _} = OptionParser.parse!(["--skip-deps", "--skip-sobelow"], @audit_option_spec)
      assert opts[:skip_deps] == true
      assert opts[:skip_sobelow] == true
    end

    test "accepts --output flag" do
      {opts, _} = OptionParser.parse!(["--output", "/tmp/report.json"], @audit_option_spec)
      assert opts[:output] == "/tmp/report.json"
    end

    test "combines multiple flags" do
      {opts, _} =
        OptionParser.parse!(
          ["--json", "--ci", "--skip-deps", "--verbose"],
          @audit_option_spec
        )

      assert opts[:json] == true
      assert opts[:ci] == true
      assert opts[:skip_deps] == true
      assert opts[:verbose] == true
    end
  end
end
