defmodule Backpex.Integration.Fields.CraftedValuesTest do
  @moduledoc """
  The fields that render a `Backpex.HTML.Combobox` with values no browser submits. A client can send any params, and the
  form has to refuse or ignore them instead of raising.
  """
  use Backpex.ConnCase, async: true

  import Phoenix.LiveViewTest, only: [element: 2, has_element?: 2, live: 2, render_change: 2, render_submit: 2]

  alias Backpex.Test.Post
  alias Backpex.Test.Sample

  @values [
    %{"id" => "1"},
    [%{"id" => "1"}],
    [["1"]],
    [["a", %{"b" => "c"}]],
    "not-an-id",
    ["", "not-an-id"]
  ]

  for {field, path, params} <- [
        {"Select", "/admin/samples/new", quote(do: &%{"select" => &1})},
        {"MultiSelect", "/admin/samples/new", quote(do: &%{"multi_select" => &1})},
        {"BelongsTo", "/admin/posts/new", quote(do: &%{"user_id" => &1, "category_id" => &1})},
        {"BelongsTo with server search", "/admin/post-relation-options/new", quote(do: &%{"user_id" => &1})},
        {"HasMany", "/admin/posts/new", quote(do: &%{"tags" => &1})}
      ] do
    test "#{field} ignores or refuses them on change and on save", %{conn: conn} do
      insert(:user)
      insert(:category)
      insert(:tag)

      for value <- @values, do: assert_form_kept(conn, unquote(path), unquote(params).(value))

      assert Repo.aggregate(Post, :count) == 0
      assert Repo.aggregate(Sample, :count) == 0
    end
  end

  test "HasManyThrough refuses them on change and on save", %{conn: conn} do
    user = insert(:user)

    for value <- @values do
      params = %{"users_addresses" => %{"0" => %{"address_id" => value, "type" => "billing"}}}

      assert_form_kept(conn, "/admin/user-relation-options/#{user.id}/edit", params)
    end

    assert Repo.preload(user, :users_addresses).users_addresses == []
  end

  # The form doesn't save without the other required values, or because it refuses the crafted one, so it stays open.
  defp assert_form_kept(conn, path, params) do
    {:ok, view, _html} = live(conn, path)

    for render <- [&render_change/2, &render_submit/2] do
      view |> element("#resource-form") |> render.(%{"change" => params})
      assert has_element?(view, "#resource-form")
    end
  end
end
