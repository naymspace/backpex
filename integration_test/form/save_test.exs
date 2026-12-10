defmodule Backpex.Integration.Form.SaveTest do
  use Backpex.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias Backpex.Test.Tag
  alias Backpex.Test.User

  test "creates an item and returns to the index view", %{conn: conn} do
    conn
    |> visit(~p"/admin/tags/new")
    |> fill_in("Name", with: "Phoenix")
    |> click_button("Save")
    |> assert_path(~p"/admin/tags")
    |> assert_has("table tbody tr", count: 1)
    |> assert_has("p", text: "Phoenix", exact: true)
  end

  test "prefills the form with the item, updates it and returns to the index view", %{conn: conn} do
    tag = insert(:tag, name: "Elixir")

    conn
    |> visit(~p"/admin/tags/#{tag.id}/edit")
    |> assert_has("input", label: "Name", value: "Elixir")
    |> fill_in("Name", with: "Phoenix")
    |> click_button("Save")
    |> assert_path(~p"/admin/tags")
    |> assert_has("table tbody tr", count: 1)
    |> assert_has("p", text: "Phoenix", exact: true)
  end

  # The form holds the item as it was when the form was mounted (the base item). Every test changes the row behind the
  # LiveView's back and then saves the form.
  describe "saving an item that changed while the edit form was open" do
    setup %{conn: conn} do
      user = insert(:user, username: "alice", avatar: "old.png")

      session =
        conn
        |> visit(~p"/admin/users/#{user.id}/edit")
        |> fill_in("Username", with: "bob")

      %{user: user, session: session}
    end

    test "raises ForbiddenError when the admin may no longer edit it", %{user: user, session: session} do
      # `visit/2` links the LiveView to the test process. The save makes it crash, so the EXIT signal has to arrive as a
      # message instead of killing the test.
      Process.flag(:trap_exit, true)

      # `Backpex.Test.UserLive.can?/3` denies `:edit` for the user named "locked".
      user |> Ecto.Changeset.change(username: "locked") |> Repo.update!()

      assert {{%Backpex.ForbiddenError{}, _stacktrace}, _mfa} = catch_exit(click_button(session, "Save"))

      assert Repo.get(User, user.id).username == "locked"
    end

    test "returns to the index with a message when it has left the scope of the item query", %{
      user: user,
      session: session
    } do
      # `Backpex.Test.UserLive.item_query/3` hides soft-deleted users.
      user |> Ecto.Changeset.change(deleted_at: DateTime.utc_now(:second)) |> Repo.update!()

      session
      |> click_button("Save")
      |> assert_path(~p"/admin/users")
      |> assert_has("div", text: "User was not saved, as it no longer exists or is no longer available.")

      assert Repo.get(User, user.id).username == "alice"
    end

    test "returns to the index with a message when it was deleted", %{user: user, session: session} do
      Repo.delete!(user)

      session
      |> click_button("Save")
      |> assert_path(~p"/admin/users")
      |> assert_has("div", text: "User was not saved, as it no longer exists or is no longer available.")
    end

    test "keeps the value of a field that turned readonly", %{user: user, session: session} do
      # The age field of `Backpex.Test.UserLive` is readonly for users with this avatar. The admin changes it, but it
      # is readonly for the item as it is now.
      user |> Ecto.Changeset.change(avatar: "frozen.png", age: 40) |> Repo.update!()

      session
      |> fill_in("Age", with: "50")
      |> click_button("Save")
      |> assert_path(~p"/admin/users")

      assert %User{username: "bob", age: 40} = Repo.get(User, user.id)
    end

    test "saves only the values the admin changed and keeps the values others wrote to the other fields", %{
      user: user,
      session: session
    } do
      # The form has no field for the avatar. Its age field still holds the value of the base item, as the admin did
      # not touch it.
      user |> Ecto.Changeset.change(avatar: "new.png", age: 40) |> Repo.update!()

      session
      |> click_button("Save")
      |> assert_path(~p"/admin/users")

      assert %User{username: "bob", avatar: "new.png", age: 40} = Repo.get(User, user.id)

      # The `item` assign of the socket that `on_item_updated/2` receives is the base item.
      assert_received {:on_item_updated, %User{username: "alice", avatar: "old.png", age: 30}, %User{username: "bob"}}
    end

    test "saves the value of a field the admin changed over a value someone else wrote to it", %{
      user: user,
      session: session
    } do
      user |> Ecto.Changeset.change(username: "carol") |> Repo.update!()

      session
      |> click_button("Save")
      |> assert_path(~p"/admin/users")

      assert Repo.get(User, user.id).username == "bob"
    end
  end

  # A submit without a submitter, e.g. `form.requestSubmit()` in a hook, sends the values without `save-type`.
  describe "without a submitter" do
    test "creates an item with the submitted values", %{conn: conn} do
      conn
      |> visit(~p"/admin/tags/new")
      |> unwrap(fn view -> view |> form("#resource-form", change: %{name: "Phoenix"}) |> render_submit() end)
      |> assert_path(~p"/admin/tags")
      |> assert_has("p", text: "Phoenix", exact: true)

      assert [%Tag{name: "Phoenix"}] = Repo.all(Tag)
    end

    test "updates the item with the submitted values", %{conn: conn} do
      tag = insert(:tag, name: "Elixir")

      conn
      |> visit(~p"/admin/tags/#{tag.id}/edit")
      |> unwrap(fn view -> view |> form("#resource-form", change: %{name: "Phoenix"}) |> render_submit() end)
      |> assert_path(~p"/admin/tags")
      |> assert_has("p", text: "Phoenix", exact: true)

      assert Repo.reload!(tag).name == "Phoenix"
    end
  end
end
