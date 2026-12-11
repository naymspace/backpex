defmodule Backpex.E2E.InlineCRUDTest do
  use Backpex.E2ECase, async: true

  alias Backpex.Test.User.EmergencyContact
  alias Backpex.Test.User.WebLink

  # For each input of an InlineCRUD field: its width as a share of the field's width, its top and bottom edge, and the
  # width of the label of its child field, the last label of InlineCRUD that `aria-labelledby` names. A select submits
  # through a hidden input: what the admin sees is its control, and its trigger is the labelled element, which names
  # its value after the labels. The tests give the field a single entry.
  @input_boxes """
  name => [...document.querySelectorAll(`[name^="change[${name}]["]:not([type=hidden])`)].map(input => {
    const select = input.closest('[data-part=root]')
    const box = (select ? select.querySelector('[data-part=control]') : input).getBoundingClientRect()
    const labelled = select ? select.querySelector('[data-part=trigger]') : input
    const labelIds = labelled.getAttribute('aria-labelledby').split(' ').filter(id => id.startsWith('inline-crud-label-'))
    const label = document.getElementById(labelIds.pop())
    return {
      share: box.width / input.closest('dd').getBoundingClientRect().width,
      top: box.top,
      bottom: box.bottom,
      labelWidth: label.getBoundingClientRect().width
    }
  })
  """

  # For each text in the field with the given label: the box of the innermost rendered element with that text, in the
  # order of the texts. A visually hidden element is rendered, 1px wide.
  @text_boxes """
  ([fieldLabel, texts]) => {
    const dt = [...document.querySelectorAll('dt')].find(dt => dt.textContent.trim() === fieldLabel)
    const elements = [...dt.nextElementSibling.querySelectorAll('*')]
      .filter(element => element.children.length === 0 && element.checkVisibility())
    return texts.map(text => {
      const box = elements.find(element => element.textContent.trim() === text).getBoundingClientRect()
      return { width: box.width, top: box.top, bottom: box.bottom }
    })
  }
  """

  describe "at the width of a phone" do
    @describetag browser_context_opts: [viewport: %{width: 375, height: 812}]

    test "the form stacks the child fields of an entry at the width of the field", %{conn: conn} do
      user = insert(:user, web_links: [%WebLink{label: "Blog", url: "https://example.com/", platform: "website"}])

      conn
      |> visit(~p"/admin/users/#{user.id}/edit")
      |> assert_has("body .phx-connected")
      |> evaluate(@input_boxes, [is_function: true, arg: "web_links"], &assert_stacked/1)
      |> evaluate(@input_boxes, [is_function: true, arg: "social_links"], &assert_stacked/1)
      |> evaluate(@input_boxes, [is_function: true, arg: "emergency_contact"], &assert_stacked/1)
    end

    test "the show page stacks the child fields of an entry under their labels", %{conn: conn} do
      user = insert(:user, web_links: [%WebLink{label: "Blog", url: "https://example.com/", platform: "website"}])

      conn
      |> visit(~p"/admin/users/#{user.id}/show")
      |> assert_has("body .phx-connected")
      |> evaluate(
        @text_boxes,
        [
          is_function: true,
          arg: ["Web links", ["Label", "Blog", "URL", "https://example.com/", "Platform", "Website"]]
        ],
        &assert_stacked_texts/1
      )
    end

    # `Backpex.Test.UserRelationOptionsLive` sets `layout: :table` for `social_links`.
    test "the form keeps the table layout that the field sets", %{conn: conn} do
      user = insert(:user)

      conn
      |> visit(~p"/admin/user-relation-options/#{user.id}/edit")
      |> assert_has("body .phx-connected")
      |> evaluate(@input_boxes, [is_function: true, arg: "social_links"], &assert_side_by_side/1)
    end
  end

  describe "at the width of a desktop" do
    @describetag browser_context_opts: [viewport: %{width: 1280, height: 800}]

    test "the form shows the child fields of an entry side by side under a header", %{conn: conn} do
      user = insert(:user)

      conn
      |> visit(~p"/admin/users/#{user.id}/edit")
      |> assert_has("body .phx-connected")
      |> evaluate(@input_boxes, [is_function: true, arg: "social_links"], &assert_side_by_side/1)
      |> assert_has("[aria-hidden=true]", text: "URL")
    end

    test "the index shows the child fields of an entry side by side", %{conn: conn} do
      insert(:user)

      conn
      |> visit(~p"/admin/users")
      |> assert_has("body .phx-connected")
      |> evaluate(
        """
        () => ['Website', 'https://example.com/'].map(text => {
          const element = [...document.querySelectorAll('tbody td *')]
            .find(element => element.children.length === 0 && element.textContent.trim() === text)
          return { top: element.getBoundingClientRect().top }
        })
        """,
        [is_function: true],
        &assert_side_by_side/1
      )
    end

    # `Backpex.Test.UserRelationOptionsLive` sets `layout: :stacked` for `emergency_contact`.
    test "the index keeps the stacked layout that the field sets", %{conn: conn} do
      insert(:user, emergency_contact: %EmergencyContact{name: "Ada", phone: "0123"})

      conn
      |> visit(~p"/admin/user-relation-options")
      |> assert_has("body .phx-connected")
      |> evaluate(
        """
        () => ['Name', 'Ada', 'Phone', '0123'].map(text => {
          const box = [...document.querySelectorAll('tbody td *')]
            .find(element => element.children.length === 0 && element.checkVisibility() && element.textContent.trim() === text)
            .getBoundingClientRect()
          return { width: box.width, top: box.top, bottom: box.bottom }
        })
        """,
        [is_function: true],
        &assert_stacked_texts/1
      )
    end

    # `Backpex.Test.UserRelationOptionsLive` sets `layout: :stacked` for `emergency_contact`.
    test "the form keeps the stacked layout that the field sets", %{conn: conn} do
      user = insert(:user)

      conn
      |> visit(~p"/admin/user-relation-options/#{user.id}/edit")
      |> assert_has("body .phx-connected")
      |> evaluate(@input_boxes, [is_function: true, arg: "emergency_contact"], &assert_stacked/1)
    end
  end

  # Every input takes most of the field's width, has a visible label and starts below the one before it.
  defp assert_stacked(boxes) do
    assert length(boxes) > 1

    for %{"share" => share, "labelWidth" => label_width} <- boxes do
      assert share > 0.8
      assert label_width > 1
    end

    boxes
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.each(fn [above, below] -> assert below["top"] >= above["bottom"] end)
  end

  # Every text is visible and starts below the one before it.
  defp assert_stacked_texts(boxes) do
    for %{"width" => width} <- boxes, do: assert(width > 1)

    boxes
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.each(fn [above, below] -> assert below["top"] >= above["bottom"] end)
  end

  # The inputs share a line.
  defp assert_side_by_side(boxes) do
    assert length(boxes) > 1
    assert boxes |> Enum.map(& &1["top"]) |> Enum.uniq() |> length() == 1
  end
end
