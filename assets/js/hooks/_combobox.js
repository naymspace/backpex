/**
 * The behaviour of `select/1`, `combobox/1` and `tags_input/1` of
 * `Backpex.HTML.Combobox`. The root's `data-mode` names the component:
 *
 * - `select`: the trigger is the combobox and keeps the focus; it marks the
 *   active option with `aria-activedescendant` and has typeahead.
 * - `combobox`: the trigger opens a dialog, and the focus moves into its search
 *   input, which marks the active option and filters the options.
 * - `tags`: the text input is the combobox. Enter, a separator and leaving the
 *   input add the typed text as a value; the options are suggestions, and no
 *   option is active until the arrow keys move into them. The values are
 *   buttons that remove them.
 *
 * The server renders all markup, including the selected state, and the hook
 * only toggles attributes (`hidden`, `aria-*`, `data-*`), sets input values and
 * clones the server-rendered badge template. It knows no class names and no
 * texts, so the styling lives in HEEx as variants on those attributes.
 *
 * The selection is always read from the form inputs. A change updates them
 * and the display right away, then dispatches `input` and `change` on the
 * anchor input, so LiveView sends the form's `phx-change`. After a patch the
 * server-rendered inputs are the truth again: `updated()` re-derives the state
 * from the DOM and re-applies what only the client knows (open popup, query,
 * active option), because morphdom strips attributes the server did not
 * render. Only the popup's position and side (`style`, `data-placement`) are
 * exempt: the popup marks them with `JS.ignore_attributes/1`, as removing them
 * for the moment of a patch resizes the popup, which clamps the scroll position
 * of its listbox, and makes a closing popup jump while it fades out. A form
 * reset restores the selection the server rendered last,
 * which the root keeps in `data-default-value`.
 *
 * Parts are looked up by `data-part` when needed instead of in `mounted()`,
 * as a patch can re-create them while the hook stays mounted.
 *
 * The popup is a manual popover in the top layer, so nothing clips it, and
 * Floating UI keeps it next to the control.
 *
 * Document listeners and the positioning only exist while the popup is open,
 * so pages with many comboboxes don't pay an event-handler tax for closed
 * ones.
 */
import { autoUpdate, computePosition, flip, offset, shift, size } from '@floating-ui/dom'

const TYPEAHEAD_RESET_MS = 500
const POPUP_OFFSET = 4
const VIEWPORT_MARGIN = 8
// What takes the focus on a click or with Tab. The listbox has `tabindex="-1"`
// only to be no tab stop, so a click in it leaves the focus where it is.
const FOCUSABLE = 'a[href], button, input, select, textarea, [tabindex]:not([tabindex="-1"])'
const SELECT_ALL_BUTTONS = '[data-part="select-all-button"], [data-part="deselect-all-button"]'
const ROWS = '[data-part="option"], [data-part="create"]'
// The key of the row that adds the typed text among the rows that can be
// active. The other rows are options and use their value, which never
// contains a NUL.
const CREATE = '\u0000create'
// The keys that the trigger of an open combobox hands on to its search input.
const SEARCH_KEYS = new Set(['ArrowDown', 'ArrowUp', 'Enter', 'Home', 'End'])

/**
 * Lowercases a text and strips its diacritics, so that "Zürich" matches "zur".
 */
export function normalizeText (text) {
  return String(text ?? '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
}

/**
 * Whether a label contains the query, ignoring case and diacritics.
 */
export function matchesQuery (label, query) {
  const needle = normalizeText(query).trim()
  return needle === '' || normalizeText(label).includes(needle)
}

/**
 * The index of the option to activate when moving from `current` in
 * `direction` ('next', 'previous', 'first' or 'last'), considering only the
 * indexes whose entry in `enabled` is true. It does not wrap around: at either
 * end it stays on `current`. Without a current option (-1), 'next' starts at
 * the first and 'previous' at the last option. Returns -1 when no option is
 * enabled.
 */
export function nextEnabledIndex (enabled, current, direction) {
  const indexes = enabled.flatMap((isEnabled, index) => (isEnabled ? [index] : []))
  if (indexes.length === 0) return -1

  const first = indexes[0]
  const last = indexes[indexes.length - 1]

  switch (direction) {
    case 'first': return first
    case 'last': return last
    case 'next':
      if (current < 0) return first
      return indexes.find((index) => index > current) ?? (enabled[current] ? current : last)
    case 'previous':
      if (current < 0) return last
      return indexes.findLast((index) => index < current) ?? (enabled[current] ? current : first)
    default: return current
  }
}

/**
 * The index of the option a typeahead buffer selects, or -1. It searches the
 * enabled labels that start with the buffer, beginning after `current` and
 * wrapping around. A buffer of one repeated character ("aaa") cycles through
 * the labels starting with that character, as in a native select.
 */
export function typeaheadIndex (labels, enabled, buffer, current) {
  const normalized = normalizeText(buffer)
  if (normalized === '') return -1

  const repeated = [...normalized].every((char) => char === normalized[0])
  const prefix = repeated ? normalized[0] : normalized
  // A longer buffer refines the current match, so the current option is
  // checked first; a repeated character moves on to the next match.
  const start = repeated || current < 0 ? current + 1 : current
  const count = labels.length

  for (let step = 0; step < count; step++) {
    const index = (start + step) % count
    if (enabled[index] && normalizeText(labels[index]).startsWith(prefix)) return index
  }

  return -1
}

/**
 * A computed `max-width` or `max-height` in pixels: `Infinity` for `none`, and
 * a percentage of `base`, as the computed value of a percentage stays one.
 */
export function cssLimit (value, base) {
  const number = parseFloat(value)
  if (Number.isNaN(number)) return Infinity

  return value.trim().endsWith('%') ? (base * number) / 100 : number
}

/**
 * What a text typed into a creatable combobox stands for:
 *
 * - `{ type: 'option', value }`: it equals the label or the value of an
 *   option, so it selects that option
 * - `{ type: 'selected', value }`: it equals a selected value that is no
 *   option, so there is nothing to add
 * - `{ type: 'create', value }`: it is a new value
 * - `{ type: 'none' }`: it is blank, or it equals a disabled option
 *
 * Texts are equal when they only differ in upper and lower case or in the
 * whitespace around them. Unlike the search, this keeps accents apart: "Mull"
 * must not become "Müll".
 *
 * `options` are `{ label, value, disabled }`.
 */
export function resolveText (text, options, selectedValues) {
  const value = String(text ?? '').trim()
  if (value === '') return { type: 'none' }

  const key = value.toLowerCase()
  const same = (other) => String(other ?? '').trim().toLowerCase() === key

  const option = options.find((option) => same(option.label)) ?? options.find((option) => same(option.value))
  if (option) return option.disabled ? { type: 'none' } : { type: 'option', value: option.value }

  const selected = selectedValues.find(same)
  if (selected !== undefined) return { type: 'selected', value: selected }

  return { type: 'create', value }
}

// Replaces the `%{value}` of a text the server rendered. A function as the
// replacement keeps a `$&` or `$'` in the value as it is.
function fill (text, value) {
  return String(text ?? '').replace('%{value}', () => value)
}

// Joins texts that a tags input splits at its separator.
function joiner (separator) {
  return separator.trim() === '' ? separator : `${separator} `
}

function isPrintableKey (event) {
  return event.key.length === 1 && !event.ctrlKey && !event.metaKey && !event.altKey
}

export default {
  mounted () {
    this.isOpen = false
    this.query = ''
    this.activeValue = null
    this.labels = new Map()
    this.typeahead = ''
    this.typeaheadTimer = null
    this.searchTimer = null
    this.searchSeq = 0
    this.searchPending = false
    this.announces = false
    this.lastPushedQuery = ''
    this.closeOnFocusMove = false
    this.openController = null
    this.stopAutoUpdate = null
    this.popupMaxHeight = Infinity
    this.popupMaxWidth = Infinity
    this.popupWidth = 0
    // The keys typed while the server renders the popup, see `activate`.
    this.activation = null
    this.activationController = null
    this.controller = new AbortController()

    const options = { signal: this.controller.signal }
    // Before LiveView 1.2.10, a combobox that turns disabled or readonly keeps
    // its hook although the server renders it without one, so the handlers
    // only run while the root has `phx-hook`.
    const on = (type, handler) => {
      this.el.addEventListener(type, (event) => { if (this.isInteractive()) handler(event) }, options)
    }
    on('click', (event) => this.handleClick(event))
    on('mousedown', (event) => this.handleMousedown(event))
    on('pointermove', (event) => this.handlePointermove(event))
    on('keydown', (event) => this.handleKeydown(event))
    on('keyup', (event) => this.handleKeyup(event))
    on('focusout', (event) => this.handleFocusout(event))
    on('focusin', () => { if (this.isOpen) this.syncOpenState() })
    on('input', (event) => this.handleSearchEvent(event))
    on('change', (event) => this.handleSearchEvent(event))
    on('combobox:open', () => this.open())
    on('combobox:close', () => this.close())
    on('combobox:clear', () => this.setSelection([]))
    on('combobox:select-all', () => this.selectAll())
    // On the document, as the anchor's form can change with a patch, and a
    // `form` attribute can tie the combobox to a form it is not inside.
    document.addEventListener('reset', (event) => {
      if (this.isInteractive() && event.target === this.part('anchor')?.form && !event.defaultPrevented) this.handleReset()
    }, options)

    this.rememberLabels()
  },
  beforeUpdate () {
    this.focusedBeforeUpdate = this.el.contains(document.activeElement)
  },
  updated () {
    const hadFocus = this.focusedBeforeUpdate
    this.focusedBeforeUpdate = false

    if (!this.isInteractive()) {
      this.close()
      return
    }

    this.rememberLabels()
    this.syncOptions(this.selectedValues())

    // LiveView keeps the value of the focused input; restore the text in case
    // the focus is elsewhere, e.g. on a button of the footer. The text of a
    // tags input stays while its popup is closed.
    const input = this.textInput()
    if (input && (this.isOpen || this.isTags()) && input.value !== this.query) input.value = this.query

    if (this.isOpen) {
      const popup = this.part('popup')
      if (!popup) {
        this.close()
        return
      }
      if (!popup.matches(':popover-open')) popup.showPopover()

      // The patch may have removed the focused element, e.g. the "Show more"
      // button of the footer after the last page. Keep the focus in the
      // combobox, so the keyboard still reaches it.
      if (hadFocus && !this.el.contains(document.activeElement)) {
        this.focusHome()?.focus({ preventScroll: true })
      }

      this.filterOptions()
      const active = this.activeOption()
      // The options of a patch that arrives before the reply to the typed
      // query are not its results; `setSearchPending` activates those.
      const fallback = this.awaitsResults() ? null : this.defaultActiveValue()
      this.setActive(active && this.isNavigable(active) ? this.activeValue : fallback, { scroll: false })
      // The patch may have re-created the control or the popup.
      this.startPositioning()
    }

    this.el.toggleAttribute('data-loading', this.searchPending)
    this.part('listbox')?.toggleAttribute('aria-busy', this.searchPending)
    this.syncOpenState()

    // The server rendered the popup of a component that waited for its
    // activation: open it, as the admin asked for, and apply the keys typed
    // meanwhile.
    if (this.activation && this.part('popup')) {
      const { keys, cancelled } = this.activation
      this.endActivation()
      if (!cancelled) {
        this.open()
        this.replayKeys(keys)
      }
    }
  },
  destroyed () {
    this.controller.abort()
    this.openController?.abort()
    this.activationController?.abort()
    this.stopPositioning()
    clearTimeout(this.typeaheadTimer)
    clearTimeout(this.searchTimer)
  },

  // Parts

  part (name) {
    return this.el.querySelector(`[data-part="${name}"]`)
  },
  mode () {
    return this.el.dataset.mode
  },
  isTags () {
    return this.mode() === 'tags'
  },
  // The text input: the search input of a combobox, the input of a tags
  // input.
  textInput () {
    return this.part('search') ?? this.part('input')
  },
  // The element that marks the active option while the popup is open: the
  // trigger of a select, the text input otherwise.
  activeOwner () {
    return this.mode() === 'select' ? this.part('trigger') : this.textInput()
  },
  // Where the focus goes after a change with the pointer: the text input
  // while it is visible, else the trigger.
  focusHome () {
    if (this.isTags() || (this.isOpen && this.part('search'))) return this.textInput()
    return this.part('trigger')
  },
  isInteractive () {
    return this.el.hasAttribute('phx-hook')
  },
  options () {
    const listbox = this.part('listbox')
    return listbox ? Array.from(listbox.querySelectorAll('[data-part="option"]')) : []
  },
  optionByValue (value) {
    if (value === null) return null
    return this.options().find((option) => option.dataset.value === value) || null
  },
  // The rows the keyboard and the pointer can activate: the row that adds the
  // typed text, if the combobox is creatable, and the options.
  rows () {
    const listbox = this.part('listbox')
    return listbox ? Array.from(listbox.querySelectorAll(ROWS)) : []
  },
  keyOf (row) {
    return row.dataset.part === 'create' ? CREATE : row.dataset.value
  },
  activeOption () {
    if (this.activeValue === null) return null
    return this.rows().find((row) => this.keyOf(row) === this.activeValue) || null
  },
  // A tags input adds typed texts as values.
  isCreatable () {
    return this.isTags()
  },
  separator () {
    return this.el.dataset.separator || null
  },
  isMultiple () {
    return this.el.hasAttribute('data-multiple')
  },
  max () {
    const max = parseInt(this.el.dataset.max, 10)
    return Number.isNaN(max) ? Infinity : max
  },
  isServerSearch () {
    return this.el.hasAttribute('data-on-search')
  },
  isVisible (option) {
    return !option.hidden && !option.closest('[data-part="group"]')?.hidden
  },
  isNavigable (option) {
    return this.isVisible(option) && option.getAttribute('aria-disabled') !== 'true'
  },
  firstNavigableValue () {
    const row = this.rows().find((row) => this.isNavigable(row))
    return row ? this.keyOf(row) : null
  },
  label (value) {
    return this.labels.get(value) ?? value
  },

  // Remembers the label of every value the hook has seen, so it can label a
  // badge whose option the server no longer renders, e.g. after a search.
  rememberLabels () {
    for (const option of this.options()) this.labels.set(option.dataset.value, option.dataset.label)
    for (const badge of this.el.querySelectorAll('[data-part="badge"]')) {
      const label = badge.querySelector('[data-part="badge-label"]')
      if (label) this.labels.set(badge.dataset.value, label.textContent)
    }
    const anchor = this.part('anchor')
    const valueLabel = this.part('value-label')
    if (!this.isMultiple() && anchor?.value && valueLabel && !valueLabel.hidden) {
      this.labels.set(anchor.value, valueLabel.textContent)
    }
  },

  // Selection

  selectedValues () {
    const anchor = this.part('anchor')
    if (!anchor) return []
    if (!this.isMultiple()) return anchor.value === '' ? [] : [anchor.value]
    return Array.from(this.part('inputs').querySelectorAll('input[type="hidden"]'), (input) => input.value)
  },
  setSelection (values) {
    const current = this.selectedValues()
    if (values.length === current.length && values.every((value, index) => value === current[index])) return

    this.writeInputs(values)
    this.renderSelection(values)
    this.syncOptions(values)
    // Whether the typed text can be added depends on the selection.
    if (this.isCreatable() && this.isOpen) this.filterOptions()
    if (this.isTags()) this.announceChange(current, values)
    this.notify(values)
  },
  // Tells screen readers which values a tags input added and removed: its
  // values are buttons outside the listbox, whose changes they don't notice.
  announceChange (before, after) {
    const status = this.part('status')
    if (!status) return

    const removed = before.filter((value) => !after.includes(value))
    const added = after.filter((value) => !before.includes(value))
    this.writeStatus([
      ...removed.map((value) => fill(status.dataset.removedText, this.label(value))),
      ...added.map((value) => fill(status.dataset.addedText, this.label(value)))
    ].join(' '))
  },
  writeInputs (values) {
    const anchor = this.part('anchor')
    if (!anchor) return

    if (!this.isMultiple()) {
      anchor.value = values[0] ?? ''
      return
    }

    const container = this.part('inputs')
    const existing = Array.from(container.querySelectorAll('input[type="hidden"]'))
    this.reconcile(container, existing, values, (input) => input.value, (value) => {
      const input = document.createElement('input')
      input.type = 'hidden'
      // A combobox without a name submits nothing, like its server-rendered inputs.
      if (anchor.name) input.name = `${anchor.name}[]`
      input.value = value
      if (anchor.hasAttribute('form')) input.setAttribute('form', anchor.getAttribute('form'))
      return input
    })
  },
  renderSelection (values) {
    const placeholder = this.part('placeholder')
    if (placeholder) placeholder.hidden = values.length > 0

    const clear = this.part('clear')
    if (clear) clear.hidden = values.length === 0

    if (!this.isMultiple()) {
      const valueLabel = this.part('value-label')
      if (!valueLabel) return
      valueLabel.hidden = values.length === 0
      valueLabel.textContent = values.length === 0 ? '' : this.label(values[0])
      return
    }

    // With `display="count"`, the control shows how many values are selected
    // instead of a badge per value.
    const count = this.part('value-count')
    if (count) {
      count.hidden = values.length === 0
      this.part('value-count-number').textContent = String(values.length)
      return
    }

    const container = this.part('value')
    const template = this.part('badge-template')
    if (!container || !template) return

    const existing = Array.from(container.querySelectorAll('[data-part="badge"]'))
    this.reconcile(container, existing, values, (badge) => badge.dataset.value, (value) => {
      const badge = template.content.firstElementChild.cloneNode(true)
      badge.dataset.value = value
      badge.querySelector('[data-part="badge-label"]').textContent = this.label(value)
      // The button of a tags input is named after what it does.
      const remove = badge.querySelector('button[data-part="badge-remove"]')
      if (remove) remove.setAttribute('aria-label', fill(this.el.dataset.removeLabel, this.label(value)))
      return badge
    })
    // The list of a tags input is hidden while it is empty.
    if (this.isTags()) container.hidden = values.length === 0
  },
  // Makes the children of `container` one element per value, in order. It
  // keeps the elements of values that stay selected instead of re-creating
  // them, so the patch that follows the change finds them as rendered.
  reconcile (container, elements, values, valueOf, create) {
    const byValue = new Map(elements.map((element) => [valueOf(element), element]))
    for (const element of elements) {
      if (!values.includes(valueOf(element))) element.remove()
    }
    for (const value of values) container.appendChild(byValue.get(value) ?? create(value))
  },
  // Marks the selected options and, once `max` values are selected, disables
  // the others. Options the server disabled keep `data-disabled`.
  syncOptions (values) {
    const maxReached = this.isMultiple() && values.length >= this.max()

    for (const option of this.options()) {
      const selected = values.includes(option.dataset.value)
      option.setAttribute('aria-selected', String(selected))
      const disabled = option.hasAttribute('data-disabled') || (maxReached && !selected)
      if (disabled) option.setAttribute('aria-disabled', 'true')
      else option.removeAttribute('aria-disabled')
    }

    this.syncSelectAll(values)
  },
  // The values "select all" and "deselect all" act on: the options the search
  // shows, except the ones the server disabled.
  selectableValues () {
    return this.options()
      .filter((option) => this.isVisible(option) && !option.hasAttribute('data-disabled'))
      .map((option) => option.dataset.value)
  },
  // Shows the number of selected values and marks the button that has nothing
  // to do. `aria-disabled` instead of `disabled`: a button that disables
  // itself while it has focus would drop the focus to the body.
  syncSelectAll (values) {
    const count = this.part('selected-count')
    if (!count) return
    count.textContent = String(values.length)

    const selectable = this.selectableValues()
    const selected = selectable.filter((value) => values.includes(value)).length
    this.setAriaDisabled(this.part('select-all-button'), selected === selectable.length)
    this.setAriaDisabled(this.part('deselect-all-button'), selected === 0)
  },
  setAriaDisabled (element, disabled) {
    if (!element) return
    if (disabled) element.setAttribute('aria-disabled', 'true')
    else element.removeAttribute('aria-disabled')
  },
  notify (values) {
    const anchor = this.part('anchor')
    anchor.dispatchEvent(new window.Event('input', { bubbles: true }))
    anchor.dispatchEvent(new window.Event('change', { bubbles: true }))

    const value = this.isMultiple() ? values : (values[0] ?? '')
    this.el.dispatchEvent(new window.CustomEvent('combobox:change', { bubbles: true, detail: { value } }))
  },
  choose (option) {
    if (!option || option.getAttribute('aria-disabled') === 'true') return
    if (option.dataset.part === 'create') {
      this.acceptText()
      this.close()
      return
    }

    const value = option.dataset.value
    const values = this.selectedValues()

    if (!this.isMultiple()) {
      // Selecting the selected option again keeps it; only clearing deselects.
      this.setSelection([value])
      this.close({ focus: true })
      return
    }

    this.setActive(value, { scroll: false })
    this.setSelection(values.includes(value) ? values.filter((v) => v !== value) : [...values, value])
    // The text led to this option, so the next value starts with an empty
    // input. The popup stays open for the next suggestion.
    if (this.isTags()) this.clearText()
  },
  // Options as `resolveText` takes them.
  optionData () {
    return this.options().map((option) => ({
      label: option.dataset.label,
      value: option.dataset.value,
      disabled: option.hasAttribute('data-disabled')
    }))
  },
  // Adds typed texts to the values of a tags input: a text that stands for an
  // option selects it, any other text becomes a new value, up to `max`.
  // Returns the texts that are not among the values now, trimmed: one that
  // stands for a disabled option and one without room. Blank texts are
  // skipped.
  addTexts (texts) {
    const options = this.optionData()
    let values = this.selectedValues()
    const rejected = []

    for (const text of texts) {
      const resolved = resolveText(text, options, values)
      if (resolved.type === 'none') {
        if (text.trim() !== '') rejected.push(text.trim())
      } else if (resolved.type === 'selected' || values.includes(resolved.value)) {
        continue
      } else if (values.length >= this.max()) {
        rejected.push(text.trim())
      } else {
        values = [...values, resolved.value]
      }
    }

    this.setSelection(values)
    return rejected
  },
  // Adds the text of a tags input as values, split at the separator, and
  // empties the input. The texts that can't be added stay, so the admin sees
  // that they were not taken.
  acceptText () {
    const input = this.textInput()
    if (!input || input.value.trim() === '') return

    const separator = this.separator()
    const rejected = this.addTexts(separator ? input.value.split(separator) : [input.value])
    if (rejected.length === 0) {
      this.clearText()
    } else if (separator) {
      input.value = rejected.join(joiner(separator))
      this.query = input.value
    }
  },
  remove (value) {
    this.setSelection(this.selectedValues().filter((v) => v !== value))
  },
  // Removes the value of a button of a tags input and moves the focus to the
  // button that takes its place, or to the input after the last one.
  removeTag (badge) {
    const container = this.part('value')
    const index = Array.from(container.querySelectorAll('[data-part="badge"]')).indexOf(badge)
    this.remove(badge.dataset.value)

    const rest = Array.from(container.querySelectorAll('[data-part="badge"]'))
    const next = rest[Math.min(index, rest.length - 1)]
    ;(next?.querySelector('[data-part="badge-remove"]') ?? this.textInput())?.focus()
  },
  selectAll () {
    if (!this.isMultiple()) return
    const values = this.selectedValues()
    const room = this.max() - values.length
    if (room <= 0) return

    const added = this.options()
      .filter((option) => this.isNavigable(option) && !values.includes(option.dataset.value))
      .map((option) => option.dataset.value)
      .slice(0, room)
    this.setSelection([...values, ...added])
  },
  // Deselects the options the search shows. Selected values it hides stay.
  deselectAll () {
    const selectable = this.selectableValues()
    this.setSelection(this.selectedValues().filter((value) => !selectable.includes(value)))
  },

  // Open state

  open () {
    const popup = this.part('popup')
    if (this.isOpen) return
    if (!popup) {
      this.activate()
      return
    }

    // Mark the combobox as open only once the popup shows, so a failing
    // showPopover() does not leave it open without a popup.
    if (!popup.matches(':popover-open')) popup.showPopover()
    this.isOpen = true
    this.attachOpenListeners()
    // A tags input keeps its text while the popup is closed.
    this.filterOptions()

    // A tags input activates no option until the arrow keys move into them.
    const selected = !this.isTags() && this.selectedValues().map((value) => this.optionByValue(value)).find((option) => option && this.isNavigable(option))
    this.setActive(selected ? selected.dataset.value : this.defaultActiveValue(), { scroll: false })
    this.syncOpenState()
    this.part('search')?.focus({ preventScroll: true })

    // The popup's own maximum size comes from its classes; read it before the
    // positioning limits the size to the room next to the control.
    Object.assign(popup.style, { maxHeight: '', maxWidth: '', minWidth: '' })
    const style = getComputedStyle(popup)
    this.popupMaxHeight = cssLimit(style.maxHeight, window.innerHeight)
    this.popupMaxWidth = cssLimit(style.maxWidth, window.innerWidth)
    this.popupWidth = 0

    // Scroll to the active option once the popup has its final height.
    this.startPositioning().then(() => {
      if (this.isOpen) this.activeOption()?.scrollIntoView({ block: 'nearest' })
    })

    // With `on_open` the server renders the options only now.
    if (this.el.dataset.onOpen) this.pushToServer(this.el.dataset.onOpen, { id: this.el.id })
    this.el.dispatchEvent(new window.CustomEvent('combobox:opened', { bubbles: true }))
  },
  close ({ focus = false } = {}) {
    if (!this.isOpen) return
    this.isOpen = false
    this.closeOnFocusMove = false
    this.openController?.abort()
    this.openController = null
    this.stopPositioning()

    // Move focus before hiding the popup, as hiding the focused search input
    // would drop focus to the body.
    if (focus) this.focusHome()?.focus()

    const popup = this.part('popup')
    if (popup?.matches(':popover-open')) popup.hidePopover()

    this.typeahead = ''
    clearTimeout(this.typeaheadTimer)
    this.setActive(null)
    // The text of a tags input is its value in the making, not a search.
    if (!this.isTags()) this.resetQuery()
    this.announces = false
    this.syncStatus(0)
    this.syncOpenState()
    this.el.dispatchEvent(new window.CustomEvent('combobox:closed', { bubbles: true }))
  },
  toggle () {
    if (this.isOpen) this.close({ focus: true })
    else this.open()
  },
  // With `on_activate`, the server renders the popup only when the admin
  // first opens the component: push the event once, remember the keys typed
  // until the reply, and let `updated` open the popup.
  activate (keys = '') {
    const event = this.el.dataset.onActivate
    if (!event) return
    if (this.activation) {
      // The admin came back before the reply.
      this.activation.cancelled = false
      this.activation.keys += keys
      return
    }

    this.activation = { keys, cancelled: false }
    // A click outside before the reply means the admin moved on: the reply
    // then renders the popup without opening it.
    this.activationController = new AbortController()
    document.addEventListener('pointerdown', (event) => {
      if (this.activation && !this.el.contains(event.target)) this.activation.cancelled = true
    }, { capture: true, signal: this.activationController.signal })

    const result = this.pushToServer(event, { id: this.el.id })
    // A reply without a popup, e.g. because the server declined, lets the
    // next attempt push again. LiveView patches before it resolves the push,
    // so a popup has been opened by then.
    const settle = () => { if (!this.part('popup')) this.endActivation() }
    if (result && typeof result.then === 'function') result.then(settle, settle)
  },
  endActivation () {
    this.activation = null
    this.activationController?.abort()
    this.activationController = null
  },
  awaitsActivation () {
    return Boolean(this.el.dataset.onActivate) && !this.part('popup')
  },
  // Applies the characters typed before the popup was there: they jump to an
  // option of a select and go into the search input of a combobox.
  replayKeys (keys) {
    if (keys === '' || !this.isOpen) return
    const search = this.part('search')
    if (search) {
      search.value += keys
      this.search(search.value)
      return
    }
    for (const key of keys) this.typeaheadKey(key)
  },
  syncOpenState () {
    const trigger = this.part('trigger')
    const input = this.textInput()
    trigger?.setAttribute('aria-expanded', String(this.isOpen))
    // The text input is a combobox, unless a tags input has no suggestions.
    if (input?.getAttribute('role') === 'combobox') input.setAttribute('aria-expanded', String(this.isOpen))
    this.el.toggleAttribute('data-open', this.isOpen)

    const owner = this.activeOwner()
    const active = this.isOpen && this.activeOption()
    trigger?.removeAttribute('aria-activedescendant')
    input?.removeAttribute('aria-activedescendant')
    if (owner && active && this.isVisible(active)) owner.setAttribute('aria-activedescendant', active.id)
  },
  attachOpenListeners () {
    this.openController = new AbortController()
    const signal = this.openController.signal

    document.addEventListener('pointerdown', (event) => this.handleDocumentPointerdown(event), { capture: true, signal })
  },

  // Position

  // Keeps the popup next to the control while it is open: `autoUpdate`
  // repositions it when an ancestor scrolls, the window resizes, or the
  // control or the popup change their size or place. Returns the promise of
  // the first positioning.
  startPositioning () {
    this.stopPositioning()

    const popup = this.part('popup')
    const control = this.part('control')
    if (!this.isOpen || !popup || !control) return Promise.resolve()

    let first = null
    this.stopAutoUpdate = autoUpdate(control, popup, () => {
      const positioned = this.position(control, popup)
      first ??= positioned
    })
    return first ?? Promise.resolve()
  },
  stopPositioning () {
    this.stopAutoUpdate?.()
    this.stopAutoUpdate = null
  },
  // The popup opens below the control and flips above it when it does not
  // fit below. It stays inside the viewport and is never taller than the room
  // on its side or larger than its classes allow. It is at least as wide as
  // the control, also when its classes allow less: a minimum width wins over
  // a maximum width. While it is open it keeps the width it has reached, so
  // that it does not jump when a search leaves only short options.
  position (control, popup) {
    return computePosition(control, popup, {
      strategy: 'fixed',
      placement: 'bottom-start',
      middleware: [
        offset(POPUP_OFFSET),
        flip({ padding: VIEWPORT_MARGIN }),
        shift({ padding: VIEWPORT_MARGIN }),
        size({
          padding: VIEWPORT_MARGIN,
          apply: ({ availableWidth, availableHeight, rects }) => {
            const room = Math.max(0, availableWidth)
            this.popupWidth = Math.max(this.popupWidth, rects.floating.width)
            Object.assign(popup.style, {
              minWidth: `${Math.min(Math.max(rects.reference.width, this.popupWidth), room)}px`,
              maxWidth: `${Math.min(room, this.popupMaxWidth)}px`,
              maxHeight: `${Math.max(0, Math.min(availableHeight, this.popupMaxHeight))}px`
            })
          }
        })
      ]
    }).then(({ x, y, placement }) => {
      if (!this.isOpen) return
      Object.assign(popup.style, { left: `${x}px`, top: `${y}px` })
      popup.dataset.placement = placement.split('-')[0]
    })
  },

  // Active option

  setActive (value, { scroll = true } = {}) {
    this.activeValue = value
    for (const row of this.rows()) row.toggleAttribute('data-active', value !== null && this.keyOf(row) === value)

    const active = this.activeOption()
    if (active && scroll) active.scrollIntoView({ block: 'nearest' })
    this.syncOpenState()
  },
  moveActive (direction) {
    const rows = this.rows()
    const enabled = rows.map((row) => this.isNavigable(row))
    const current = rows.findIndex((row) => this.keyOf(row) === this.activeValue)
    const index = nextEnabledIndex(enabled, current, direction)
    if (index >= 0) this.setActive(this.keyOf(rows[index]))
  },
  typeaheadKey (key) {
    clearTimeout(this.typeaheadTimer)
    this.typeahead += key
    this.typeaheadTimer = setTimeout(() => { this.typeahead = '' }, TYPEAHEAD_RESET_MS)

    this.open()
    const options = this.options()
    const index = typeaheadIndex(
      options.map((option) => option.dataset.label),
      options.map((option) => this.isNavigable(option)),
      this.typeahead,
      options.findIndex((option) => option.dataset.value === this.activeValue)
    )
    if (index >= 0) this.setActive(options[index].dataset.value)
  },

  // Search

  // Hides the options that don't match the query (local search only), the
  // groups without a visible option, and shows the empty state when no option
  // is visible.
  filterOptions () {
    const local = !this.isServerSearch()

    for (const option of this.options()) {
      if (local) option.hidden = !matchesQuery(option.dataset.label, this.query)
    }
    // A creatable combobox also shows the option the text stands for when the
    // search does not find it, e.g. because the text is its value.
    if (this.isCreatable()) {
      const resolved = resolveText(this.query, this.optionData(), this.selectedValues())
      const option = resolved.type === 'option' && this.optionByValue(resolved.value)
      if (option) option.hidden = false
    }
    for (const group of this.el.querySelectorAll('[data-part="group"]')) {
      group.hidden = !Array.from(group.querySelectorAll('[data-part="option"]')).some((option) => !option.hidden)
    }

    // While the server loads the options and none is there yet, the popup
    // says so instead of claiming that there are none. Neither does it while
    // it offers to add the typed text.
    const creating = this.syncCreate()
    const count = this.options().filter((option) => this.isVisible(option)).length
    const loading = this.searchPending && count === 0
    const empty = this.part('empty')
    if (empty) empty.hidden = loading || creating || count > 0
    const loadingPart = this.part('loading')
    if (loadingPart) loadingPart.hidden = !loading

    this.syncStatus(count, creating)
    this.syncSelectAll(this.selectedValues())
  },
  // Tells screen readers what a search found: they don't notice options
  // appearing and disappearing. Only once the user searched or the server was
  // asked for options, so that opening the popup stays quiet. The texts are
  // rendered by the server.
  //
  // A select only announces that the server loads its options, or that there
  // are none; the active option tells the rest. A tags input leaves the text
  // alone while there is nothing to announce, as it may tell which value was
  // added or removed.
  syncStatus (count, creating = false) {
    const status = this.part('status')
    if (!status) return
    if (this.isTags() && !(this.isOpen && this.announces)) return

    let text = ''
    if (this.isOpen && this.announces) {
      if (this.searchPending) text = status.dataset.loadingText ?? ''
      // The row that adds the typed text tells what Enter does.
      else if (count === 0) text = creating ? '' : (status.dataset.emptyText ?? '')
      else text = (status.dataset.resultsText ?? '').replace('%{number}', String(count))
    }
    this.writeStatus(text)
  },
  writeStatus (text) {
    const status = this.part('status')
    // Writing the same text again would announce it again.
    if (status && status.textContent.trim() !== text) status.textContent = text
  },
  // Shows the row that adds the typed text while the text is a new value and
  // the selection has room for it, and puts the text into the row. Returns
  // whether the row shows.
  syncCreate () {
    const row = this.part('create')
    if (!row) return false

    const values = this.selectedValues()
    const resolved = resolveText(this.query, this.optionData(), values)
    const room = !this.isMultiple() || values.length < this.max()
    const creating = resolved.type === 'create' && room

    row.hidden = !creating
    const text = row.querySelector('[data-part="create-value"]')
    if (text) text.textContent = creating ? resolved.value : ''
    return creating
  },
  // The row a new search activates: the first one. In a tags input none, so
  // that screen readers keep announcing the typed text, and Enter adds it.
  defaultActiveValue () {
    if (this.isTags()) return null
    return this.firstNavigableValue()
  },
  search (query) {
    this.query = query
    if (this.isTags()) {
      this.suggest()
      return
    }
    this.announces = true

    if (this.isServerSearch()) {
      // The options belong to the previous query until the server replies,
      // so Enter must not choose one of them.
      this.setActive(null)
      clearTimeout(this.searchTimer)
      const debounce = parseInt(this.el.dataset.searchDebounce, 10)
      this.searchTimer = setTimeout(() => this.pushSearch(query), Number.isNaN(debounce) ? 0 : debounce)
      return
    }

    this.filterOptions()
    this.setActive(this.defaultActiveValue())
  },
  // Shows the suggestions of a tags input for its text: the popup opens while
  // the text is not blank and there is a row to show, and closes when there is
  // none.
  suggest () {
    this.announces = this.query.trim() !== ''
    if (!this.part('popup')) return

    this.filterOptions()
    const visible = this.rows().some((row) => this.isVisible(row))
    if (!visible || (!this.isOpen && !this.announces)) this.close()
    else if (!this.isOpen) this.open()
    else this.setActive(null)
  },
  // Opens the popup of a tags input, if it has a row to show.
  openSuggestions () {
    if (!this.part('popup')) return
    this.filterOptions()
    if (this.rows().some((row) => this.isVisible(row))) this.open()
  },
  // Empties the input of a tags input. An open popup stays open and shows all
  // suggestions.
  clearText () {
    const input = this.textInput()
    if (input) input.value = ''
    this.query = ''
    this.announces = false
    if (!this.isOpen) return

    this.filterOptions()
    const active = this.activeOption()
    this.setActive(active && this.isNavigable(active) ? this.activeValue : null, { scroll: false })
  },
  pushSearch (query) {
    this.lastPushedQuery = query
    this.pushToServer(this.el.dataset.onSearch, { query, id: this.el.id })
  },
  // Pushes an event to the LiveView, or to `phx-target`, and shows the loading
  // state until the server replied.
  pushToServer (event, payload) {
    const seq = ++this.searchSeq
    this.announces = true
    this.setSearchPending(true)

    const target = this.el.getAttribute('phx-target')
    const result = target ? this.pushEventTo(target, event, payload) : this.pushEvent(event, payload)

    // Only the reply to the latest event ends the loading state; an earlier
    // reply arriving late must not hide the spinner of a newer search.
    const done = () => { if (seq === this.searchSeq) this.setSearchPending(false) }
    if (result && typeof result.then === 'function') result.then(done, done)
    else done()
    return result
  },
  setSearchPending (pending) {
    this.searchPending = pending
    this.el.toggleAttribute('data-loading', pending)
    this.part('listbox')?.toggleAttribute('aria-busy', pending)
    // The empty state, the loading state and the status depend on it.
    if (this.isOpen) this.filterOptions()
    // LiveView patches the results before it resolves the push, so the first
    // result becomes active only now.
    if (!pending && this.isOpen && this.activeValue === null && !this.awaitsResults()) {
      this.setActive(this.defaultActiveValue(), { scroll: false })
    }
  },
  // Whether the server has not yet answered the typed query: the search waits
  // for its debounce or for the reply.
  awaitsResults () {
    return this.isServerSearch() && (this.searchPending || this.query !== this.lastPushedQuery)
  },
  resetQuery () {
    clearTimeout(this.searchTimer)
    const search = this.part('search')
    if (search) search.value = ''
    if (this.query === '' && this.lastPushedQuery === '') return
    this.query = ''

    if (!this.isServerSearch()) this.filterOptions()
    else if (this.lastPushedQuery !== '') this.pushSearch('')
  },

  // Event handlers

  handleClick (event) {
    const target = event.target

    const remove = target.closest('[data-part="badge-remove"]')
    if (remove) {
      const badge = remove.closest('[data-part="badge"]')
      if (this.isTags()) {
        this.removeTag(badge)
        return
      }
      this.remove(badge.dataset.value)
      this.focusHome()?.focus()
      return
    }

    if (target.closest('[data-part="clear"]')) {
      this.setSelection([])
      this.focusHome()?.focus()
      return
    }

    // A click on the control of a tags input focuses its input, and a click on
    // the input opens the suggestions.
    if (this.isTags() && target.closest('[data-part="control"]')) {
      const input = this.textInput()
      if (target === input) this.openSuggestions()
      else input?.focus()
      return
    }

    if (target.closest('[data-part="trigger"]')) {
      this.toggle()
      return
    }

    const button = target.closest(SELECT_ALL_BUTTONS)
    if (button) {
      if (button.getAttribute('aria-disabled') === 'true') return
      if (button.dataset.part === 'select-all-button') this.selectAll()
      else this.deselectAll()
      return
    }

    const row = target.closest(ROWS)
    if (row && this.part('listbox')?.contains(row)) this.choose(row)
  },
  // Keeps focus on the trigger or the search input when clicking an option,
  // a badge's remove control or the popup's background; otherwise the click
  // would blur them and close the popup.
  handleMousedown (event) {
    const target = event.target
    if (target.closest('[data-part="badge-remove"]')) {
      event.preventDefault()
      return
    }
    // The control of a tags input around its input must not take the focus
    // from it, which would add the typed text.
    if (this.isTags() && target.closest('[data-part="control"]') && target !== this.textInput()) {
      event.preventDefault()
      return
    }
    const popup = this.part('popup')
    if (!popup?.contains(target)) return
    // Only a focusable element of the popup takes the focus. One around the
    // combobox, e.g. the menu of a dropdown, must not: focus would leave the
    // combobox and close the popup before the click.
    const focusable = target.closest(FOCUSABLE)
    if (!focusable || !popup.contains(focusable)) {
      event.preventDefault()
      return
    }
    // Buttons and links of the popup, e.g. select all or "Show more" in the
    // footer, take focus with the keyboard, but a click on them leaves it where
    // it is. Safari focuses no button on a click, so the focus would move to
    // the body and the hook could not keep it in the combobox when a patch
    // removes the button.
    if (focusable.matches('a[href], button')) event.preventDefault()
  },
  handlePointermove (event) {
    const row = event.target.closest(ROWS)
    if (!this.isOpen || !row || !this.isNavigable(row)) return
    if (this.keyOf(row) !== this.activeValue) this.setActive(this.keyOf(row), { scroll: false })
  },
  handleKeydown (event) {
    if (event.isComposing) return

    const trigger = this.part('trigger')
    const input = this.textInput()
    let onTrigger = trigger !== null && event.target === trigger
    let onInput = input !== null && event.target === input

    if (event.key === 'Escape') {
      // Like the APG editable combobox: Escape closes the popup, and clears
      // the text when the popup is closed.
      if (this.isTags() && onInput && !this.isOpen && input.value !== '') {
        event.preventDefault()
        event.stopPropagation()
        this.clearText()
        return
      }
      if (!this.isOpen) return
      // Only close the popup, not a surrounding modal or dropdown.
      event.preventDefault()
      event.stopPropagation()
      this.close({ focus: true })
      return
    }

    if (event.key === 'Tab') {
      // Without focusable content in the popup, Tab leaves the combobox, so
      // close the popup even if focus moves to another part of it.
      if (this.isOpen && !this.hasFocusableSlotContent()) this.closeOnFocusMove = true
      return
    }

    if (this.isTags()) {
      if (onInput) this.handleTagsKeydown(event, input)
      return
    }

    // The trigger of a combobox has the focus while its popup is open after
    // the user moved it there, e.g. with Shift+Tab. The search input marks
    // the active option, so it takes the keys that move or choose.
    if (onTrigger && this.isOpen && input && SEARCH_KEYS.has(event.key)) {
      input.focus({ preventScroll: true })
      onTrigger = false
      onInput = true
    }

    if (!onTrigger && !onInput) return

    switch (event.key) {
      case 'ArrowDown':
      case 'ArrowUp':
        event.preventDefault()
        if (!this.isOpen) this.open()
        else this.moveActive(event.key === 'ArrowDown' ? 'next' : 'previous')
        return
      case 'Home':
      case 'End':
        // In the search input, Home and End move the caret.
        if (!this.isOpen || onInput) return
        event.preventDefault()
        this.moveActive(event.key === 'Home' ? 'first' : 'last')
        return
      case 'Enter':
        // Also keeps Enter from submitting the form while the popup is open.
        event.preventDefault()
        if (!this.isOpen) this.open()
        else this.choose(this.activeOption())
        return
      case ' ':
        if (onInput) return
        event.preventDefault()
        if (this.typeahead !== '') this.typeaheadKey(' ')
        else if (!this.isOpen) this.open()
        else this.choose(this.activeOption())
        return
      case 'Backspace':
      case 'Delete':
        if (!onTrigger) return
        event.preventDefault()
        // Removes the last badge. Without badges there is no last value to
        // see, so the key clears the selection like the clear button.
        if (this.isMultiple() && !this.part('value-count')) this.setSelection(this.selectedValues().slice(0, -1))
        else if (this.part('clear')) this.setSelection([])
        return
      default:
        if (!onTrigger || !isPrintableKey(event)) return
        // Until the server renders the popup, the key waits for it.
        if (this.awaitsActivation()) {
          event.preventDefault()
          this.activate(event.key)
          return
        }
        // With a search input, opening moves focus there and the typed
        // character lands in it. An open popup, e.g. after the focus moved
        // back to the trigger, only needs the focus moved.
        if (input && this.isOpen) input.focus({ preventScroll: true })
        else if (input) this.open()
        else {
          event.preventDefault()
          this.typeaheadKey(event.key)
        }
    }
  },
  // The input of a tags input keeps the focus and its keys for the text: only
  // the arrow keys, Enter and Backspace in the empty input do more.
  handleTagsKeydown (event, input) {
    switch (event.key) {
      case 'ArrowDown':
      case 'ArrowUp':
        if (!this.part('popup')) return
        event.preventDefault()
        if (!this.isOpen) this.openSuggestions()
        else this.moveActive(event.key === 'ArrowDown' ? 'next' : 'previous')
        return
      case 'Enter': {
        const active = this.isOpen ? this.activeOption() : null
        if (active) {
          event.preventDefault()
          this.choose(active)
          return
        }
        // Enter in the empty input submits the form, like in a text input.
        if (input.value.trim() === '' && !this.isOpen) return
        event.preventDefault()
        this.acceptText()
        this.close()
        return
      }
      case 'Backspace':
        if (input.value !== '') return
        event.preventDefault()
        this.setSelection(this.selectedValues().slice(0, -1))
    }
  },
  // A button activates on the keyup of Space; keydown already handled it.
  handleKeyup (event) {
    if (event.key === ' ' && event.target === this.part('trigger')) event.preventDefault()
  },
  handleFocusout (event) {
    const next = event.relatedTarget
    const leaving = !next || !this.el.contains(next)
    // A tags input adds the typed text when the focus leaves it, so that a
    // text that looks entered is not lost. Not when the window loses focus,
    // e.g. to copy something: the focus comes back to the input then.
    if (leaving && this.isTags() && document.hasFocus()) this.acceptText()
    // A reply to the activation that arrives after the admin moved on
    // renders the popup, but doesn't open it.
    if (this.activation && next && !this.el.contains(next)) this.activation.cancelled = true
    // With `phx-debounce="blur"` on the anchor input, LiveView holds the
    // change back until that input blurs. It never has focus, so it blurs
    // when focus leaves the combobox.
    if (leaving) this.part('anchor')?.dispatchEvent(new window.Event('blur'))

    if (!this.isOpen) return
    // A null relatedTarget is a click on something that can't take focus;
    // the pointerdown listener decides whether that was outside.
    if (this.closeOnFocusMove || (next && !this.el.contains(next))) this.close()
  },
  // A form reset brings back the selection the server rendered last, like the
  // `value` and `selected` attributes of native inputs; the root keeps it in
  // `data-default-value`, which the hook never writes. The reset event fires
  // before the browser resets the inputs, but it leaves the hook's hidden
  // inputs alone and sets the anchor to its `value` attribute, which is the
  // same render. So the selection is restored right away, before LiveView
  // sends `phx-change` with the reset values one frame later. Like a native
  // reset, it dispatches no `input`, `change` or `combobox:change`.
  handleReset () {
    const values = JSON.parse(this.el.dataset.defaultValue ?? '[]')
    // The reset empties the text input of a tags input.
    if (this.isTags()) this.query = ''
    this.close()
    this.writeInputs(values)
    this.renderSelection(values)
    this.syncOptions(values)
  },
  // The text input has no name and must not reach LiveView's form handling,
  // which would send `phx-change` for every keystroke.
  handleSearchEvent (event) {
    const input = this.textInput()
    if (!input || event.target !== input) return
    event.stopPropagation()
    if (event.type !== 'input') return

    // With a separator, the texts before it are added, typed or pasted, and
    // the text after the last one stays in the input.
    const separator = this.isTags() && this.separator()
    if (separator && input.value.includes(separator)) {
      const texts = input.value.split(separator)
      const last = texts.pop().trimStart()
      // The texts that can't be added stay before the one being typed, so
      // the admin sees that they were not taken.
      input.value = [...this.addTexts(texts), last].join(joiner(separator))
    }

    this.search(input.value)
  },
  handleDocumentPointerdown (event) {
    const target = event.target
    if (this.el.contains(target)) return
    // The label toggles the popup through the trigger.
    if (target.closest?.(`label[for="${this.part('trigger')?.id}"]`)) return
    this.close()
  },
  hasFocusableSlotContent () {
    const popup = this.part('popup')
    if (!popup) return false
    const search = this.part('search')
    return Array.from(popup.querySelectorAll(FOCUSABLE)).some((element) =>
      element !== search && !element.disabled
    )
  }
}
