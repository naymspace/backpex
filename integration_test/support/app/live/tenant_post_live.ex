defmodule Backpex.Test.TenantPostLive do
  @moduledoc """
  Posts scoped by their user, who stands in for a tenant. The `on_mount` hook assigns the `"user_id"` of the session as
  `:current_user_id`. With a user, the item query shows only the posts of that user and the views subscribe to the
  topic of that user. Without one, the views act like those of an admin: they show every post and subscribe to the
  topic of all posts. `broadcast_topics/1` sends the events of a post to the topic of its user and to that of all posts.
  """
  use Backpex.LiveResource,
    adapter_config: [
      schema: Backpex.Test.Post,
      repo: Backpex.Test.Repo,
      update_changeset: &Backpex.Test.Post.update_changeset/3,
      create_changeset: &Backpex.Test.Post.create_changeset/3,
      item_query: &__MODULE__.item_query/3
    ],
    on_mount: __MODULE__

  import Ecto.Query, only: [where: 3]

  @all_posts_topic "tenant-posts:all"

  def on_mount(:default, _params, session, socket) do
    {:cont, Phoenix.Component.assign(socket, :current_user_id, session["user_id"])}
  end

  def item_query(query, _live_action, %{current_user_id: nil}), do: query
  def item_query(query, _live_action, assigns), do: where(query, [post], post.user_id == ^assigns.current_user_id)

  @doc "The topic of the posts of a user."
  def topic(user_id), do: "tenant-posts:user:#{user_id}"

  @impl Backpex.LiveResource
  def broadcast_topics(%{user_id: user_id}), do: [topic(user_id), @all_posts_topic]

  @impl Backpex.LiveResource
  def subscription_topics(%{current_user_id: nil}), do: [@all_posts_topic]
  def subscription_topics(%{current_user_id: user_id}), do: [topic(user_id)]

  @impl Backpex.LiveResource
  def layout(_assigns), do: {Backpex.Test.Layouts, :admin}

  @impl Backpex.LiveResource
  def singular_name, do: "Post"

  @impl Backpex.LiveResource
  def plural_name, do: "Posts"

  @impl Backpex.LiveResource
  def fields, do: [title: %{module: Backpex.Fields.Text, label: "Title"}]
end
