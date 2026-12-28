defmodule PersonalSiteWeb.Live.BlogTagsIndexTest do
  use ExUnit.Case, async: true

  alias Phoenix.LiveView.Socket
  alias PersonalSiteWeb.Live.BlogTagsIndex

  defp socket(sort_by) do
    %Socket{assigns: %{__changed__: %{}, sort_by: sort_by}}
  end

  describe ~s(handle_event "sort") do
    test "assigns allowlisted sort_by values" do
      for {param, expected} <- [
            {"alphabetical", :alphabetical},
            {"frequency", :frequency},
            {"recent", :recent}
          ] do
        assert {:noreply, updated} =
                 BlogTagsIndex.handle_event("sort", %{"sort_by" => param}, socket(:recent))

        assert updated.assigns.sort_by == expected
      end
    end

    test "ignores unknown and unallowlisted existing atom values" do
      for param <- ["unknown", "ok", "error"] do
        assert {:noreply, updated} =
                 BlogTagsIndex.handle_event("sort", %{"sort_by" => param}, socket(:frequency))

        assert updated.assigns.sort_by == :frequency
      end
    end

    test "ignores non-string sort_by values" do
      for param <- [nil, 123, %{}, ["recent"]] do
        assert {:noreply, updated} =
                 BlogTagsIndex.handle_event("sort", %{"sort_by" => param}, socket(:alphabetical))

        assert updated.assigns.sort_by == :alphabetical
      end
    end

    test "ignores malformed params missing sort_by" do
      assert {:noreply, updated} =
               BlogTagsIndex.handle_event("sort", %{}, socket(:recent))

      assert updated.assigns.sort_by == :recent
    end
  end
end
