defmodule Backpex.Integration.Fields.InlineCRUDTest do
  use Backpex.ConnCase, async: true

  alias Backpex.Test.User.EmergencyContact
  alias Phoenix.LiveViewTest

  require Phoenix.LiveViewTest

  # `Backpex.Test.UserLive` has an InlineCRUD field of the `embeds_one` `emergency_contact`.
  describe "an embeds_one" do
    test "saves an entry for an item without one and then updates that entry", %{conn: conn} do
      user = insert(:user)

      save_emergency_contact(conn, user, %{name: "Ada", phone: "0123"})

      assert %{emergency_contact: %EmergencyContact{id: id, name: "Ada", phone: "0123"}} = Repo.reload!(user)

      save_emergency_contact(conn, user, %{name: "Grace"})

      assert %{emergency_contact: %EmergencyContact{id: ^id, name: "Grace", phone: "0123"}} = Repo.reload!(user)
    end

    test "shows the entry", %{conn: conn} do
      user = insert(:user, emergency_contact: %EmergencyContact{name: "Ada", phone: "0123"})

      conn
      |> visit(~p"/admin/users/#{user.id}/show")
      |> assert_has("dd", text: "Phone")
      |> assert_has("dd", text: "Ada")
      |> assert_has("dd", text: "0123")
    end

    test "shows no entry for an item without one", %{conn: conn} do
      user = insert(:user)

      conn
      |> visit(~p"/admin/users/#{user.id}/show")
      |> assert_has("dt", text: "Emergency contact")
      |> refute_has("dd", text: "0123")
    end
  end

  # `Backpex.Test.ProductLive` sets the `live_resource` of its InlineCRUD field `short_links` to
  # `Backpex.Test.ShortLinkLive`, which may not show the short link `private`.
  describe "an entry of a field with a live resource" do
    test "links to its show page", %{conn: conn} do
      product = insert(:product, short_links: [build(:short_link, short_key: "docs")])

      conn
      |> visit(~p"/admin/products/#{product.id}/show")
      |> assert_has("a[href='/admin/short-links/docs/show'][aria-label='Show']")
    end

    test "has no link if the admin may not show it", %{conn: conn} do
      product = insert(:product, short_links: [build(:short_link, short_key: "private")])

      conn
      |> visit(~p"/admin/products/#{product.id}/show")
      |> assert_has("dd", text: "private")
      |> refute_has("a[href='/admin/short-links/private/show']")
    end
  end

  defp save_emergency_contact(conn, user, params) do
    conn
    |> visit(~p"/admin/users/#{user.id}/edit")
    |> unwrap(fn view ->
      view
      |> LiveViewTest.form("#resource-form", change: %{emergency_contact: params})
      |> LiveViewTest.put_submitter("button[value=save]")
      |> LiveViewTest.render_submit()
    end)
  end
end
