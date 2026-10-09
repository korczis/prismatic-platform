defmodule PrismaticOsintSocialMedia.Observation do
  @moduledoc """
  Canonical observation model for normalized social media intelligence.
  """

  alias PrismaticOsintSocialMedia.{Attrs, Evidence}

  @enforce_keys [
    :id,
    :platform,
    :provider,
    :acquisition_transport,
    :object_type,
    :canonical_url,
    :actor,
    :content
  ]
  defstruct [
    :id,
    :platform,
    :provider,
    :acquisition_transport,
    :object_type,
    :canonical_url,
    :actor,
    :content,
    external_id: nil,
    conversation_id: nil,
    parent_id: nil,
    published_at: nil,
    observed_at: nil,
    metrics: %{},
    evidence: nil,
    provenance: %{},
    visibility: :public
  ]

  @type t :: %__MODULE__{
          id: String.t(),
          platform: String.t(),
          provider: String.t(),
          acquisition_transport: atom(),
          object_type: :post | :profile | :comment | :thread | :message | :network_edge,
          canonical_url: String.t(),
          actor: map(),
          content: String.t(),
          external_id: String.t() | nil,
          conversation_id: String.t() | nil,
          parent_id: String.t() | nil,
          published_at: DateTime.t() | nil,
          observed_at: DateTime.t(),
          metrics: map(),
          evidence: Evidence.t() | nil,
          provenance: map(),
          visibility: :public | :authenticated | :private | :ephemeral
        }

  @object_types %{
    "post" => :post,
    "profile" => :profile,
    "comment" => :comment,
    "thread" => :thread,
    "message" => :message,
    "network_edge" => :network_edge
  }

  @visibilities %{
    "public" => :public,
    "authenticated" => :authenticated,
    "private" => :private,
    "ephemeral" => :ephemeral
  }

  # The transports the providers declare (`supported_transports/0`), the
  # `Provider` behaviour's `:official_api`, and generic `:http`.
  @transports %{
    "public_web" => :public_web,
    "http" => :http,
    "official_api" => :official_api,
    "authenticated_browser" => :authenticated_browser,
    "cdp" => :cdp,
    "offline_fixture" => :offline_fixture,
    "authorized_test_harness" => :authorized_test_harness
  }

  @doc """
  Constructs a new Observation struct with evidence preservation.

  `object_type` (default `:post`), `visibility` (default `:public`) and
  `acquisition_transport` (default `:public_web`) must be one of their enum
  atoms, or its string form. `platform`, `provider`, `canonical_url` and
  `content` must be strings; `actor` a map or a string (taken as the username).
  `evidence` may be an `%Evidence{}` or a map for `Evidence.build/1`, whose
  errors are returned. Malformed values are errors, never exceptions.
  """
  @spec new(term()) :: {:ok, t()} | {:error, list(String.t())}
  def new(attrs) when is_map(attrs) do
    platform = Attrs.fetch(attrs, :platform)
    provider = Attrs.fetch(attrs, :provider)
    canonical_url = Attrs.fetch(attrs, :canonical_url)
    actor = Attrs.fetch(attrs, :actor)
    content = Attrs.fetch(attrs, :content)

    {transport, errors} =
      enum(
        Attrs.fetch(attrs, :acquisition_transport, :public_web),
        @transports,
        "acquisition_transport",
        []
      )

    {obj_type, errors} =
      enum(Attrs.fetch(attrs, :object_type, :post), @object_types, "object_type", errors)

    {visibility, errors} =
      enum(Attrs.fetch(attrs, :visibility, :public), @visibilities, "visibility", errors)

    errors =
      errors
      |> string_error(platform, "platform")
      |> string_error(provider, "provider")
      |> string_error(canonical_url, "canonical_url")
      |> string_error(content, "content")
      |> actor_error(actor)

    {id, errors} = id(Attrs.fetch(attrs, :id), errors)
    {evidence, errors} = evidence(Attrs.fetch(attrs, :evidence), errors)

    # Attrs.fetch/3 returns an explicit nil rather than the default, so each field
    # is checked as given: a default applies only when the key is absent.
    external_id = Attrs.fetch(attrs, :external_id)
    conversation_id = Attrs.fetch(attrs, :conversation_id)
    parent_id = Attrs.fetch(attrs, :parent_id)
    published_at = Attrs.fetch(attrs, :published_at)
    observed_at = default_if_absent(Attrs.fetch(attrs, :observed_at, :absent), DateTime.utc_now())
    metrics = default_if_absent(Attrs.fetch(attrs, :metrics, :absent), %{})
    provenance = default_if_absent(Attrs.fetch(attrs, :provenance, :absent), %{})

    errors =
      errors
      |> optional_string_error(external_id, "external_id")
      |> optional_string_error(conversation_id, "conversation_id")
      |> optional_string_error(parent_id, "parent_id")
      |> check_error(
        is_nil(published_at) or match?(%DateTime{}, published_at),
        "published_at must be nil or a DateTime"
      )
      |> check_error(match?(%DateTime{}, observed_at), "observed_at must be a DateTime")
      |> check_error(is_map(metrics) and not is_struct(metrics), "metrics must be a map")
      |> check_error(is_map(provenance) and not is_struct(provenance), "provenance must be a map")

    if errors == [] do
      obs = %__MODULE__{
        id: id,
        platform: platform,
        provider: provider,
        acquisition_transport: transport,
        object_type: obj_type,
        canonical_url: canonical_url,
        actor: if(is_map(actor), do: actor, else: %{username: actor}),
        content: content,
        external_id: external_id,
        conversation_id: conversation_id,
        parent_id: parent_id,
        published_at: published_at,
        observed_at: observed_at,
        metrics: metrics,
        evidence: evidence,
        provenance: provenance,
        visibility: visibility
      }

      {:ok, obs}
    else
      {:error, Enum.reverse(errors)}
    end
  end

  def new(other), do: {:error, ["observation attributes must be a map, got: #{inspect(other)}"]}

  defp default_if_absent(:absent, default), do: default
  defp default_if_absent(value, _default), do: value

  defp optional_string_error(errors, nil, _field), do: errors

  defp optional_string_error(errors, value, _field) when is_binary(value) and value != "",
    do: errors

  defp optional_string_error(errors, _value, field),
    do: ["#{field} must be nil or a non-empty string" | errors]

  defp check_error(errors, true, _message), do: errors
  defp check_error(errors, false, message), do: [message | errors]

  # An absent or nil id is generated; nil carries no identity to preserve.
  defp id(nil, errors),
    do: {"obs-" <> (:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower)), errors}

  defp id(id, errors) when is_binary(id) and id != "", do: {id, errors}
  defp id(id, errors), do: {nil, ["id must be a non-empty string, got: #{inspect(id)}" | errors]}

  defp enum(value, table, field, errors) do
    atom =
      cond do
        is_binary(value) -> Map.get(table, value)
        is_atom(value) and not is_nil(value) and value in Map.values(table) -> value
        true -> nil
      end

    if atom,
      do: {atom, errors},
      else:
        {nil,
         [
           "#{field} must be one of #{inspect(Map.values(table))}, got: #{inspect(value)}"
           | errors
         ]}
  end

  defp string_error(errors, nil, field), do: ["#{field} is required" | errors]
  defp string_error(errors, value, _field) when is_binary(value), do: errors

  defp string_error(errors, value, field),
    do: ["#{field} must be a string, got: #{inspect(value)}" | errors]

  defp actor_error(errors, nil), do: ["actor is required" | errors]
  defp actor_error(errors, actor) when is_binary(actor), do: errors
  defp actor_error(errors, actor) when is_map(actor) and not is_struct(actor), do: errors

  defp actor_error(errors, actor),
    do: ["actor must be a map or a string, got: #{inspect(actor)}" | errors]

  defp evidence(nil, errors), do: {nil, errors}
  defp evidence(%Evidence{} = ev, errors), do: {ev, errors}

  defp evidence(%{} = ev_map, errors) when not is_struct(ev_map) do
    case Evidence.build(ev_map) do
      {:ok, ev} -> {ev, errors}
      {:error, ev_errors} -> {nil, ["invalid evidence: #{Enum.join(ev_errors, ", ")}" | errors]}
    end
  end

  defp evidence(other, errors) do
    {nil, ["evidence must be an %Evidence{} or a map, got: #{inspect(other)}" | errors]}
  end
end
