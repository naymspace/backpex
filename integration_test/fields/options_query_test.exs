defmodule Backpex.Integration.Fields.OptionsQueryTest do
  use Backpex.DataCase, async: true

  alias Backpex.Fields.OptionsQuery
  alias Backpex.Test.Address

  # A label the options query computes, as the addresses of the demo have it: a virtual field filled with
  # `select_merge`, which exists only in the result of the options query.
  describe "a search by a virtual field" do
    setup do
      query =
        from(address in Address,
          where: address.country == :de,
          order_by: address.street,
          select_merge: %{full_address: fragment("concat(?, ', ', ?)", address.street, address.city)}
        )

      opts = [repo: Repo, queryable: Address, label: :full_address, value: :id, search_by: :full_address]

      addresses = [
        insert(:address, street: "Elm Street", city: "Hamburg"),
        insert(:address, street: "Oak Street", city: "Berlin"),
        insert(:address, street: "Pine Street", city: "Hamburg")
      ]

      insert(:address, street: "Ash Street", city: "Hamburg", country: :us)

      %{query: query, opts: opts, addresses: addresses}
    end

    test "matches the computed label within the options query", %{query: query, opts: opts, addresses: addresses} do
      [elm, _oak, pine] = addresses

      # The city is only part of the computed label; the US address is no option.
      assert OptionsQuery.list(query, [search: "hamburg"], opts) == [
               {"Elm Street, Hamburg", elm.id},
               {"Pine Street, Hamburg", pine.id}
             ]

      assert OptionsQuery.page(query, [search: "hamburg", offset: 1, limit: 1], opts) ==
               {[{"Pine Street, Hamburg", pine.id}], false}

      assert OptionsQuery.count(query, [search: "street, h"], opts) == 2
    end

    test "escapes LIKE wildcards", %{query: query, opts: opts} do
      assert OptionsQuery.list(query, [search: "%"], opts) == []
    end
  end
end
