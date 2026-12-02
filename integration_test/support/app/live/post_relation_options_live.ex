defmodule Backpex.Test.PostRelationOptionsLive do
  @moduledoc """
  A LiveResource of posts whose relation fields set the options that `Backpex.Test.PostLive` leaves at their defaults:
  `display_field_form`, an ordering `options_query`, server search (`server_search`) and `query_limit`
  of an index editable `Backpex.Fields.BelongsTo` without a prompt, and
  `link_assocs`, `prompt` and `not_found_text` of `Backpex.Fields.HasMany`.
  Its resource action `Backpex.Test.ResourceActions.AssignAuthor` has a BelongsTo field.
  """
  use Backpex.LiveResource,
    adapter_config: [
      schema: Backpex.Test.Post,
      repo: Backpex.Test.Repo,
      update_changeset: &Backpex.Test.Post.update_changeset/3,
      create_changeset: &Backpex.Test.Post.create_changeset/3
    ]

  import Ecto.Query

  @impl Backpex.LiveResource
  def layout(_assigns), do: {Backpex.Test.Layouts, :admin}

  @impl Backpex.LiveResource
  def singular_name, do: "Post"

  @impl Backpex.LiveResource
  def plural_name, do: "Posts"

  @impl Backpex.LiveResource
  def resource_actions do
    [assign_author: %{module: Backpex.Test.ResourceActions.AssignAuthor}]
  end

  @impl Backpex.LiveResource
  def fields do
    [
      title: %{module: Backpex.Fields.Text, label: "Title"},
      user: %{
        module: Backpex.Fields.BelongsTo,
        label: "Author",
        display_field: :username,
        display_field_form: :first_name,
        options_query: fn query, _assigns -> order_by(query, [user], user.first_name) end,
        server_search: true,
        query_limit: 2,
        # The tests have fewer options than the default threshold of the search input.
        searchable_options: true,
        index_editable: true,
        live_resource: Backpex.Test.UserLive
      },
      tags: %{
        module: Backpex.Fields.HasMany,
        label: "Tags",
        display_field: :name,
        live_resource: Backpex.Test.TagLive,
        link_assocs: false,
        prompt: "Pick some tags",
        not_found_text: "No tags match"
      }
    ]
  end
end
