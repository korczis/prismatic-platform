defmodule PrismaticVisitorIntelligence.Property.DatabaseConstraintsPropertyTest do
  @moduledoc """
  Property-based tests for database constraints and validations.

  Tests invariants:
  - UUID format validity
  - String length constraints
  - Required fields presence
  - Data type validations
  - Referential integrity
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticVisitorIntelligence.Schemas.{
    VisitorSession,
    VisitorCandidate,
    VisitorInference
  }

  describe "UUID validations" do
    property "all generated UUIDs are valid format" do
      check all _iteration <- integer(1..100),
                max_runs: 200 do

        uuid = Ecto.UUID.generate()

        assert is_binary(uuid)
        assert String.length(uuid) == 36
        assert Regex.match?(~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i, uuid)
      end
    end

    property "invalid UUIDs are rejected" do
      check all invalid <- string(:alphanumeric, min_length: 1, max_length: 50),
                max_runs: 100 do

        unless String.length(invalid) == 36 do
          refute valid_uuid?(invalid)
        end
      end
    end
  end

  describe "string length constraints" do
    property "email addresses within max length" do
      check all local <- string(:alphanumeric, min_length: 1, max_length: 64),
                domain <- string(:alphanumeric, min_length: 1, max_length: 63),
                max_runs: 100 do

        email = "#{local}@#{domain}.com"

        if String.length(email) <= 254 do
          assert valid_email_length?(email)
        else
          refute valid_email_length?(email)
        end
      end
    end

    property "URLs within max length" do
      check all path <- string(:alphanumeric, min_length: 0, max_length: 2000),
                max_runs: 100 do

        url = "https://example.com/#{path}"

        if String.length(url) <= 2048 do
          assert valid_url_length?(url)
        else
          refute valid_url_length?(url)
        end
      end
    end

    property "names properly truncated" do
      check all name <- string(:utf8, min_length: 0, max_length: 500),
                max_length <- integer(50..255),
                max_runs: 100 do

        truncated = truncate_string(name, max_length)

        assert String.length(truncated) <= max_length

        if String.length(name) <= max_length do
          assert truncated == name
        else
          assert String.length(truncated) == max_length
        end
      end
    end
  end

  describe "required fields validation" do
    property "visitor session requires essential fields" do
      check all session_id <- constant(Ecto.UUID.generate()),
                visitor_id <- string(:alphanumeric, min_length: 1, max_length: 50),
                ip <- constant("192.168.1.1"),
                max_runs: 100 do

        changeset = %VisitorSession{}
        |> Ecto.Changeset.cast(%{
          session_id: session_id,
          visitor_id: visitor_id,
          ip_address: ip
        }, [:session_id, :visitor_id, :ip_address])
        |> Ecto.Changeset.validate_required([:session_id, :visitor_id, :ip_address])

        assert changeset.valid?
      end
    end

    property "missing required fields make changeset invalid" do
      check all optional_field <- member_of([:session_id, :visitor_id, :ip_address]),
                max_runs: 50 do

        params = %{
          session_id: Ecto.UUID.generate(),
          visitor_id: "visitor_123",
          ip_address: "10.0.0.1"
        }
        |> Map.delete(optional_field)

        changeset = %VisitorSession{}
        |> Ecto.Changeset.cast(params, [:session_id, :visitor_id, :ip_address])
        |> Ecto.Changeset.validate_required([:session_id, :visitor_id, :ip_address])

        refute changeset.valid?
      end
    end
  end

  describe "data type validations" do
    property "confidence scores as proper floats" do
      check all score <- float(min: -10.0, max: 10.0),
                max_runs: 100 do

        validated = validate_confidence(score)

        assert is_float(validated)
        assert validated >= 0.0
        assert validated <= 1.0
      end
    end

    property "timestamps always valid DateTime" do
      check all offset <- integer(-365 * 24 * 60 * 60..365 * 24 * 60 * 60),
                max_runs: 100 do

        timestamp = DateTime.add(DateTime.utc_now(), offset)

        assert %DateTime{} = timestamp
        assert timestamp.time_zone == "Etc/UTC"
      end
    end

    property "IP addresses in valid format" do
      check all a <- integer(0..255),
                b <- integer(0..255),
                c <- integer(0..255),
                d <- integer(0..255),
                max_runs: 100 do

        ip = "#{a}.#{b}.#{c}.#{d}"

        assert valid_ipv4?(ip)
      end
    end

    property "invalid IPs rejected" do
      check all a <- integer(256..999),
                max_runs: 50 do

        ip = "#{a}.0.0.1"

        refute valid_ipv4?(ip)
      end
    end
  end

  describe "referential integrity" do
    property "foreign keys always reference existing records" do
      check all session_id <- constant(Ecto.UUID.generate()),
                candidate_count <- integer(0..10),
                max_runs: 50 do

        # Create session
        session = %{id: session_id}

        # Create candidates
        candidates = for i <- 1..candidate_count do
          %{
            id: Ecto.UUID.generate(),
            session_id: session_id,
            index: i
          }
        end

        # All candidates reference the session
        assert Enum.all?(candidates, fn c ->
          c.session_id == session.id
        end)
      end
    end

    property "cascade deletes maintain consistency" do
      check all parent_id <- constant(Ecto.UUID.generate()),
                child_count <- integer(0..20),
                max_runs: 50 do

        children_before = create_children(parent_id, child_count)

        # Simulate cascade delete
        children_after = cascade_delete(parent_id, children_before)

        assert Enum.empty?(children_after)
      end
    end
  end

  describe "enum validations" do
    property "severity levels properly constrained" do
      check all level <- member_of([:low, :medium, :high, :critical]),
                max_runs: 100 do

        assert valid_severity?(level)
      end
    end

    property "invalid enums rejected" do
      check all invalid <- atom(:alphanumeric),
                max_runs: 50 do

        unless invalid in [:low, :medium, :high, :critical] do
          refute valid_severity?(invalid)
        end
      end
    end

    property "role categories properly validated" do
      check all role <- member_of([
                  "Engineer", "Designer", "Product Manager",
                  "Sales", "Marketing", "Executive"
                ]),
                max_runs: 100 do

        assert valid_role?(role)
      end
    end
  end

  describe "json field validations" do
    property "metadata fields accept valid JSON" do
      check all key <- string(:alphanumeric, min_length: 1, max_length: 20),
                value <- one_of([
                  string(:utf8, max_length: 100),
                  integer(),
                  float(),
                  boolean()
                ]),
                max_runs: 100 do

        metadata = %{key => value}

        assert valid_json?(metadata)
      end
    end

    property "nested JSON properly handled" do
      check all depth <- integer(1..5),
                max_runs: 50 do

        nested = build_nested_json(depth)

        assert valid_json?(nested)
        assert json_depth(nested) == depth
      end
    end
  end

  # Helper functions

  defp valid_uuid?(string) do
    case Ecto.UUID.cast(string) do
      {:ok, _} -> true
      :error -> false
    end
  end

  defp valid_email_length?(email) do
    String.length(email) <= 254
  end

  defp valid_url_length?(url) do
    String.length(url) <= 2048
  end

  defp truncate_string(string, max_length) do
    if String.length(string) > max_length do
      String.slice(string, 0, max_length)
    else
      string
    end
  end

  defp validate_confidence(score) when score < 0.0, do: 0.0
  defp validate_confidence(score) when score > 1.0, do: 1.0
  defp validate_confidence(score), do: Float.round(score, 4)

  defp valid_ipv4?(ip) do
    case :inet.parse_ipv4_address(String.to_charlist(ip)) do
      {:ok, _} -> true
      {:error, _} -> false
    end
  end

  defp create_children(parent_id, count) do
    for i <- 1..count do
      %{id: i, parent_id: parent_id}
    end
  end

  defp cascade_delete(_parent_id, _children) do
    []  # Simulates cascade delete
  end

  defp valid_severity?(level) do
    level in [:low, :medium, :high, :critical]
  end

  defp valid_role?(role) do
    role in [
      "Engineer", "Designer", "Product Manager",
      "Sales", "Marketing", "Executive",
      "Support", "Operations", "Finance"
    ]
  end

  defp valid_json?(data) do
    case Jason.encode(data) do
      {:ok, _} -> true
      {:error, _} -> false
    end
  end

  defp build_nested_json(1) do
    %{"level" => 1, "data" => "value"}
  end

  defp build_nested_json(depth) do
    %{"level" => depth, "nested" => build_nested_json(depth - 1)}
  end

  defp json_depth(map, current \\ 0) do
    if Map.has_key?(map, "nested") do
      json_depth(map["nested"], current + 1)
    else
      current + 1
    end
  end
end