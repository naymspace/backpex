defmodule Backpex.E2E.A11yTest do
  use Backpex.E2ECase, async: true

  import Fluffy.Playwright, only: [evaluate: 2, press_sequentially: 3]

  alias Fluffy.Playwright.Keyboard

  # Every view of every LiveResource of the test app, so a markup change in Backpex that breaks accessibility fails here
  # even if no other test looks at that view. `{path, factory, primary key, views}`.
  @resources [
    {"/admin/users", :user, :id, [:index, :new, :show, :edit]},
    {"/admin/addresses", :address, :id, [:index, :new, :show, :edit]},
    {"/admin/products", :product, :id, [:index, :new, :show, :edit]},
    {"/admin/product-short-links", :product, :id, [:index, :show, :edit]},
    {"/admin/invoices", :invoice, :id, [:index]},
    {"/admin/film-reviews", :film_review, :id, [:index, :new, :show, :edit]},
    {"/admin/short-links", :short_link, :short_key, [:index, :new, :show, :edit]},
    {"/admin/samples", :sample, :id, [:index, :new, :show, :edit]},
    {"/admin/index-edit-samples", :sample, :id, [:index]},
    {"/admin/posts", :post, :id, [:index, :new, :show, :edit]},
    {"/admin/post-relation-options", :post, :id, [:index, :edit]},
    {"/admin/user-relation-options", :user, :id, [:edit]},
    {"/admin/categories", :category, :id, [:index, :new, :show, :edit]},
    {"/admin/tags", :tag, :id, [:index, :new, :show, :edit]},
    {"/admin/notes", :note, :id, [:index, :new, :show, :edit]}
  ]

  for {path, factory, primary_key, views} <- @resources, view <- views do
    @tag path: path, factory: factory, primary_key: primary_key, view: view
    test "#{path} #{view}", %{session: session} = context do
      item = insert(context.factory)
      # Encoded like the router encodes a path segment: a space becomes `%20`, not `+`.
      id = item |> Map.fetch!(context.primary_key) |> to_string() |> URI.encode(&URI.char_unreserved?/1)

      path =
        case context.view do
          :index -> context.path
          :new -> "#{context.path}/new"
          :show -> "#{context.path}/#{id}/show"
          :edit -> "#{context.path}/#{id}/edit"
        end

      session
      |> visit(path)
      |> assert_a11y()
    end
  end

  # At this width, the table of the HasManyThrough field of users scrolls sideways and their InlineCRUD fields stack
  # their entries.
  for view <- [:show, :edit] do
    @tag Playwright.Test.use(viewport: %{width: 375, height: 812})
    @tag view: view
    test "/admin/users #{view} with an address and a web link at the width of a phone", %{session: session, view: view} do
      address = %Backpex.Test.UsersAddresses{address: build(:address), type: :billing}
      web_link = %Backpex.Test.User.WebLink{label: "Blog", url: "https://example.com/"}
      user = insert(:user, users_addresses: [address], web_links: [web_link])

      session
      |> visit("/admin/users/#{user.id}/#{view}")
      |> assert_a11y()
    end
  end

  test "the delete confirmation modal", %{session: session} do
    insert(:address)

    session
    |> visit(~p"/admin/addresses")
    |> click(by_role(:table) |> button("Delete"))
    |> assert_has(by_role(:dialog))
    |> assert_a11y()
  end

  test "the filter dropdown with an open multi select and an open select", %{session: session} do
    insert_list(3, :post)

    session
    |> visit(~p"/admin/posts")
    |> press(button("Filters"), "Enter")
    |> press(combobox("Users"), "Enter")
    |> assert(count(options("Users"), 3))
    |> click(options("Users") |> first())
    |> assert_has(combobox("Users 1 selected", exact: true))
    |> assert_a11y()
    |> Keyboard.press("Escape")
    |> press(combobox("Category"), "Enter")
    |> assert_has(combobox("Category", expanded: true))
    |> assert_a11y()
  end

  test "an open belongs to combobox that loads its options page by page", %{session: session} do
    post = insert(:post)
    insert_list(2, :user)

    session
    |> visit(~p"/admin/post-relation-options/#{post.id}/edit")
    |> press(combobox("Author"), "Enter")
    |> assert(count(options("Author"), 2))
    |> assert_has(button("Show more"))
    |> assert_a11y()
  end

  test "an open has many combobox with a selection", %{session: session} do
    insert_list(3, :tag)

    session
    |> visit(~p"/admin/posts/new")
    |> press(combobox("Tags"), "Enter")
    |> assert(count(options("Tags"), 3))
    |> click(options("Tags") |> first())
    |> assert(count(by_css("#resource-form_tags [data-part=badge]"), 1))
    |> assert_a11y()
  end

  test "an open select with a search input and groups in light and dark mode", %{session: session} do
    session
    |> visit(~p"/admin/addresses/new")
    |> press(combobox("Country"), "Enter")
    |> assert(focused(combobox_search("Country")))
    |> assert_a11y()
    |> theme("dark")
    |> assert_a11y()
  end

  test "an open index editable select", %{session: session} do
    insert(:sample)

    session
    |> visit(~p"/admin/index-edit-samples")
    |> press(combobox("Select"), "Enter")
    |> assert_has(combobox("Select", expanded: true))
    |> assert_a11y()
  end

  test "the select of a has many through field in its modal", %{session: session} do
    insert_list(2, :address)

    session
    |> visit(~p"/admin/users/new")
    |> click(button("Attach Address"))
    |> assert_has(by_role(:dialog))
    # The placeholder tells it from the "Address Type" select.
    |> open_combobox("Address Choose")
    |> assert(focused(combobox_search("Address")))
    |> assert_a11y()
  end

  test "the combobox fixture with closed and open comboboxes in light and dark mode", %{session: session} do
    # Other comboboxes of the fixture have "tags" in their label as well.
    tags = ~r/^Tags/
    labels = combobox("Labels", exact: true)
    disabled_tags = by_role(:listbox, "Tags", exact: true) |> by_role(:option, disabled: true)
    close_popup = &click(&1, heading("Combobox"))

    session
    |> visit(~p"/admin/combobox")
    |> open_combobox(tags)
    |> click(option("Tags", "Elixir"))
    |> assert_has(by_css("#combobox_tags-value [data-part=badge]"))
    |> close_popup.()
    |> assert_a11y()
    |> theme("dark")
    |> assert_a11y()
    |> theme("light")
    # Grouped options with a disabled one, and an active option.
    |> open_combobox("Fruit")
    |> press(combobox_search("Fruit"), "ArrowDown")
    |> assert_a11y()
    |> theme("dark")
    |> assert_a11y()
    # Badges and options disabled by max.
    |> open_combobox(tags)
    |> click(option("Tags", "Phoenix"))
    |> click(option("Tags", "Ecto"))
    |> assert(count(disabled_tags, 4))
    |> assert_a11y()
    |> theme("light")
    |> assert_a11y()
    # The select all line with an enabled and a disabled button.
    |> open_combobox("All tags")
    |> assert_has(by_role(:dialog, "All tags") |> button("Deselect all", disabled: true))
    |> assert_a11y()
    |> theme("dark")
    |> assert_a11y()
    # A tags input with values, its suggestions and the active row that adds the typed text.
    |> close_popup.()
    |> press_sequentially(labels, "Alt,")
    |> press_sequentially(labels, "Neu")
    |> press(labels, "ArrowDown")
    |> assert_has(by_css("#combobox_labels-create[data-active]") |> filter(has_text: "Neu"))
    |> assert(count(by_css("#combobox_labels-value [data-part=badge-remove]"), 1))
    |> assert_a11y()
    |> theme("light")
    |> assert_a11y()
    # A tags input without suggestions.
    |> press_sequentially(by_role(:textbox, "Keywords"), "alpha")
    |> press(by_role(:textbox, "Keywords"), "Enter")
    |> assert(count(by_css("#combobox_keywords-value [data-part=badge-remove]"), 1))
    |> assert_a11y()
  end

  test "pagination with a placeholder for skipped pages", %{session: session} do
    insert_list(100, :film_review)

    session
    |> visit(~p"/admin/film-reviews")
    |> assert_has(by_css(".join-item") |> filter(has_text: "..."))
    |> assert_a11y()
  end

  test "an open multi select of a resource action with a selection", %{session: session} do
    session
    |> visit(~p"/admin/users/invite/resource-action")
    |> press(combobox("Users"), "Enter")
    |> assert(count(options("Users"), 2))
    |> click(options("Users") |> first())
    |> assert(count(by_css("#resource-form_users [data-part=badge]"), 1))
    |> assert_a11y()
  end

  # Sets the theme on the page only: the theme selector would close the open popup.
  defp theme(session, theme), do: tap(session, &evaluate(&1, "document.documentElement.dataset.theme = '#{theme}'"))
end
