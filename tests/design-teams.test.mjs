import { before, after, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { randomBytes, randomUUID } from 'node:crypto';
import pg from 'pg';
import { createAccountService, accountConsentVersion } from '../server/accounts/service.js';
import { createInvitationMailer, invitationLetter } from '../server/accounts/design-teams.js';

const db = process.env.EXP_ACCOUNT_TEST_DATABASE_URL;
if (!db || !new URL(db).searchParams.get('host')?.startsWith('/tmp/exp-account-test.')) throw new Error('Disposable local PostgreSQL required');
const admin = new pg.Pool({ connectionString: db });
const url = new URL(db); url.pathname = '/exp_design_teams';
const pool = new pg.Pool({ connectionString: url.href });
const runtime = new pg.Pool({ connectionString: url.href, options: '-c role=exp_account_app' });
const origin = 'https://accounts.example.test', secret = randomBytes(32).toString('hex');
const codes = [], letters = [];
let failMail = false, ip = 0, service, count = 0;
const make = (extra = {}) => createAccountService({ pool: runtime, origin, secret, designTeamsEnabled: true, sendOTP: async mail => { codes.push(mail); },
  sendInvitations: async mails => { if (failMail) throw new Error('private transport detail'); letters.push(...mails); }, ...extra });
const read = name => readFile(new URL(`../migrations/${name}`, import.meta.url), 'utf8');
before(async () => {
  await admin.query('CREATE DATABASE exp_design_teams');
  // The whole file runs as the least-privilege website role, using the real grants.
  await admin.query('CREATE ROLE exp_account_app');
  await pool.query(await read('003_free_accounts.sql'));
  await pool.query(`GRANT SELECT,INSERT,UPDATE,DELETE ON exp_member_user,exp_member_session,exp_member_identity,
    exp_member_verification,exp_member_rate_limit,exp_member_mail_limit TO exp_account_app`);
  service = make();
});
after(async () => { await Promise.all([runtime.end(), pool.end(), admin.end()]); });

async function call(body, cookie = '', using = service) {
  const response = await using.handle(new Request(`${origin}/api/account`, { method: body ? 'POST' : 'GET',
    headers: { origin, 'content-type': 'application/json', 'x-exp-client-ip': `192.0.2.${++ip % 250 + 1}`, cookie }, body: body ? JSON.stringify(body) : undefined }));
  return { status: response.status, body: await response.json(), cookie: response.headers.getSetCookie().map(c => c.split(';')[0]).join('; ') };
}
async function person(name) {
  const email = `${name.toLowerCase()}-${++count}@example.test`;
  assert.equal((await call({ action: 'send-code', email })).status, 200);
  const joined = await call({ action: 'verify-code', email, otp: codes.findLast(mail => mail.email === email).otp, intent: 'register', name, accountConsent: true, consentVersion: accountConsentVersion });
  assert.equal(joined.status, 200);
  return { email, name, cookie: joined.cookie };
}
const ok = async (body, who) => { const r = await call(body, who.cookie); assert.equal(r.status, 200, JSON.stringify(r.body)); return r.body; };
const refused = async (status, body, who, pattern) => { const r = await call(body, who.cookie); assert.equal(r.status, status, JSON.stringify(r.body)); if (pattern) assert.match(r.body.error, pattern); return r.body; };
async function newTeam(owner, plan = 'small', name = 'Northwind') { const id = randomUUID(); await ok({ action: 'create-design-team', id, name, plan }, owner); return id; }
const invite = (team, emails, level = 'propose', extra = {}) => ({ action: 'invite-to-team', team, emails, level, canApprove: true, canManage: false, ...extra });
const view = async (team, who) => (await ok({ action: 'design-team', team }, who)).team;
async function join(owner, team, who, level, extra) {
  await ok(invite(team, [who.email], level, extra), owner);
  const mine = (await ok({ action: 'design-teams' }, who)).invitations;
  await ok({ action: 'accept-team-invitation', invitation: mine[0].id }, who);
  return (await view(team, owner)).members.find(row => row.email === who.email);
}

test('before the migration, teams are closed and accounts still work, including deletion', async () => {
  const who = await person('Early');
  assert.deepEqual(await ok({ action: 'design-teams' }, who), { ok: true, open: false, teams: [], invitations: [], plans: [] });
  await refused(503, { action: 'create-design-team', id: randomUUID(), name: 'A', plan: 'small' }, who);
  await ok({ action: 'delete-account', confirmation: 'DELETE' }, who);
  await pool.query(await read('015_design_teams.sql'));
  await pool.query(await read('grants/015_design_teams.sql'));
});
test('the website role cannot change plans, or a team’s price, limits, owner or paused state', async () => {
  for (const sql of ['UPDATE exp_design_team_plan SET yearly_price_cents=0', 'UPDATE exp_design_team SET yearly_price_cents=0', 'UPDATE exp_design_team SET editor_limit=99',
    'UPDATE exp_design_team SET paused_at=NULL', 'UPDATE exp_design_team SET owner_id=owner_id']) await assert.rejects(runtime.query(sql), { code: '42501' });
});
test('creating a team makes one owner on an editor seat, and a retry never makes a second team', async () => {
  const ari = await person('Ari'), id = randomUUID(), body = { action: 'create-design-team', id, name: ' Northwind ', plan: 'small' };
  await ok(body, ari); await ok(body, ari);
  assert.equal((await ok({ action: 'design-teams' }, ari)).teams.length, 1);
  const team = await view(id, ari);
  assert.equal(team.name, 'Northwind');
  assert.deepEqual(team.seats, { editor: { used: 1, limit: 5 }, reviewer: { used: 0, limit: 10 } });
  assert.deepEqual(team.plan, { name: 'Small', editors: 5, reviewers: 10, yearlyCents: 94800 });
  assert.equal(team.members[0].owner, true); assert.equal(team.members[0].editable, false);
  for (const name of ['', 'x'.repeat(61), 'Visit https://bad.example', 'bad.example', 'Two\nlines']) assert.equal((await refused(400, { ...body, id: randomUUID(), name }, ari)).field, 'name');
  await refused(400, { ...body, id: randomUUID(), plan: 'free' }, ari);
  await newTeam(ari); await newTeam(ari);
  await refused(409, { ...body, id: randomUUID() }, ari, /up to 3/);
});
test('someone joins with their own account, sees the team, and is not told teammates’ addresses', async () => {
  const ari = await person('Ari'), maya = await person('Maya'), team = await newTeam(ari);
  const sent = await ok(invite(team, [maya.email.toUpperCase()]), ari);
  assert.equal(sent.emailed, true); assert.equal(letters.at(-1).to, maya.email);
  const [mine] = (await ok({ action: 'design-teams' }, maya)).invitations;
  assert.equal((await ok({ action: 'team-invitation', invitation: mine.id }, maya)).invitation.from, 'Ari');
  await ok({ action: 'accept-team-invitation', invitation: mine.id }, maya);
  await refused(404, { action: 'accept-team-invitation', invitation: mine.id }, maya);
  const seen = await view(team, maya);
  assert.equal(seen.manages, false); assert.deepEqual(seen.invitations, []);
  assert.equal(seen.seats, undefined); assert.equal(seen.plan, undefined);
  assert.equal(JSON.stringify(seen).includes(ari.email), false);
});
test('an invitation works only for the address it was sent to, and never says who that is', async () => {
  const ari = await person('Ari'), stranger = await person('Stranger'), team = await newTeam(ari);
  await ok(invite(team, ['someone@example.test']), ari);
  const invitation = (await view(team, ari)).invitations[0].id;
  for (const action of ['team-invitation', 'accept-team-invitation', 'decline-team-invitation']) {
    const wrong = await refused(404, { action, invitation }, stranger), invented = await refused(404, { action, invitation: randomUUID() }, stranger);
    assert.deepEqual(wrong, invented);
  }
  assert.equal((await call({ action: 'accept-team-invitation', invitation })).status, 401);
  await refused(404, { action: 'design-team', team }, stranger);
});
test('declining, cancelling and expiry all stop an invitation and free the seat', async () => {
  const ari = await person('Ari'), maya = await person('Maya'), team = await newTeam(ari);
  const only = async () => (await view(team, ari)).invitations[0];
  await ok(invite(team, [maya.email]), ari);
  await ok({ action: 'decline-team-invitation', invitation: (await only()).id }, maya);
  await ok(invite(team, [maya.email]), ari);
  const cancelled = (await only()).id;
  await ok({ action: 'cancel-team-invitation', team, invitation: cancelled }, ari);
  await refused(404, { action: 'accept-team-invitation', invitation: cancelled }, maya);
  await ok(invite(team, [maya.email]), ari);
  await pool.query("UPDATE exp_design_team_invitation SET expires_at=now()-interval '1 minute', sent_at=now()-interval '1 day' WHERE team_id=$1", [team]);
  await refused(410, { action: 'accept-team-invitation', invitation: (await only()).id }, maya, /expired/);
  assert.equal((await view(team, ari)).seats.editor.used, 1);
  await ok({ action: 'resend-team-invitation', team, invitation: (await only()).id }, ari);
  await refused(429, { action: 'resend-team-invitation', team, invitation: (await only()).id }, ari);
  await ok({ action: 'accept-team-invitation', invitation: (await only()).id }, maya);
});
test('editor and reviewer seats are counted separately and hold under simultaneous invitations', async () => {
  const ari = await person('Ari'), team = await newTeam(ari);
  await refused(409, invite(team, [1, 2, 3, 4, 5].map(n => `e${n}@example.test`)), ari, /4 editor seats left/);
  const replies = await Promise.all([1, 2, 3, 4, 5, 6].map(n => call(invite(team, [`race${n}@example.test`]), ari.cookie)));
  assert.equal(replies.filter(r => r.status === 200).length, 4);
  assert.equal((await refused(409, invite(team, ['late@example.test'], 'publish'), ari, /All 5 editor seats/)).field, 'level');
  await ok(invite(team, Array.from({ length: 10 }, (_, n) => `r${n}@example.test`), 'comment'), ari);
  await refused(409, invite(team, ['r11@example.test'], 'approve'), ari, /All 10 reviewer seats/);
  // One team can have its own limits without touching the plan or the other seat type.
  await pool.query('UPDATE exp_design_team SET reviewer_limit=11 WHERE id=$1', [team]);
  await ok(invite(team, ['r11@example.test'], 'approve'), ari);
  assert.equal((await view(team, ari)).seats.editor.limit, 5);
});
test('two people accepting at once each get exactly one place', async () => {
  const ari = await person('Ari'), maya = await person('Maya'), team = await newTeam(ari);
  await ok(invite(team, [maya.email]), ari);
  const { id } = (await view(team, ari)).invitations[0];
  const replies = await Promise.all([1, 2, 3].map(() => call({ action: 'accept-team-invitation', invitation: id }, maya.cookie)));
  assert.equal(replies.filter(r => r.status === 200).length, 1);
  assert.equal((await view(team, ari)).members.length, 2);
});
test('levels decide approval: always for Approve and Override, never for Comment, a choice for Propose and Publish', async () => {
  const ari = await person('Ari'), maya = await person('Maya'), team = await newTeam(ari), member = await join(ari, team, maya, 'propose');
  assert.equal(member.canApprove, true);
  for (const [level, choice, expected] of [['comment', true, false], ['approve', false, true], ['propose', false, false], ['publish', true, true], ['override', false, true]]) {
    await ok({ action: 'change-team-member', team, member: member.id, level, canApprove: choice, canManage: false }, ari);
    const now = (await view(team, maya)).members.find(row => row.you);
    assert.equal(now.level, level); assert.equal(now.canApprove, expected);
  }
  await refused(400, { action: 'change-team-member', team, member: member.id, level: 'owner', canApprove: true, canManage: false }, ari);
  await refused(400, { action: 'change-team-member', team, member: member.id, level: 'propose', canApprove: true, canManage: false, owner: true }, ari);
});
test('changing seat type respects the other seat’s limit', async () => {
  const ari = await person('Ari'), lee = await person('Lee'), team = await newTeam(ari), member = await join(ari, team, lee, 'approve');
  await ok(invite(team, [1, 2, 3, 4].map(n => `full${n}@example.test`)), ari);
  await refused(409, { action: 'change-team-member', team, member: member.id, level: 'publish', canApprove: true, canManage: false }, ari, /editor seats/);
  await ok({ action: 'change-team-member', team, member: member.id, level: 'comment', canApprove: false, canManage: false }, ari);
});
test('people who manage the team can’t raise themselves, touch the owner, or hand out the strongest access', async () => {
  const ari = await person('Ari'), ops = await person('Ops'), jo = await person('Jo'), maya = await person('Maya'), team = await newTeam(ari);
  const manager = await join(ari, team, ops, 'comment', { canManage: true }), strong = await join(ari, team, jo, 'override');
  const change = { action: 'change-team-member', team, level: 'propose', canApprove: true, canManage: false };
  const member = await join(ops, team, maya, 'propose');
  await ok({ ...change, member: member.id, level: 'publish' }, ops);
  await refused(403, { ...change, member: member.id, level: 'override' }, ops);
  await refused(403, { ...change, member: member.id, canManage: true }, ops);
  await refused(409, { ...change, member: manager.id }, ops, /your own/);
  await refused(403, { ...change, member: strong.id }, ops);
  await refused(403, { action: 'remove-team-member', team, member: strong.id }, ops);
  const owner = (await view(team, ops)).members.find(row => row.owner);
  await refused(409, { action: 'remove-team-member', team, member: owner.id }, ops);
  await refused(409, { action: 'remove-team-member', team, member: owner.id }, ari);
  await refused(403, invite(team, ['x@example.test'], 'override'), ops);
  await refused(403, invite(team, ['x@example.test'], 'comment', { canManage: true }), ops);
  await refused(403, { action: 'close-design-team', team, confirmation: 'CLOSE' }, ops);
  assert.equal((await view(team, ops)).plan, undefined);
});
test('ordinary members can’t invite, change or remove anyone, and another team’s ids don’t work', async () => {
  const ari = await person('Ari'), jo = await person('Jo'), maya = await person('Maya'), other = await person('Other');
  const team = await newTeam(ari), elsewhere = await newTeam(other);
  await join(ari, team, jo, 'override'); const member = await join(ari, team, maya, 'propose');
  await refused(403, invite(team, ['x@example.test']), jo);
  await refused(403, { action: 'remove-team-member', team, member: member.id }, jo);
  await refused(403, { action: 'change-team-member', team, member: member.id, level: 'comment', canApprove: false, canManage: false }, jo);
  await refused(404, { action: 'remove-team-member', team: elsewhere, member: member.id }, other);
  await refused(404, { action: 'remove-team-member', team, member: member.id }, other);
  assert.equal((await view(team, ari)).members.length, 3);
});
test('a removed designer keeps their account, loses the team at once, and opens a seat', async () => {
  const ari = await person('Ari'), maya = await person('Maya'), team = await newTeam(ari), member = await join(ari, team, maya, 'propose');
  await ok({ action: 'remove-team-member', team, member: member.id }, ari);
  await refused(404, { action: 'design-team', team }, maya);
  assert.deepEqual((await ok({ action: 'design-teams' }, maya)).teams, []);
  assert.equal((await call(undefined, maya.cookie)).body.user.email, maya.email);
  assert.equal((await view(team, ari)).seats.editor.used, 1);
  await refused(404, { action: 'remove-team-member', team, member: member.id }, ari);
});
test('members can leave; an owner closes the team, and must do that before deleting their account', async () => {
  const ari = await person('Ari'), maya = await person('Maya'), team = await newTeam(ari);
  await join(ari, team, maya, 'propose'); await ok({ action: 'leave-design-team', team }, maya);
  await join(ari, team, maya, 'propose');
  await refused(409, { action: 'leave-design-team', team }, ari);
  await refused(409, { action: 'delete-account', confirmation: 'DELETE' }, ari, /Close it/);
  await assert.rejects(pool.query('DELETE FROM exp_member_user WHERE email=$1', [ari.email]), { code: '23503' });
  await refused(400, { action: 'close-design-team', team, confirmation: 'close' }, ari);
  await ok({ action: 'close-design-team', team, confirmation: 'CLOSE' }, ari);
  assert.deepEqual((await ok({ action: 'design-teams' }, maya)).teams, []);
  await ok({ action: 'delete-account', confirmation: 'DELETE' }, ari);
  await ok({ action: 'delete-account', confirmation: 'DELETE' }, maya);
});
test('failed mail keeps the invitation, says so, and can be sent again', async () => {
  const ari = await person('Ari'), team = await newTeam(ari);
  failMail = true;
  const reply = await ok(invite(team, ['late@example.test']), ari).finally(() => { failMail = false; });
  assert.equal(reply.emailed, false); assert.doesNotMatch(JSON.stringify(reply), /transport/);
  const [waiting] = (await view(team, ari)).invitations; assert.equal(waiting.emailed, false);
  assert.equal((await ok({ action: 'resend-team-invitation', team, invitation: waiting.id }, ari)).emailed, true);
  assert.equal((await view(team, ari)).invitations[0].emailed, true);
});
test('addresses are checked, repeated ones are merged, and hourly use is capped', async () => {
  const ari = await person('Ari'), team = await newTeam(ari, 'medium');
  for (const emails of [[], 'a@example.test', ['no'], ['a@b.test,c@d.test'], [7], Array(11).fill('a@example.test')]) await refused(400, invite(team, emails), ari);
  assert.equal((await ok(invite(team, ['a@example.test', 'A@example.test']), ari)).invited, 1);
  await refused(409, invite(team, ['a@example.test']), ari, /Already/);
  await refused(409, invite(team, [ari.email]), ari, /Already/);
  await pool.query('UPDATE exp_design_team_limit SET count=60');
  await refused(429, invite(team, ['b@example.test']), ari);
  assert.equal((await view(team, ari)).invitations.length, 1);
});
test('turned off or paused, nobody can be added, but people can still see, leave and be removed', async () => {
  const ari = await person('Ari'), maya = await person('Maya'), lee = await person('Lee'), team = await newTeam(ari), member = await join(ari, team, maya, 'propose');
  await ok(invite(team, [lee.email]), ari);
  const invitation = (await view(team, ari)).invitations[0].id;
  await pool.query('UPDATE exp_design_team SET paused_at=now() WHERE id=$1', [team]);
  await refused(409, invite(team, ['x@example.test']), ari, /paused/);
  await refused(409, { action: 'accept-team-invitation', invitation }, lee, /paused/);
  const off = make({ designTeamsEnabled: false });
  assert.equal((await call(undefined, ari.cookie, off)).body.designTeamsOpen, false);
  assert.equal((await call(invite(team, ['x@example.test']), ari.cookie, off)).status, 503);
  assert.equal((await call({ action: 'accept-team-invitation', invitation }, lee.cookie, off)).status, 503);
  assert.equal((await call({ action: 'design-team', team }, ari.cookie, off)).status, 200);
  assert.equal((await call({ action: 'remove-team-member', team, member: member.id }, ari.cookie, off)).status, 200);
});
test('unanswered addresses are cleared 30 days after the invitation expires', async () => {
  const ari = await person('Ari'), team = await newTeam(ari);
  await ok(invite(team, ['old@example.test']), ari);
  await pool.query("UPDATE exp_design_team_invitation SET expires_at=now()-interval '31 days' WHERE team_id=$1", [team]);
  assert.deepEqual((await view(team, ari)).invitations, []);
  assert.equal((await pool.query("SELECT 1 FROM exp_design_team_invitation WHERE email='old@example.test'")).rowCount, 0);
});
test('the email is plain, names no address, and only counts as sent with a receipt for each person', async () => {
  const mail = { id: randomUUID(), to: 'sam@example.test', team: 'Northwind', from: 'Ari' };
  const letter = invitationLetter(mail, origin, 'EXP <a@example.test>');
  assert.match(letter.text, new RegExp(`${origin}/account/teams/join\\?invitation=${mail.id}`)); assert.equal(letter.html, undefined);
  const reply = (status, body) => createInvitationMailer({ apiKey: 'k', from: 'f', origin, fetcher: async () => Response.json(body, { status }) })([mail]);
  await reply(200, { data: [{ id: 'one' }] });
  await assert.rejects(reply(200, { data: [] })); await assert.rejects(reply(500, {}));
  await assert.rejects(createInvitationMailer({ origin })([mail]));
});
