// Isolated headless checks of this review artifact, never the owner's browser.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { pathToFileURL } = require('node:url');
const root = path.resolve(__dirname, '../..');
const { chromium } = require(path.join(root, 'artifacts/design-browser-tools/node_modules/playwright-core'));
const output = path.join(root, 'artifacts/creative-week-review');
const url = pathToFileURL(path.join(root, 'prototype/planivro-creative-week.html')).href;
fs.mkdirSync(output, { recursive: true });

(async () => {
  const browser = await chromium.launch({ executablePath: 'C:/Program Files/Google/Chrome/Application/chrome.exe', headless: true });
  const context = await browser.newContext({ viewport: { width: 1440, height: 1000 }, locale: 'ru-RU' });
  const page = await context.newPage();
  const errors = [];
  const requests = [];
  page.on('pageerror', error => errors.push(String(error)));
  page.on('request', request => { if (request.url().startsWith('http')) requests.push(request.url()); });
  async function ready() {
    await page.evaluate(async () => {
      await document.fonts.ready;
      await Promise.allSettled(document.getAnimations().map(animation => animation.finished));
    });
  }
  async function capture(name) {
    await ready();
    assert.equal(await page.evaluate(() => document.documentElement.scrollWidth > innerWidth + 1), false, `${name}: page overflow`);
    await page.screenshot({ path: path.join(output, `${name}.png`), fullPage: true });
    if (name === 'week-desktop') await page.screenshot({ path: path.join(__dirname, 'preview.png'), fullPage: false });
  }
  async function view(name) {
    await page.locator(`.sidebar button[data-view="${name}"]`).click();
  }
  try {
    await page.goto(url);
    const motionVerified = await page.locator('.cover-bars').evaluate(element => {
      const animation = element.getAnimations()[0];
      if (!animation) return false;
      animation.pause();
      animation.currentTime = 0;
      const start = getComputedStyle(element).clipPath;
      animation.currentTime = 375;
      const middle = getComputedStyle(element).clipPath;
      animation.finish();
      return start !== middle;
    });
    assert.equal(motionVerified, true, 'Authored week animation changes visible geometry');
    await ready();
    assert.equal(await page.evaluate(() => document.fonts.check('16px Manrope')), true);
    await capture('week-desktop');
    await view('today');
    await capture('today-desktop');
    await view('notes');
    await capture('notes-desktop');
    await page.locator('[data-open-note="n1"]').click();
    await capture('editor-desktop');
    await page.locator('#note-title').fill('Сценарий: сохранившаяся мысль');
    await page.locator('#note-body').fill('Текст после редактирования.');
    await page.locator('[data-action="notes-back"]').click();
    await page.reload();
    await page.locator('.note-card[data-open-note="n1"]').click();
    assert.equal(await page.locator('#note-title').inputValue(), 'Сценарий: сохранившаяся мысль');
    assert.equal(await page.locator('#note-body').textContent(), 'Текст после редактирования.');
    await view('settings');
    await page.locator('[data-theme-choice="dark"]').click();
    await capture('settings-dark-desktop');
    await view('week');
    await capture('week-dark-desktop');
    await page.locator('[data-action="theme"]').click();
    await page.locator('.toolbar-right [data-action="add-task"]').click();
    await page.locator('#task-title').fill('Проверить концепцию с заказчиком');
    assert.equal(await page.locator('#delete-task').isVisible(), false, 'New task has no delete action');
    await capture('task-dialog-desktop');
    await page.locator('#task-day').selectOption('1');
    await page.locator('#task-project').selectOption('work');
    await page.locator('#task-details').fill('Договориться о визуальном направлении');
    await page.locator('#task-form [type="submit"]').click();
    assert.equal(await page.locator('.task h3', { hasText: 'Проверить концепцию с заказчиком' }).count(), 1);
    await page.reload();
    assert.equal(await page.locator('.task h3', { hasText: 'Проверить концепцию с заказчиком' }).count(), 1);
    await page.getByRole('button', { name: 'Завершить: Проверить концепцию с заказчиком', exact: true }).click();
    assert.equal(await page.locator('.task.completed h3', { hasText: 'Проверить концепцию с заказчиком' }).count(), 1);
    await page.locator('#toast [data-action="undo-task"]').click();
    assert.equal(await page.locator('.task.completed h3', { hasText: 'Проверить концепцию с заказчиком' }).count(), 0);
    await page.locator('#search').fill('нет-такой-задачи');
    assert.equal(await page.getByText('В планах ничего не нашлось', { exact: true }).count(), 1);
    await page.locator('#search').fill('');
    await page.locator('.filter-control summary').click();
    await page.locator('#filter-high').check();
    assert.equal(await page.getByText('Прогулка без телефона', { exact: true }).count(), 0);
    await page.locator('.filter-control summary').click();
    await page.locator('[data-action="reset-filters"]').click();
    await page.locator('[data-action="account"]').first().click();
    await capture('account-desktop');
    await page.locator('[data-view="admin"]').click();
    await capture('admin-desktop');
    await page.locator('.brand').click();
    assert.equal(await page.getByRole('heading', { name: 'Моя неделя', exact: true }).count(), 1);
    await page.evaluate(() => { localStorage.removeItem('planivro-creative-week-concept-v1'); });
    await page.goto(url);
    for (const size of [{ width: 820, height: 1180 }, { width: 390, height: 844 }, { width: 375, height: 812 }]) {
      await page.setViewportSize(size);
      await capture(`week-${size.width}`);
    }
    await page.setViewportSize({ width: 390, height: 844 });
    await page.locator('.bottom-nav [data-view="notes"]').click();
    await capture('notes-mobile');
    await page.locator('.note-card[data-open-note="n1"]').click();
    await capture('editor-mobile');
    await page.locator('.bottom-nav [data-action="add-task"]').click();
    await capture('task-dialog-mobile');
    await page.locator('[data-action="close-task"]').first().click();
    await page.locator('.bottom-nav [data-view="settings"]').click();
    await page.locator('[data-action="motion"]').click();
    assert.equal(await page.locator('html').getAttribute('data-motion'), 'off');
    await page.emulateMedia({ reducedMotion: 'reduce' });
    await page.locator('.bottom-nav [data-view="week"]').click();
    await page.locator('[data-day="4"]').click();
    assert.equal(await page.locator('.day-column').first().getAttribute('aria-label'), 'Пятница');
    await page.locator('[data-action="mobile-search"]').click();
    await page.locator('#search').fill('обратную связь');
    assert.equal(await page.locator('.task h3').count(), 1);
    await page.locator('#search').fill('');
    await page.locator('[data-action="mobile-search"]').click();
    await page.setViewportSize({ width: 844, height: 390 });
    await capture('week-landscape');
    const reducedPage = await context.newPage();
    await reducedPage.emulateMedia({ reducedMotion: 'reduce' });
    await reducedPage.goto(url);
    assert.ok(await reducedPage.locator('.cover-bars').evaluate(element => parseFloat(getComputedStyle(element).animationDuration) <= .001));
    await reducedPage.close();
    assert.deepEqual(errors, [], 'Browser errors');
    assert.deepEqual(requests, [], 'Standalone file must make no remote requests');
    const failureContext = await browser.newContext({ viewport: { width: 1440, height: 900 } });
    await failureContext.addInitScript(() => { Storage.prototype.setItem = () => { throw new Error('QuotaExceededError'); }; });
    const failurePage = await failureContext.newPage();
    await failurePage.goto(url);
    await failurePage.getByRole('button', { name: 'Завершить: Собрать историю для нового ролика', exact: true }).click();
    assert.match(await failurePage.locator('#toast').textContent(), /не разрешил сохранение/);
    await failureContext.close();
    fs.writeFileSync(path.join(output, 'verification.json'), JSON.stringify({ result: 'passed', screenshots: fs.readdirSync(output).filter(file => file.endsWith('.png')), browserErrors: errors, externalRequests: requests, checked: ['offline embedded font', 'task create/reload/complete/undo', 'search/no results', 'priority filter', 'note edit/reload', 'dark theme', 'all primary screens', '375/390/820/1440 widths', 'landscape', 'reduced motion', 'storage refusal feedback'] }, null, 2));
    console.log('PASS: isolated Chrome; interactions, offline file, responsive screenshots, storage refusal, no browser errors.');
  } finally {
    await browser.close();
  }
})().catch(error => { console.error(error); process.exitCode = 1; });
