import { afterEach, beforeEach, describe, expect, test } from 'bun:test'

import Dropdown from '../../assets/js/hooks/_dropdown'

class FakeElement {
  constructor (id, children = []) {
    const classes = new Set()

    this.id = id
    this.attributes = new Map()
    this.children = children
    this.listeners = {}
    for (const child of children) child.parentElement = this
    this.classList = {
      add: (name) => classes.add(name),
      remove: (name) => classes.delete(name),
      contains: (name) => classes.has(name),
      toggle: (name, force) => {
        const add = force === undefined ? !classes.has(name) : force
        add ? classes.add(name) : classes.delete(name)
        return add
      }
    }
  }

  setAttribute (name, value) {
    this.attributes.set(name, String(value))
  }

  getAttribute (name) {
    return this.attributes.get(name) ?? null
  }

  hasAttribute (name) {
    return this.attributes.has(name)
  }

  toggleAttribute (name, force) {
    const add = force === undefined ? !this.attributes.has(name) : force
    add ? this.attributes.set(name, '') : this.attributes.delete(name)
    return add
  }

  contains (node) {
    return node === this || this.children.some((child) => child.contains(node))
  }

  querySelector (selector) {
    const id = selector.slice(1)
    for (const child of this.children) {
      if (child.id === id) return child
      const found = child.querySelector(selector)
      if (found) return found
    }
    return null
  }

  addEventListener (type, listener) {
    this.listeners[type] = [...(this.listeners[type] || []), listener]
  }

  removeEventListener (type, listener) {
    this.listeners[type] = (this.listeners[type] || []).filter((l) => l !== listener)
  }

  dispatch (type, event) {
    for (const listener of this.listeners[type] || []) listener(event)
  }

  focus () {
    globalThis.document.activeElement = this
  }
}

function event (target, props = {}) {
  return { target, preventDefault: () => {}, ...props }
}

function editableDropdown () {
  const option = new FakeElement('option')
  const trigger = new FakeElement('dd-trigger')
  const menu = new FakeElement('dd-menu', [option])
  const root = new FakeElement('dd', [trigger, menu])
  return { root, trigger, menu, option }
}

function mountHook (root) {
  const hook = Object.create(Dropdown)
  hook.el = root
  hook.mounted()
  return hook
}

function patch (hook, children) {
  hook.beforeUpdate()
  hook.el.children = children
  hook.updated()
}

function isOpen (root) {
  return root.classList.contains('dropdown-open')
}

describe('BackpexDropdown', () => {
  beforeEach(() => {
    globalThis.document = new FakeElement('document')
    globalThis.document.activeElement = null
  })

  afterEach(() => {
    delete globalThis.document
  })

  test('toggles from the trigger and stays open for clicks in the menu', () => {
    const { root, trigger, option } = editableDropdown()
    mountHook(root)

    root.dispatch('mousedown', event(trigger))
    expect(isOpen(root)).toBe(true)

    root.dispatch('mousedown', event(option))
    expect(isOpen(root)).toBe(true)

    root.dispatch('mousedown', event(root))
    expect(isOpen(root)).toBe(false)
  })

  test('marks the trigger expanded and the menu inert by the open state', () => {
    const { root, trigger, menu } = editableDropdown()
    mountHook(root)

    expect(trigger.getAttribute('aria-expanded')).toBe('false')
    expect(menu.hasAttribute('inert')).toBe(true)

    root.dispatch('mousedown', event(trigger))
    expect(trigger.getAttribute('aria-expanded')).toBe('true')
    expect(menu.hasAttribute('inert')).toBe(false)

    root.dispatch('mousedown', event(root))
    expect(trigger.getAttribute('aria-expanded')).toBe('false')
    expect(menu.hasAttribute('inert')).toBe(true)
  })

  test('restores the open state on a trigger and menu that a patch re-created', () => {
    const { root, trigger } = editableDropdown()
    const hook = mountHook(root)
    root.dispatch('mousedown', event(trigger))

    const newTrigger = new FakeElement('dd-trigger')
    const newMenu = new FakeElement('dd-menu')
    patch(hook, [newTrigger, newMenu])

    expect(isOpen(root)).toBe(true)
    expect(newTrigger.getAttribute('aria-expanded')).toBe('true')
    expect(newMenu.hasAttribute('inert')).toBe(false)
  })

  test('leaves a dropdown without a trigger alone', () => {
    const root = new FakeElement('dd', [new FakeElement('dd-menu')])
    const hook = mountHook(root)

    patch(hook, [new FakeElement('dd-menu')])

    expect(root.classList.contains('dropdown-open')).toBe(false)
    expect(root.classList.contains('dropdown-close')).toBe(false)
  })

  test('stays open for clicks in a menu that a patch re-created', () => {
    const { root } = editableDropdown()
    const hook = mountHook(root)

    // Before LiveView 1.2.10, a dropdown that turns readonly and back keeps
    // its hook, but the readonly render drops the menu, so it is re-created.
    const readonlyTrigger = new FakeElement('dd-trigger')
    patch(hook, [readonlyTrigger])

    const option = new FakeElement('option')
    const trigger = new FakeElement('dd-trigger')
    patch(hook, [trigger, new FakeElement('dd-menu', [option])])

    root.dispatch('mousedown', event(trigger))
    root.dispatch('mousedown', event(option))

    expect(isOpen(root)).toBe(true)
  })

  test('closes and does not open while a patch removed the menu', () => {
    const { root, trigger } = editableDropdown()
    const hook = mountHook(root)
    root.dispatch('mousedown', event(trigger))

    patch(hook, [trigger])
    expect(isOpen(root)).toBe(false)
    expect(document.listeners.mousedown).toEqual([])

    root.dispatch('mousedown', event(trigger))
    root.dispatch('keydown', event(trigger, { key: 'Enter' }))
    expect(isOpen(root)).toBe(false)
  })

  test('toggles with Enter and Space on the trigger only', () => {
    const { root, trigger, option } = editableDropdown()
    mountHook(root)

    root.dispatch('keydown', event(trigger, { key: 'Enter' }))
    expect(isOpen(root)).toBe(true)

    root.dispatch('keydown', event(option, { key: ' ' }))
    expect(isOpen(root)).toBe(true)

    root.dispatch('keydown', event(trigger, { key: ' ' }))
    expect(isOpen(root)).toBe(false)
  })

  test('focuses the current trigger on Escape after a patch replaced it', () => {
    const { root, trigger, menu } = editableDropdown()
    const hook = mountHook(root)
    root.dispatch('mousedown', event(trigger))

    const newTrigger = new FakeElement('dd-trigger')
    patch(hook, [newTrigger, menu])
    document.dispatch('keydown', event(document, { key: 'Escape' }))

    expect(isOpen(root)).toBe(false)
    expect(document.activeElement).toBe(newTrigger)
  })

  test('skips restoring focus to an element without id that a patch removed', () => {
    const { root, trigger } = editableDropdown()
    const hook = mountHook(root)
    const option = new FakeElement('')
    root.children = [trigger, new FakeElement('dd-menu', [option])]
    option.focus()

    expect(() => patch(hook, [trigger, new FakeElement('dd-menu')])).not.toThrow()
  })

  test('does not open when the icon of a multi_select or has_many badge X is clicked', () => {
    const { root, trigger } = editableDropdown()
    // The badge X: an icon inside an element that carries data-no-dropdown-toggle, inside the trigger.
    const icon = new FakeElement('icon')
    const x = new FakeElement('x', [icon])
    x.setAttribute('data-no-dropdown-toggle', '')
    trigger.children = [x]
    x.parentElement = trigger
    mountHook(root)

    // The icon is where a click on the X lands; the hook checks its parent, the X element.
    root.dispatch('mousedown', event(icon))
    expect(isOpen(root)).toBe(false)

    // A mousedown elsewhere in the dropdown still toggles it.
    root.dispatch('mousedown', event(trigger))
    expect(isOpen(root)).toBe(true)
  })
})
