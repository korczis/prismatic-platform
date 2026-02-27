defmodule PrismaticPatterns.SecretValidation do
  @moduledoc """
  Fail-Fast Secret Validation Pattern - Immediate validation of required secrets.

  Validates required environment variables and secrets at application startup,
  crashing immediately if any are missing or invalid. Based on the pattern
  observed in PrismaticWeb.Application.validate_secrets!/0.

  ## Usage

  ```elixir
  defmodule MyApp.Application do
    use Application

    def start(type, _args) do
      # Validate before starting supervision tree
      PrismaticPatterns.SecretValidation.validate_required!([
        "DATABASE_URL",
        "SECRET_KEY_BASE",
        "EXTERNAL_API_KEY"
      ])

      # Application continues only if validation passes
      children = [...]
      Supervisor.start_link(children, opts)
    end
  end
  ```

  ## Validation Types

  - Environment variables existence
  - Minimum length requirements
  - Format validation (URLs, base64, hex, etc.)
  - Custom validation functions
  - Conditional requirements based on environment
  """

  require Logger

  @type validation_rule ::
          String.t()
          | {String.t(), keyword()}
          | {String.t(), (String.t() -> boolean())}

  @type validation_error :: %{
          variable: String.t(),
          reason: :missing | :too_short | :invalid_format | :custom_failed,
          details: term()
        }

  @doc """
  Validates required environment variables, crashing on failure.

  Raises `RuntimeError` if any variables are missing or invalid.
  """
  @spec validate_required!([validation_rule()]) :: :ok
  def validate_required!(rules) when is_list(rules) do
    case validate_required(rules) do
      :ok ->
        :ok

      {:error, errors} ->
        error_message = format_validation_errors(errors)
        Logger.error("Secret validation failed:\n#{error_message}")
        raise "Required secrets validation failed. Check environment variables."
    end
  end

  @doc """
  Validates required environment variables, returning errors without crashing.

  Returns `:ok` if all validations pass, or `{:error, [validation_error()]}` on failure.
  """
  @spec validate_required([validation_rule()]) :: :ok | {:error, [validation_error()]}
  def validate_required(rules) when is_list(rules) do
    errors =
      rules
      |> Enum.map(&validate_single_rule/1)
      |> Enum.filter(&(&1 != :ok))
      |> Enum.map(fn {:error, error} -> error end)

    case errors do
      [] -> :ok
      errors -> {:error, errors}
    end
  end

  @doc """
  Validates secrets for a specific environment only.
  """
  @spec validate_for_env([validation_rule()], atom()) :: :ok | {:error, [validation_error()]}
  def validate_for_env(rules, env) when is_list(rules) and is_atom(env) do
    if current_env() == env do
      validate_required(rules)
    else
      :ok
    end
  end

  defp current_env do
    case System.get_env("MIX_ENV") do
      "prod" -> :prod
      "test" -> :test
      "dev" -> :dev
      _ -> if Code.ensure_loaded?(Mix), do: Mix.env(), else: :prod
    end
  end

  @doc """
  Validates production secrets, crashing on failure in production environment.
  """
  @spec validate_production!([validation_rule()]) :: :ok
  def validate_production!(rules) when is_list(rules) do
    if production_env?() do
      validate_required!(rules)
    else
      :ok
    end
  end

  defp production_env? do
    current_env() == :prod
  end

  @doc """
  Validates that environment variables are properly formatted URLs.
  """
  @spec validate_urls!([String.t()]) :: :ok
  def validate_urls!(url_vars) when is_list(url_vars) do
    rules =
      Enum.map(url_vars, fn var ->
        {var, &valid_url?/1}
      end)

    validate_required!(rules)
  end

  @doc """
  Validates secrets with conditional requirements.
  """
  @spec validate_conditional([{validation_rule(), (-> boolean())}]) ::
          :ok | {:error, [validation_error()]}
  def validate_conditional(conditional_rules) when is_list(conditional_rules) do
    applicable_rules =
      conditional_rules
      |> Enum.filter(fn {_rule, condition_fn} -> condition_fn.() end)
      |> Enum.map(fn {rule, _condition_fn} -> rule end)

    validate_required(applicable_rules)
  end

  # Private implementation

  defp validate_single_rule(var) when is_binary(var) do
    validate_single_rule({var, []})
  end

  defp validate_single_rule({var, opts}) when is_binary(var) and is_list(opts) do
    case System.get_env(var) do
      nil ->
        {:error, %{variable: var, reason: :missing, details: "Environment variable not set"}}

      value ->
        validate_value(var, value, opts)
    end
  end

  defp validate_single_rule({var, validator_fn}) when is_binary(var) and is_function(validator_fn, 1) do
    case System.get_env(var) do
      nil ->
        {:error, %{variable: var, reason: :missing, details: "Environment variable not set"}}

      value ->
        if validator_fn.(value) do
          :ok
        else
          {:error,
           %{variable: var, reason: :custom_failed, details: "Custom validation function failed"}}
        end
    end
  end

  defp validate_value(var, value, opts) do
    with :ok <- validate_min_length(var, value, opts),
         :ok <- validate_format(var, value, opts) do
      :ok
    end
  end

  defp validate_min_length(var, value, opts) do
    min_length = Keyword.get(opts, :min_length)

    if min_length && String.length(value) < min_length do
      {:error,
       %{
         variable: var,
         reason: :too_short,
         details: "Must be at least #{min_length} characters, got #{String.length(value)}"
       }}
    else
      :ok
    end
  end

  defp validate_format(var, value, opts) do
    format = Keyword.get(opts, :format)

    case format do
      nil -> :ok
      :url -> validate_url_format(var, value)
      :base64 -> validate_base64_format(var, value)
      :hex -> validate_hex_format(var, value)
      :email -> validate_email_format(var, value)
      {:regex, pattern} -> validate_regex_format(var, value, pattern)
    end
  end

  defp validate_url_format(var, value) do
    if valid_url?(value) do
      :ok
    else
      {:error,
       %{variable: var, reason: :invalid_format, details: "Must be a valid URL"}}
    end
  end

  defp validate_base64_format(var, value) do
    case Base.decode64(value) do
      {:ok, _} ->
        :ok

      :error ->
        {:error,
         %{variable: var, reason: :invalid_format, details: "Must be valid base64"}}
    end
  end

  defp validate_hex_format(var, value) do
    if String.match?(value, ~r/^[0-9a-fA-F]+$/) do
      :ok
    else
      {:error,
       %{variable: var, reason: :invalid_format, details: "Must be valid hexadecimal"}}
    end
  end

  defp validate_email_format(var, value) do
    if String.match?(value, ~r/^[^\s]+@[^\s]+\.[^\s]+$/) do
      :ok
    else
      {:error,
       %{variable: var, reason: :invalid_format, details: "Must be a valid email address"}}
    end
  end

  defp validate_regex_format(var, value, pattern) do
    if String.match?(value, pattern) do
      :ok
    else
      {:error,
       %{variable: var, reason: :invalid_format, details: "Must match pattern #{inspect(pattern)}"}}
    end
  end

  defp valid_url?(url) do
    uri = URI.parse(url)
    uri.scheme != nil && uri.host != nil
  end

  defp format_validation_errors(errors) do
    errors
    |> Enum.map(fn error ->
      "  #{error.variable}: #{format_error_reason(error.reason)} - #{error.details}"
    end)
    |> Enum.join("\n")
  end

  defp format_error_reason(:missing), do: "MISSING"
  defp format_error_reason(:too_short), do: "TOO_SHORT"
  defp format_error_reason(:invalid_format), do: "INVALID_FORMAT"
  defp format_error_reason(:custom_failed), do: "VALIDATION_FAILED"
end