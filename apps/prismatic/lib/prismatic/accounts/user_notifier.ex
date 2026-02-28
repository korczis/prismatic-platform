defmodule Prismatic.Accounts.UserNotifier do
  @moduledoc """
  User notification and email service for account operations.

  Provides email notifications for user registration, confirmation,
  password reset, and other authentication-related actions.
  """

  import Swoosh.Email

  alias Prismatic.Mailer

  # Delivers the email using the application mailer.
  defp deliver(recipient, subject, body) do
    email =
      new()
      |> to(recipient)
      |> from({"Prismatic", "noreply@prismatic.com"})
      |> subject(subject)
      |> text_body(body)

    with {:ok, _metadata} <- Mailer.deliver(email) do
      {:ok, email}
    end
  end

  @doc """
  Deliver instructions to confirm account.
  """
  @spec deliver_confirmation_instructions(term(), term()) :: term()
  def deliver_confirmation_instructions(user, url) do
    deliver(user.email, "Potvrzení registrace - Prismatic", """

    ==============================

    Vítejte v Prismatic!

    Děkujeme za registraci. Pro dokončení registrace prosím potvrdtě svůj email kliknutím na odkaz níže:

    #{url}

    Pokud jste se neregistrovali na Prismatic, ignorujte tento email.

    ==============================
    """)
  end

  @doc """
  Deliver instructions to reset a user password.
  """
  @spec deliver_reset_password_instructions(term(), term()) :: term()
  def deliver_reset_password_instructions(user, url) do
    deliver(user.email, "Reset hesla - Prismatic", """

    ==============================

    Reset hesla

    Obdrželi jsme požadavek na reset hesla pro váš účet na Prismatic.

    Pro nastavení nového hesla klikněte na odkaz níže:

    #{url}

    Pokud jste nepožádali o reset hesla, ignorujte tento email.

    ==============================
    """)
  end

  @doc """
  Deliver instructions to update a user email.
  """
  @spec deliver_update_email_instructions(term(), term()) :: term()
  def deliver_update_email_instructions(user, url) do
    deliver(user.email, "Potvrzení změny emailu - Prismatic", """

    ==============================

    Změna emailové adresy

    Pro potvrzení změny emailové adresy klikněte na odkaz níže:

    #{url}

    Pokud jste nepožádali o změnu emailu, ignorujte tento email.

    ==============================
    """)
  end
end
