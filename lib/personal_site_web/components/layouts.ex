defmodule PersonalSiteWeb.Layouts do
  use PersonalSiteWeb, :html

  embed_templates "layouts/*"

  attr :flash, :map, required: true
  attr :users, :list, required: true
  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <.flash_group flash={@flash} />
    <.live_component module={PersonalSiteWeb.Live.Cursors} id="cursors" users={@users} />
    {render_slot(@inner_block)}
    """
  end
end
