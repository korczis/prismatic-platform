defmodule Prismatic.Epistemic.Entity do
  @moduledoc """
  Entity normalization types for epistemic pipeline.

  Minimum viable entity types for Wave-1 sources:
  - Email
  - Domain
  - IP
  - Company (IČO)
  - Person

  ## Relationship Types

  - `domain_resolves_to_ip`
  - `domain_has_mx`
  - `company_exists_in_registry`
  - `company_has_statutory_rep`
  - `email_linked_to_domain`
  - `person_is_representative_of`

  ## GitLab Tracking

  - EPIC: #119 Epistemic Pipeline B+A
  - Issue: #123 EP-004 Entity Normalization Schema
  """

  @type entity_type :: :email | :domain | :ip | :company | :person

  @type email :: %{
          type: :email,
          address: String.t(),
          domain_part: String.t(),
          local_part: String.t(),
          verified: boolean() | nil
        }

  @type domain :: %{
          type: :domain,
          name: String.t(),
          tld: String.t(),
          registrar: String.t() | nil
        }

  @type ip :: %{
          type: :ip,
          address: String.t(),
          version: :v4 | :v6,
          asn: String.t() | nil,
          geo: map() | nil
        }

  @type company :: %{
          type: :company,
          ico: String.t(),
          name: String.t() | nil,
          legal_form: String.t() | nil,
          address: String.t() | nil
        }

  @type person :: %{
          type: :person,
          name: String.t(),
          roles: [map()]
        }

  @type entity :: email() | domain() | ip() | company() | person()

  @doc """
  Create an email entity from an address.
  """
  @spec email(String.t()) :: email()
  def email(address) when is_binary(address) do
    [local_part, domain_part] =
      case String.split(address, "@") do
        [local, domain] -> [local, domain]
        _ -> [address, ""]
      end

    %{
      type: :email,
      address: address,
      domain_part: domain_part,
      local_part: local_part,
      verified: nil
    }
  end

  @doc """
  Create a domain entity from a domain name.
  """
  @spec domain(String.t()) :: domain()
  def domain(name) when is_binary(name) do
    tld =
      name
      |> String.split(".")
      |> List.last()
      |> String.downcase()

    %{
      type: :domain,
      name: String.downcase(name),
      tld: tld,
      registrar: nil
    }
  end

  @doc """
  Create an IP entity from an address.
  """
  @spec ip(String.t()) :: ip()
  def ip(address) when is_binary(address) do
    version = if String.contains?(address, ":"), do: :v6, else: :v4

    %{
      type: :ip,
      address: address,
      version: version,
      asn: nil,
      geo: nil
    }
  end

  @doc """
  Create a company entity from IČO.
  """
  @spec company(String.t()) :: company()
  def company(ico) when is_binary(ico) do
    # Normalize IČO to 8 digits
    normalized_ico = ico |> String.replace(~r/\s/, "") |> String.pad_leading(8, "0")

    %{
      type: :company,
      ico: normalized_ico,
      name: nil,
      legal_form: nil,
      address: nil
    }
  end

  @doc """
  Create a person entity from name.
  """
  @spec person(String.t()) :: person()
  def person(name) when is_binary(name) do
    %{
      type: :person,
      name: name,
      roles: []
    }
  end

  @doc """
  Get entity type from entity map.
  """
  @spec entity_type(entity()) :: entity_type()
  def entity_type(%{type: type}), do: type

  @doc """
  Get canonical identifier for entity (for deduplication/grouping).
  """
  @spec canonical_id(entity()) :: String.t()
  def canonical_id(%{type: :email, address: address}), do: "email:#{String.downcase(address)}"
  def canonical_id(%{type: :domain, name: name}), do: "domain:#{String.downcase(name)}"
  def canonical_id(%{type: :ip, address: address}), do: "ip:#{address}"
  def canonical_id(%{type: :company, ico: ico}), do: "company:#{ico}"
  def canonical_id(%{type: :person, name: name}), do: "person:#{String.downcase(name)}"

  @doc """
  Get sources that can provide data for this entity type.
  """
  @spec applicable_sources(entity()) :: [atom()]
  def applicable_sources(%{type: :email}), do: [:github_public]
  def applicable_sources(%{type: :domain}), do: [:dns_resolver, :http_fetch]
  def applicable_sources(%{type: :ip}), do: [:dns_resolver]
  def applicable_sources(%{type: :company}), do: [:cz_ares, :cz_or]
  def applicable_sources(%{type: :person}), do: [:cz_or, :github_public]
end
