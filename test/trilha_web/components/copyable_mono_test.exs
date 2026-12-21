defmodule TrilhaWeb.CopyableMonoTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  test "expõe o valor e os textos para o hook de cópia" do
    button =
      render_component(&TrilhaWeb.CoreComponents.copyable_mono/1,
        id: "c1",
        kind: :commit,
        value: "a1b2c3d"
      )
      |> LazyHTML.from_fragment()
      |> LazyHTML.query("button#c1")

    assert LazyHTML.attribute(button, "data-value") == ["a1b2c3d"]
    assert LazyHTML.attribute(button, "data-message") == ["Hash a1b2c3d copiado."]
    assert LazyHTML.attribute(button, "aria-label") == ["Copiar hash a1b2c3d"]
  end
end
