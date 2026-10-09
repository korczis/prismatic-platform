defmodule PrismaticOsintSocialMedia.OperationRequest do
  @moduledoc """
  First-class representation of an Operation Request submitted to the Policy Engine.

  `engagement` optionally attaches a `RestrictedEngagement`; `PolicyEngine` then
  enforces its integrity, activity window, target scope and capability grants
  and denials in addition to the authorization context; any other value of
  `engagement` is an error.

  `environment`, `data_classification`, `expected_impact` and each entry of
  `evidence_requirements` must come from `RequestVocabulary` (the lists
  `PolicyEngine` enforces), given as the atom or its string form:

    * `environment` — `#{inspect(PrismaticOsintSocialMedia.RequestVocabulary.values(:environment))}`
    * `data_classification` — `#{inspect(PrismaticOsintSocialMedia.RequestVocabulary.values(:data_classification))}`
    * `expected_impact` — `#{inspect(PrismaticOsintSocialMedia.RequestVocabulary.values(:expected_impact))}`
    * `evidence_requirements` — a list of `#{inspect(PrismaticOsintSocialMedia.RequestVocabulary.values(:evidence_requirement))}`

  `capability`, `action`, `target` and `purpose` must be non-empty strings
  (never coerced); `engagement_id` is `nil` or a non-empty string.
  `operator_identity` must be a non-empty string; it defaults to the context's
  `operator`, and the resolved value is validated whatever its source.

  `authorization_context` is a plain map (built with `AuthorizationContext.new/1`)
  or an `%AuthorizationContext{}` whose `verify_integrity/1` passes; any other
  struct is an error. An attached `engagement` must likewise pass
  `RestrictedEngagement.verify_integrity/1`. `PolicyEngine` verifies both again
  before relying on them.
  """

  alias PrismaticOsintSocialMedia.{
    Attrs,
    AuthorizationContext,
    RequestVocabulary,
    RestrictedEngagement
  }

  @default_evidence [:dom_capture, :sha256_hash]
  @integrity_message "authorization_context failed its integrity check " <>
                       "(edited after AuthorizationContext.new/1, or built by hand)"

  @enforce_keys [:capability, :action, :target, :purpose, :authorization_context]
  defstruct [
    :capability,
    :action,
    :target,
    :purpose,
    :authorization_context,
    engagement_id: nil,
    engagement: nil,
    environment: :staging,
    operator_identity: "anonymous",
    data_classification: :unclassified,
    expected_impact: :low,
    evidence_requirements: [:dom_capture, :sha256_hash],
    requested_at: nil,
    metadata: %{}
  ]

  @type t :: %__MODULE__{
          capability: String.t(),
          action: String.t(),
          target: String.t(),
          purpose: String.t(),
          authorization_context: AuthorizationContext.t(),
          engagement_id: String.t() | nil,
          engagement: RestrictedEngagement.t() | nil,
          environment: :production | :staging | :lab_fixture | :development,
          operator_identity: String.t(),
          data_classification: :unclassified | :confidential | :restricted,
          expected_impact: :low | :medium | :high | :critical,
          evidence_requirements: list(atom()),
          requested_at: DateTime.t(),
          metadata: map()
        }

  @doc """
  Constructs a new OperationRequest struct.
  """
  @spec new(term()) :: {:ok, t()} | {:error, list(String.t())}
  def new(attrs) when is_map(attrs) do
    errors = []

    cap = Attrs.fetch(attrs, :capability)
    action = Attrs.fetch(attrs, :action)
    target = Attrs.fetch(attrs, :target)
    purpose = Attrs.fetch(attrs, :purpose)
    auth_ctx = Attrs.fetch(attrs, :authorization_context)
    engagement = Attrs.fetch(attrs, :engagement)
    requested_at = Attrs.fetch(attrs, :requested_at, DateTime.utc_now())
    metadata = Attrs.fetch(attrs, :metadata, %{})

    engagement_id = Attrs.fetch(attrs, :engagement_id)

    errors =
      errors
      |> Attrs.required_string_errors(cap, "capability")
      |> Attrs.required_string_errors(action, "action")
      |> Attrs.required_string_errors(target, "target")
      |> Attrs.required_string_errors(purpose, "purpose")
      |> engagement_id_errors(engagement_id)

    errors =
      if match?(%DateTime{}, requested_at),
        do: errors,
        else: ["requested_at must be a DateTime" | errors]

    errors = if is_map(metadata), do: errors, else: ["metadata must be a map" | errors]

    {environment, errors} = vocabulary(attrs, :environment, :staging, errors)
    {classification, errors} = vocabulary(attrs, :data_classification, :unclassified, errors)
    {impact, errors} = vocabulary(attrs, :expected_impact, :low, errors)

    {evidence, errors} =
      evidence_requirements(Attrs.fetch(attrs, :evidence_requirements, @default_evidence), errors)

    errors = engagement_errors(engagement, errors)
    {auth_struct, errors} = authorization_context(auth_ctx, errors)

    # Validated after defaulting: the context's operator is checked like an
    # explicit operator_identity, whatever its source.
    operator_identity = Attrs.fetch(attrs, :operator_identity, operator_of(auth_struct))
    errors = operator_identity_errors(attrs, auth_struct, operator_identity, errors)

    if errors == [] do
      req = %__MODULE__{
        capability: cap,
        action: action,
        target: target,
        purpose: purpose,
        authorization_context: auth_struct,
        engagement_id: engagement_id,
        engagement: engagement,
        environment: environment,
        operator_identity: operator_identity,
        data_classification: classification,
        expected_impact: impact,
        evidence_requirements: evidence,
        requested_at: requested_at,
        metadata: metadata
      }

      {:ok, req}
    else
      {:error, Enum.reverse(errors)}
    end
  end

  def new(_attrs), do: {:error, ["operation request attributes must be a map"]}

  defp vocabulary(attrs, field, default, errors) do
    value = Attrs.fetch(attrs, field, default)

    case RequestVocabulary.cast(field, value) do
      {:ok, atom} ->
        {atom, errors}

      :error ->
        message =
          "#{field} must be one of #{inspect(RequestVocabulary.values(field))}, " <>
            "got: #{inspect(value)}"

        {nil, [message | errors]}
    end
  end

  defp evidence_requirements(requirements, errors) do
    case cast_evidence(requirements, []) do
      {:ok, atoms} ->
        {atoms, errors}

      :error ->
        message =
          "evidence_requirements must be a list of " <>
            "#{inspect(RequestVocabulary.values(:evidence_requirement))}, " <>
            "got: #{inspect(requirements)}"

        {nil, [message | errors]}
    end
  end

  # Walks the list itself so an improper list is an error, not a crash.
  defp cast_evidence([], acc), do: {:ok, Enum.reverse(acc)}

  defp cast_evidence([requirement | rest], acc) do
    case RequestVocabulary.cast(:evidence_requirement, requirement) do
      {:ok, atom} -> cast_evidence(rest, [atom | acc])
      :error -> :error
    end
  end

  defp cast_evidence(_other, _acc), do: :error

  # Without a usable context there is no default to check; the context has
  # already produced its own error.
  defp operator_identity_errors(attrs, auth_struct, identity, errors) do
    cond do
      Attrs.non_empty_string?(identity) ->
        errors

      is_nil(auth_struct) and not Attrs.present?(attrs, :operator_identity) ->
        errors

      true ->
        ["operator_identity must be a non-empty string, got: #{inspect(identity)}" | errors]
    end
  end

  defp operator_of(%AuthorizationContext{operator: operator}), do: operator
  defp operator_of(nil), do: nil

  defp engagement_id_errors(errors, nil), do: errors

  defp engagement_id_errors(errors, id) do
    if Attrs.non_empty_string?(id),
      do: errors,
      else: ["engagement_id must be nil or a non-empty string, got: #{inspect(id)}" | errors]
  end

  defp engagement_errors(nil, errors), do: errors

  defp engagement_errors(%RestrictedEngagement{} = engagement, errors) do
    case RestrictedEngagement.verify_integrity(engagement) do
      :ok -> errors
      {:error, :integrity_check_failed} -> ["engagement failed its integrity check" | errors]
    end
  end

  defp engagement_errors(_other, errors),
    do: ["engagement must be a %RestrictedEngagement{}" | errors]

  # A struct is verified, a plain map is built; nothing else is accepted.
  defp authorization_context(%AuthorizationContext{} = ctx, errors) do
    case AuthorizationContext.verify_integrity(ctx) do
      :ok -> {ctx, errors}
      {:error, :integrity_check_failed} -> {nil, [@integrity_message | errors]}
    end
  end

  defp authorization_context(nil, errors),
    do: {nil, ["authorization_context is required" | errors]}

  defp authorization_context(map, errors) when is_map(map) and not is_struct(map) do
    case AuthorizationContext.new(map) do
      {:ok, ctx} ->
        {ctx, errors}

      {:error, ctx_errors} ->
        {nil, ["invalid authorization_context: #{Enum.join(ctx_errors, ", ")}" | errors]}
    end
  end

  defp authorization_context(%other{}, errors) do
    message =
      "authorization_context must be a map or %AuthorizationContext{}, got: %#{inspect(other)}{}"

    {nil, [message | errors]}
  end

  defp authorization_context(_other, errors),
    do: {nil, ["authorization_context must be a map" | errors]}
end
