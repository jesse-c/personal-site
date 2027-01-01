defmodule PersonalSiteWeb.CoreComponentsTest do
  use ExUnit.Case, async: true

  import Phoenix.Component, only: [to_form: 2]
  import Phoenix.LiveViewTest
  alias PersonalSiteWeb.CoreComponents

  test "input hides errors until the field has been used" do
    params = %{"message" => ""}
    errors = [message: {"is required", []}]
    unused = to_form(Map.put(params, "_unused_message", ""), errors: errors)
    used = to_form(params, errors: errors)

    refute render_component(&CoreComponents.input/1, field: unused[:message]) =~ "is required"
    assert render_component(&CoreComponents.input/1, field: used[:message]) =~ "is required"
  end
end
