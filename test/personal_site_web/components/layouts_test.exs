defmodule PersonalSiteWeb.LayoutsTest do
  use PersonalSiteWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "Kopya has a standalone page title", %{conn: conn} do
    conn = get(conn, ~p"/apps/kopya")
    assert html_response(conn, 200) =~ "<title>Kopya</title>"

    {:ok, view, _html} = live(conn)
    assert page_title(view) == "Kopya"
  end

  test "Kopya loads the current stylesheet and LiveView bundle", %{conn: conn} do
    html = conn |> get(~p"/apps/kopya") |> html_response(200)

    assert html =~ ~s(href="/assets/css/app.css")
    assert html =~ ~s(src="/assets/js/app.js")
  end

  test "both root layouts render one set of connection notices and cursors", %{conn: conn} do
    for path <- [~p"/about", ~p"/apps/kopya"] do
      {:ok, _view, html} = live(conn, path)
      document = LazyHTML.from_document(html)

      for selector <- ["#client-error", "#server-error", "#cursors"] do
        assert LazyHTML.query(document, selector) |> Enum.count() == 1
      end
    end
  end
end
