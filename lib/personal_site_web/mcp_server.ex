defmodule PersonalSiteWeb.MCPServer do
  @moduledoc """
  Stateless JSON-RPC 2.0 MCP request handler.

  All work runs in the calling process, so requests are never serialised
  through a shared GenServer and malformed input cannot crash a global
  process.
  """

  alias PersonalSite.Blog
  alias PersonalSiteWeb.MCPErrors

  @server_info %{
    "name" => "Jesse Claven",
    "version" => "0.1.0",
    "protocolVersion" => "2025-03-26",
    "capabilities" => %{
      "tools" => %{}
    }
  }

  @tools [
    %{
      "name" => "list_blog_posts",
      "description" => "List all blog posts with their metadata (title, slug, date, tags)",
      "inputSchema" => %{
        "type" => "object",
        "properties" => %{
          "limit" => %{
            "type" => "integer",
            "description" => "Maximum number of posts to return (optional)",
            "minimum" => 1
          }
        },
        "additionalProperties" => false
      }
    },
    %{
      "name" => "read_blog_post",
      "description" => "Read a specific blog post by its slug",
      "inputSchema" => %{
        "type" => "object",
        "properties" => %{
          "slug" => %{
            "type" => "string",
            "description" => "The slug identifier of the blog post"
          }
        },
        "required" => ["slug"],
        "additionalProperties" => false
      }
    }
  ]

  @spec handle_request(term(), term()) :: map()
  def handle_request(method, params \\ %{})

  def handle_request("initialize", _params) do
    success_response(%{
      "protocolVersion" => @server_info["protocolVersion"],
      "capabilities" => @server_info["capabilities"],
      "serverInfo" => @server_info
    })
  end

  def handle_request("tools/list", _params), do: success_response(%{"tools" => @tools})

  def handle_request("tools/call", %{"name" => tool_name, "arguments" => args})
      when is_binary(tool_name) and is_map(args) do
    case execute_tool(tool_name, args) do
      {:ok, result} -> success_response(result)
      {:error, message} -> error_response(MCPErrors.invalid_params(), message)
    end
  end

  def handle_request("tools/call", _params),
    do: error_response(MCPErrors.invalid_params(), "Invalid tools/call parameters")

  def handle_request(method, _params) do
    error_response(MCPErrors.method_not_found(), "Method not found: #{method_name(method)}")
  end

  defp method_name(method) when is_binary(method), do: method
  defp method_name(method) when is_atom(method), do: Atom.to_string(method)
  defp method_name(_method), do: "unknown"

  defp execute_tool("list_blog_posts", args) do
    with {:ok, posts} <- maybe_limit_posts(Blog.all_posts(), Map.get(args, "limit")) do
      content = [
        %{
          "type" => "text",
          "text" =>
            "Blog Posts:\n\n" <> format_posts_list(Enum.map(posts, &format_post_summary/1))
        }
      ]

      {:ok, %{"content" => content, "isError" => false}}
    end
  end

  defp execute_tool("read_blog_post", %{"slug" => slug}) when is_binary(slug) do
    post = Blog.get_post_by_slug!(slug)
    content = [%{"type" => "text", "text" => format_full_post(post)}]
    {:ok, %{"content" => content, "isError" => false}}
  rescue
    Blog.NotFoundError -> {:error, "Blog post with slug '#{slug}' not found"}
  end

  defp execute_tool("read_blog_post", _args), do: {:error, "Missing required parameter: slug"}
  defp execute_tool(tool_name, _args), do: {:error, "Unknown tool: #{tool_name}"}

  defp maybe_limit_posts(posts, nil), do: {:ok, posts}

  defp maybe_limit_posts(posts, limit) when is_integer(limit) and limit > 0,
    do: {:ok, Enum.take(posts, limit)}

  defp maybe_limit_posts(_posts, limit) when is_integer(limit) and limit <= 0,
    do: {:error, "Limit must be greater than 0"}

  defp maybe_limit_posts(_posts, _limit), do: {:error, "Limit must be an integer"}

  defp format_post_summary(post),
    do: %{
      "title" => post.title,
      "slug" => post.slug,
      "date_created" => Date.to_string(post.date_created),
      "date_updated" => if(post.date_updated, do: Date.to_string(post.date_updated)),
      "tags" => post.tags
    }

  defp format_posts_list(posts) do
    Enum.map_join(posts, "\n", fn post ->
      updated = if post["date_updated"], do: " (updated: #{post["date_updated"]})", else: ""
      tags = if Enum.any?(post["tags"]), do: " | Tags: #{Enum.join(post["tags"], ", ")}", else: ""
      "- **#{post["title"]}** (#{post["slug"]}) - #{post["date_created"]}#{updated}#{tags}"
    end)
  end

  defp format_full_post(post) do
    updated =
      if post.date_updated, do: " (updated: #{Date.to_string(post.date_updated)})", else: ""

    tags = if Enum.any?(post.tags), do: "\n**Tags:** #{Enum.join(post.tags, ", ")}", else: ""

    """
    # #{post.title}

    **Published:** #{Date.to_string(post.date_created)}#{updated}#{tags}
    **Slug:** #{post.slug}

    ---

    #{post.body}
    """
  end

  defp success_response(result) do
    %{"jsonrpc" => "2.0", "result" => result}
  end

  defp error_response(code, message) do
    %{
      "jsonrpc" => "2.0",
      "error" => %{"code" => code, "message" => message}
    }
  end
end
