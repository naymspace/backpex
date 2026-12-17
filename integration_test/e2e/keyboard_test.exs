defmodule Backpex.E2E.KeyboardTest do
  use Backpex.E2ECase, async: true

  alias Backpex.Test.Product
  alias Backpex.Test.Repo

  describe "filters" do
    test "applies a filter preset with the keyboard", %{session: session} do
      insert_list(3, :post)

      session
      |> visit(~p"/admin/posts")
      |> press(button("Filters"), "Enter")
      |> assert_has(button("Over 100"))
      |> press(by_role(:spinbutton, "To"), tab_key())
      |> assert(focused(button("Over 100")))
      |> press(button("Over 100"), "Enter")
      |> assert_has(button("Clear Likes filter"))
      |> assert(page_path(~p"/admin/posts", params: %{"filters[likes][start]" => "100"}))
    end
  end

  describe "has many combobox" do
    test "keeps the options of the closed popup out of the tab order", %{session: session} do
      insert_list(3, :tag)
      focus_in_popup = by_css("#resource-form_tags-popup :focus")

      session
      |> visit(~p"/admin/posts/new")
      |> assert_has(combobox("Tags", expanded: false))
      |> press(combobox("Tags"), tab_key())
      |> assert(count(focus_in_popup, 0))
      |> press(combobox("Tags"), "Enter")
      |> assert_has(combobox("Tags", expanded: true))
      |> assert(focused(combobox_search("Tags")))
      |> assert(count(focus_in_popup, 1))
      |> press(combobox_search("Tags"), "Escape")
      |> assert_has(combobox("Tags", expanded: false))
      |> assert(focused(combobox("Tags")))
      |> press(combobox("Tags"), tab_key())
      |> assert(count(focus_in_popup, 0))
    end

    test "selects and deselects all options with the keyboard", %{session: session} do
      insert_list(3, :tag)
      selected_tags = by_css("#has-many-tags [data-part=badge]")
      select_all = button("Select all", exact: true)
      deselect_all = button("Deselect all", exact: true)

      # "Select all" sends an event to the server. The focus assertions retry, since the buttons are patched after each
      # event. The button is above the search input.
      session
      |> visit(~p"/admin/posts/new")
      |> press(combobox("Tags"), "Enter")
      |> assert(focused(combobox_search("Tags")))
      |> press(combobox_search("Tags"), "Shift+" <> tab_key())
      |> assert(focused(select_all))
      |> press(select_all, "Enter")
      |> assert(count(selected_tags, 3))
      |> assert(focused(deselect_all))
      |> press(deselect_all, "Space")
      |> refute_has(selected_tags)
      |> assert(focused(select_all))
      |> assert_has(combobox("Tags", expanded: true))
    end

    test "selects an option with the keyboard and saves it", %{session: session} do
      [tag | _tags] = Enum.map(~w[Alpha Beta Gamma], &insert(:tag, name: &1))
      post = insert(:post, tags: [])

      session
      |> visit(~p"/admin/posts/#{post.id}/edit")
      |> press(combobox("Tags"), "ArrowDown")
      |> assert(attribute(option("Tags", "Alpha"), "data-active", ""))
      |> press(combobox_search("Tags"), "Enter")
      |> assert_has(combobox("Tags Alpha", exact: true))
      |> press(combobox_search("Tags"), "Escape")
      |> click(button("Save", exact: true))
      |> assert(page_path(~p"/admin/posts"))

      assert [%{id: id}] = post |> Repo.preload(:tags, force: true) |> Map.fetch!(:tags)
      assert id == tag.id
    end
  end

  describe "inline crud" do
    test "removes rows with the keyboard", %{session: session} do
      short_links = [
        build(:short_link, url: "https://example.com/first"),
        build(:short_link, url: "https://example.com/second")
      ]

      product = insert(:product, short_links: short_links)
      target_urls = by_role(:textbox, "Short Links Target URL")

      session
      |> visit(~p"/admin/products/#{product.id}/edit")
      |> press(first(target_urls), tab_key())
      |> assert(focused(button("Delete entry 1")))
      |> press(button("Delete entry 1"), "Enter")
      |> assert(count(target_urls, 1))
      |> assert(value(target_urls, "https://example.com/second"))
      |> assert(focused(button("Delete entry 1")))
      |> press(button("Delete entry 1"), "Space")
      |> assert(count(target_urls, 0))
      |> assert(focused(by_role(:checkbox, "Add entry")))
      |> assert_a11y()
      |> click(button("Save"))
      |> assert(page_path(~p"/admin/products"))

      assert %{short_links: []} = Product |> Repo.get!(product.id) |> Repo.preload(:short_links)
    end
  end
end
