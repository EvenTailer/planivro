const main = document.querySelector('#main');
let toastTimer;
let lastRemovedTask;
let lastViewToken;

function sanitizeNoteHtml(value) {
  const template = document.createElement('template');
  template.innerHTML = String(value);
  const allowed = new Set(['P', 'BR', 'STRONG', 'B', 'EM', 'I', 'U', 'H2', 'H3', 'UL', 'OL', 'LI', 'BLOCKQUOTE', 'DIV']);
  [...template.content.querySelectorAll('*')].forEach(element => {
    if (['SCRIPT', 'STYLE', 'IFRAME', 'OBJECT', 'IMG', 'SVG'].includes(element.tagName)) {
      element.remove();
    } else if (!allowed.has(element.tagName)) {
      element.replaceWith(...element.childNodes);
    } else {
      [...element.attributes].forEach(attribute => element.removeAttribute(attribute.name));
    }
  });
  return template.innerHTML;
}
function validData(data) {
  const colors = ['peach', 'mint', 'lilac', 'blue', 'lemon'];
  const id = value => typeof value === 'string' && /^[a-zA-Z0-9_-]{1,80}$/.test(value);
  return data && Array.isArray(data.tasks) && data.tasks.length <= 500 &&
    Array.isArray(data.notes) && data.notes.length <= 200 && Array.isArray(data.projects) &&
    data.projects.every(item => id(item.id) && typeof item.name === 'string' && colors.includes(item.color) && /^#[a-fA-F0-9]{6}$/.test(item.dot)) &&
    data.tasks.every(item => id(item.id) && typeof item.title === 'string' && typeof item.details === 'string' && typeof item.project === 'string' && typeof item.done === 'boolean' && Number.isInteger(item.day) && item.day >= -2 && item.day <= 6) &&
    data.notes.every(item => id(item.id) && typeof item.title === 'string' && typeof item.body === 'string' && typeof item.preview === 'string' && typeof item.type === 'string' && typeof item.date === 'string' && colors.includes(item.color));
}
function loadDemo() {
  try {
    const raw = localStorage.getItem(storageKey);
    if (!raw) return;
    const saved = JSON.parse(raw);
    if (!validData(saved.data)) throw new Error('Invalid stored concept data');
    state.data = saved.data;
    state.theme = ['light', 'dark', 'system'].includes(saved.theme) ? saved.theme : 'light';
    state.motion = saved.motion !== false;
    state.hideDone = saved.hideDone === true;
    state.mode = saved.mode === 'list' ? 'list' : 'board';
  } catch {
    state.storageAvailable = false;
    toast('Не удалось прочитать сохранённый пример. Открыта исходная версия.');
  }
}
function persist() {
  try {
    localStorage.setItem(storageKey, JSON.stringify({ data: state.data, theme: state.theme, motion: state.motion, hideDone: state.hideDone, mode: state.mode }));
    state.storageAvailable = true;
    return true;
  } catch {
    state.storageAvailable = false;
    toast('Браузер не разрешил сохранение. Изменения доступны только в этом сеансе.');
    return false;
  }
}
function toast(message, undo = false) {
  const element = document.querySelector('#toast');
  element.innerHTML = `${icon('check')}<span>${escapeHtml(message)}</span>${undo ? '<button data-action="undo-task">Отменить</button>' : ''}`;
  element.classList.add('visible');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => element.classList.remove('visible'), 4500);
}
function applyTheme() {
  const dark = state.theme === 'dark' || (state.theme === 'system' && matchMedia('(prefers-color-scheme:dark)').matches);
  document.documentElement.dataset.theme = dark ? 'dark' : 'light';
  document.documentElement.dataset.motion = state.motion ? 'on' : 'off';
}
function renderSidebar() {
  document.querySelector('#project-nav').innerHTML = state.data.projects.map(project => `<button data-project="${escapeHtml(project.id)}" class="${state.project === project.id ? 'active' : ''}"><span class="project-dot" style="--dot:${project.dot}"></span>${escapeHtml(project.name)}<span class="nav-count">${state.data.tasks.filter(task => task.project === project.id && !task.done).length}</span></button>`).join('');
  document.querySelectorAll('[data-view]').forEach(button => {
    const active = button.dataset.view === state.view && !state.project;
    button.classList.toggle('active', active);
    if (active) button.setAttribute('aria-current', 'page');
    else button.removeAttribute('aria-current');
  });
  document.querySelector('[data-count="today"]').textContent = state.data.tasks.filter(task => task.day === 0 && !task.done && !task.weekOffset).length;
  document.querySelector('[data-count="week"]').textContent = state.data.tasks.filter(task => task.day >= -1 && !task.done && !task.weekOffset).length;
  document.querySelector('[data-count="notes"]').textContent = state.data.notes.length;
}
function render() {
  const renderers = { week: renderWeek, today: renderToday, all: renderAll, notes: renderNotes, settings: renderSettings, account: renderAccount, admin: renderAdmin };
  main.innerHTML = (renderers[state.view] || renderWeek)();
  const viewToken = [state.view, state.note, state.weekOffset, state.day, state.mode, state.project].join('/');
  if (viewToken === lastViewToken) {
    main.querySelector('.view-enter')?.classList.remove('view-enter');
    main.querySelectorAll('.cover-bars').forEach(element => { element.style.animation = 'none'; });
  }
  lastViewToken = viewToken;
  renderSidebar();
  const labels = { week: 'Планирование', today: 'Сегодня', all: 'Все задачи', notes: 'Заметки', settings: 'Настройки', account: 'Аккаунт', admin: 'Владелец' };
  document.querySelector('#breadcrumb-current').textContent = state.project ? projectFor(state.project).name : labels[state.view];
  document.querySelector('#search').placeholder = state.view === 'notes' ? 'Найти среди заметок' : 'Найти в своих планах';
  mountIcons();
  fitNoteTitle();
  document.fonts.ready.then(fitNoteTitle);
  if (!state.storageAvailable && document.querySelector('#save-state')) document.querySelector('#save-state').textContent = 'Только в этом сеансе · сохранение недоступно';
}
function fitNoteTitle() {
  const title = document.querySelector('#note-title');
  if (!title) return;
  title.style.height = 'auto';
  title.style.height = `${title.scrollHeight}px`;
}
function navigate(view, project = null) {
  state.view = view;
  state.project = project;
  state.note = null;
  state.query = '';
  document.querySelector('#search').value = '';
  if (view === 'today') state.weekOffset = 0;
  document.body.classList.remove('menu-open');
  history.replaceState(null, '', `#${view}`);
  render();
  window.scrollTo({ top: 0, behavior: 'instant' });
}
function openTask(id = null, day = state.view === 'today' ? 0 : state.day) {
  const task = state.data.tasks.find(item => item.id === id);
  state.editingTask = task?.id || null;
  document.querySelector('#task-dialog-title').textContent = task ? 'Детали задачи' : 'Новая задача';
  document.querySelector('#task-title').value = task?.title || '';
  document.querySelector('#task-day').value = String(task?.day ?? day);
  weekDates().forEach((date, index) => {
    document.querySelector(`#task-day option[value="${index}"]`).textContent = `${weekdays[index]}, ${dateLabel(date)}`;
  });
  document.querySelector('#task-priority').value = task?.priority || 'none';
  document.querySelector('#task-project').innerHTML = '<option value="">Без списка</option>' + state.data.projects.map(project => `<option value="${escapeHtml(project.id)}">${escapeHtml(project.name)}</option>`).join('');
  document.querySelector('#task-project').value = task?.project || state.project || '';
  document.querySelector('#task-details').value = task?.details || '';
  document.querySelector('#task-submit-label').textContent = task ? 'Сохранить изменения' : 'Добавить задачу';
  document.querySelector('#delete-task').hidden = !task;
  document.querySelector('#task-dialog').showModal();
  document.querySelector('#task-title').focus();
}
function toggleTask(id) {
  const task = state.data.tasks.find(item => item.id === id);
  if (!task) return;
  task.done = !task.done;
  const saved = persist();
  render();
  if (saved) toast(task.done ? 'Ещё одно дело позади. Хорошая работа.' : 'Задача снова в плане', true);
  lastRemovedTask = { id, done: !task.done, toggle: true };
}
function openNote(id) {
  state.view = 'notes';
  state.project = null;
  state.note = id;
  document.body.classList.remove('menu-open');
  render();
}
function newNote() {
  const note = { id: `n-${crypto.randomUUID()}`, title: 'Новая мысль', color: 'lilac', type: 'Идеи', date: 'Только что', preview: 'Здесь начинается новая история', body: '<p>С чего хочется начать?</p>' };
  state.data.notes.unshift(note);
  persist();
  openNote(note.id);
  document.querySelector('#note-title').select();
}
function saveNote() {
  const note = state.data.notes.find(item => item.id === state.note);
  if (!note) return;
  note.title = document.querySelector('#note-title').value.trim() || 'Без названия';
  note.body = sanitizeNoteHtml(document.querySelector('#note-body').innerHTML);
  note.preview = document.querySelector('#note-body').textContent.slice(0, 180);
  note.date = 'Только что';
  const saved = persist();
  document.querySelector('#save-state').textContent = saved ? 'Сохранено в этом браузере' : 'Только в этом сеансе · сохранение недоступно';
}
function exportDemo() {
  const url = URL.createObjectURL(new Blob([JSON.stringify(state.data, null, 2)], { type: 'application/json' }));
  const link = document.createElement('a');
  link.href = url;
  link.download = 'planivro-design-example.json';
  link.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
  toast('Данные примера подготовлены к скачиванию');
}
const actions = {
  'add-task': () => openTask(),
  'close-task': () => document.querySelector('#task-dialog').close(),
  'new-list': () => document.querySelector('#list-dialog').showModal(),
  'close-list': () => document.querySelector('#list-dialog').close(),
  'new-note': newNote,
  'notes-back': () => { state.note = null; render(); },
  account: () => navigate('account'),
  menu: () => document.body.classList.toggle('menu-open'),
  'mobile-search': () => { document.body.classList.toggle('search-open'); if (document.body.classList.contains('search-open')) document.querySelector('#search').focus(); },
  'close-menu': () => document.body.classList.remove('menu-open'),
  theme: () => { state.theme = document.documentElement.dataset.theme === 'dark' ? 'light' : 'dark'; applyTheme(); persist(); render(); },
  motion: () => { state.motion = !state.motion; applyTheme(); persist(); render(); },
  'toggle-completed': () => { state.hideDone = !state.hideDone; persist(); render(); },
  'prev-week': () => { state.weekOffset--; render(); },
  'next-week': () => { state.weekOffset++; render(); },
  'example-week': () => { state.weekOffset = 0; state.day = 0; render(); },
  'prev-day': () => { state.day = Math.max(0, state.day - 1); render(); },
  'next-day': () => { state.day = Math.min(6, state.day + 1); render(); },
  'reset-filters': () => { state.highOnly = false; state.hideDone = false; render(); },
  'clear-search': () => { state.query = ''; document.querySelector('#search').value = ''; render(); },
  export: exportDemo,
  'delete-task': () => {
    lastRemovedTask = state.data.tasks.find(task => task.id === state.editingTask);
    state.data.tasks = state.data.tasks.filter(task => task.id !== state.editingTask);
    const saved = persist();
    document.querySelector('#task-dialog').close();
    render();
    if (saved) toast('Задача удалена из примера', true);
  },
  'undo-task': () => {
    if (!lastRemovedTask) return;
    if (lastRemovedTask.toggle) state.data.tasks.find(task => task.id === lastRemovedTask.id).done = lastRemovedTask.done;
    else state.data.tasks.push(lastRemovedTask);
    lastRemovedTask = null;
    persist(); render(); toast('Действие отменено');
  },
  'copy-note': async () => {
    try { await navigator.clipboard.writeText(document.querySelector('#note-body').textContent); toast('Текст заметки скопирован'); }
    catch { toast('Копирование недоступно. Выделите текст и нажмите Ctrl+C.'); }
  },
};
document.addEventListener('click', event => {
  const button = event.target.closest('button, [data-task], a[data-view]');
  if (!button) return;
  if (button.matches('a[data-view]')) event.preventDefault();
  if (button.dataset.view) navigate(button.dataset.view);
  else if (button.dataset.action) actions[button.dataset.action]?.();
  else if (button.dataset.project) navigate('all', button.dataset.project);
  else if (button.dataset.toggleTask) toggleTask(button.dataset.toggleTask);
  else if (button.dataset.editTask || button.dataset.task) openTask(button.dataset.editTask || button.dataset.task);
  else if (button.dataset.addDay) openTask(null, Number(button.dataset.addDay));
  else if (button.dataset.day) { state.day = Number(button.dataset.day); render(); }
  else if (button.dataset.mode) { state.mode = button.dataset.mode; persist(); render(); }
  else if (button.dataset.openNote) openNote(button.dataset.openNote);
  else if (button.dataset.themeChoice) { state.theme = button.dataset.themeChoice; applyTheme(); persist(); render(); }
  else if (button.dataset.settings) { state.settingsTab = button.dataset.settings; render(); }
  else if (button.dataset.accountMode) { state.accountMode = button.dataset.accountMode; render(); }
  else if (button.dataset.demoAction) toast(button.dataset.demoAction);
  else if (button.dataset.format) {
    document.querySelector('#note-body').focus();
    const command = button.dataset.format;
    document.execCommand(command === 'heading' || command === 'quote' ? 'formatBlock' : command, false, command === 'heading' ? 'h2' : command === 'quote' ? 'blockquote' : null);
    saveNote();
  }
});
document.addEventListener('mousedown', event => {
  if (event.target.closest('[data-format]')) event.preventDefault();
});
document.addEventListener('submit', event => {
  event.preventDefault();
  if (event.target.id === 'task-form') {
    const fields = new FormData(event.target);
    const existing = state.data.tasks.find(task => task.id === state.editingTask);
    const values = { title: String(fields.get('title')).trim(), day: Number(fields.get('day')), project: String(fields.get('project')), priority: String(fields.get('priority')), details: String(fields.get('details')).trim() };
    if (!values.title) { document.querySelector('#task-title').setCustomValidity('Напишите название задачи'); document.querySelector('#task-title').reportValidity(); return; }
    if (existing) Object.assign(existing, values);
    else state.data.tasks.push({ id: `t-${crypto.randomUUID()}`, ...values, time: '', done: false, weekOffset: state.weekOffset });
    const saved = persist();
    document.querySelector('#task-dialog').close();
    render();
    if (saved) toast(existing ? 'Изменения сохранены в примере' : 'Задача нашла своё место');
  } else if (event.target.id === 'list-form') {
    const fields = new FormData(event.target);
    const name = String(fields.get('name')).trim();
    if (!name) return;
    const color = String(fields.get('color'));
    const project = { id: `p-${crypto.randomUUID()}`, name, color, dot: { peach: '#ce8052', mint: '#589779', lilac: '#9a7bbf', blue: '#7288e3' }[color] };
    state.data.projects.push(project);
    persist(); document.querySelector('#list-dialog').close(); event.target.reset(); navigate('all', project.id);
  } else if (event.target.id === 'account-form') {
    document.querySelector('#account-feedback').textContent = 'Пример состояния: сервер недоступен. Введённые данные сохранены в форме для повторной попытки, но никуда не отправлены.';
  }
});
document.addEventListener('input', event => {
  if (event.target.id === 'task-title') event.target.setCustomValidity('');
  if (event.target.id === 'search') {
    state.query = event.target.value.toLowerCase().trim();
    if (!['week', 'today', 'all', 'notes'].includes(state.view)) { state.view = 'all'; state.project = null; }
    if (state.note) state.note = null;
    render();
  }
  if (event.target.id === 'note-title' || event.target.closest('#note-body')) {
    fitNoteTitle();
    document.querySelector('#save-state').textContent = 'Сохраняем…';
    saveNote();
  }
});
document.addEventListener('change', event => {
  if (event.target.id === 'filter-high') { state.highOnly = event.target.checked; render(); }
  if (event.target.id === 'filter-done') { state.hideDone = event.target.checked; persist(); render(); }
});
document.addEventListener('paste', event => {
  if (!event.target.closest('#note-body')) return;
  event.preventDefault();
  document.execCommand('insertText', false, event.clipboardData.getData('text/plain'));
});
document.addEventListener('keydown', event => {
  if ((event.ctrlKey || event.metaKey) && event.key.toLowerCase() === 'k') {
    event.preventDefault();
    if (matchMedia('(max-width:600px)').matches) document.body.classList.add('search-open');
    document.querySelector('#search').focus();
  }
  if (event.key === 'Enter' && event.target.matches('[data-task]')) openTask(event.target.dataset.task);
});
loadDemo();
applyTheme();
if (['today', 'week', 'all', 'notes', 'settings', 'account', 'admin'].includes(location.hash.slice(1))) state.view = location.hash.slice(1);
render();
matchMedia('(prefers-color-scheme:dark)').addEventListener('change', () => { if (state.theme === 'system') applyTheme(); });
