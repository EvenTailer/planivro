const seed = {
  projects: [
    { id: 'creative', name: 'Видео и творчество', color: 'peach', dot: '#ce8052' },
    { id: 'personal', name: 'Для себя', color: 'mint', dot: '#589779' },
    { id: 'work', name: 'Рабочие проекты', color: 'lilac', dot: '#9a7bbf' },
  ],
  tasks: [
    { id: 't1', title: 'Собрать историю для нового ролика', details: 'Начать с одной сильной мысли. Найти живой пример для первых 30 секунд.', day: 0, project: 'creative', priority: 'high', time: '10:00', done: false },
    { id: 't2', title: 'Прогулка без телефона', details: 'Полчаса свежего воздуха и никаких уведомлений.', day: 0, project: 'personal', priority: 'none', time: '13:00', done: false },
    { id: 't3', title: 'Обсудить концепцию с заказчиком', details: 'Показать направление, собрать замечания, договориться о следующем шаге.', day: 0, project: 'work', priority: 'medium', time: '16:30', done: false },
    { id: 't4', title: 'Разобрать входящие', details: '', day: 0, project: 'work', priority: 'none', time: '', done: true },
    { id: 't5', title: 'Записать открывающую сцену', details: 'Мягкий дневной свет. Попробовать два варианта начала.', day: 1, project: 'creative', priority: 'high', time: '11:00', done: false },
    { id: 't6', title: 'Сходить на тренировку', details: '', day: 1, project: 'personal', priority: 'none', time: '19:00', done: false },
    { id: 't7', title: 'Первый монтаж без перфекционизма', details: 'Сначала история и ритм. Детали можно довести потом.', day: 2, project: 'creative', priority: 'medium', time: '', done: false },
    { id: 't8', title: 'Отправить обновлённый макет', details: '', day: 2, project: 'work', priority: 'high', time: '15:00', done: false },
    { id: 't9', title: 'Выбрать книгу на выходные', details: 'Что-то, что давно хотелось прочитать.', day: 3, project: 'personal', priority: 'low', time: '', done: false },
    { id: 't10', title: 'Собрать обратную связь по ролику', details: 'Посмотреть свежим взглядом, оставить только важное.', day: 4, project: 'creative', priority: 'none', time: '', done: false },
    { id: 't11', title: 'Наметить идеи на следующий месяц', details: '', day: -1, project: 'creative', priority: 'none', time: '', done: false },
    { id: 't12', title: 'Посмотреть студии для съёмки', details: '', day: -2, project: 'creative', priority: 'low', time: '', done: false },
  ],
  notes: [
    { id: 'n1', title: 'Маленькие привычки. Большие перемены.', color: 'peach', type: 'Сценарий', date: 'Сегодня, 09:42', preview: 'История о том, как небольшое действие каждый день меняет гораздо больше, чем один большой рывок.', body: '<h2>Начать с малого</h2><p>У каждого большого изменения есть очень маленькое начало. Не идеальный план на год. Не обещание с понедельника. А одно действие, которое можно сделать сегодня.</p><blockquote>Показать простую вещь, в которой зритель узнает себя.</blockquote><h2>Открывающая сцена</h2><p>Утро. Чашка кофе. Открытый блокнот. Одна строчка вместо десяти обещаний.</p><ul><li>Начать с живого наблюдения</li><li>Дать зрителю почувствовать историю</li><li>Закончить конкретным маленьким шагом</li></ul>' },
    { id: 'n2', title: 'Идеи, которые стоит попробовать', color: 'lilac', type: 'Идеи', date: 'Вчера, 18:20', preview: 'Новый формат видео. Разговор без сценария. История одного обычного дня.', body: '<h2>Не потерять мысль</h2><p>Не каждая идея должна сразу становиться проектом. Иногда ей просто нужно место.</p><ul><li>Снять обычный день без спешки</li><li>Попробовать рассказ от первого лица</li><li>Собрать истории зрителей</li></ul>' },
    { id: 'n3', title: 'Что помогает мне перезагрузиться', color: 'mint', type: 'Личное', date: '5 декабря', preview: 'Долгая прогулка, бумажная книга и вечер, в котором ничего не надо успевать.', body: '<h2>Мой список простых вещей</h2><p>Прогулка новым маршрутом. Хорошая книга. Встреча, на которую не нужно торопиться.</p><p>Оставлять в неделе место не только для дел, но и для себя.</p>' },
    { id: 'n4', title: 'Встреча по новому проекту', color: 'blue', type: 'Работа', date: '4 декабря', preview: 'Настроение, первые референсы и решения, которые нужно обсудить.', body: '<h2>О чём договорились</h2><p>Сначала показать сильную визуальную концепцию. Проверить её на основных экранах. Собрать конкретную обратную связь.</p>' },
    { id: 'n5', title: 'Места для маленького путешествия', color: 'lemon', type: 'Личное', date: '3 декабря', preview: 'Небольшой город, длинный завтрак и возможность свернуть с привычного маршрута.', body: '<h2>Маршрут без спешки</h2><p>Выбрать один город. Забронировать уютное место. Оставить время просто погулять.</p>' },
    { id: 'n6', title: 'Заметки о визуальном стиле', color: 'lilac', type: 'Идеи', date: '2 декабря', preview: 'Цвет как настроение. Типографика как характер. Детали, которые хочется рассматривать.', body: '<h2>Тёплая, живая система</h2><p>Насыщенный кобальт, мягкий абрикос, глубокий оттенок чернил. Цвет помогает различать содержание и делает рабочую неделю своей.</p>' },
  ],
};
const storageKey = 'planivro-creative-week-concept-v1';
const state = {
  view: 'week', project: null, day: 0, weekOffset: 0, mode: 'board', query: '',
  highOnly: false, hideDone: false, note: null, editingTask: null,
  theme: 'light', motion: true, accountMode: 'login', settingsTab: 'appearance',
  data: structuredClone(seed), storageAvailable: true,
};
const weekdays = ['Понедельник', 'Вторник', 'Среда', 'Четверг', 'Пятница', 'Суббота', 'Воскресенье'];
const shortDays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
function escapeHtml(value) {
  return String(value).replace(/[&<>"']/g, character => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[character]);
}
function projectFor(id) {
  return state.data.projects.find(project => project.id === id) || { id: '', name: 'Без списка', color: 'blue', dot: '#7288e3' };
}
function visibleTasks(day = null) {
  return state.data.tasks.filter(task =>
    (!['week', 'today'].includes(state.view) || (task.weekOffset || 0) === state.weekOffset) &&
    (day === null || task.day === day) &&
    (!state.project || task.project === state.project) &&
    (!state.highOnly || task.priority === 'high') &&
    (!state.hideDone || !task.done) &&
    (!state.query || `${task.title} ${task.details}`.toLocaleLowerCase('ru').includes(state.query)),
  );
}
function weekDates() {
  const start = new Date(2026, 11, 7 + state.weekOffset * 7);
  return Array.from({ length: 7 }, (_, index) => new Date(start.getFullYear(), start.getMonth(), start.getDate() + index));
}
function dateLabel(date, options = { day: 'numeric', month: 'long' }) {
  return date.toLocaleDateString('ru-RU', options);
}
