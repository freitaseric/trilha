defmodule TrilhaWeb.Api.ChangesetJSON do
  def error(%{changeset: changeset}) do
    errors =
      changeset
      |> Ecto.Changeset.traverse_errors(&TrilhaWeb.CoreComponents.translate_error/1)
      |> Enum.flat_map(fn {field, messages} ->
        Enum.map(messages, fn message -> %{field: field, message: message} end)
      end)

    %{message: "Dados inválidos", errors: errors}
  end
end
