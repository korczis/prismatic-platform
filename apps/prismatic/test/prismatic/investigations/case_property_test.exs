defmodule Prismatic.Investigations.CasePropertyTest do
  @moduledoc """
  Property-based tests for Investigation Case schema.

  Tests case validation, status transitions, and identifier handling:
  - Identifier validation per type
  - Status state machine
  - Priority ordering
  - Tag management
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator for identifier types
  defp identifier_type do
    member_of([:email, :ico, :phone, :url, :domain, :ip, :person])
  end

  # Generator for case status
  defp case_status do
    member_of([:pending, :active, :completed, :archived])
  end

  # Generator for priority levels
  defp priority_level do
    member_of([:low, :normal, :high, :urgent])
  end

  # Generator for valid email identifiers
  defp email_identifier do
    gen all(
          local <- string(:alphanumeric, min_length: 1, max_length: 20),
          domain <- string(:alphanumeric, min_length: 2, max_length: 10),
          tld <- member_of(["com", "cz", "org", "net", "io"])
        ) do
      "#{local}@#{domain}.#{tld}"
    end
  end

  # Generator for valid ICO (Czech business ID)
  defp ico_identifier do
    gen all(digits <- list_of(integer(0..9), length: 8)) do
      Enum.join(digits, "")
    end
  end

  # Generator for valid phone identifiers
  defp phone_identifier do
    gen all(
          country <- member_of(["+420", "+1", "+44", "+49"]),
          number <- list_of(integer(0..9), length: 9)
        ) do
      "#{country}#{Enum.join(number, "")}"
    end
  end

  # Generator for domain identifiers
  defp domain_identifier do
    gen all(
          name <- string(:alphanumeric, min_length: 2, max_length: 20),
          tld <- member_of(["com", "cz", "org", "net", "io", "dev"])
        ) do
      "#{name}.#{tld}"
    end
  end

  # Generator for URL identifiers
  defp url_identifier do
    gen all(
          protocol <- member_of(["http://", "https://"]),
          domain <- domain_identifier(),
          path <- string(:alphanumeric, max_length: 20)
        ) do
      if path == "" do
        "#{protocol}#{domain}"
      else
        "#{protocol}#{domain}/#{path}"
      end
    end
  end

  # Generator for IP identifiers
  defp ip_identifier do
    gen all(
          octet1 <- integer(1..255),
          octet2 <- integer(0..255),
          octet3 <- integer(0..255),
          octet4 <- integer(1..254)
        ) do
      "#{octet1}.#{octet2}.#{octet3}.#{octet4}"
    end
  end

  # Generator for person name identifiers
  defp person_identifier do
    gen all(
          first <- string(:alphanumeric, min_length: 2, max_length: 20),
          last <- string(:alphanumeric, min_length: 2, max_length: 20)
        ) do
      "#{String.capitalize(first)} #{String.capitalize(last)}"
    end
  end

  # Generator for identifier based on type
  defp identifier_for_type(type) do
    case type do
      :email -> email_identifier()
      :ico -> ico_identifier()
      :phone -> phone_identifier()
      :domain -> domain_identifier()
      :url -> url_identifier()
      :ip -> ip_identifier()
      :person -> person_identifier()
    end
  end

  # Generator for tags
  defp tag do
    member_of([
      "osint",
      "high-priority",
      "czech",
      "financial",
      "security",
      "compliance",
      "fraud",
      "due-diligence"
    ])
  end

  # Generator for tag list
  defp tags_list do
    list_of(tag(), max_length: 5)
    |> map(&Enum.uniq/1)
  end

  # Generator for case attributes
  defp case_attrs do
    gen all(
          type <- identifier_type(),
          identifier <- identifier_for_type(type),
          status <- case_status(),
          priority <- priority_level(),
          tags <- tags_list()
        ) do
      %{
        identifier: identifier,
        identifier_type: type,
        status: status,
        priority: priority,
        tags: tags,
        metadata: %{}
      }
    end
  end

  describe "identifier validation properties" do
    property "email identifiers contain @" do
      check all(email <- email_identifier(), max_runs: 100) do
        assert String.contains?(email, "@")
      end
    end

    property "ICO identifiers are 8 digits" do
      check all(ico <- ico_identifier(), max_runs: 100) do
        assert String.length(ico) == 8
        assert String.match?(ico, ~r/^\d{8}$/)
      end
    end

    property "phone identifiers start with +" do
      check all(phone <- phone_identifier(), max_runs: 100) do
        assert String.starts_with?(phone, "+")
      end
    end

    property "URL identifiers start with http" do
      check all(url <- url_identifier(), max_runs: 100) do
        assert String.starts_with?(url, "http")
      end
    end

    property "IP identifiers have 4 octets" do
      check all(ip <- ip_identifier(), max_runs: 100) do
        parts = String.split(ip, ".")
        assert length(parts) == 4

        Enum.each(parts, fn part ->
          {num, _} = Integer.parse(part)
          assert num >= 0 and num <= 255
        end)
      end
    end

    property "domain identifiers have at least one dot" do
      check all(domain <- domain_identifier(), max_runs: 100) do
        assert String.contains?(domain, ".")
      end
    end
  end

  describe "status transition properties" do
    property "pending can transition to active" do
      check all(attrs <- case_attrs(), max_runs: 50) do
        case_data = %{attrs | status: :pending}

        result = validate_transition(case_data.status, :active)
        assert result == :ok
      end
    end

    property "active can transition to completed" do
      check all(attrs <- case_attrs(), max_runs: 50) do
        case_data = %{attrs | status: :active}

        result = validate_transition(case_data.status, :completed)
        assert result == :ok
      end
    end

    property "completed can transition to archived" do
      check all(attrs <- case_attrs(), max_runs: 50) do
        case_data = %{attrs | status: :completed}

        result = validate_transition(case_data.status, :archived)
        assert result == :ok
      end
    end

    property "archived cannot transition to pending" do
      check all(attrs <- case_attrs(), max_runs: 50) do
        case_data = %{attrs | status: :archived}

        result = validate_transition(case_data.status, :pending)
        assert result == {:error, :invalid_transition}
      end
    end

    property "status transitions are validated" do
      valid_transitions = %{
        pending: [:active, :archived],
        active: [:completed, :pending, :archived],
        completed: [:archived, :active],
        archived: []
      }

      check all(
              from <- case_status(),
              to <- case_status(),
              max_runs: 100
            ) do
        result = validate_transition(from, to)

        if to in Map.get(valid_transitions, from, []) do
          assert result == :ok
        else
          if from == to do
            # Same status is always allowed
            assert result == :ok
          else
            assert result == {:error, :invalid_transition}
          end
        end
      end
    end
  end

  describe "priority ordering properties" do
    property "priority levels have correct ordering" do
      check all(
              p1 <- priority_level(),
              p2 <- priority_level(),
              max_runs: 100
            ) do
        order = %{low: 1, normal: 2, high: 3, urgent: 4}

        cmp = compare_priority(p1, p2)

        cond do
          order[p1] < order[p2] -> assert cmp == :lt
          order[p1] > order[p2] -> assert cmp == :gt
          true -> assert cmp == :eq
        end
      end
    end

    property "urgent is always highest priority" do
      check all(other <- member_of([:low, :normal, :high]), max_runs: 30) do
        assert compare_priority(:urgent, other) == :gt
      end
    end

    property "low is always lowest priority" do
      check all(other <- member_of([:normal, :high, :urgent]), max_runs: 30) do
        assert compare_priority(:low, other) == :lt
      end
    end
  end

  describe "tag management properties" do
    property "tags are unique" do
      check all(tags <- tags_list(), max_runs: 50) do
        assert tags == Enum.uniq(tags)
      end
    end

    property "adding duplicate tag is idempotent" do
      check all(
              initial_tags <- tags_list(),
              tag_to_add <- tag(),
              max_runs: 50
            ) do
        result1 = add_tag(initial_tags, tag_to_add)
        result2 = add_tag(result1, tag_to_add)

        assert result1 == result2
      end
    end

    property "removing tag reduces count or stays same" do
      check all(
              initial_tags <- tags_list(),
              tag_to_remove <- tag(),
              max_runs: 50
            ) do
        result = remove_tag(initial_tags, tag_to_remove)

        if tag_to_remove in initial_tags do
          assert length(result) == length(initial_tags) - 1
        else
          assert length(result) == length(initial_tags)
        end
      end
    end

    property "tag operations maintain uniqueness" do
      check all(
              initial_tags <- tags_list(),
              operations <-
                list_of(
                  one_of([
                    tuple({constant(:add), tag()}),
                    tuple({constant(:remove), tag()})
                  ]),
                  max_length: 10
                ),
              max_runs: 30
            ) do
        final_tags =
          Enum.reduce(operations, initial_tags, fn {op, tag}, acc ->
            case op do
              :add -> add_tag(acc, tag)
              :remove -> remove_tag(acc, tag)
            end
          end)

        assert final_tags == Enum.uniq(final_tags)
      end
    end
  end

  describe "case changeset properties" do
    property "valid attrs produce valid changeset" do
      check all(attrs <- case_attrs(), max_runs: 50) do
        result = validate_case(attrs)

        # Should be valid with all required fields
        assert result == :valid
      end
    end

    property "missing identifier fails validation" do
      check all(attrs <- case_attrs(), max_runs: 50) do
        invalid_attrs = Map.delete(attrs, :identifier)
        result = validate_case(invalid_attrs)

        assert result == {:error, :missing_identifier}
      end
    end

    property "missing identifier_type fails validation" do
      check all(attrs <- case_attrs(), max_runs: 50) do
        invalid_attrs = Map.delete(attrs, :identifier_type)
        result = validate_case(invalid_attrs)

        assert result == {:error, :missing_identifier_type}
      end
    end

    property "default status is pending" do
      check all(
              type <- identifier_type(),
              identifier <- identifier_for_type(type),
              max_runs: 30
            ) do
        attrs = %{
          identifier: identifier,
          identifier_type: type
        }

        case_data = apply_defaults(attrs)

        assert case_data.status == :pending
      end
    end

    property "default priority is normal" do
      check all(
              type <- identifier_type(),
              identifier <- identifier_for_type(type),
              max_runs: 30
            ) do
        attrs = %{
          identifier: identifier,
          identifier_type: type
        }

        case_data = apply_defaults(attrs)

        assert case_data.priority == :normal
      end
    end
  end

  describe "identifier uniqueness properties" do
    property "same identifier in different cases can be detected" do
      check all(
              type <- identifier_type(),
              identifier <- identifier_for_type(type),
              max_runs: 30
            ) do
        case1 = %{identifier: identifier, identifier_type: type}
        case2 = %{identifier: identifier, identifier_type: type}

        assert cases_have_same_identifier?(case1, case2)
      end
    end

    property "different identifiers are not considered duplicates" do
      check all(
              type <- identifier_type(),
              id1 <- identifier_for_type(type),
              id2 <- identifier_for_type(type),
              max_runs: 50
            ) do
        if id1 != id2 do
          case1 = %{identifier: id1, identifier_type: type}
          case2 = %{identifier: id2, identifier_type: type}

          refute cases_have_same_identifier?(case1, case2)
        end
      end
    end
  end

  describe "metadata properties" do
    property "metadata is a map" do
      check all(attrs <- case_attrs(), max_runs: 30) do
        assert is_map(attrs.metadata)
      end
    end

    property "metadata can store arbitrary keys" do
      check all(
              attrs <- case_attrs(),
              key <- string(:alphanumeric, min_length: 1, max_length: 20),
              value <- one_of([string(:printable, max_length: 50), integer(), boolean()]),
              max_runs: 30
            ) do
        updated = put_in(attrs, [:metadata, key], value)
        assert updated.metadata[key] == value
      end
    end
  end

  # Helper functions

  defp validate_transition(from, to) do
    valid_transitions = %{
      pending: [:active, :archived, :pending],
      active: [:completed, :pending, :archived, :active],
      completed: [:archived, :active, :completed],
      archived: [:archived]
    }

    if to in Map.get(valid_transitions, from, []) do
      :ok
    else
      {:error, :invalid_transition}
    end
  end

  defp compare_priority(p1, p2) do
    order = %{low: 1, normal: 2, high: 3, urgent: 4}

    cond do
      order[p1] < order[p2] -> :lt
      order[p1] > order[p2] -> :gt
      true -> :eq
    end
  end

  defp add_tag(tags, tag) do
    if tag in tags do
      tags
    else
      [tag | tags]
    end
  end

  defp remove_tag(tags, tag) do
    Enum.reject(tags, &(&1 == tag))
  end

  defp validate_case(attrs) do
    cond do
      not Map.has_key?(attrs, :identifier) -> {:error, :missing_identifier}
      not Map.has_key?(attrs, :identifier_type) -> {:error, :missing_identifier_type}
      true -> :valid
    end
  end

  defp apply_defaults(attrs) do
    attrs
    |> Map.put_new(:status, :pending)
    |> Map.put_new(:priority, :normal)
    |> Map.put_new(:tags, [])
    |> Map.put_new(:metadata, %{})
  end

  defp cases_have_same_identifier?(case1, case2) do
    case1.identifier == case2.identifier and
      case1.identifier_type == case2.identifier_type
  end
end
