defmodule Backpex.E2E.KeyboardTest do
  use Backpex.E2ECase, async: true

  alias Backpex.Test.Product
  alias Backpex.Test.Repo

  describe "filters" do
    test "applies a filter preset with the keyboard", %{conn: conn} do
      insert_list(3, :post)

      conn
      |> visit(~p"/admin/posts")
      |> assert_has("body .phx-connected")
      |> press("#filter-dropdown-trigger", "Enter")
      |> assert_has("#filter-dropdown-menu button", text: "Over 100")
      |> press(~s|input[name="filters[likes][end]"]|, tab_key())
      |> assert_has("button[type=button]:focus", text: "Over 100")
      |> press("button:focus", "Enter")
      |> assert_has(~s|button[aria-label="Clear Likes filter"]|)
      |> evaluate("decodeURIComponent(window.location.search)", fn search ->
        assert search =~ "filters[likes][start]=100"
      end)
    end
  end

  describe "has many combobox" do
    test "keeps the options of the closed popup out of the tab order", %{conn: conn} do
      insert_list(3, :tag)
      focus_in_popup = "document.activeElement.closest('#resource-form_tags-popup') !== null"

      conn
      |> visit(~p"/admin/posts/new")
      |> assert_has("body .phx-connected")
      |> assert_has("#resource-form_tags-trigger[aria-expanded=false]")
      |> press("#resource-form_tags-trigger", tab_key())
      |> evaluate(focus_in_popup, &refute/1)
      |> press("#resource-form_tags-trigger", "Enter")
      |> assert_has("#resource-form_tags-trigger[aria-expanded=true]")
      |> assert_has("#resource-form_tags-search:focus")
      |> evaluate(focus_in_popup, &assert/1)
      |> press("#resource-form_tags-search", "Escape")
      |> assert_has("#resource-form_tags-trigger[aria-expanded=false]")
      |> assert_has("#resource-form_tags-trigger:focus")
      |> press("#resource-form_tags-trigger", tab_key())
      |> evaluate(focus_in_popup, &refute/1)
    end

    test "selects and deselects all options with the keyboard", %{conn: conn} do
      insert_list(3, :tag)
      selected_tags = "#has-many-tags [data-part=badge]"

      # "Select all" sends an event to the server, so the LiveView has to be connected before the key presses. The focus
      # assertions retry, since the buttons are patched after each event. The button is above the search input.
      conn
      |> visit(~p"/admin/posts/new")
      |> assert_has("body .phx-connected")
      |> press("#resource-form_tags-trigger", "Enter")
      |> assert_has("#resource-form_tags-search:focus")
      |> press("#resource-form_tags-search", "Shift+" <> tab_key())
      |> assert_has("#has-many-tags button:focus", text: "Select all", exact: true)
      |> press("#has-many-tags button:has-text('Select all')", "Enter")
      |> assert_has(selected_tags, count: 3)
      |> assert_has("#has-many-tags button:focus", text: "Deselect all", exact: true)
      |> press("#has-many-tags button:has-text('Deselect all')", "Space")
      |> refute_has(selected_tags)
      |> assert_has("#has-many-tags button:focus", text: "Select all", exact: true)
      |> assert_has("#resource-form_tags-trigger[aria-expanded=true]")
    end

    test "selects an option with the keyboard and saves it", %{conn: conn} do
      [tag | _tags] = Enum.map(~w[Alpha Beta Gamma], &insert(:tag, name: &1))
      post = insert(:post, tags: [])

      conn
      |> visit(~p"/admin/posts/#{post.id}/edit")
      |> assert_has("body .phx-connected")
      |> press("#resource-form_tags-trigger", "ArrowDown")
      |> assert_has("#resource-form_tags-listbox [role=option][data-active]", text: "Alpha", exact: true)
      |> press("#resource-form_tags-search", "Enter")
      |> assert_has("#has-many-tags [data-part=badge-label]", text: "Alpha", exact: true)
      |> press("#resource-form_tags-search", "Escape")
      |> click("#form-action-save")
      |> assert_path(~p"/admin/posts")

      assert [%{id: id}] = post |> Repo.preload(:tags, force: true) |> Map.fetch!(:tags)
      assert id == tag.id
    end
  end

  describe "inline crud" do
    test "removes rows with the keyboard", %{conn: conn} do
      short_links = [
        build(:short_link, url: "https://example.com/first"),
        build(:short_link, url: "https://example.com/second")
      ]

      product = insert(:product, short_links: short_links)
      url_input = fn index -> "input[type=text][name='change[short_links][#{index}][url]']" end

      conn
      |> visit(~p"/admin/products/#{product.id}/edit")
      |> assert_has("body .phx-connected")
      |> press(url_input.(0), tab_key())
      |> evaluate("document.activeElement.getAttribute('aria-label')", &assert(&1 == "Delete entry 1"))
      |> press("button[aria-label='Delete entry 1']", "Enter")
      |> refute_has(url_input.(1))
      |> assert_has(url_input.(0), value: "https://example.com/second")
      |> evaluate("document.activeElement.getAttribute('aria-label')", &assert(&1 == "Delete entry 1"))
      |> press("button[aria-label='Delete entry 1']", "Space")
      |> refute_has(url_input.(0))
      |> evaluate("document.activeElement.getAttribute('aria-label')", &assert(&1 == "Add entry"))
      |> assert_a11y()
      |> click_button("Save")
      |> assert_path(~p"/admin/products")

      assert %{short_links: []} = Product |> Repo.get!(product.id) |> Repo.preload(:short_links)
    end
  end
end
