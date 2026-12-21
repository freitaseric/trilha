defmodule TrilhaWeb.EmptyViewTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  test "mostra o ícone pedido e omite a ação vazia" do
    html =
      render_component(&TrilhaWeb.CoreComponents.empty_view/1,
        id: "vazio",
        title: "Nada aqui",
        description: "Nenhum resultado.",
        art_kind: :not_found
      )
      |> LazyHTML.from_fragment()

    assert Enum.count(LazyHTML.query(html, "#vazio .hero-magnifying-glass")) == 1
    assert Enum.count(LazyHTML.query(html, "#vazio .mt-2")) == 0
  end
end
