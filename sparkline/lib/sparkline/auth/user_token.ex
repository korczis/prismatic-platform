defmodule Sparkline.Auth.UserToken do
  @moduledoc """
  User tokens for various authentication purposes.

  Handles:
  - Email confirmation tokens
  - Password reset tokens
  - Session tokens
  - API tokens
  """
  use Ecto.Schema
  import Ecto.Query
  alias Sparkline.Auth.{User, UserToken}

  @type t :: %__MODULE__{}

  @hash_algorithm :sha256
  @rand_size 32

  # Token validity periods
  @reset_password_validity_in_days 1
  @confirm_validity_in_days 7
  @change_email_validity_in_days 7
  @session_validity_in_days 60

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "user_tokens" do
    field :token, :binary
    field :context, :string
    field :sent_to, :string
    field :used_at, :naive_datetime

    belongs_to :user, User

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  @doc """
  Generates a token that will be stored in a signed place,
  such as session or cookie. As they are signed, those
  tokens do not need to be hashed.

  The reason why we store session tokens in the database, even
  though Phoenix already provides a session cookie, is because
  Phoenix' default session cookies are not persisted, they are
  simply signed and potentially encrypted. This means they are
  valid indefinitely, unless you change the signing/encryption
  salt.

  Therefore, storing them allows individual user
  sessions to be expired. The token system can also be extended
  to store additional data, such as the device used for logging in.
  You could then use this information to display all valid sessions
  and devices in the UI and allow users to explicitly expire any
  session they deem invalid.
  """
  @spec build_session_token(User.t()) :: {String.t(), t()}
  def build_session_token(user) do
    token = :crypto.strong_rand_bytes(@rand_size)

    {Base.url_encode64(token, padding: false),
     %UserToken{token: token, context: "session", user_id: user.id}}
  end

  @doc """
  Checks if the token is valid and returns its underlying lookup query.

  The query returns the user found by the token, if any.

  The given token is valid if it matches its hashed counterpart in the
  database and the user session has not expired.
  """
  @spec verify_session_token_query(String.t()) :: {:ok, Ecto.Query.t()} | :error
  def verify_session_token_query(token) do
    case Base.url_decode64(token, padding: false) do
      {:ok, decoded_token} ->
        {:ok, session_token_query(decoded_token)}

      :error ->
        :error
    end
  end

  defp session_token_query(token) do
    from token in token_and_context_query(token, "session"),
      join: user in assoc(token, :user),
      where: token.inserted_at > ago(@session_validity_in_days, "day"),
      where: is_nil(token.used_at),
      select: user
  end

  @doc """
  Builds a token and its hash to be delivered to the user's email.

  The non-hashed token is sent to the user email while the
  hashed part is stored in the database. The original token cannot be
  reconstructed, which means anyone with read-only access to the database
  cannot directly use the token in the application to gain access.
  Furthermore, if the user changes their email in the system, the tokens
  sent to the previous email are no longer valid.

  Users can easily adapt the existing code to provide other types of
  delivery methods, for example, by phone numbers.
  """
  @spec build_email_token(User.t(), String.t()) :: {String.t(), t()}
  def build_email_token(user, context) do
    build_hashed_token(user, context, user.email)
  end

  defp build_hashed_token(user, context, sent_to) do
    token = :crypto.strong_rand_bytes(@rand_size)
    hashed_token = :crypto.hash(@hash_algorithm, token)

    {Base.url_encode64(token, padding: false),
     %UserToken{
       token: hashed_token,
       context: context,
       sent_to: sent_to,
       user_id: user.id
     }}
  end

  @doc """
  Checks if the token is valid and returns its underlying lookup query.

  The query returns the user found by the token, if any.

  The given token is valid if it matches its hashed counterpart in the
  database and it has not expired. The context must always start with
  "confirm" or "reset_password".
  """
  @spec verify_email_token_query(String.t(), String.t()) :: {:ok, Ecto.Query.t()} | :error
  def verify_email_token_query(token, context) do
    case Base.url_decode64(token, padding: false) do
      {:ok, decoded_token} ->
        hashed_token = :crypto.hash(@hash_algorithm, decoded_token)
        days = days_for_context(context)

        {:ok,
         from(token in token_and_context_query(hashed_token, context),
           join: user in assoc(token, :user),
           where: token.inserted_at > ago(^days, "day") and token.sent_to == user.email,
           where: is_nil(token.used_at),
           select: user
         )}

      :error ->
        :error
    end
  end

  defp days_for_context("confirm"), do: @confirm_validity_in_days
  defp days_for_context("reset_password"), do: @reset_password_validity_in_days

  @doc """
  Checks if the token is valid and returns its underlying lookup query.

  The query returns the user token record found by the token, if any.

  The given token is valid if it matches its hashed counterpart in the
  database and it has not expired. The context must always start with
  "change_email".
  """
  @spec verify_change_email_token_query(String.t(), String.t()) :: {:ok, Ecto.Query.t()} | :error
  def verify_change_email_token_query(token, context) do
    case Base.url_decode64(token, padding: false) do
      {:ok, decoded_token} ->
        hashed_token = :crypto.hash(@hash_algorithm, decoded_token)

        {:ok,
         from(token in token_and_context_query(hashed_token, context),
           where: token.inserted_at > ago(@change_email_validity_in_days, "day"),
           where: is_nil(token.used_at)
         )}

      :error ->
        :error
    end
  end

  @doc """
  Returns the token struct for the given token value and context.
  """
  @spec token_and_context_query(binary(), String.t()) :: Ecto.Query.t()
  def token_and_context_query(token, context) do
    from UserToken, where: [token: ^token, context: ^context]
  end

  @doc """
  Gets all tokens for the given user for the given contexts.
  """
  @spec user_and_contexts_query(User.t(), list(String.t())) :: Ecto.Query.t()
  def user_and_contexts_query(user, :all) do
    from t in UserToken, where: t.user_id == ^user.id
  end

  def user_and_contexts_query(user, [_ | _] = contexts) do
    from t in UserToken, where: t.user_id == ^user.id and t.context in ^contexts
  end

  @doc """
  Marks a token as used.
  """
  @spec mark_as_used!(t()) :: t()
  def mark_as_used!(token) do
    token
    |> Ecto.Changeset.change(used_at: NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second))
    |> Sparkline.Repo.update!()
  end
end
