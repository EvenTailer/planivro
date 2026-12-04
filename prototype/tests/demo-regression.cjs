// Executes the actual inline demo script with a minimal DOM adapter.
// This checks data/event behavior, not layout, focus, native dialogs, or touch.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const html = fs.readFileSync(path.join(__dirname, '..', 'planivro-demo.html'), 'utf8');
const scripts = [...html.matchAll(/<script\b[^>]*>([\s\S]*?)<\/script>/gi)];
assert.equal(scripts.length, 1, 'Expected one inline application script');
const script = new vm.Script(scripts[0][1], { filename: 'planivro-demo.inline.js' });
const storageKey = 'planivro-demo-v1';

function boot({ raw = null, denyRead = false, denyWrite = false } = {}) {
  const elements = new Map();
  const events = new Map();
  const storage = new Map(raw === null ? [] : [[storageKey, raw]]);
  let writes = 0;
  let ids = 0;
  function element(selector) {
    if (!elements.has(selector)) {
      const classes = new Set();
      elements.set(selector, {
        innerHTML: '', textContent: '', outerHTML: '', value: '', dataset: {}, style: {},
        classList: { add: c => classes.add(c), remove: c => classes.delete(c), contains: c => classes.has(c) },
        addEventListener() {}, setAttribute() {}, setCustomValidity() {}, reportValidity() {},
        focus() {}, select() {}, showModal() {}, close() {}, click() {},
        querySelector: element, getBoundingClientRect: () => ({ left: 0, top: 0, right: 100, bottom: 100 }),
      });
    }
    return elements.get(selector);
  }
  const context = vm.createContext({
    document: {
      querySelector: element, querySelectorAll: () => [], documentElement: { dataset: {} }, body: { style: {} },
      addEventListener: (name, callback) => events.set(name, callback), createElement: element,
    },
    localStorage: {
      getItem: key => { if (denyRead) throw new Error('SecurityError'); return storage.get(key) ?? null; },
      setItem: (key, value) => { if (denyWrite) throw new Error('QuotaExceededError'); writes++; storage.set(key, value); },
    },
    innerWidth: 1440, matchMedia: () => ({ matches: true, addEventListener() {} }),
    CSS: { escape: value => String(value) }, crypto: { randomUUID: () => `test-${++ids}` },
    setTimeout: () => 1, clearTimeout() {}, Blob, URL, console,
  });
  script.runInContext(context);
  return {
    run: code => vm.runInContext(code, context),
    element, storage, writes: () => writes,
    state: () => JSON.parse(vm.runInContext('JSON.stringify(state)', context)),
    submit(id) { events.get('submit')({ target: { id }, preventDefault() {} }); },
    input(id) { events.get('input')({ target: { id, value: element(`#${id}`).value, setCustomValidity() {} } }); },
    action(action, { id, owner } = {}) {
      const target = {
        dataset: { action, id, owner },
        closest: selector => selector === '[data-action]' ? target : null,
        hasAttribute: () => false,
      };
      events.get('click')({ target });
    },
  };
}

const checks = [];
function test(name, callback) {
  try { callback(); checks.push({ name, pass: true }); console.log(`PASS ${name}`); }
  catch (error) { checks.push({ name, pass: false }); console.error(`FAIL ${name}: ${error.message}`); }
}

test('standalone asset contract and JavaScript syntax', () => {
  assert.doesNotMatch(html, /<(?:script|link|img)\b[^>]*(?:src|href)\s*=\s*["']https?:/i);
  assert.match(html, /prefers-reduced-motion/);
  assert.match(html, /<html\s+lang="ru"/);
});
test('seed loads and persists', () => {
  const app = boot();
  assert.equal(app.state().profiles.length, 2);
  assert.equal(app.writes(), 1);
  assert.equal(JSON.parse(app.storage.get(storageKey)).active, 'ilya');
});
test('quick add, whitespace validation, complete and reload', () => {
  const app = boot();
  const count = app.state().profiles[0].tasks.length;
  app.element('#quick-title').value = '   ';
  app.submit('quick-form');
  assert.equal(app.state().profiles[0].tasks.length, count);
  app.element('#quick-title').value = 'QA новая задача';
  app.submit('quick-form');
  const added = app.state().profiles[0].tasks.at(-1);
  assert.equal(added.title, 'QA новая задача');
  app.action('toggle-task', { id: added.id });
  const reloaded = boot({ raw: app.storage.get(storageKey) });
  assert.equal(reloaded.state().profiles[0].tasks.at(-1).done, true);
});
test('task date move through form survives reload', () => {
  const app = boot();
  app.run("openTask('t5')");
  app.element('#task-title').value = 'Перенесённая задача';
  app.element('#task-date').value = '2027-01-03';
  app.element('#task-list').value = 'video';
  app.element('#task-note').value = 'n1';
  app.element('#task-reminder').value = '18:00';
  app.submit('task-form');
  const reloaded = boot({ raw: app.storage.get(storageKey) });
  assert.equal(reloaded.state().profiles[0].tasks.find(t => t.id === 't5').date, '2027-01-03');
});
test('notes save immediately and remain in their profile', () => {
  const app = boot();
  app.run("navigate('notes')");
  app.element('#note-title').value = 'QA сценарий';
  app.element('#note-body').value = 'Текст перед сменой профиля';
  app.element('#note-kind').value = 'Сценарий';
  app.input('note-body');
  app.action('switch-profile', { id: 'anna' });
  assert.equal(app.run('profile().id'), 'anna');
  assert.doesNotMatch(app.element('#navigation').innerHTML, /data-view="admin"/);
  assert.equal(app.run("allowedTarget('ilya')"), false);
  const stored = boot({ raw: app.storage.get(storageKey) }).state();
  assert.equal(stored.profiles[0].notes[0].body, 'Текст перед сменой профиля');
  assert.notEqual(stored.profiles[1].notes[0].body, 'Текст перед сменой профиля');
});
test('owner edit retains target identity and audit', () => {
  const app = boot();
  app.action('toggle-task', { id: 'a1', owner: 'anna' });
  assert.equal(app.state().active, 'ilya');
  assert.equal(app.state().profiles[1].tasks[0].done, true);
  assert.equal(app.state().audit.length, 1);
});
test('new demo profiles are users and cannot edit another profile', () => {
  const app = boot();
  app.element('#profile-name').value = 'Третий пользователь';
  app.submit('profile-form');
  const created = app.state().profiles.at(-1);
  assert.equal(created.role, 'user');
  assert.equal(created.tasks.length, 0);
  app.action('switch-profile', { id: created.id });
  const before = app.state().profiles[0].tasks.find(t => t.id === 't5').done;
  app.action('toggle-task', { id: 't5', owner: 'ilya' });
  assert.equal(app.state().profiles[0].tasks.find(t => t.id === 't5').done, before);
});
test('soft delete and restore keep the original task', () => {
  const app = boot();
  const count = app.state().profiles[0].tasks.length;
  app.run("openTask('t5')");
  app.action('delete-task');
  assert.equal(app.state().profiles[0].tasks.find(t => t.id === 't5').deleted, true);
  app.action('restore', { id: 't5' });
  const reloaded = boot({ raw: app.storage.get(storageKey) });
  assert.equal(reloaded.state().profiles[0].tasks.length, count);
  assert.equal(reloaded.state().profiles[0].tasks.find(t => t.id === 't5').deleted, false);
});
test('XSS payload is rendered as text', () => {
  const app = boot();
  app.run(`profile().tasks[0].title = '<img src=x onerror=alert(1)>'; render()`);
  assert.doesNotMatch(app.element('#main').innerHTML, /<img src=x/);
  assert.match(app.element('#main').innerHTML, /&lt;img src=x/);
});
test('denied storage and write quota show unsaved state', () => {
  const denied = boot({ denyRead: true });
  assert.equal(denied.writes(), 0);
  assert.match(denied.element('#main').innerHTML, /role="alert"/);
  const quota = boot({ denyWrite: true });
  quota.element('#quick-title').value = 'В памяти';
  quota.submit('quick-form');
  assert.equal(quota.state().profiles[0].tasks.at(-1).title, 'В памяти');
  assert.match(quota.element('#storage-indicator').innerHTML, /Не сохранено/);
});
test('malformed JSON preserved without overwrite', () => {
  const app = boot({ raw: '{broken' });
  assert.equal(app.writes(), 0);
  assert.equal(app.storage.get(storageKey), '{broken');
  assert.match(app.element('#main').innerHTML, /Исходная запись не перезаписана/);
});
test('invalid calendar date is rejected before rendering', () => {
  const original = boot().state();
  original.profiles[0].tasks[0].date = '2026-99-99';
  const raw = JSON.stringify(original);
  const app = boot({ raw });
  assert.equal(app.writes(), 0);
  assert.equal(app.storage.get(storageKey), raw);
});
test('invalid audit row is rejected before owner rendering', () => {
  const original = boot().state();
  original.audit = [null];
  const app = boot({ raw: JSON.stringify(original) });
  assert.equal(app.writes(), 0);
  app.run("navigate('admin')");
});
test('week header derives its year across New Year', () => {
  const app = boot();
  app.run('weekOffset=5');
  assert.match(app.run('weekRange()'), /2027/);
  assert.doesNotMatch(app.run('weekRange()'), /2026$/);
});

console.log(`\n${checks.filter(c => c.pass).length}/${checks.length} checks passed`);
if (checks.some(c => !c.pass)) process.exitCode = 1;
