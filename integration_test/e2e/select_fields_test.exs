defmodule Backpex.E2E.SelectFieldsTest do
  use Backpex.E2ECase, async: true

  import Fluffy.Playwright, only: [evaluate: 2, press_sequentially: 3]

  alias Backpex.Test.Address
  alias Backpex.Test.Post
  alias Backpex.Test.Repo
  alias Backpex.Test.Sample

  # The fields and filters that render `Backpex.HTML.Combobox.combobox/1`. `Backpex.E2E.ComboboxTest` covers the
  # combobox itself; these tests cover what the fields add to it and that a selection reaches the server.

  # The modal of a has many through field.
  @modal by_role(:dialog) |> filter(has: button("Apply"))

  defp badges(id), do: by_css("##{id} [data-part=badge]")

  # A row of an index view, whose name has the id of its item.
  defp row(item), do: by_role(:row, item.id)

  # What the server saved, once it has: a change of an index form is saved without a navigation.
  defp assert_saved(session, read, expected),
    do: assert(session, poll(fn _session -> read.() end, &assert(&1 == expected)))

  defp widths(id) do
    """
    (() => {
      const control = document.getElementById('#{id}-trigger').parentElement
      const label = control.querySelector('[data-part=value-label]')
      return {
        control: control.getBoundingClientRect().width,
        column: control.closest('.fieldset').getBoundingClientRect().width,
        page: document.documentElement.scrollWidth,
        viewport: window.innerWidth,
        truncated: label.scrollWidth > label.clientWidth
      }
    })()
    """
  end

  describe "multi select field" do
    test "selects, searches and deselects in the browser and submits the selection", %{session: session} do
      selected_count = by_css("#resource-form_users [data-part=selected-count]")

      session
      |> visit(~p"/admin/users/invite/resource-action")
      |> open_combobox("Users")
      |> assert(count(options("Users"), 2))
      |> click(button("Select all", exact: true))
      |> assert(count(badges("resource-form_users"), 2))
      |> assert(text(selected_count, "2"))
      |> click(button("Deselect all", exact: true))
      |> refute_has(badges("resource-form_users"))
      |> assert(text(selected_count, "0"))
      # The search filters the options in the browser.
      |> press_sequentially(combobox_search("Users"), "bo")
      |> assert(count(options("Users"), 1))
      |> click(option("Users", "Bob"))
      |> assert_has(combobox("Users Bob", exact: true))
      |> press(combobox_search("Users"), "Escape")
      |> assert_has(combobox("Users", expanded: false))
      |> fill(by_label("Text"), "Hello")
      |> click(by_role(:dialog) |> button("Send email"))
      |> assert_has(by_text("An email has been successfully sent to the specified users: user_id_bob."))
    end
  end

  describe "has many field" do
    test "loads more options, searches them on the server and saves the selection", %{session: session} do
      # The field loads 10 options at a time.
      for number <- 1..12, do: insert(:tag, name: "Topic #{String.pad_leading(to_string(number), 2, "0")}")
      post = insert(:post, tags: [])

      session
      |> visit(~p"/admin/posts/#{post.id}/edit")
      |> open_combobox("Tags")
      |> assert(count(options("Tags"), 10))
      |> click(button("Show more"))
      |> assert(count(options("Tags"), 12))
      |> refute_has(button("Show more"))
      |> assert_has(combobox("Tags", expanded: true))
      # The patch removed the focused button; the focus stays in the combobox.
      |> assert(focused(combobox_search("Tags")))
      |> click(option("Tags", "Topic 01"))
      |> assert(count(badges("resource-form_tags"), 1))
      |> press_sequentially(combobox_search("Tags"), "Topic 12")
      |> assert(count(options("Tags"), 1))
      # The selected tag is not among the search results, but stays selected.
      |> assert_has(combobox("Tags Topic 01", exact: true))
      |> click(option("Tags", "Topic 12"))
      |> assert(count(badges("resource-form_tags"), 2))
      |> press(combobox_search("Tags"), "Escape")
      |> assert_has(combobox("Tags", expanded: false))
      |> click(button("Save", exact: true))
      |> assert(page_path(~p"/admin/posts"))

      saved = Post |> Repo.get!(post.id) |> Repo.preload(:tags) |> Map.fetch!(:tags)
      assert saved |> Enum.map(& &1.name) |> Enum.sort() == ["Topic 01", "Topic 12"]
    end
  end

  describe "belongs to field with query_limit" do
    test "loads more options, searches them on the server and saves the selection", %{session: session} do
      # The field loads 2 options at a time and is labelled with the first name.
      [anna, _bert, carl] = for name <- ~w[Anna Bert Carl], do: insert(:user, first_name: name)
      post = insert(:post, user: anna)

      session
      |> visit(~p"/admin/post-relation-options/#{post.id}/edit")
      |> open_combobox("Author")
      |> assert(count(options("Author"), 2))
      |> click(button("Show more"))
      |> assert(count(options("Author"), 3))
      |> refute_has(button("Show more"))
      |> assert(focused(combobox_search("Author")))
      |> press_sequentially(combobox_search("Author"), "car")
      |> assert(count(options("Author"), 1))
      |> click(option("Author", "Carl"))
      |> assert_has(combobox("Author Carl", expanded: false, exact: true))
      |> click(button("Save", exact: true))
      |> assert(page_path(~p"/admin/post-relation-options"))

      assert Repo.get!(Post, post.id).user_id == carl.id
    end
  end

  describe "select field" do
    test "searches its options and saves the selected one", %{session: session} do
      session
      |> visit(~p"/admin/addresses/new")
      # Without a prompt it selects its first option, like a native select.
      |> assert_has(combobox("Country Germany", exact: true))
      |> refute_has(by_css("#resource-form_country [data-part=clear]"))
      |> fill(by_label("Street Name"), "Main Street 1")
      |> fill(by_label("Zip Code"), "12345")
      |> fill(by_label("City"), "Toronto")
      |> open_combobox("Country")
      |> assert(count(options("Country"), 5))
      |> press_sequentially(combobox_search("Country"), "can")
      |> assert(count(options("Country"), 1))
      |> press(combobox_search("Country"), "Enter")
      |> assert_has(combobox("Country Canada", expanded: false, exact: true))
      |> click(button("Save", exact: true))
      |> assert(page_path(~p"/admin/addresses"))

      assert %Address{country: :ca} = Repo.get_by!(Address, street: "Main Street 1")
    end

    test "saves a selection and a cleared selection on the index view", %{session: session} do
      sample = insert(:sample, select: :one)
      select = combobox(row(sample), "Select")
      saved_select = fn -> Repo.get!(Sample, sample.id).select end

      session
      |> visit(~p"/admin/index-edit-samples")
      |> assert_has(combobox(row(sample), "Select One"))
      |> click(select)
      |> assert_has(combobox(row(sample), "Select", expanded: true))
      |> click(option("Select", "Two"))
      |> assert_has(combobox(row(sample), "Select Two", expanded: false))
      |> assert_saved(saved_select, :two)
      # The field has a prompt, so the selection can be cleared.
      |> click(by_css("#index-form-input-select-#{sample.id} [data-part=clear]"))
      |> assert_has(combobox(row(sample), "Select Choose one"))
      |> assert_saved(saved_select, nil)
    end
  end

  # Each row of the index view renders its select without the popup until the admin opens it.
  describe "index forms" do
    test "render the popup of a row once it is opened with the mouse or the keyboard", %{session: session} do
      [first, second, third] = for select <- [:one, :three, :one], do: insert(:sample, select: select)

      session
      |> visit(~p"/admin/index-edit-samples")
      |> assert_has(combobox(row(first), "Select One"))
      |> refute_has(by_css("[data-part=popup]"))
      |> click(combobox(row(first), "Select"))
      |> assert_has(combobox(row(first), "Select", expanded: true))
      |> assert(count(by_role(row(first), :option), 3))
      |> assert(attribute(by_role(row(first), :option, "One"), "data-active", ""))
      |> press(combobox(row(first), "Select"), "Escape")
      |> refute_has(by_css("#index-form-input-select-#{second.id}-popup"))
      # The arrow keys open the popup like the click, and the focus stays on the trigger of the select.
      |> press(combobox(row(second), "Select"), "ArrowDown")
      |> assert_has(combobox(row(second), "Select", expanded: true))
      |> assert(attribute(by_role(row(second), :option, "Three"), "data-active", ""))
      |> assert(focused(combobox(row(second), "Select")))
      |> press(combobox(row(second), "Select"), "Escape")
      # A letter typed before the popup is there jumps to the option it starts.
      |> press(combobox(row(third), "Select"), "t")
      |> assert_has(combobox(row(third), "Select", expanded: true))
      |> assert(attribute(by_role(row(third), :option, "Two"), "data-active", ""))
      |> press(combobox(row(third), "Select"), "Enter")
      |> assert_has(combobox(row(third), "Select Two"))
      |> assert_saved(fn -> Repo.get!(Sample, third.id).select end, :two)
    end

    test "put a letter typed before the popup is there into the search input", %{session: session} do
      post = insert(:post, user: insert(:user, first_name: "Carl"))
      for name <- ~w(Anna Bert), do: insert(:user, first_name: name)

      session
      |> visit(~p"/admin/post-relation-options")
      |> refute_has(by_css("#index-form-input-user-#{post.id}-popup"))
      |> press(combobox(row(post), "Author"), "b")
      |> assert_has(combobox(row(post), "Author", expanded: true))
      |> assert(focused(combobox_search("Author")))
      |> assert(value(combobox_search("Author"), "b"))
      |> assert(count(options("Author"), 1))
      |> assert_has(option("Author", "Bert"))
    end
  end

  describe "long option labels" do
    @long_label String.duplicate("A category with a very long name ", 6)
    @long_word String.duplicate("Categoryname", 12)

    test "stay inside the form column and truncate the selected label", %{session: session} do
      post = insert(:post, category: insert(:category, name: @long_label))

      widths =
        session
        |> visit(~p"/admin/posts/#{post.id}/edit")
        |> evaluate(widths("resource-form_category_id"))

      assert widths["control"] <= widths["column"]
      assert widths["page"] <= widths["viewport"]
      assert widths["truncated"]
    end

    test "cap the control of the index form and keep short labels whole", %{session: session} do
      long = insert(:sample, category: insert(:category, name: @long_label))
      short = insert(:sample, category: insert(:category, name: "Short"))

      session = visit(session, ~p"/admin/index-edit-samples")

      long_widths = evaluate(session, widths("index-form-input-category-#{long.id}"))
      assert long_widths["control"] <= 320
      assert long_widths["truncated"]

      refute evaluate(session, widths("index-form-input-category-#{short.id}"))["truncated"]
    end

    @tag Playwright.Test.use(viewport: %{width: 360, height: 640})
    test "wrap a word longer than the popup", %{session: session} do
      insert(:category, name: @long_word)

      session =
        session
        |> visit(~p"/admin/posts/new")
        |> open_combobox("Category")
        |> assert_has(option("Category", @long_word))

      assert evaluate(
               session,
               "(() => { const l = document.getElementById('resource-form_category_id-listbox'); return l.scrollWidth <= l.clientWidth })()"
             )
    end
  end

  describe "has many through field" do
    test "selects the related record in the modal", %{session: session} do
      for street <- ["Elm Street", "Oak Street"], do: insert(:address, street: street)

      session
      |> visit(~p"/admin/users/new")
      |> click(button("Attach Address"))
      |> assert_has(@modal)
      # The placeholder tells it from the "Address Type" select.
      |> assert_has(combobox("Address Choose Address ..."))
      |> open_combobox("Address Choose")
      |> press_sequentially(combobox_search("Address"), "oak")
      |> assert(count(options("Address"), 1))
      |> click(option("Address", "Oak Street"))
      # The popup closes, the modal stays open.
      |> assert_has(combobox("Address Oak Street", expanded: false, exact: true))
      |> assert_has(@modal)
      |> click(button("Apply"))
      |> assert_has(by_role(:cell, "Oak Street"))
    end
  end

  describe "has many through field with server search" do
    test "loads more options, searches them on the server and selects one in the modal", %{session: session} do
      # The field loads 2 options at a time and only offers German addresses.
      for street <- ["Elm Street", "Oak Street", "Pine Street"], do: insert(:address, street: street)

      session
      |> visit(~p"/admin/user-relation-options/#{insert(:user).id}/edit")
      |> click(button("Attach Address"))
      |> assert_has(@modal)
      |> open_combobox("Address Choose")
      |> assert(count(options("Address"), 2))
      |> click(button("Show more"))
      |> assert(count(options("Address"), 3))
      |> press_sequentially(combobox_search("Address"), "pine")
      |> assert(count(options("Address"), 1))
      |> click(option("Address", "Pine Street"))
      |> assert_has(combobox("Address Pine Street", exact: true))
      |> assert_has(@modal)
      |> click(button("Apply"))
      |> assert_has(by_role(:cell, "Pine Street"))
    end
  end

  describe "filters" do
    test "filter by the selected options while the filter dropdown and the combobox stay open", %{session: session} do
      [post, other_post, _third_post] = posts = insert_list(3, :post)
      [user, other_user, _third_user] = Enum.map(posts, &Repo.preload(&1, :user).user)
      rows = by_role(:table) |> by_role(:rowgroup) |> last() |> by_role(:row)

      session
      |> visit(~p"/admin/posts")
      |> assert(count(rows, 3))
      |> click(button("Filters"))
      |> open_combobox("Users")
      # The menu of the dropdown is focusable; a click on an option must not move the focus to it.
      |> click(option("Users", "#{user.first_name} #{user.last_name}"))
      |> assert(count(rows, 1))
      # The control of the filter shows the number of selected values, not a badge for each.
      |> assert_has(combobox("Users 1 selected", expanded: true, exact: true))
      |> refute_has(badges("filter-form_user_id"))
      |> assert_has(button("Filters", expanded: true))
      |> click(option("Users", "#{other_user.first_name} #{other_user.last_name}"))
      |> assert(count(rows, 2))
      |> assert_has(combobox("Users 2 selected", exact: true))
      |> assert(
        page_url(fn url ->
          query = URI.decode(url.query)
          query =~ "filters[user_id][]=#{post.user_id}" and query =~ "filters[user_id][]=#{other_post.user_id}"
        end)
      )
      |> press(combobox_search("Users"), "Escape")
      # Escape closes the combobox, not the filter dropdown.
      |> assert_has(combobox("Users", expanded: false))
      |> assert_has(button("Filters", expanded: true))
    end

    test "filter by the option of the select filter and clear it", %{session: session} do
      [post | _posts] = insert_list(3, :post)
      category = Repo.preload(post, :category).category
      rows = by_role(:table) |> by_role(:rowgroup) |> last() |> by_role(:row)

      session
      |> visit(~p"/admin/posts")
      |> click(button("Filters"))
      |> open_combobox("Category")
      |> click(option("Category", category.name))
      |> assert(count(rows, 1))
      |> assert_has(combobox("Category", expanded: false))
      |> assert_has(button("Filters", expanded: true))
      |> click(by_css("#filter-form_category_id [data-part=clear]"))
      |> assert(count(rows, 3))
      |> assert_has(combobox("Category Select category ..."))
    end
  end
end
