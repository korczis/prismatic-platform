defmodule PrismaticFlatzone.AuthManager do
  @moduledoc """
  JWT lifecycle manager pro Flat Zone GraphQL API.

  Provádí počáteční login s credentials z `config :prismatic_flatzone`,
  cachuje JWT v GenServer state, automaticky obnovuje při blízké expiraci.

  ## State

  - `:not_authenticated` — chybí credentials nebo login selhal. Validní
    výchozí stav v test/dev prostředí, kde se používá `HttpMock`.
  - `:authenticated` — máme valid JWT + refresh token + expires_at.

  ## Token expiry

  JWT `exp` claim se dekóduje přes `Base.url_decode64/2` + `Jason.decode/1`.
  Pokud token nemá platný `exp`, použije se fallback
  `Application.get_env(:prismatic_flatzone, :token_lifetime_ms, 1_800_000)`
  (30 min).

  Safety margin pro refresh: 60 sekund před expirací.

  ## Bezpečnost

  Credentials se NEUKLÁDAJÍ v GenServer state (riziko memory exposure
  v `:observer` / `:sys.get_state/1` dumps). Při každém re-loginu se
  čtou znovu z `Application.get_env`.
  """

  use GenServer

  alias PrismaticFlatzone.Client
  alias PrismaticFlatzone.Telemetry

  require Logger

  @call_timeout 20_000
  @safety_margin_ms 60_000

  defmodule State do
    @moduledoc false

    @type status :: :not_authenticated | :authenticated

    @type t :: %__MODULE__{
            status: status(),
            current_token: String.t() | nil,
            refresh_token: String.t() | nil,
            expires_at: integer() | nil
          }

    defstruct status: :not_authenticated,
              current_token: nil,
              refresh_token: nil,
              expires_at: nil
  end

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Vrátí aktuální JWT token. Pokud chybí nebo je blízko expirace,
  automaticky obnoví přes refresh token (s fallbackem na re-login).
  """
  @spec current_token() ::
          {:ok, String.t()} | {:error, :not_authenticated | :authentication_failed}
  def current_token do
    GenServer.call(__MODULE__, :current_token, @call_timeout)
  end

  @doc "Vynucená obnova tokenu, ignoruje cache TTL."
  @spec force_refresh() ::
          {:ok, String.t()} | {:error, :not_authenticated | :authentication_failed}
  def force_refresh do
    GenServer.call(__MODULE__, :force_refresh, @call_timeout)
  end

  @doc "Vyčistí state, vrátí GenServer do :not_authenticated."
  @spec logout() :: :ok
  def logout do
    GenServer.cast(__MODULE__, :logout)
  end

  @impl true
  def init(_opts) do
    case credentials() do
      nil ->
        {:ok, %State{status: :not_authenticated}}

      {_user, _pass} ->
        {:ok, %State{status: :not_authenticated}, {:continue, :login}}
    end
  end

  @impl true
  def handle_continue(:login, state) do
    case do_login(state) do
      {:ok, new_state} -> {:noreply, new_state}
      {:error, _reason} -> {:noreply, %State{status: :not_authenticated}}
    end
  end

  @impl true
  def handle_call(:current_token, _from, %State{status: :not_authenticated} = state) do
    {:reply, {:error, :not_authenticated}, state}
  end

  @impl true
  def handle_call(:current_token, _from, %State{status: :authenticated} = state) do
    if near_expiry?(state.expires_at) do
      ensure_fresh_token(state)
    else
      {:reply, {:ok, state.current_token}, state}
    end
  end

  @impl true
  def handle_call(:force_refresh, _from, %State{status: :not_authenticated} = state) do
    case do_login(state) do
      {:ok, new_state} -> {:reply, {:ok, new_state.current_token}, new_state}
      {:error, _} -> {:reply, {:error, :authentication_failed}, state}
    end
  end

  @impl true
  def handle_call(:force_refresh, _from, %State{status: :authenticated} = state) do
    ensure_fresh_token(%State{state | expires_at: 0})
  end

  @impl true
  def handle_cast(:logout, _state) do
    {:noreply, %State{status: :not_authenticated}}
  end

  defp ensure_fresh_token(state) do
    case do_refresh(state) do
      {:ok, new_state} ->
        {:reply, {:ok, new_state.current_token}, new_state}

      {:error, _} ->
        case do_login(state) do
          {:ok, new_state} ->
            {:reply, {:ok, new_state.current_token}, new_state}

          {:error, reason} ->
            Logger.error(
              "[flatzone] auth failed (refresh + re-login both failed): #{inspect(reason)}"
            )

            Telemetry.emit([:prismatic_flatzone, :auth, :failed], %{}, %{reason: inspect(reason)})
            {:reply, {:error, :authentication_failed}, %State{status: :not_authenticated}}
        end
    end
  end

  defp do_login(_state) do
    case credentials() do
      nil ->
        {:error, :missing_credentials}

      {user, pass} ->
        case Client.login(user, pass) do
          {:ok, %{token: token, refresh_token: refresh}} when is_binary(token) ->
            new_state = %State{
              status: :authenticated,
              current_token: token,
              refresh_token: refresh,
              expires_at: compute_expiry(token)
            }

            Telemetry.emit([:prismatic_flatzone, :auth, :login], %{}, %{result: :ok})
            {:ok, new_state}

          {:ok, _} ->
            {:error, :empty_token}

          {:error, _} = error ->
            error
        end
    end
  end

  defp do_refresh(%State{refresh_token: nil}), do: {:error, :no_refresh_token}

  defp do_refresh(%State{refresh_token: refresh} = state) do
    case Client.refresh_token(refresh) do
      {:ok, %{token: token, refresh_token: new_refresh}} when is_binary(token) ->
        new_state = %State{
          state
          | current_token: token,
            refresh_token: new_refresh,
            expires_at: compute_expiry(token),
            status: :authenticated
        }

        Telemetry.emit([:prismatic_flatzone, :auth, :refresh], %{}, %{result: :ok})
        {:ok, new_state}

      {:ok, _} ->
        {:error, :empty_token}

      {:error, _} = error ->
        error
    end
  end

  defp credentials do
    user = Application.get_env(:prismatic_flatzone, :username)
    pass = Application.get_env(:prismatic_flatzone, :password)

    if is_binary(user) and is_binary(pass) and user != "" and pass != "" do
      {user, pass}
    end
  end

  defp compute_expiry(token) do
    case decode_jwt_expiry(token) do
      {:ok, exp_unix_seconds} ->
        exp_unix_seconds * 1000

      {:error, _} ->
        lifetime = Application.get_env(:prismatic_flatzone, :token_lifetime_ms, 1_800_000)
        System.system_time(:millisecond) + lifetime
    end
  end

  defp near_expiry?(nil), do: true

  defp near_expiry?(expires_at) when is_integer(expires_at) do
    expires_at < System.system_time(:millisecond) + @safety_margin_ms
  end

  @doc """
  Dekóduje JWT `exp` claim. Public pro testovatelnost.

  JWT formát: `header.payload.signature` (tři base64url segmenty).
  Ověřuje pouze strukturu — podpis NEVALIDUJE (server side concern).
  """
  @spec decode_jwt_expiry(String.t()) :: {:ok, integer()} | {:error, :malformed | :no_exp}
  def decode_jwt_expiry(jwt) when is_binary(jwt) do
    with [_, payload_b64, _] <- String.split(jwt, "."),
         {:ok, payload_json} <- Base.url_decode64(payload_b64, padding: false),
         {:ok, claims} <- Jason.decode(payload_json),
         exp when is_integer(exp) <- Map.get(claims, "exp", :no_exp) do
      {:ok, exp}
    else
      :no_exp -> {:error, :no_exp}
      _ -> {:error, :malformed}
    end
  end

  def decode_jwt_expiry(_), do: {:error, :malformed}
end
