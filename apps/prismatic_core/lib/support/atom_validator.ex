# credo:disable-for-this-file Credo.Check.Warning.UnsafeAtomCreation
# Why: Whitelist creator: bounded atom creation from trusted string list IS the purpose.
defmodule Support.AtomValidator do
  @moduledoc """
  Enterprise-grade atom validation with compile-time whitelists.

  ## Security Warning

  **NEVER use String.to_atom/1 with untrusted input!**

  Atoms are **never garbage collected** in the Erlang VM. An attacker sending
  random strings can exhaust the atom table (default limit: ~1 million atoms),
  causing the entire VM to crash with:

      no more index entries in atom_tab (max=1048576)

  ## Solution: Whitelist Validation

  This module provides safe atom validation using:

  1. **Compile-time whitelists** - Define valid atoms as module attributes
  2. **String.to_existing_atom/1** - Only converts atoms that already exist
  3. **Explicit validation** - Reject invalid values at boundaries

  ## Usage Examples

      # Define whitelist
      @valid_frame_types ~w(initial intermediate final terminal)a

      # Validate with default fallback
      validate_atom(user_input, @valid_frame_types, :initial)
      # => :initial (if user_input invalid)
      # => :final (if user_input = "final")

      # Validate with error raising
      validate_atom!(user_input, @valid_frame_types)
      # => :final (if valid)
      # => ** (ArgumentError) Invalid atom: "invalid_type". Expected one of: [:initial, :intermediate, :final, :terminal]

      # Validate list of atoms
      validate_atom_list(["initial", "final"], @valid_frame_types, [])
      # => [:initial, :final]

  ## Performance

  - **Validation**: O(n) where n = whitelist size (typically < 20)
  - **Conversion**: O(1) hash lookup via String.to_existing_atom/1
  - **No allocation**: Atoms already exist at compile time

  ## Integration with Phoenix/Ecto

      # Phoenix controller parameter validation
      @spec create(term(), term()) :: term()
      def create(conn, %{"frame_type" => type_str}) do
        frame_type = Support.AtomValidator.validate_atom(
          type_str,
          @valid_frame_types,
          :initial
        )

        # Safe to use - guaranteed to be valid atom or default
        Blackboard.create_frame(%{type: frame_type})
      end

      # Ecto changeset validation
      @spec changeset(term(), term()) :: term()
      def changeset(frame, attrs) do
        frame
        |> cast(attrs, [:type_str])
        |> validate_atom_field(:type_str, :type, @valid_frame_types)
      end

      defp validate_atom_field(changeset, string_field, atom_field, whitelist) do
        case get_change(changeset, string_field) do
          nil -> changeset
          value ->
            case Support.AtomValidator.validate_atom(value, whitelist) do
              {:ok, atom} -> put_change(changeset, atom_field, atom)
              {:error, reason} -> add_error(changeset, string_field, reason)
            end
        end
      end

  ## Whitelisting Strategy

  1. **Identify all valid values** for each atom field (code review + documentation)
  2. **Create module attributes** with compile-time lists (`@valid_types ~w(...)a`)
  3. **Validate at boundaries** (API, CLI, external data sources)
  4. **Document rationale** (why these values, what they mean)

  ## Testing

      test "validates atoms against whitelist" do
        whitelist = ~w(foo bar baz)a

        assert validate_atom("foo", whitelist) == {:ok, :foo}
        assert validate_atom("invalid", whitelist) == {:error, "Invalid atom: \\"invalid\\""}
        assert validate_atom("foo", whitelist, :bar) == :foo
        assert validate_atom("invalid", whitelist, :bar) == :bar
      end

  ## See Also

  - Erlang Atom Table: https://www.erlang.org/doc/efficiency_guide/advanced.html#atoms
  - OWASP: Atom Exhaustion DoS
  - Elixir Security Working Group guidelines
  """

  require Logger

  @type atom_whitelist :: [atom()]
  @type validation_result :: {:ok, atom()} | {:error, String.t()}

  @doc """
  Validates a string against an atom whitelist, returning {:ok, atom} or {:error, reason}.

  ## Parameters

  - `value` - String to validate (or atom that's already validated)
  - `whitelist` - List of valid atoms (compile-time defined)

  ## Returns

  - `{:ok, atom}` if value is in whitelist
  - `{:error, reason}` if value is invalid

  ## Examples

      iex> Support.AtomValidator.validate_atom("foo", ~w(foo bar)a)
      {:ok, :foo}

      iex> Support.AtomValidator.validate_atom("invalid", ~w(foo bar)a)
      {:error, "Invalid atom: \\"invalid\\". Expected one of: [:foo, :bar]"}

      iex> Support.AtomValidator.validate_atom(:foo, ~w(foo bar)a)
      {:ok, :foo}
  """
  @spec validate_atom(String.t() | atom(), atom_whitelist()) :: validation_result()
  def validate_atom(value, whitelist) when is_atom(value) and is_list(whitelist) do
    if value in whitelist do
      {:ok, value}
    else
      {:error, "Invalid atom: #{inspect(value)}. Expected one of: #{inspect(whitelist)}"}
    end
  end

  def validate_atom(value, whitelist) when is_binary(value) and is_list(whitelist) do
    # Try to convert to existing atom
    atom =
      try do
        String.to_existing_atom(value)
      rescue
        ArgumentError -> nil
      end

    case atom do
      nil ->
        Logger.warning("Atom validation failed: #{inspect(value)} not in whitelist #{inspect(whitelist)}")
        {:error, "Invalid atom: #{inspect(value)}. Expected one of: #{inspect(whitelist)}"}

      atom ->
        if atom in whitelist do
          {:ok, atom}
        else
          Logger.warning("Atom validation failed: #{inspect(atom)} not in whitelist #{inspect(whitelist)}")
          {:error, "Invalid atom: #{inspect(value)}. Expected one of: #{inspect(whitelist)}"}
        end
    end
  end

  @doc """
  Validates a string against an atom whitelist, returning the atom or a default value.

  This is a convenience wrapper around `validate_atom/2` that returns a default
  value instead of an error tuple when validation fails.

  ## Parameters

  - `value` - String to validate (or atom that's already validated)
  - `whitelist` - List of valid atoms (compile-time defined)
  - `default` - Default atom to return if validation fails (must be in whitelist)

  ## Returns

  - The validated atom if valid
  - The default atom if validation fails

  ## Examples

      iex> Support.AtomValidator.validate_atom("foo", ~w(foo bar)a, :bar)
      :foo

      iex> Support.AtomValidator.validate_atom("invalid", ~w(foo bar)a, :bar)
      :bar
  """
  @spec validate_atom(String.t() | atom(), atom_whitelist(), atom()) :: atom()
  def validate_atom(value, whitelist, default)
      when is_list(whitelist) and is_atom(default) do
    unless default in whitelist do
      raise ArgumentError,
            "Default atom #{inspect(default)} must be in whitelist #{inspect(whitelist)}"
    end

    case validate_atom(value, whitelist) do
      {:ok, atom} -> atom
      {:error, _reason} -> default
    end
  end

  @doc """
  Validates a string against an atom whitelist, raising an error if invalid.

  ## Parameters

  - `value` - String to validate (or atom that's already validated)
  - `whitelist` - List of valid atoms (compile-time defined)

  ## Returns

  - The validated atom if valid

  ## Raises

  - `ArgumentError` if validation fails

  ## Examples

      iex> Support.AtomValidator.validate_atom!("foo", ~w(foo bar)a)
      :foo

      iex> Support.AtomValidator.validate_atom!("invalid", ~w(foo bar)a)
      ** (ArgumentError) Invalid atom: "invalid". Expected one of: [:foo, :bar]
  """
  @spec validate_atom!(String.t() | atom(), atom_whitelist()) :: atom()
  def validate_atom!(value, whitelist) when is_list(whitelist) do
    case validate_atom(value, whitelist) do
      {:ok, atom} -> atom
      {:error, reason} -> raise ArgumentError, reason
    end
  end

  @doc """
  Validates a list of strings against an atom whitelist.

  ## Parameters

  - `values` - List of strings to validate
  - `whitelist` - List of valid atoms (compile-time defined)
  - `default` - Default value to use for entire list if any validation fails (optional)

  ## Returns

  - List of validated atoms if all valid
  - Empty list or default if any validation fails

  ## Examples

      iex> Support.AtomValidator.validate_atom_list(["foo", "bar"], ~w(foo bar)a)
      {:ok, [:foo, :bar]}

      iex> Support.AtomValidator.validate_atom_list(["foo", "invalid"], ~w(foo bar)a)
      {:error, "Invalid atom: \\"invalid\\". Expected one of: [:foo, :bar]"}

      iex> Support.AtomValidator.validate_atom_list(["foo", "invalid"], ~w(foo bar)a, [])
      []
  """
  @spec validate_atom_list([String.t()], atom_whitelist()) ::
          {:ok, [atom()]} | {:error, String.t()}
  @spec validate_atom_list(term(), term()) :: :ok | {:error, term()}
  def validate_atom_list(values, whitelist) when is_list(values) and is_list(whitelist) do
    results = Enum.map(values, &validate_atom(&1, whitelist))

    if Enum.all?(results, fn result -> match?({:ok, _}, result) end) do
      atoms = Enum.map(results, fn {:ok, atom} -> atom end)
      {:ok, atoms}
    else
      # Return first error
      {:error, reason} = Enum.find(results, fn result -> match?({:error, _}, result) end)
      {:error, reason}
    end
  end

  @spec validate_atom_list([String.t()], atom_whitelist(), list()) :: [atom()]
  def validate_atom_list(values, whitelist, default)
      when is_list(values) and is_list(whitelist) and is_list(default) do
    case validate_atom_list(values, whitelist) do
      {:ok, atoms} -> atoms
      {:error, _reason} -> default
    end
  end

  @doc """
  Creates a whitelist from a list of strings, useful for compile-time validation.

  ## Examples

      iex> Support.AtomValidator.whitelist_from_strings(["foo", "bar", "baz"])
      [:foo, :bar, :baz]
  """
  @spec whitelist_from_strings([String.t()]) :: atom_whitelist()
  # ZERO:TO_ATOM_OK - This IS the whitelist creation utility; atoms created here
  # are the bounded set used to validate all other atom conversions platform-wide.
  def whitelist_from_strings(strings) when is_list(strings) do
    Enum.map(strings, &String.to_atom/1)
  end

  @doc """
  Validates that a whitelist contains only atoms and has no duplicates.

  This is useful for validating module attributes at compile time.

  ## Examples

      iex> Support.AtomValidator.valid_whitelist?(~w(foo bar)a)
      true

      iex> Support.AtomValidator.valid_whitelist?(["foo", "bar"])
      false

      iex> Support.AtomValidator.valid_whitelist?(~w(foo bar foo)a)
      false
  """
  @spec valid_whitelist?(any()) :: boolean()
  def valid_whitelist?(whitelist) when is_list(whitelist) do
    all_atoms? = Enum.all?(whitelist, &is_atom/1)
    no_duplicates? = length(whitelist) == length(Enum.uniq(whitelist))

    all_atoms? and no_duplicates?
  end

  def valid_whitelist?(_), do: false
end
