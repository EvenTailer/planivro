function taskCard(task) {
  const project = projectFor(task.project);
  const detail = task.details ? `<p class="task-detail">${escapeHtml(task.details)}</p>` : '';
  const priority = { high: 'Высокий', medium: 'Средний', low: 'Низкий' }[task.priority] || '';
  return `<article class="task ${project.color} ${task.done ? 'completed' : ''}" data-task="${escapeHtml(task.id)}" tabindex="0" role="button" aria-label="Открыть задачу: ${escapeHtml(task.title)}">
    <div class="task-top">
      <button class="task-check" data-toggle-task="${escapeHtml(task.id)}" aria-label="${task.done ? 'Вернуть в работу' : 'Завершить'}: ${escapeHtml(task.title)}" aria-pressed="${task.done}"><span>${task.done ? icon('check') : ''}</span></button>
      ${priority ? `<span class="task-priority">${icon('flag')}${priority}</span>` : ''}
      <button class="task-more" data-edit-task="${escapeHtml(task.id)}" aria-label="Изменить задачу: ${escapeHtml(task.title)}">${icon('more')}</button>
    </div>
    <div class="task-body"><h3>${escapeHtml(task.title)}</h3>${detail}
      <div class="task-meta"><span>${escapeHtml(project.name)}</span><span>${task.time ? `${icon('clock')}${escapeHtml(task.time)}` : ''}</span>${priority ? `<span class="task-priority-inline">${icon('flag')}${priority}</span>` : ''}</div>
    </div>
  </article>`;
}
function cover(title = 'Моя неделя', subtitle, daily = false) {
  const dates = weekDates();
  const tasks = visibleTasks().filter(task => task.day >= -1);
  const label = subtitle || `${dateLabel(dates[0], { day: 'numeric' })}–${dateLabel(dates[6])} · ${tasks.filter(task => !task.done).length} задач в плане`;
  return `<div class="week-cover">
    <section class="week-title-panel"><div><h1>${title}</h1><p>${label}<br><span class="cover-motto">Важное найдёт своё место</span></p></div>
      ${daily ? '' : `<div class="cover-mobile-nav"><button class="icon-button" data-action="prev-week" aria-label="Предыдущая неделя">${icon('chevron-left')}</button><button class="icon-button" data-action="next-week" aria-label="Следующая неделя">${icon('chevron-right')}</button></div>`}
      <div class="cover-period" aria-hidden="true">${String(dates[0].getDate()).padStart(2, '0')}${daily ? '<span>Пн</span>' : `<span>—</span>${String(dates[6].getDate()).padStart(2, '0')}`}</div>
      <div class="cover-bars" aria-hidden="true">${'<i></i>'.repeat(7)}</div>
    </section>
    <button class="continue-note" data-open-note="n1"><span>${icon('note')}Продолжить заметку</span><h3>Маленькие привычки.<br> Большие перемены.</h3><small>Сценарий · есть новая мысль?</small><span>${icon('arrow-up-right')}</span></button>
  </div>`;
}
function filters() {
  return `<details class="filter-control"><summary>${icon('filter')}<span>Фильтры${state.highOnly || state.hideDone ? ' · включены' : ''}</span></summary>
    <div class="filter-panel"><label><input type="checkbox" id="filter-high" ${state.highOnly ? 'checked' : ''}>Только высокий приоритет</label><label><input type="checkbox" id="filter-done" ${state.hideDone ? 'checked' : ''}>Скрыть выполненные</label><button class="button quiet" data-action="reset-filters">Сбросить фильтры</button></div>
  </details>`;
}
function plannerToolbar() {
  return `<div class="planner-toolbar"><div class="toolbar-left">
    <div class="segmented" aria-label="Вид недели"><button data-mode="board" class="${state.mode === 'board' ? 'active' : ''}" aria-pressed="${state.mode === 'board'}">${icon('board')}Доска</button><button data-mode="list" class="${state.mode === 'list' ? 'active' : ''}" aria-pressed="${state.mode === 'list'}">${icon('list')}Список</button></div>
    <div class="date-navigation"><button class="icon-button" data-action="prev-week" aria-label="Предыдущая неделя">${icon('chevron-left')}</button><span class="range-label">${dateLabel(weekDates()[0], { month: 'long', year: 'numeric' })}</span><button class="icon-button" data-action="next-week" aria-label="Следующая неделя">${icon('chevron-right')}</button></div>
    </div><div class="toolbar-right">${filters()}<button class="button primary" data-action="add-task">${icon('plus')}Добавить задачу</button></div></div>`;
}
function dayStrip() {
  return `<div class="week-strip" aria-label="Выбрать день недели">${weekDates().map((date, index) => `<button class="day-tab ${state.day === index ? 'active' : ''} ${index >= 5 ? 'weekend' : ''}" data-day="${index}" aria-pressed="${state.day === index}" aria-label="${weekdays[index]}, ${dateLabel(date)}"><span>${shortDays[index]}</span><strong>${date.getDate()}</strong></button>`).join('')}</div>`;
}
function column(day) {
  const items = visibleTasks(day);
  return `<section class="day-column" aria-label="${weekdays[day]}"><header class="column-heading"><h3>${weekdays[day]}</h3><span>${items.filter(task => !task.done).length}</span><button class="icon-button" data-add-day="${day}" aria-label="Добавить задачу: ${weekdays[day]}">${icon('plus')}</button></header>
    ${items.map(taskCard).join('')}
    <button class="add-in-column" data-add-day="${day}">${icon('plus')}${items.length ? 'Ещё одна задача' : 'Оставить место для планов'}</button>
  </section>`;
}
function emptyState(title, description, action = 'add-task', label = 'Добавить задачу') {
  return `<section class="empty-state"><span>${icon('flower')}</span><h2>${title}</h2><p>${description}</p><button class="button primary" data-action="${action}">${icon('plus')}${label}</button></section>`;
}
function renderWeek() {
  const dates = weekDates();
  const range = Array.from({ length: Math.min(4, 7 - state.day) }, (_, index) => state.day + index);
  const weekly = visibleTasks(-1);
  const board = `<div class="section-heading board-heading"><div><h2>Планы по дням</h2><p>Выберите день выше, чтобы перейти к нему</p></div><div class="date-navigation"><button class="icon-button" data-action="prev-day" aria-label="Предыдущий день" ${state.day === 0 ? 'disabled' : ''}>${icon('chevron-left')}</button><button class="icon-button" data-action="next-day" aria-label="Следующий день" ${state.day === 6 ? 'disabled' : ''}>${icon('chevron-right')}</button></div></div><div class="board-grid">${range.map(column).join('')}</div>`;
  const agenda = `<div class="task-list">${visibleTasks().filter(task => task.day >= 0).sort((a, b) => a.day - b.day).map(taskCard).join('')}</div>`;
  const noResults = state.query && !visibleTasks().length;
  return `<section class="view-enter">${cover()}${plannerToolbar()}${dayStrip()}
    ${noResults ? emptyState('В планах ничего не нашлось', 'Попробуйте другое слово или сбросьте фильтры.', 'clear-search', 'Очистить поиск') : state.mode === 'board' ? board : agenda || emptyState('Пока без планов', 'Начните с одного дела, для которого хочется найти время.')}
    <div class="weekly-pocket"><span>${icon('inbox')}</span><div><h3>На неделю, без привязки ко дню</h3><p>${weekly.length ? escapeHtml(weekly[0].title) : 'Для задач, которым пока не нужен точный день'}</p></div><button class="button quiet" data-add-day="-1">${icon('plus')}Добавить</button></div>
    ${weekly.length ? `<div class="task-list" style="margin-top:12px">${weekly.map(taskCard).join('')}</div>` : ''}
    ${state.weekOffset ? '<button class="button quiet" style="margin-top:16px" data-action="example-week">Вернуться к демонстрационной неделе</button>' : ''}
  </section>`;
}
function renderToday() {
  const items = visibleTasks(0);
  return `<section class="view-enter">${cover('Сегодня', 'Понедельник, 7 декабря · демонстрационный день', true)}
    <div class="section-heading"><div><h2>По одному делу за раз</h2><p class="section-description">${items.filter(task => !task.done).length} в плане · ${items.filter(task => task.done).length} завершено</p></div><button class="button primary" data-action="add-task">${icon('plus')}Добавить задачу</button></div>
    <div class="today-layout"><div class="task-list">${items.map(taskCard).join('') || emptyState('День открыт для планов', 'Начните с того, что важно именно вам.')}</div>
      <aside class="daily-note"><span>${icon('sun')}</span><h3>Не всё сразу.<br>Но что-то важное.</h3><p>Хороший день — не тот, в котором больше галочек. Оставьте время для того, что вас наполняет.</p><button class="button" data-view="notes">Записать мысль${icon('arrow-up-right')}</button></aside>
    </div></section>`;
}
function renderAll() {
  const items = visibleTasks();
  const project = state.project ? projectFor(state.project) : null;
  const groups = [['В плане', items.filter(task => !task.done && task.day >= 0)], ['На неделю и без даты', items.filter(task => !task.done && task.day < 0)], ['Завершённые', items.filter(task => task.done)]];
  return `<section class="view-enter">${project ? `<header class="list-cover ${project.color}"><div><h1>${escapeHtml(project.name)}</h1><p>${items.filter(task => !task.done).length} задач · пространство для ваших планов</p></div><span>${icon('folder')}</span></header>` : '<h1>Все задачи</h1><p class="section-description">Большие планы начинаются с маленьких шагов</p>'}
    <div class="planner-toolbar" style="margin-top:24px"><span class="section-description">${items.length} задач в этом пространстве</span><div class="toolbar-right">${filters()}<button class="button primary" data-action="add-task">${icon('plus')}Добавить задачу</button></div></div>
    ${items.length ? groups.filter(([, tasks]) => tasks.length).map(([title, tasks]) => `<section class="list-section"><h3>${title} · ${tasks.length}</h3><div class="task-list">${tasks.map(taskCard).join('')}</div></section>`).join('') : emptyState('Здесь начинается новый план', state.query ? 'По вашему запросу нет совпадений. Попробуйте другое слово.' : 'Добавьте первую задачу. Пара слов — уже хороший старт.')}
  </section>`;
}
function renderNotes() {
  if (state.note) return renderEditor();
  const notes = state.data.notes.filter(note => `${note.title} ${note.preview}`.toLowerCase().includes(state.query));
  return `<section class="view-enter"><div class="section-heading"><div><h1>Место для мыслей</h1><p class="section-description">Идеи, сценарии и всё, что не хочется потерять</p></div><button class="button primary" data-action="new-note">${icon('plus')}Новая заметка</button></div>
    <div class="note-grid">${notes.map(note => `<button class="note-card ${note.color}" data-open-note="${escapeHtml(note.id)}">${icon(note.type === 'Сценарий' ? 'note' : note.type === 'Идеи' ? 'flower' : 'folder')}<h3>${escapeHtml(note.title)}</h3><p>${escapeHtml(note.preview)}</p><small>${escapeHtml(note.type)} · ${escapeHtml(note.date)}</small></button>`).join('')}</div>
    ${notes.length ? '' : emptyState('Чистый лист — тоже начало', state.query ? 'Ничего не найдено. Попробуйте другой запрос.' : 'Сохраните мысль, пока она рядом.', 'new-note', 'Написать заметку')}
  </section>`;
}
function renderEditor() {
  const note = state.data.notes.find(item => item.id === state.note);
  if (!note) { state.note = null; return renderNotes(); }
  return `<section class="view-enter"><div class="section-heading"><button class="button quiet" data-action="notes-back">${icon('arrow-left')}Все заметки</button><span class="pill ${note.color}">${escapeHtml(note.type)}</span></div>
    <div class="editor-layout"><nav class="note-index" aria-label="Заметки">${state.data.notes.map(item => `<button data-open-note="${escapeHtml(item.id)}" class="${item.id === note.id ? 'active' : ''}"><span class="project-dot" style="--dot:${{ peach: '#ce8052', mint: '#589779', lilac: '#9a7bbf', blue: '#7288e3', lemon: '#a49a50' }[item.color] || '#7288e3'}"></span><span>${escapeHtml(item.title)}<small>${escapeHtml(item.type)}</small></span></button>`).join('')}</nav>
      <article class="editor-paper"><div class="editor-save"><span>${icon('check')}</span><span id="save-state">Сохранено в этом браузере</span><button class="icon-button" data-action="copy-note" aria-label="Скопировать текст заметки">${icon('link')}</button></div>
        <label><span class="sr-only">Название заметки</span><textarea class="editor-title" id="note-title" rows="1" maxlength="150" aria-label="Название заметки">${escapeHtml(note.title)}</textarea></label>
        <div class="formatting" role="toolbar" aria-label="Форматирование заметки"><button data-format="bold" aria-label="Жирный">${icon('bold')}</button><button data-format="italic" aria-label="Курсив">${icon('italic')}</button><button data-format="underline" aria-label="Подчеркнуть">${icon('underline')}</button><span class="divider"></span><button data-format="heading" aria-label="Заголовок">H2</button><button data-format="insertUnorderedList" aria-label="Маркированный список">${icon('list')}</button><button data-format="quote" aria-label="Цитата">${icon('quote')}</button><span class="divider"></span><button data-format="undo" aria-label="Отменить">${icon('undo')}</button><button data-format="removeFormat" aria-label="Очистить форматирование">${icon('type')}</button></div>
        <div class="note-body" id="note-body" contenteditable="true" role="textbox" aria-label="Текст заметки" aria-multiline="true">${sanitizeNoteHtml(note.body)}</div>
      </article></div></section>`;
}
function themeOption(theme, title, subtitle) {
  return `<button class="theme-option ${state.theme === theme ? 'active' : ''}" data-theme-choice="${theme}" aria-pressed="${state.theme === theme}"><div class="theme-mini ${theme}" aria-hidden="true"><i></i><span><b></b><em></em><em></em></span></div><strong>${title}</strong><small>${subtitle}</small></button>`;
}
function renderSettings() {
  const appearance = `<h3>Пусть пространство будет вашим</h3><p>Выберите настроение, в котором приятно планировать день</p><div class="theme-options">${themeOption('light', 'Светлая', 'Воздух и цвет')}${themeOption('dark', 'Тёмная', 'Тихие вечерние планы')}${themeOption('system', 'Как в системе', 'Вслед за устройством')}</div>
    <div class="setting-row"><div><h3>Живые переходы</h3><p>Плавная смена экранов и отклик на действия</p></div><button class="switch" role="switch" aria-label="Анимации интерфейса" aria-checked="${state.motion}" data-action="motion"></button></div>
    <div class="setting-row"><div><h3>Спокойный список</h3><p>Скрывать выполненные задачи в планах</p></div><button class="switch" role="switch" aria-label="Скрывать выполненные задачи" aria-checked="${state.hideDone}" data-action="toggle-completed"></button></div>`;
  const storage = `<h3>Этот прототип живёт в браузере</h3><p>Демонстрационные задачи и заметки сохраняются только на этом устройстве. Это отдельный образец интерфейса, он не подключён к вашим данным Planivro.</p><div class="setting-row"><div><h3>Скачать данные примера</h3><p>JSON с задачами и заметками этого прототипа</p></div><button class="button secondary" data-action="export">Скачать</button></div><div class="setting-row"><div><h3>О синхронизации</h3><p>В дизайн-концепции нет соединения с сервером. Настоящая синхронизация относится к отдельной реализации приложения.</p></div>${icon('shield')}</div>`;
  return `<section class="view-enter"><h1>Настройки</h1><p class="section-description">Маленькие детали, из которых складывается комфорт</p><div class="settings-layout"><nav class="settings-tabs" aria-label="Разделы настроек"><button data-settings="appearance" class="${state.settingsTab === 'appearance' ? 'active' : ''}">${icon('sun')}Внешний вид</button><button data-settings="storage" class="${state.settingsTab === 'storage' ? 'active' : ''}">${icon('monitor')}Данные примера</button><button data-view="account">${icon('shield')}Аккаунт</button></nav><div class="settings-panel">${state.settingsTab === 'storage' ? storage : appearance}</div></div></section>`;
}
function renderAccount() {
  const register = state.accountMode === 'register';
  return `<section class="view-enter"><div class="section-heading"><h1>Ваше пространство</h1><button class="button quiet" data-view="admin">${icon('shield')}Демо: экран владельца</button></div><div class="account-layout"><aside class="account-art"><span>${icon('flower')}</span><h2>Для планов.<br>Для мыслей.<br>Для себя.</h2><p>Не просто список дел.<br>Место, где собирается ваша жизнь.</p><div class="account-stack" aria-hidden="true"><div>Сохранить хорошую мысль</div><div>Оставить время для себя</div><div>Сделать первый шаг</div></div></aside>
    <form class="account-form" id="account-form"><div class="segmented"><button type="button" data-account-mode="login" class="${!register ? 'active' : ''}">Войти</button><button type="button" data-account-mode="register" class="${register ? 'active' : ''}">Создать аккаунт</button></div><h2>${register ? 'Всё начинается здесь' : 'Ваши планы уже ждут'}</h2><p>${register ? 'Пример оформления регистрации' : 'Пример оформления входа в Planivro'}</p>${register ? '<label class="field">Имя<input autocomplete="off" placeholder="Как к вам обращаться" required></label>' : ''}<label class="field">Электронная почта<input type="email" autocomplete="off" placeholder="name@example.com" required></label><label class="field">Пароль<input type="password" autocomplete="off" minlength="8" placeholder="Не вводите настоящий пароль" required></label><button type="submit" class="button primary">${register ? 'Посмотреть состояние регистрации' : 'Посмотреть состояние входа'}${icon('arrow-up-right')}</button><p id="account-feedback" class="inline-error" role="status"></p><div class="demo-notice">Демонстрационная форма. Данные никуда не отправляются и не сохраняются. Вход, регистрация и защита аккаунта требуют настоящего сервера.</div></form></div></section>`;
}
function renderAdmin() {
  const users = [['Анна К.', 'anna@example.test', 'Владелец', 'mint'], ['Михаил Д.', 'mikhail@example.test', 'Пользователь', 'blue'], ['Ольга С.', 'olga@example.test', 'Приглашение', 'peach']];
  return `<section class="view-enter"><div class="section-heading"><div><h1>Управление пространством</h1><p class="section-description">Демонстрационные записи · интерфейс владельца</p></div><button class="button secondary" data-view="account">${icon('arrow-left')}К аккаунту</button></div><div class="admin-banner">${icon('shield')}Это визуальный образец. Реальные действия над аккаунтами доступны только после серверной проверки прав.</div><div class="admin-table-wrap"><table class="admin-table"><thead><tr><th>Пользователь</th><th>Роль и состояние</th><th>Последняя активность</th><th>Действия</th></tr></thead><tbody>${users.map(([name, email, role, color], index) => `<tr><td>${name}<small>${email}</small></td><td><span class="pill ${color}">${role}</span></td><td>${index === 0 ? 'Сегодня, 09:42' : index === 1 ? 'Вчера, 18:20' : 'Ожидает приглашения'}</td><td><button class="button quiet" data-demo-action="Управление аккаунтом требует подключения к серверу">Подробнее${icon('arrow-up-right')}</button></td></tr>`).join('')}</tbody></table></div><div class="weekly-pocket">${icon('list')}<div><h3>Журнал действий</h3><p>Выбор пользователя, подтверждение и история изменений — отдельные состояния административного интерфейса</p></div></div></section>`;
}
