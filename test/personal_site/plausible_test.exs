defmodule PersonalSite.PlausibleTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

  alias PersonalSite.Plausible

  describe "sanitise_user_agent/1" do
    test "keeps a normal user-agent unchanged" do
      assert Plausible.sanitise_user_agent("Mozilla/5.0 (Macintosh)") ==
               "Mozilla/5.0 (Macintosh)"
    end

    test "replaces CR/LF and control characters with spaces" do
      assert Plausible.sanitise_user_agent("Agent\r\nX-Injected: 1\x00\t\x1F\x7FEnd") ==
               "Agent X-Injected: 1 End"
    end

    test "trims leading and trailing whitespace" do
      assert Plausible.sanitise_user_agent("  curl/8.0  \r\n") == "curl/8.0"
    end

    test "caps length at 256 characters" do
      long_ua = String.duplicate("a", 300)
      result = Plausible.sanitise_user_agent(long_ua)

      assert String.length(result) == 256
      assert result == String.duplicate("a", 256)
    end

    test "falls back to default for empty or whitespace/control-only strings" do
      assert Plausible.sanitise_user_agent("") == "MCP-Server/1.0"
      assert Plausible.sanitise_user_agent("   \r\n\t\x00  ") == "MCP-Server/1.0"
    end

    test "falls back to default for non-binary values" do
      assert Plausible.sanitise_user_agent(nil) == "MCP-Server/1.0"
      assert Plausible.sanitise_user_agent(123) == "MCP-Server/1.0"
      assert Plausible.sanitise_user_agent(["Agent"]) == "MCP-Server/1.0"
    end
  end

  describe "track_pageview/5" do
    test "starts a supervised task and returns :ok" do
      sup = start_supervised!({Task.Supervisor, max_children: 1})

      assert :ok = Plausible.track_pageview("/mcp", "TestAgent/1.0", {127, 0, 0, 1}, "GET", sup)
    end

    test "logs a warning and drops the event when max_children is reached" do
      sup = start_supervised!({Task.Supervisor, max_children: 1})
      parent = self()

      {:ok, blocker} =
        Task.Supervisor.start_child(sup, fn ->
          send(parent, :started)

          receive do
            :release -> :ok
          end
        end)

      assert_receive :started

      log =
        capture_log(fn ->
          assert :ok =
                   Plausible.track_pageview("/mcp", "TestAgent/1.0", {127, 0, 0, 1}, "GET", sup)
        end)

      assert log =~ "Plausible task limit reached"
      send(blocker, :release)
    end
  end
end
