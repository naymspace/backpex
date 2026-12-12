defmodule DemoWeb.Browser.PostBrowserTest do
  use DemoWeb.BrowserCase, async: false
  use DemoWeb, :verified_routes
  use DemoWeb.A11yAssertions

  import Demo.EctoFactory

  @moduletag :playwright

  describe "posts index" do
    test "a11y", %{session: session} do
      insert_list(10, :post)

      session
      |> visit(~p"/admin/posts")
      |> assert_a11y()
    end

    test "a11y with the filter dropdown and its multi select open", %{session: session} do
      insert_list(3, :post)
      options = by_role(:listbox, "Users") |> by_role(:option)

      session
      |> visit(~p"/admin/posts")
      |> press(button("Filters"), "Enter")
      |> press(by_role(:combobox, "Users"), "Enter")
      |> assert(count(options, 3))
      |> assert_a11y()
    end
  end

  describe "posts show" do
    test "a11y", %{session: session} do
      post = insert(:post)

      session
      |> visit(~p"/admin/posts/#{post.id}/show")
      |> assert_a11y()
    end
  end

  describe "posts edit" do
    test "a11y", %{session: session} do
      post = insert(:post)

      session
      |> visit(~p"/admin/posts/#{post.id}/edit")
      |> assert_a11y()
    end
  end

  describe "posts new" do
    test "a11y", %{session: session} do
      session
      |> visit(~p"/admin/posts/new")
      |> assert_a11y()
    end

    test "a11y with the tags combobox open", %{session: session} do
      insert_list(3, :tag)
      options = by_role(:listbox, "Tags") |> by_role(:option)

      session
      |> visit(~p"/admin/posts/new")
      |> press(by_role(:combobox, "Tags"), "Enter")
      |> assert(count(options, 3))
      |> assert_a11y()
    end
  end
end
