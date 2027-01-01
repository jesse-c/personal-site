defmodule PersonalSiteWeb.LayoutsTest do
  use PersonalSiteWeb.ConnCase, async: true

  test "Kopya loads the current stylesheet and LiveView bundle", %{conn: conn} do
    html = conn |> get(~p"/apps/kopya") |> html_response(200)

    assert html =~ ~s(href="/assets/css/app.css")
    assert html =~ ~s(src="/assets/js/app.js")
  end
end
