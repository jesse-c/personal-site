defmodule PersonalSiteWeb.PresenceTest do
  use ExUnit.Case, async: false

  alias PersonalSiteWeb.Presence

  describe "combine_presence_changes/3" do
    test "adds new user on join" do
      users = []

      joins = %{
        "socket-1" => %{
          metas: [%{x: 10, y: 20, name: "alice", hsl: "hsl(100, 70%, 40%)"}]
        }
      }

      leaves = %{}

      result = Presence.combine_presence_changes(users, joins, leaves)

      assert [%{socket_id: "socket-1", x: 10, y: 20, name: "alice", hsl: "hsl(100, 70%, 40%)"}] =
               result
    end

    test "updates existing user on join with same socket_id" do
      users = [
        %{socket_id: "socket-1", x: 10, y: 20, name: "alice", hsl: "hsl(100, 70%, 40%)"}
      ]

      joins = %{
        "socket-1" => %{
          metas: [%{x: 50, y: 60, name: "alice-updated", hsl: "hsl(200, 70%, 40%)"}]
        }
      }

      leaves = %{}

      result = Presence.combine_presence_changes(users, joins, leaves)

      assert [
               %{
                 socket_id: "socket-1",
                 x: 50,
                 y: 60,
                 name: "alice-updated",
                 hsl: "hsl(200, 70%, 40%)"
               }
             ] = result
    end

    test "removes user on leave" do
      users = [
        %{socket_id: "socket-1", x: 10, y: 20, name: "alice", hsl: "hsl(100, 70%, 40%)"},
        %{socket_id: "socket-2", x: 30, y: 40, name: "bob", hsl: "hsl(200, 70%, 40%)"}
      ]

      joins = %{}

      leaves = %{
        "socket-1" => %{
          metas: [%{x: 10, y: 20, name: "alice", hsl: "hsl(100, 70%, 40%)"}]
        }
      }

      result = Presence.combine_presence_changes(users, joins, leaves)

      assert [%{socket_id: "socket-2", name: "bob"}] = result
    end

    test "handles simultaneous joins and leaves" do
      users = [
        %{socket_id: "socket-1", x: 10, y: 20, name: "alice", hsl: "hsl(100, 70%, 40%)"}
      ]

      joins = %{
        "socket-2" => %{
          metas: [%{x: 50, y: 60, name: "bob", hsl: "hsl(200, 70%, 40%)"}]
        }
      }

      leaves = %{
        "socket-1" => %{
          metas: [%{x: 10, y: 20, name: "alice", hsl: "hsl(100, 70%, 40%)"}]
        }
      }

      result = Presence.combine_presence_changes(users, joins, leaves)

      assert [%{socket_id: "socket-2", name: "bob"}] = result
    end

    test "handles empty joins and leaves" do
      users = [
        %{socket_id: "socket-1", x: 10, y: 20, name: "alice", hsl: "hsl(100, 70%, 40%)"}
      ]

      result = Presence.combine_presence_changes(users, %{}, %{})

      assert users == result
    end
  end
end
