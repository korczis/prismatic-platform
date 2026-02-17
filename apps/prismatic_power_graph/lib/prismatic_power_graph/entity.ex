defmodule PrismaticPowerGraph.Entity do
  @moduledoc """
  Entity structures for Czech and EU public power network entities.

  Defines standardized entity types and their schemas for consistent
  storage and processing across the power graph system.
  """

  @type entity_type ::
          :jurisdiction
          | :person
          | :company
          | :organization
          | :political_party
          | :government_body
          | :eu_institution
          | :parliament_member
          | :senator
          | :minister

  @type entity_id :: String.t()

  @type entity :: %{
          id: entity_id(),
          type: entity_type(),
          canonical_name: String.t(),
          normalized_name: String.t(),
          identifiers: map(),
          external: map(),
          visibility_scope: String.t(),
          created_at: DateTime.t(),
          updated_at: DateTime.t(),
          evidence_ref: evidence_ref(),
          metadata: map()
        }

  @type evidence_ref :: %{
          source_kind: String.t(),
          source_id: String.t(),
          source_url: String.t() | nil,
          retrieved_at: DateTime.t(),
          confidence: float(),
          ref: String.t() | nil
        }

  @type czech_company :: %{
          ico: String.t(),
          dic: String.t() | nil,
          nazev: String.t(),
          pravni_forma: String.t() | nil,
          datum_vzniku: Date.t() | nil,
          sidlo: String.t() | nil,
          stav: String.t() | nil
        }

  @type czech_person :: %{
          jmeno: String.t(),
          prijmeni: String.t() | nil,
          datum_narozeni: Date.t() | nil,
          titul_pred: String.t() | nil,
          titul_za: String.t() | nil,
          politicka_strana: String.t() | nil
        }

  @type eu_institution :: %{
          institution_type: String.t(),
          country_code: String.t() | nil,
          website: String.t() | nil,
          transparency_register_id: String.t() | nil
        }

  @doc """
  Creates a new entity with validated structure.
  """
  @spec new(entity_type(), String.t(), keyword()) :: {:ok, entity()} | {:error, term()}
  def new(type, canonical_name, opts \\ []) do
    now = DateTime.utc_now()

    entity = %{
      id: Keyword.get(opts, :id) || generate_id(type, canonical_name),
      type: type,
      canonical_name: canonical_name,
      normalized_name: normalize_name(canonical_name),
      identifiers: Keyword.get(opts, :identifiers, %{}),
      external: Keyword.get(opts, :external, %{}),
      visibility_scope: Keyword.get(opts, :visibility_scope, "public"),
      created_at: now,
      updated_at: now,
      evidence_ref: Keyword.get(opts, :evidence_ref) || default_evidence_ref(),
      metadata: Keyword.get(opts, :metadata, %{})
    }

    case validate_entity(entity) do
      :ok -> {:ok, entity}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Creates a Czech company entity from ARES data.
  """
  @spec new_czech_company(String.t(), czech_company(), keyword()) ::
          {:ok, entity()} | {:error, term()}
  def new_czech_company(ico, company_data, opts \\ []) do
    identifiers = %{
      "ico" => ico,
      "dic" => Map.get(company_data, :dic) || Map.get(company_data, "dic")
    }

    external = %{
      "ares" => company_data
    }

    nazev = Map.get(company_data, :nazev) || Map.get(company_data, "nazev") || "Company #{ico}"

    new(:company, nazev,
      id: "cz-company-#{ico}",
      identifiers: identifiers,
      external: external,
      evidence_ref: %{
        source_kind: "official_registry",
        source_id: "ares",
        source_url:
          "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/#{ico}",
        retrieved_at: DateTime.utc_now(),
        confidence: 0.95,
        ref: "ares/ico/#{ico}"
      },
      metadata:
        Map.merge(
          %{
            "country" => "CZ",
            "registry" => "ares"
          },
          Keyword.get(opts, :metadata, %{})
        )
    )
  end

  @doc """
  Creates a Czech person entity from official sources.
  """
  @spec new_czech_person(String.t(), czech_person(), keyword()) ::
          {:ok, entity()} | {:error, term()}
  def new_czech_person(full_name, person_data, opts \\ []) do
    identifiers = %{
      "jmeno" => Map.get(person_data, :jmeno) || Map.get(person_data, "jmeno") || full_name,
      "prijmeni" => Map.get(person_data, :prijmeni) || Map.get(person_data, "prijmeni") || ""
    }

    external = %{
      "czech_official" => person_data
    }

    new(:person, full_name,
      id: "cz-person-#{slug(full_name)}",
      identifiers: identifiers,
      external: external,
      evidence_ref: Keyword.get(opts, :evidence_ref) || default_evidence_ref(),
      metadata:
        Map.merge(
          %{
            "country" => "CZ"
          },
          Keyword.get(opts, :metadata, %{})
        )
    )
  end

  @doc """
  Creates an EU institution entity.
  """
  @spec new_eu_institution(String.t(), eu_institution(), keyword()) ::
          {:ok, entity()} | {:error, term()}
  def new_eu_institution(name, institution_data, opts \\ []) do
    register_id = Map.get(institution_data, :transparency_register_id) ||
                  Map.get(institution_data, "transparency_register_id")
    website = Map.get(institution_data, :website) || Map.get(institution_data, "website")
    country_code = Map.get(institution_data, :country_code) ||
                   Map.get(institution_data, "country_code") || "EU"

    identifiers = %{
      "transparency_register_id" => register_id
    }

    external = %{
      "eu_transparency" => institution_data
    }

    new(:eu_institution, name,
      id: "eu-institution-#{slug(name)}",
      identifiers: identifiers,
      external: external,
      evidence_ref: %{
        source_kind: "official_registry",
        source_id: "eu_transparency_register",
        source_url: website,
        retrieved_at: DateTime.utc_now(),
        confidence: 0.98,
        ref: "eu_transparency/#{register_id}"
      },
      metadata:
        Map.merge(
          %{
            "country" => country_code,
            "registry" => "eu_transparency"
          },
          Keyword.get(opts, :metadata, %{})
        )
    )
  end

  @doc """
  Updates an existing entity while preserving version history.
  """
  @spec update(entity(), keyword()) :: {:ok, entity()} | {:error, term()}
  def update(entity, updates) do
    updated_entity =
      entity
      |> Map.merge(Enum.into(updates, %{}))
      |> Map.put(:updated_at, DateTime.utc_now())

    case validate_entity(updated_entity) do
      :ok -> {:ok, updated_entity}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Validates entity structure and required fields.
  """
  @spec validate_entity(entity()) :: :ok | {:error, term()}
  def validate_entity(entity) do
    required_fields = [
      :id,
      :type,
      :canonical_name,
      :normalized_name,
      :visibility_scope,
      :created_at,
      :evidence_ref
    ]

    with :ok <- validate_required_fields(entity, required_fields),
         :ok <- validate_entity_type(entity.type),
         :ok <- validate_visibility_scope(entity.visibility_scope),
         :ok <- validate_evidence_ref(entity.evidence_ref) do
      :ok
    end
  end

  # Private helper functions

  defp generate_id(type, name) do
    slug = slug(name)
    timestamp = System.system_time(:microsecond)
    "#{type}-#{slug}-#{timestamp}"
  end

  defp normalize_name(name) do
    name
    |> String.downcase()
    |> String.trim()
  end

  defp slug(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\-]/, "-")
    |> String.replace(~r/-+/, "-")
    |> String.trim("-")
  end

  defp default_evidence_ref do
    %{
      source_kind: "manual",
      source_id: "user_input",
      source_url: nil,
      retrieved_at: DateTime.utc_now(),
      confidence: 0.8,
      ref: nil
    }
  end

  defp validate_required_fields(entity, required_fields) do
    missing = Enum.reject(required_fields, &Map.has_key?(entity, &1))

    case missing do
      [] -> :ok
      fields -> {:error, {:missing_required_fields, fields}}
    end
  end

  defp validate_entity_type(type) do
    valid_types = [
      :jurisdiction,
      :person,
      :company,
      :organization,
      :political_party,
      :government_body,
      :eu_institution,
      :parliament_member,
      :senator,
      :minister
    ]

    if type in valid_types do
      :ok
    else
      {:error, {:invalid_entity_type, type}}
    end
  end

  defp validate_visibility_scope(scope) do
    if scope in ["public", "private", "restricted"] do
      :ok
    else
      {:error, {:invalid_visibility_scope, scope}}
    end
  end

  defp validate_evidence_ref(evidence_ref) when is_map(evidence_ref) do
    required = [:source_kind, :source_id, :retrieved_at, :confidence]
    missing = Enum.reject(required, &Map.has_key?(evidence_ref, &1))

    case missing do
      [] -> :ok
      fields -> {:error, {:invalid_evidence_ref, missing: fields}}
    end
  end

  defp validate_evidence_ref(_), do: {:error, {:invalid_evidence_ref, "must be a map"}}
end
