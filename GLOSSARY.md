# Backpex

Backpex generates admin panels for Phoenix apps from LiveResources. This glossary fixes the words the maintainers use for what an admin sees and works with.

## InlineCRUD

**Entry**:
One item of an InlineCRUD field: one embed, or one associated record of a `has_many`.
_Avoid_: Row, item, line

**Child field**:
A field configured in the `child_fields` of an InlineCRUD field, shown once per entry.
_Avoid_: Sub-field, nested field, column

**Table layout**:
The layout of an InlineCRUD field with one line per entry and one column per child field, labelled by a header.
_Avoid_: Desktop layout, row layout

**Stacked layout**:
The layout of an InlineCRUD field with one block per entry and the child fields of each entry stacked under their own labels, used when the field is too narrow for the table layout.
_Avoid_: Mobile layout, card layout
