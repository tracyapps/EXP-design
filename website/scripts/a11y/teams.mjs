// Design teams in a real browser, keyboard only, against the real service and a
// disposable database. Run: npm run test:a11y:teams (after building the website).
import assert from 'node:assert/strict';
import { mkdir } from 'node:fs/promises';
import path from 'node:path';
import { chromium } from 'playwright';
import AxeBuilder from '@axe-core/playwright';
import { startFixture } from './fixture.mjs';

const output = process.env.EXP_A11Y_OUTPUT;
if (!output?.includes('/output/a11y/')) throw Error('Use npm run test:a11y:teams');
await mkdir(output, { recursive: true });
const fixture = await startFixture();
const browser = await chromium.launch({ headless: true, ...(process.env.EXP_CHROMIUM ? { executablePath: process.env.EXP_CHROMIUM } : {}) });
const review = new Set();

async function tabTo(page, locator) {
  await locator.waitFor();
  for (let i = 0; i < 120; i++) { if (await locator.evaluate(el => el === document.activeElement)) return; await page.keyboard.press('Tab'); }
  throw Error(`Keyboard could not reach ${await locator.evaluate(el => el.outerHTML.slice(0, 160))}`);
}
const press = async (page, locator, key = 'Enter') => { await tabTo(page, locator); await page.keyboard.press(key); };
const type = async (page, locator, value) => { await tabTo(page, locator); await page.keyboard.press('ControlOrMeta+A'); await page.keyboard.type(value); };
const button = (page, name) => page.getByRole('button', { name, exact: true });
const link = (page, name) => page.getByRole('link', { name, exact: true });
async function arrived(page, heading) {
  await page.getByRole('heading', { name: heading, level: 1 }).waitFor();
  await page.waitForFunction(() => document.activeElement?.id === 'account-title');
}
async function look(page, name) {
  const width = await page.evaluate(() => ({ page: document.documentElement.scrollWidth, view: innerWidth }));
  assert.ok(width.page <= width.view, `${name} scrolls sideways: ${width.page} > ${width.view}`);
  const small = await page.locator('.design-teams :is(button, .design-team-actions a, .design-team-button)').evaluateAll(all => all.filter(el => el.offsetParent && el.getBoundingClientRect().height < 43.5).map(el => el.textContent));
  assert.deepEqual(small, [], `${name} has small targets`);
  const result = await new AxeBuilder({ page }).withTags(['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa']).analyze();
  assert.deepEqual(result.violations.map(v => `${v.id}: ${v.nodes.map(n => n.target).join(', ')}`), [], name);
  // The shared header and footer are covered by the main website check.
  for (const item of result.incomplete) for (const node of item.nodes) if (/design-team/.test(node.target.join())) review.add(`${item.id}: ${node.target.join(', ')}`);
  await page.screenshot({ path: path.join(output, `${name}.png`), fullPage: true });
}

try {
  for (const variant of [{ name: 'dark-wide', colorScheme: 'dark', width: 1280 }, { name: 'light-phone', colorScheme: 'light', width: 390 }]) {
    await fixture.resetIPWindow();
    async function visitor() {
      const context = await browser.newContext({ colorScheme: variant.colorScheme, viewport: { width: variant.width, height: 900 }, reducedMotion: 'reduce', permissions: ['clipboard-read', 'clipboard-write'] });
      await context.route('**/*', route => new URL(route.request().url()).origin === fixture.origin ? route.continue() : route.fulfill({ status: 200, body: '', contentType: 'text/css' }));
      const page = await context.newPage(); page.setDefaultTimeout(7000);
      page.on('pageerror', error => { throw error; });
      return page;
    }
    async function register(page, email, name) {
      await page.getByRole('radio', { name: 'Create account' }).check();
      await page.getByLabel('Email address').fill(email); await page.getByLabel('Display name').fill(name);
      await page.getByRole('checkbox', { name: /Create my optional EXP account/ }).check();
      await button(page, 'Email me a code').click(); await page.getByLabel('Six-digit code').waitFor();
      await page.getByLabel('Six-digit code').fill(fixture.mail.findLast(item => item.kind === 'account' && item.email === email).otp);
      await page.keyboard.press('Enter');
    }
    const shot = name => `${variant.name}-${name}`, ariEmail = `ari-${variant.name}@example.test`, mayaEmail = `maya-${variant.name}@example.test`;

    const ari = await visitor();
    await ari.goto(`${fixture.origin}/account`); await register(ari, ariEmail, 'Ari');
    await ari.getByRole('heading', { name: 'Hello, Ari.' }).waitFor();
    await press(ari, ari.getByRole('navigation', { name: 'Your account' }).getByRole('link', { name: 'Your teams' }));
    await ari.getByRole('heading', { name: 'You’re not on a team yet' }).waitFor(); await look(ari, shot('1-no-team'));
    await press(ari, button(ari, 'Start a team')); await arrived(ari, 'Start a team');
    await type(ari, ari.getByLabel('Team name'), 'www.bad.example'); await press(ari, button(ari, 'Create team'));
    await ari.getByRole('alert').filter({ hasText: 'without web addresses' }).waitFor();
    await ari.waitForFunction(() => document.activeElement?.id === 'team-name');
    await type(ari, ari.getByLabel('Team name'), 'Northwind');
    await tabTo(ari, ari.getByRole('radio', { name: /Small/ })); await ari.keyboard.press('ArrowDown');
    await ari.getByText('$2,388').waitFor(); await ari.keyboard.press('ArrowUp'); await ari.getByText('$948').waitFor(); await look(ari, shot('2-start'));
    await press(ari, button(ari, 'Create team')); await arrived(ari, 'Northwind');
    await ari.getByRole('status').filter({ hasText: 'Northwind is ready' }).waitFor();

    await press(ari, button(ari, 'Invite people')); await arrived(ari, 'Invite people');
    await type(ari, ari.getByLabel('Email addresses'), `${mayaEmail}\nsam@example.test`);
    await press(ari, button(ari, 'Not the person who does this?')); await press(ari, button(ari, 'Copy message'));
    await ari.getByRole('status').filter({ hasText: 'Copied.' }).waitFor();
    assert.match(await ari.evaluate(() => navigator.clipboard.readText()), new RegExp(`${mayaEmail}, sam@example.test[\\s\\S]*Access needed: Write on GitHub`));
    await ari.getByLabel('What can they do?').selectOption('comment');
    assert.equal(await ari.getByRole('checkbox', { name: 'Can approve teammates’ changes' }).count(), 0);
    await ari.getByText('10 of 10 reviewer seats are free.').waitFor();
    await ari.getByLabel('What can they do?').selectOption('propose'); await look(ari, shot('3-invite'));
    await tabTo(ari, ari.getByRole('checkbox', { name: 'Can approve teammates’ changes' }));
    await button(ari, 'Send 2 invitations').focus(); await ari.keyboard.press('Enter'); await arrived(ari, 'Northwind');
    await ari.getByRole('status').filter({ hasText: '2 invitations sent.' }).waitFor();
    await press(ari, button(ari, 'Cancel the invitation to sam@example.test'));
    await ari.getByRole('status').filter({ hasText: 'is cancelled' }).waitFor(); await look(ari, shot('4-team'));

    const invitation = fixture.mail.findLast(item => item.kind === 'team-invitation' && item.to === mayaEmail);
    const maya = await visitor();
    await maya.goto(`${fixture.origin}/account/teams/join?invitation=${invitation.id}`);
    await maya.getByRole('heading', { name: 'You’re invited to a team.' }).waitFor(); await register(maya, mayaEmail, 'Maya');
    await maya.getByRole('heading', { name: 'Ari invited you to Northwind', level: 1 }).waitFor(); await look(maya, shot('5-join'));
    await press(maya, button(maya, 'Join Northwind')); await arrived(maya, 'Northwind');
    assert.equal(await maya.getByText(ariEmail).count(), 0); assert.equal(await button(maya, 'Invite people').count(), 0); await look(maya, shot('6-member'));

    await ari.reload(); await press(ari, link(ari, 'Change what Maya can do')); await arrived(ari, 'What can Maya do?');
    const seen = () => ari.getByRole('list', { name: 'Buttons Maya sees' }).getByRole('listitem').allTextContents();
    assert.deepEqual(await seen(), ['Comment', 'Approve', 'Request a change']);
    await press(ari, ari.getByRole('checkbox', { name: 'Can approve teammates’ changes' }), 'Space');
    assert.deepEqual(await seen(), ['Comment', 'Request a change']); await look(ari, shot('7-access'));
    await ari.getByRole('radio', { name: 'Propose' }).focus(); await ari.keyboard.press('ArrowDown');
    assert.ok(await ari.getByRole('radio', { name: 'Publish' }).isChecked());
    await press(ari, button(ari, 'Save')); await arrived(ari, 'Northwind');
    await ari.getByRole('status').filter({ hasText: 'Maya is now Editor, Publish.' }).waitFor(); await ari.getByText('Can’t approve').waitFor();

    await press(ari, link(ari, 'Remove Maya')); await arrived(ari, 'Remove Maya from Northwind?'); await look(ari, shot('8-remove'));
    await press(ari, button(ari, 'Remove Maya')); await arrived(ari, 'Northwind');
    await maya.reload(); await maya.getByText('That team isn’t available.').waitFor();
    await maya.goto(`${fixture.origin}/account`); await maya.getByRole('heading', { name: 'Hello, Maya.' }).waitFor();

    await ari.goBack(); await ari.getByRole('heading', { name: 'You can’t change this person' }).waitFor(); await ari.goForward(); await arrived(ari, 'Northwind');
    await press(ari, link(ari, 'Close this team')); await arrived(ari, 'Close Northwind?'); await look(ari, shot('9-close'));
    await type(ari, ari.getByLabel('Type CLOSE to confirm'), 'CLOSE'); await press(ari, button(ari, 'Close Northwind')); await arrived(ari, 'Your teams');
    await ari.context().close(); await maya.context().close();
    console.log(`${variant.name}: passed`);
  }
  assert.deepEqual(fixture.errors, []);
  if (review.size) console.log('Needs a human look (not passes):\n' + [...review].join('\n'));
} finally { await browser.close(); await fixture.close(); }
