# Listen to PubSub Events

As mentioned in the [installation guide](get_started/installation.md) you are able to configure PubSub events for each
*LiveResources* individually. Backpex will use the configuration to publish `deleted`, `updated` and `created` events.
Backpex will listen to these events and update the UI accordingly. Sometimes you may want to listen to these events and 
perform some custom actions. For example you want to show a toast to all users currently on the resource that a post has
been created.

### Customize Configuration

You may overwrite the PubSub configuration for your Posts *LiveResource* like this:

```elixir
use Backpex.LiveResource,
  ...,
  pubsub: [
    server: Demo.PubSub
    topic: "posts"
  ]
```

If you do not set a topic yourself, we take the stringified version of the live resource name as the default topic.

```elixir
iex(1)> to_string(DemoWeb.UserLive)
"Elixir.DemoWeb.UserLive"
```

The server can be configured in your `config.exs`:

```elixir
config :backpex, pubsub_server: Demo.PubSub,
```

### Scope topics

By default, every event of a *LiveResource* goes to its one topic, and every index and show view of the *LiveResource*
subscribes to it. In a multi-tenant app, each view only shows the items of its own tenant, but it still receives the
events of every tenant and reloads for events that can never change what it shows.

Two callbacks decide where an event goes and what a view subscribes to. Both default to the topic of the `pubsub`
option:

- `c:Backpex.LiveResource.broadcast_topics/1` receives the created, updated or deleted item and returns the topics its
  events go to.
- `c:Backpex.LiveResource.subscription_topics/1` receives the assigns of the index or show view when it mounts and
  returns the topics the view subscribes to. The assigns hold those of your `on_mount` hooks, e.g. the current scope.

Scope both by tenant:

```elixir
@impl Backpex.LiveResource
def broadcast_topics(%{tenant_id: tenant_id}), do: ["posts:tenant:#{tenant_id}"]

@impl Backpex.LiveResource
def subscription_topics(%{current_scope: scope}), do: ["posts:tenant:#{scope.tenant.id}"]
```

Views whose scope depends on the user can combine topics. Here admins see the posts of their tenant, and everyone else
only their own posts:

```elixir
@impl Backpex.LiveResource
def broadcast_topics(post), do: ["posts:tenant:#{post.tenant_id}", "posts:user:#{post.user_id}"]

@impl Backpex.LiveResource
def subscription_topics(%{current_scope: %{admin?: true} = scope}), do: ["posts:tenant:#{scope.tenant.id}"]
def subscription_topics(%{current_scope: scope}), do: ["posts:user:#{scope.user.id}"]
```

> #### Cover every item a view can show {: .warning}
>
> The subscription topics of a view must cover every item the [item query](item-query.md) can show in that view.
> Otherwise the view misses the events of the items left out and shows stale data until it is reloaded.

An event goes to each topic once, even if several items return the same topic:

- An update goes to the topics of the item before and after the update. An item that moves to another tenant or user
  reaches the views of both.
- `Backpex.Resource.update_all/5` broadcasts each item with the topics of the item as it was passed in, from before the
  update: it doesn't read the items again. Views that lose an item reload, but views an item moves into don't. A bulk
  action that moves items into another scope reads them again after the update and calls
  `Backpex.Resource.broadcast/3` for each.
- `Backpex.Resource.broadcast/3` uses `broadcast_topics/1` as well, so calls from your own code reach the same views.

### Listen to events

You can listen for Backpex PubSub events by implementing the Phoenix.LiveView [`handle_info/2`](Phoenix.LiveView.html#c:handle_info/2) callback in your *LiveResource* module. You can attach this callback via an [`on_mount` hook](https://hexdocs.pm/phoenix_live_view/Phoenix.LiveView.html#on_mount/1) by setting the `on_mount` option in your LiveResource.

```elixir
# in your resource configuration file
use Backpex.LiveResource,
  on_mount: __MODULE__,
  ...

  def on_mount(:default, _params, _session, socket) do
    socket = Phoenix.LiveView.attach_hook(socket, :handle_pubsub_messages, :handle_info, &handle_info/2)
    {:cont, socket}
  end

  def handle_info({"created", item}, socket) do
    # make something in response to the event
    {:halt, socket}
  end

  def handle_info({"updated", item}, socket) do
    # make something in response to the event
    {:halt, socket}
  end

  def handle_info({"deleted", item}, socket) do
    # make something in response to the event
    {:halt, socket}
  end

  ...
end
```
