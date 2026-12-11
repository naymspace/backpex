import { afterEach, beforeEach, describe, expect, test } from 'bun:test'

import Combobox, {
  cssLimit,
  matchesQuery,
  nextEnabledIndex,
  normalizeText,
  resolveText,
  typeaheadIndex
} from '../../assets/js/hooks/_combobox'

// Bun has no DOM, and the hook listens on the document, so every test gets a fake one.
let realDocument

beforeEach(() => {
  realDocument = globalThis.document
  globalThis.document = {
    listeners: [],
    addEventListener (type, listener, { signal }) {
      const entry = { type, listener }
      this.listeners.push(entry)
      signal.addEventListener('abort', () => { this.listeners = this.listeners.filter((e) => e !== entry) })
    },
    dispatch (type, event) {
      this.listeners.filter((l) => l.type === type).forEach((l) => l.listener(event))
    }
  }
})

afterEach(() => {
  globalThis.document = realDocument
})

describe('normalizeText and matchesQuery', () => {
  test('ignore case and diacritics', () => {
    expect(normalizeText('Zürich')).toBe('zurich')
    expect(normalizeText('ÉCOLE Ångström')).toBe('ecole angstrom')
    // Decomposed input (e + combining acute) normalizes the same as composed.
    expect(normalizeText('René')).toBe('rene')
    expect(normalizeText(null)).toBe('')
    expect(normalizeText(42)).toBe('42')

    expect(matchesQuery('René Descartes', 'rene')).toBe(true)
    expect(matchesQuery('Rene Descartes', 'RENÉ')).toBe(true)
    expect(matchesQuery('Zürich', 'ZUR')).toBe(true)
  })

  test('match substrings and treat a blank query as a match', () => {
    expect(matchesQuery('Strawberry', 'berr')).toBe(true)
    expect(matchesQuery('Strawberry', 'cherry')).toBe(false)
    expect(matchesQuery('Strawberry', '')).toBe(true)
    expect(matchesQuery('Strawberry', '   ')).toBe(true)
    expect(matchesQuery('Straw berry', 'w b')).toBe(true)
  })

  test('keep letters that are not a base letter plus diacritic', () => {
    // ß and ø do not decompose; they must stay searchable as themselves.
    expect(matchesQuery('Straße', 'straß')).toBe(true)
    expect(matchesQuery('København', 'københ')).toBe(true)
  })
})

describe('nextEnabledIndex', () => {
  const enabled = [false, true, true, false, true, false]

  test('moves to the next and previous enabled index, skipping disabled ones', () => {
    expect(nextEnabledIndex(enabled, 1, 'next')).toBe(2)
    expect(nextEnabledIndex(enabled, 2, 'next')).toBe(4)
    expect(nextEnabledIndex(enabled, 4, 'previous')).toBe(2)
    expect(nextEnabledIndex(enabled, 2, 'previous')).toBe(1)
  })

  test('does not wrap at either end', () => {
    expect(nextEnabledIndex(enabled, 4, 'next')).toBe(4)
    expect(nextEnabledIndex(enabled, 1, 'previous')).toBe(1)
  })

  test('starts at the first or last without a current index', () => {
    expect(nextEnabledIndex(enabled, -1, 'next')).toBe(1)
    expect(nextEnabledIndex(enabled, -1, 'previous')).toBe(4)
  })

  test('leaves a current index that became disabled towards the nearest enabled one', () => {
    expect(nextEnabledIndex(enabled, 3, 'next')).toBe(4)
    expect(nextEnabledIndex(enabled, 3, 'previous')).toBe(2)
    expect(nextEnabledIndex(enabled, 5, 'next')).toBe(4)
    expect(nextEnabledIndex(enabled, 0, 'previous')).toBe(1)
  })

  test('jumps to the first and last enabled index', () => {
    expect(nextEnabledIndex(enabled, 2, 'first')).toBe(1)
    expect(nextEnabledIndex(enabled, 2, 'last')).toBe(4)
  })

  test('returns -1 when nothing is enabled', () => {
    for (const direction of ['next', 'previous', 'first', 'last']) {
      expect(nextEnabledIndex([false, false], 0, direction)).toBe(-1)
      expect(nextEnabledIndex([], -1, direction)).toBe(-1)
    }
  })
})

describe('typeaheadIndex', () => {
  const labels = ['Low', 'Medium', 'High', 'Highest', 'Urgent', 'Hold']
  const enabled = [true, true, true, true, true, true]

  test('finds the first label starting with the buffer, ignoring case and diacritics', () => {
    expect(typeaheadIndex(labels, enabled, 'h', -1)).toBe(2)
    expect(typeaheadIndex(labels, enabled, 'M', -1)).toBe(1)
    expect(typeaheadIndex(['Émile', 'Eva'], [true, true], 'em', -1)).toBe(0)
  })

  test('refines the current match with a longer buffer', () => {
    expect(typeaheadIndex(labels, enabled, 'hi', 2)).toBe(2)
    expect(typeaheadIndex(labels, enabled, 'highe', 2)).toBe(3)
    expect(typeaheadIndex(labels, enabled, 'ho', 2)).toBe(5)
  })

  test('cycles through the labels of a repeated character, wrapping around', () => {
    expect(typeaheadIndex(labels, enabled, 'hh', 2)).toBe(3)
    expect(typeaheadIndex(labels, enabled, 'hhh', 3)).toBe(5)
    expect(typeaheadIndex(labels, enabled, 'hhhh', 5)).toBe(2)
  })

  test('skips disabled options and returns -1 without a match', () => {
    expect(typeaheadIndex(labels, [true, true, false, true, true, true], 'h', -1)).toBe(3)
    expect(typeaheadIndex(labels, enabled, 'x', -1)).toBe(-1)
    expect(typeaheadIndex(labels, enabled, '', 0)).toBe(-1)
    expect(typeaheadIndex(labels, enabled.map(() => false), 'h', -1)).toBe(-1)
  })
})

// The hook's DOM behaviour is covered by the browser tests. These cover what a
// browser test cannot observe deterministically: timers and the order in which
// search replies arrive.
describe('cssLimit', () => {
  test('reads a computed maximum size in pixels', () => {
    expect(cssLimit('384px', 1280)).toBe(384)
    expect(cssLimit('320.5px', 1280)).toBe(320.5)
  })

  test('is unlimited without a maximum size', () => {
    expect(cssLimit('none', 1280)).toBe(Infinity)
    expect(cssLimit('', 1280)).toBe(Infinity)
  })

  test('takes a percentage of the base, as its computed value stays a percentage', () => {
    expect(cssLimit('100%', 1280)).toBe(1280)
    expect(cssLimit('50%', 360)).toBe(180)
  })
})

describe('resolveText', () => {
  const options = [
    { label: 'Datenschutz', value: 'privacy', disabled: false },
    { label: 'Müll', value: 'waste', disabled: false },
    { label: 'Gesperrt', value: 'locked', disabled: true }
  ]

  test('selects the option whose label or value equals the text, ignoring case and surrounding whitespace', () => {
    expect(resolveText('datenschutz', options, [])).toEqual({ type: 'option', value: 'privacy' })
    expect(resolveText('  DATENSCHUTZ ', options, [])).toEqual({ type: 'option', value: 'privacy' })
    expect(resolveText('Waste', options, [])).toEqual({ type: 'option', value: 'waste' })
    // An option that is selected already is still the option the text stands for.
    expect(resolveText('müll', options, ['waste'])).toEqual({ type: 'option', value: 'waste' })
  })

  test('keeps accents apart, unlike the search', () => {
    expect(resolveText('Mull', options, [])).toEqual({ type: 'create', value: 'Mull' })
    expect(resolveText('MÜLL', options, [])).toEqual({ type: 'option', value: 'waste' })
  })

  test('creates the trimmed text when nothing equals it, also for a text an option only contains', () => {
    expect(resolveText(' Daten ', options, [])).toEqual({ type: 'create', value: 'Daten' })
    expect(resolveText('Wasser', [], [])).toEqual({ type: 'create', value: 'Wasser' })
  })

  test('adds nothing for a blank text, a disabled option or a value that is selected already', () => {
    expect(resolveText('', options, [])).toEqual({ type: 'none' })
    expect(resolveText('   ', options, [])).toEqual({ type: 'none' })
    expect(resolveText(null, options, [])).toEqual({ type: 'none' })
    expect(resolveText('gesperrt', options, [])).toEqual({ type: 'none' })
    expect(resolveText('LOCKED', options, [])).toEqual({ type: 'none' })
    expect(resolveText('wasser', options, ['Wasser'])).toEqual({ type: 'selected', value: 'Wasser' })
  })
})

describe('BackpexCombobox server search', () => {
  class FakeRoot {
    constructor (attributes) {
      this.id = 'person'
      this.attributes = new Map(Object.entries(attributes))
      this.dataset = { onSearch: 'search', searchDebounce: '100' }
      this.listeners = []
    }

    getAttribute (name) { return this.attributes.get(name) ?? null }
    hasAttribute (name) { return this.attributes.has(name) }
    toggleAttribute (name, force) {
      force ? this.attributes.set(name, '') : this.attributes.delete(name)
      return force
    }

    querySelector () { return null }
    querySelectorAll () { return [] }
    addEventListener (type, listener, { signal }) {
      const entry = { type, listener }
      this.listeners.push(entry)
      signal.addEventListener('abort', () => { this.listeners = this.listeners.filter((e) => e !== entry) })
    }
  }

  let realSetTimeout, realClearTimeout, timers

  beforeEach(() => {
    timers = new Map()
    let next = 1
    realSetTimeout = globalThis.setTimeout
    realClearTimeout = globalThis.clearTimeout
    globalThis.setTimeout = (fun) => { const id = next++; timers.set(id, fun); return id }
    globalThis.clearTimeout = (id) => timers.delete(id)
  })

  afterEach(() => {
    globalThis.setTimeout = realSetTimeout
    globalThis.clearTimeout = realClearTimeout
  })

  function runTimers () {
    const pending = [...timers.values()]
    timers.clear()
    for (const fun of pending) fun()
  }

  function mountHook (attributes = { 'data-on-search': 'search' }) {
    const hook = Object.create(Combobox)
    hook.el = new FakeRoot(attributes)
    hook.pushes = []
    hook.pushEvent = (event, payload) => {
      return new Promise((resolve) => hook.pushes.push({ event, payload, resolve }))
    }
    hook.pushEventTo = (target, event, payload) => {
      hook.pushes.push({ target, event, payload, resolve: () => {} })
      return Promise.resolve([])
    }
    hook.mounted()
    return hook
  }

  test('pushes only the last query after the debounce', () => {
    const hook = mountHook()
    hook.search('a')
    hook.search('ad')
    expect(hook.pushes).toEqual([])

    runTimers()
    expect(hook.pushes.map((push) => push.payload)).toEqual([{ query: 'ad', id: 'person' }])
  })

  test('pushes to phx-target when the root has one', () => {
    const hook = mountHook({ 'data-on-search': 'search', 'phx-target': '3' })
    hook.search('ad')
    runTimers()

    expect(hook.pushes).toMatchObject([{ target: '3', event: 'search', payload: { query: 'ad', id: 'person' } }])
  })

  test('a late reply to an older query keeps the loading state of a newer one', async () => {
    const hook = mountHook()
    hook.search('a')
    runTimers()
    hook.search('ad')
    runTimers()
    expect(hook.el.hasAttribute('data-loading')).toBe(true)

    hook.pushes[0].resolve()
    await Promise.resolve()
    await Promise.resolve()
    expect(hook.el.hasAttribute('data-loading')).toBe(true)

    hook.pushes[1].resolve()
    await Promise.resolve()
    await Promise.resolve()
    expect(hook.el.hasAttribute('data-loading')).toBe(false)
  })

  // An open popup whose listbox shows the given options, with a search input
  // that Enter is pressed in. Returns a function that replaces the options, as
  // a patch with search results does.
  function openWithOptions (hook, values) {
    let rows = []
    const listbox = { querySelectorAll: () => rows, toggleAttribute () {} }
    const search = { value: '', getAttribute: () => 'combobox', setAttribute () {}, removeAttribute () {} }
    const popup = { matches: () => true, showPopover () {} }
    hook.part = (name) => ({ listbox, search, popup })[name] ?? null
    hook.startPositioning = () => {}
    hook.isOpen = true

    const show = (values) => {
      rows = values.map((value) => ({
        id: `person-option-${value}`,
        hidden: false,
        dataset: { part: 'option', value, label: value },
        getAttribute: () => null,
        setAttribute () {},
        removeAttribute () {},
        hasAttribute: () => false,
        closest: () => null,
        toggleAttribute () {},
        scrollIntoView () {}
      }))
    }
    show(values)

    hook.chosen = []
    hook.choose = (option) => hook.chosen.push(option?.dataset.value ?? null)
    hook.pressEnter = () => hook.handleKeydown({ key: 'Enter', target: search, preventDefault () {} })
    return show
  }

  async function settle () {
    await Promise.resolve()
    await Promise.resolve()
  }

  test('Enter chooses no option of the previous query while the search waits for its results', async () => {
    const hook = mountHook({ 'data-on-search': 'search', 'phx-hook': 'BackpexCombobox' })
    const show = openWithOptions(hook, ['alice', 'bob'])
    hook.setActive('alice')

    // Within the debounce.
    hook.search('bo')
    hook.pressEnter()

    // While the server searches; LiveView patches the results before it resolves the push.
    runTimers()
    hook.pressEnter()
    show(['bob'])
    hook.updated()
    hook.pressEnter()
    expect(hook.chosen).toEqual([null, null, null])

    hook.pushes[0].resolve()
    await settle()
    hook.pressEnter()
    expect(hook.chosen).toEqual([null, null, null, 'bob'])
  })

  test('the reply to an older query activates none of its results while a newer query waits for its debounce', async () => {
    const hook = mountHook({ 'data-on-search': 'search', 'phx-hook': 'BackpexCombobox' })
    const show = openWithOptions(hook, ['alice', 'bob', 'bert'])

    hook.search('b')
    runTimers()
    hook.search('be')
    show(['bob', 'bert'])
    hook.updated()
    hook.pushes[0].resolve()
    await settle()
    hook.pressEnter()
    expect(hook.chosen).toEqual([null])

    runTimers()
    show(['bert'])
    hook.updated()
    hook.pushes[1].resolve()
    await settle()
    hook.pressEnter()
    expect(hook.chosen).toEqual([null, 'bert'])
  })

  test('destroyed() removes the document listeners and stops the positioning of an open popup', () => {
    const hook = mountHook()
    let stopped = 0
    hook.attachOpenListeners()
    hook.stopAutoUpdate = () => { stopped++ }
    expect(document.listeners.map((l) => l.type)).toEqual(['reset', 'pointerdown'])

    hook.destroyed()
    expect(document.listeners).toEqual([])
    expect(stopped).toBe(1)
    expect(hook.stopAutoUpdate).toBe(null)
  })

  test('destroyed() cancels a pending search and removes the listeners', () => {
    const hook = mountHook()
    expect(hook.el.listeners.length).toBeGreaterThan(0)

    hook.search('ad')
    hook.destroyed()
    runTimers()

    expect(hook.pushes).toEqual([])
    expect(hook.el.listeners).toEqual([])
  })
})

describe('BackpexCombobox writeInputs', () => {
  class FakeInput {
    constructor () {
      this.attributes = new Map()
      this.name = ''
      this.value = ''
    }

    hasAttribute (name) { return this.attributes.has(name) }
    getAttribute (name) { return this.attributes.get(name) ?? null }
    setAttribute (name, value) { this.attributes.set(name, value) }
    remove () { this.container.children = this.container.children.filter((child) => child !== this) }
  }

  class FakeContainer {
    constructor () { this.children = [] }

    querySelectorAll () { return [...this.children] }
    appendChild (child) {
      child.container = this
      this.children = this.children.filter((c) => c !== child).concat(child)
    }
  }

  function writeInputs (anchorName, values) {
    globalThis.document.createElement = () => new FakeInput()

    const anchor = new FakeInput()
    anchor.name = anchorName
    const container = new FakeContainer()
    const hook = Object.create(Combobox)
    hook.part = (name) => ({ anchor, inputs: container })[name]
    hook.isMultiple = () => true
    hook.writeInputs(values)
    return container.children
  }

  test('names the inputs of a multiple combobox after the anchor', () => {
    expect(writeInputs('tags', ['a', 'b']).map((input) => [input.name, input.value])).toEqual([['tags[]', 'a'], ['tags[]', 'b']])
  })

  test('leaves the inputs of a multiple combobox without a name unnamed', () => {
    expect(writeInputs('', ['a', 'b']).map((input) => [input.name, input.value])).toEqual([['', 'a'], ['', 'b']])
  })
})

describe('BackpexCombobox events', () => {
  function mountHook (attributes) {
    const listeners = []
    const hook = Object.create(Combobox)
    hook.el = {
      attributes: new Map(Object.entries(attributes)),
      dataset: {},
      hasAttribute (name) { return this.attributes.has(name) },
      getAttribute (name) { return this.attributes.get(name) ?? null },
      querySelector () { return null },
      querySelectorAll () { return [] },
      addEventListener (type, listener) { listeners.push({ type, listener }) }
    }
    hook.mounted()
    hook.dispatch = (type, event = {}) => listeners.filter((l) => l.type === type).forEach((l) => l.listener(event))
    return hook
  }

  test('ignores events while the server renders the combobox without its hook', () => {
    const cleared = []
    const hook = mountHook({})
    hook.setSelection = (values) => cleared.push(values)
    hook.dispatch('combobox:clear')
    expect(cleared).toEqual([])

    hook.el.attributes.set('phx-hook', 'BackpexCombobox')
    hook.dispatch('combobox:clear')
    expect(cleared).toEqual([[]])
  })

  test('a reset of its form restores the selection the server rendered, closed', () => {
    const hook = mountHook({ 'phx-hook': 'BackpexCombobox' })
    hook.el.dataset.defaultValue = '["a","c"]'
    const form = {}
    const anchor = { form }
    hook.part = (name) => ({ anchor })[name] ?? null
    const calls = []
    for (const name of ['close', 'writeInputs', 'renderSelection', 'syncOptions', 'notify']) {
      hook[name] = (values) => calls.push(values === undefined ? [name] : [name, values])
    }

    // Another form, a reset that a listener cancelled and a form without the combobox's anchor.
    document.dispatch('reset', { target: {}, defaultPrevented: false })
    document.dispatch('reset', { target: form, defaultPrevented: true })
    anchor.form = null
    document.dispatch('reset', { target: form, defaultPrevented: false })
    expect(calls).toEqual([])

    // A combobox can belong to a form it is not inside, so the anchor's form decides.
    anchor.form = form
    document.dispatch('reset', { target: form, defaultPrevented: false })
    expect(calls).toEqual([['close'], ['writeInputs', ['a', 'c']], ['renderSelection', ['a', 'c']], ['syncOptions', ['a', 'c']]])

    // Not while the server renders the combobox without its hook.
    calls.length = 0
    hook.el.attributes.delete('phx-hook')
    document.dispatch('reset', { target: form, defaultPrevented: false })
    expect(calls).toEqual([])
  })

  test('renderSelection writes the number of values instead of badges into a control that counts them', () => {
    const hook = mountHook({ 'phx-hook': 'BackpexCombobox', 'data-multiple': '' })
    const placeholder = { hidden: false }
    const count = { hidden: true }
    const number = { textContent: '0' }
    hook.part = (name) => ({ placeholder, 'value-count': count, 'value-count-number': number })[name] ?? null

    hook.renderSelection(['a', 'b'])
    expect([placeholder.hidden, count.hidden, number.textContent]).toEqual([true, false, '2'])

    hook.renderSelection([])
    expect([placeholder.hidden, count.hidden, number.textContent]).toEqual([false, true, '0'])
  })

  test('a printable key on the trigger of an open popup moves the focus to the search input', () => {
    const hook = mountHook({ 'phx-hook': 'BackpexCombobox' })
    const trigger = {}
    let focused = 0
    const search = { focus: () => { focused++ } }
    hook.part = (name) => ({ trigger, search })[name] ?? null
    hook.isOpen = true
    let prevented = false

    hook.handleKeydown({ key: 'a', target: trigger, preventDefault: () => { prevented = true } })

    expect(focused).toBe(1)
    expect(prevented).toBe(false)
  })
})

describe('BackpexCombobox modes', () => {
  function hookFor (mode, parts = {}, dataset = {}) {
    const hook = Object.create(Combobox)
    hook.el = {
      dataset: { mode, ...dataset },
      attributes: new Map([['data-multiple', '']]),
      hasAttribute (name) { return this.attributes.has(name) }
    }
    hook.part = (name) => parts[name] ?? null
    hook.isOpen = false
    hook.query = ''
    hook.labels = new Map()
    return hook
  }

  function key (key, target) {
    const event = { key, target, prevented: false, stopped: false }
    event.preventDefault = () => { event.prevented = true }
    event.stopPropagation = () => { event.stopped = true }
    return event
  }

  test('the trigger of a select marks the active option, the text input of a combobox and a tags input does', () => {
    const trigger = { name: 'trigger' }
    const search = { name: 'search' }
    const input = { name: 'input' }

    expect(hookFor('select', { trigger }).activeOwner()).toBe(trigger)
    expect(hookFor('combobox', { trigger, search }).activeOwner()).toBe(search)
    expect(hookFor('tags', { input }).activeOwner()).toBe(input)

    // The focus goes back to the search input only while it is visible.
    const combobox = hookFor('combobox', { trigger, search })
    expect(combobox.focusHome()).toBe(trigger)
    combobox.isOpen = true
    expect(combobox.focusHome()).toBe(search)
    expect(hookFor('tags', { input }).focusHome()).toBe(input)
  })

  test('a select announces no number of results, as the active option tells what the popup shows', () => {
    const status = { dataset: { emptyText: 'None', loadingText: 'Loading' }, textContent: '' }
    const hook = hookFor('select', { status })
    hook.isOpen = true
    hook.announces = true

    hook.syncStatus(3)
    expect(status.textContent).toBe('')
    hook.syncStatus(0)
    expect(status.textContent).toBe('None')
    hook.searchPending = true
    hook.syncStatus(0)
    expect(status.textContent).toBe('Loading')
  })

  test('a tags input adds texts up to max and tells which ones it could not add', () => {
    const hook = hookFor('tags', {}, { max: '3' })
    let values = ['a']
    hook.optionData = () => [{ label: 'Apple', value: 'a', disabled: false }, { label: 'Locked', value: 'l', disabled: true }]
    hook.selectedValues = () => values
    hook.setSelection = (next) => { values = next }

    // A selected value and the option it stands for are no new value, but they are among the values.
    expect(hook.addTexts(['apple', 'A'])).toEqual([])
    expect(values).toEqual(['a'])
    expect(hook.addTexts(['new', ' '])).toEqual([])
    // A disabled option is not added, and the third value fills the room.
    expect(hook.addTexts(['locked', ' more', 'most '])).toEqual(['locked', 'most'])
    expect(values).toEqual(['a', 'new', 'more'])
  })

  test('a tags input with a separator keeps the texts it could not add in its input', () => {
    const input = { value: '' }
    const hook = hookFor('tags', { input }, { max: '3', separator: ',' })
    let values = ['a', 'b']
    hook.optionData = () => []
    hook.selectedValues = () => values
    hook.setSelection = (next) => { values = next }
    hook.search = () => {}
    const event = { target: input, type: 'input', stopPropagation () {} }

    // Pasted texts: the first fills the room, the second stays before the one being typed.
    input.value = 'c, d, e'
    hook.handleSearchEvent(event)
    expect(values).toEqual(['a', 'b', 'c'])
    expect(input.value).toBe('d, e')

    // Accepting the input adds what fits and keeps the rest.
    values = ['a']
    input.value = 'x, y, z'
    hook.clearText = () => { input.value = '' }
    hook.acceptText()
    expect(values).toEqual(['a', 'x', 'y'])
    expect(input.value).toBe('z')
    expect(hook.query).toBe('z')

    values = []
    hook.acceptText()
    expect(values).toEqual(['z'])
    expect(input.value).toBe('')
  })

  test('a tags input keeps its text when the window loses the focus', () => {
    const input = { value: 'docum' }
    const hook = hookFor('tags', { input })
    const accepted = []
    hook.acceptText = () => accepted.push(input.value)
    hook.el.contains = () => false

    document.hasFocus = () => false
    hook.handleFocusout({ relatedTarget: null })
    expect(accepted).toEqual([])

    document.hasFocus = () => true
    hook.handleFocusout({ relatedTarget: null })
    expect(accepted).toEqual(['docum'])
  })

  test('a tags input announces the values it removed and added', () => {
    const status = { dataset: { addedText: '%{value} added', removedText: '%{value} removed' }, textContent: '' }
    const hook = hookFor('tags', { status })
    hook.labels.set('a', 'Apple')

    hook.announceChange(['a', 'b'], ['b', 'c'])
    expect(status.textContent).toBe('Apple removed c added')

    // Results of a search don't replace the announcement while there is nothing to search for.
    hook.isOpen = true
    hook.announces = false
    hook.syncStatus(2)
    expect(status.textContent).toBe('Apple removed c added')

    // A `$` in a value is no replacement pattern.
    hook.announceChange([], ["US$'s", 'a$&b'])
    expect(status.textContent).toBe("US$'s added a$&b added")
  })

  test('the input of a tags input adds its text on Enter, removes the last value on Backspace and clears on Escape', () => {
    const input = { value: 'new', focus () {} }
    const hook = hookFor('tags', { input })
    const calls = []
    hook.acceptText = () => calls.push(['accept', input.value])
    hook.close = () => calls.push(['close'])
    hook.clearText = () => { input.value = ''; calls.push(['clear']) }
    let values = ['a', 'b']
    hook.selectedValues = () => values
    hook.setSelection = (next) => { values = next }

    const enter = key('Enter', input)
    hook.handleKeydown(enter)
    expect(enter.prevented).toBe(true)
    expect(calls).toEqual([['accept', 'new'], ['close']])

    // Backspace edits a text, and removes the last value in the empty input.
    calls.length = 0
    hook.handleKeydown(key('Backspace', input))
    expect(values).toEqual(['a', 'b'])
    input.value = ''
    hook.handleKeydown(key('Backspace', input))
    expect(values).toEqual(['a'])

    // Enter in the empty input with a closed popup submits the form.
    const submit = key('Enter', input)
    hook.handleKeydown(submit)
    expect(submit.prevented).toBe(false)
    expect(calls).toEqual([])

    // Escape on a closed popup clears the text, and else is left to a surrounding dialog.
    input.value = 'draft'
    const escape = key('Escape', input)
    hook.handleKeydown(escape)
    expect([escape.prevented, escape.stopped, input.value]).toEqual([true, true, ''])
    const nothing = key('Escape', input)
    hook.handleKeydown(nothing)
    expect(nothing.stopped).toBe(false)
  })

  test('the trigger of an open combobox hands the arrow keys to its search input', () => {
    const trigger = {}
    let focused = 0
    const search = { focus: () => { focused++ } }
    const hook = hookFor('combobox', { trigger, search })
    hook.isOpen = true
    const moves = []
    hook.moveActive = (direction) => moves.push(direction)

    const event = key('ArrowDown', trigger)
    hook.handleKeydown(event)

    expect(focused).toBe(1)
    expect(event.prevented).toBe(true)
    expect(moves).toEqual(['next'])
  })
})

describe('BackpexCombobox activation', () => {
  // A component rendered with `on_activate`: its root has the event, but no popup until the server renders it.
  function hookFor (mode) {
    const hook = Object.create(Combobox)
    const attributes = new Map([['phx-hook', 'BackpexCombobox']])
    const parts = { trigger: { name: 'trigger' } }

    hook.el = {
      id: 'status',
      dataset: { mode, onActivate: 'activate' },
      getAttribute (name) { return attributes.get(name) ?? null },
      hasAttribute (name) { return attributes.has(name) },
      toggleAttribute (name, force) { force ? attributes.set(name, '') : attributes.delete(name) }
    }
    hook.parts = parts
    hook.part = (name) => parts[name] ?? null
    hook.isOpen = false
    hook.query = ''
    hook.labels = new Map()
    hook.activation = null
    hook.searchSeq = 0
    hook.pushes = []
    hook.pushEvent = (event, payload) => new Promise((resolve) => hook.pushes.push({ event, payload, resolve }))
    return hook
  }

  // What `updated` does around the activation, without the DOM of an open popup.
  function stubUpdate (hook) {
    hook.opened = 0
    hook.typed = []
    hook.searched = []
    hook.rememberLabels = () => {}
    hook.syncOptions = () => {}
    hook.selectedValues = () => []
    hook.syncOpenState = () => {}
    hook.open = () => { hook.opened++; hook.isOpen = true }
    hook.typeaheadKey = (key) => hook.typed.push(key)
    hook.search = (query) => hook.searched.push(query)
  }

  function key (key, target) {
    const event = { key, target, prevented: false }
    event.preventDefault = () => { event.prevented = true }
    return event
  }

  test('opening it pushes the event once, and keys typed meanwhile wait for the popup', () => {
    const hook = hookFor('select')
    hook.open()
    hook.open()
    expect(hook.pushes.map(({ event, payload }) => ({ event, payload }))).toEqual([{ event: 'activate', payload: { id: 'status' } }])

    const event = key('b', hook.parts.trigger)
    hook.handleKeydown(event)
    expect(event.prevented).toBe(true)
    expect(hook.activation.keys).toBe('b')
    expect(hook.pushes.length).toBe(1)
  })

  test('a printable key activates it, too', () => {
    const hook = hookFor('combobox')
    hook.handleKeydown(key('k', hook.parts.trigger))

    expect(hook.pushes.map(({ event }) => event)).toEqual(['activate'])
    expect(hook.activation.keys).toBe('k')
  })

  test('once the server rendered the popup, it opens and applies the typed keys', () => {
    const select = hookFor('select')
    select.activate('br')
    stubUpdate(select)
    select.parts.popup = {}
    select.updated()

    expect(select.opened).toBe(1)
    expect(select.typed).toEqual(['b', 'r'])
    expect(select.activation).toBe(null)

    const combobox = hookFor('combobox')
    combobox.activate('ka')
    stubUpdate(combobox)
    combobox.parts.popup = {}
    combobox.parts.search = { value: '' }
    combobox.updated()

    expect(combobox.opened).toBe(1)
    expect(combobox.parts.search.value).toBe('ka')
    expect(combobox.searched).toEqual(['ka'])
  })

  test('a patch without the popup keeps it waiting, and a reply without one lets it push again', async () => {
    const hook = hookFor('select')
    hook.activate()
    stubUpdate(hook)
    hook.updated()
    expect(hook.opened).toBe(0)
    expect(hook.activation).not.toBe(null)

    hook.pushes[0].resolve()
    await Promise.resolve()
    expect(hook.activation).toBe(null)

    hook.activate()
    expect(hook.pushes.length).toBe(2)
  })

  test('a reply after the admin moved on renders the popup without opening it', () => {
    const outside = { name: 'outside' }
    const hook = hookFor('select')
    hook.el.contains = (node) => node === hook.parts.trigger
    hook.activate('b')

    // A click outside before the reply.
    document.dispatch('pointerdown', { target: outside })
    stubUpdate(hook)
    hook.parts.popup = {}
    hook.updated()
    expect(hook.opened).toBe(0)
    expect(hook.typed).toEqual([])
    expect(hook.activation).toBe(null)
    expect(document.listeners).toEqual([])

    // Moving the focus elsewhere, then coming back before the reply.
    const other = hookFor('select')
    other.el.contains = (node) => node === other.parts.trigger
    other.activate()
    stubUpdate(other)
    other.handleFocusout({ relatedTarget: outside })
    other.activate('k')
    other.parts.popup = {}
    other.updated()
    expect(other.opened).toBe(1)
    expect(other.typed).toEqual(['k'])
  })

  test('without on_activate, a component without popup does nothing', () => {
    const hook = hookFor('select')
    delete hook.el.dataset.onActivate
    hook.open()

    expect(hook.pushes).toEqual([])
    expect(hook.activation).toBe(null)
  })
})
