// Design teams (FEAT-086): who is on a team and what each person can do.
// This is a second lock on top of GitHub/GitLab and never grants code access.
// Not the public /teams research survey, which lives in server/teams.
export const designTeamActions = {
  'design-teams': [], 'design-team': ['team'], 'create-design-team': ['id', 'name', 'plan'],
  'invite-to-team': ['team', 'emails', 'level', 'canApprove', 'canManage'],
  'resend-team-invitation': ['team', 'invitation'], 'cancel-team-invitation': ['team', 'invitation'],
  'change-team-member': ['team', 'member', 'level', 'canApprove', 'canManage'],
  'remove-team-member': ['team', 'member'], 'leave-design-team': ['team'],
  'close-design-team': ['team', 'confirmation'],
  'team-invitation': ['invitation'], 'accept-team-invitation': ['invitation'], 'decline-team-invitation': ['invitation']
};

const levels = ['comment', 'approve', 'propose', 'publish', 'override'];
const seatOf = level => ['comment', 'approve'].includes(level) ? 'reviewer' : 'editor';
// Only Propose and Publish have a choice. The database enforces the same rule.
const approves = (level, choice) => ['approve', 'override'].includes(level) || (level !== 'comment' && choice);
const ownedTeamLimit = 3, inviteDays = 14, hourlyLimit = 60;
// These add access. Everything that reads or takes access away works while paused.
const opening = ['create-design-team', 'invite-to-team', 'resend-team-invitation', 'change-team-member', 'accept-team-invitation'];

const uuid = value => typeof value === 'string' && /^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/.test(value);
const result = (body, status = 200) => ({ body, status });
const fail = (error, status = 400, field) => result(field ? { error, field } : { error }, status);
// Names are mailed to people outside EXP, so they can't carry links or line breaks.
const linkLike = value => /:\/\/|www\.|[\p{Cc}\u2028\u2029\u202A-\u202E\u2066-\u2069<>]/iu.test(value) || /[^\s.]\.[a-z]{2,}(\/|\s|$)/iu.test(value);
const email = value => typeof value === 'string' && value.length <= 254 && /^[^\s@,;<>]+@[^\s@,;<>]+\.[^\s@,;<>]+$/.test(value);

// Only the owner hands out, or takes back, the two strongest permissions.
const strong = row => row.can_manage || row.level === 'override';
const ownerOnly = () => fail('Only the team’s owner can give or change Override and “add and remove people”.', 403, 'level');

function access(body) {
  if (!levels.includes(body.level)) return null;
  if (typeof body.canApprove !== 'boolean' || typeof body.canManage !== 'boolean') return null;
  return { level: body.level, canApprove: approves(body.level, body.canApprove), canManage: body.canManage };
}

function validate(body) {
  const { action } = body;
  if (action === 'create-design-team') {
    if (!uuid(body.id)) return fail('Reload this page and try again.');
    if (typeof body.name !== 'string' || !body.name.trim() || body.name.trim().length > 60) return fail('Add a team name of up to 60 characters.', 400, 'name');
    if (linkLike(body.name.trim())) return fail('Use a team name without web addresses or special formatting.', 400, 'name');
    if (typeof body.plan !== 'string') return fail('Choose a team size.', 400, 'plan');
  }
  if (designTeamActions[action].includes('team') && !uuid(body.team)) return missing();
  if (designTeamActions[action].includes('member') && !uuid(body.member)) return missing('That person isn’t on this team.');
  if (designTeamActions[action].includes('invitation') && !uuid(body.invitation)) return missing('That invitation isn’t available.');
  if (designTeamActions[action].includes('level') && !access(body)) return fail('Choose what this person can do.', 400, 'level');
  if (action === 'close-design-team' && body.confirmation !== 'CLOSE') return fail('Type CLOSE to confirm.', 400, 'confirmation');
  if (action === 'invite-to-team') {
    if (!Array.isArray(body.emails) || !body.emails.length) return fail('Add at least one email address.', 400, 'emails');
    if (body.emails.length > 10) return fail('Invite up to 10 people at a time.', 400, 'emails');
    const bad = body.emails.find(value => !email(value));
    if (bad !== undefined) return fail(`Check this address: ${String(bad).slice(0, 80)}`, 400, 'emails');
  }
  return null;
}
const missing = (error = 'That team isn’t available.') => fail(error, 404);

export async function designTeamsReady(pool) {
  return (await pool.query("SELECT to_regclass('exp_design_team') IS NOT NULL AS ready")).rows[0].ready;
}
// An owner has to close the team first, so teammates never lose it by surprise.
export async function ownsDesignTeam(pool, userId) {
  return await designTeamsReady(pool) && (await pool.query('SELECT 1 FROM exp_design_team WHERE owner_id=$1 LIMIT 1', [userId])).rowCount > 0;
}

export async function handleDesignTeams({ pool, user, body, enabled, sendInvitations }) {
  const { action } = body, userId = user.id;
  const invalid = validate(body);
  if (invalid) return invalid;
  if (!await designTeamsReady(pool)) return action === 'design-teams'
    ? result({ ok: true, open: false, teams: [], invitations: [], plans: [] }) : fail('Teams aren’t open yet.', 503);
  if (!enabled && opening.includes(action)) return fail('Teams aren’t open yet.', 503);

  const client = await pool.connect();
  const outbox = [];
  let response;
  try {
    await client.query('BEGIN');
    const actor = (await client.query('SELECT id, name, email FROM exp_member_user WHERE id=$1 FOR UPDATE', [userId])).rows[0];
    if (!actor) { await client.query('ROLLBACK'); return fail('Please sign in again.', 401); }
    response = await perform(actor);
    // A refusal leaves nothing behind, including any use of the hourly limit.
    await client.query(response.status === 200 ? 'COMMIT' : 'ROLLBACK');
  } catch (error) {
    await client.query('ROLLBACK');
    if (error.code === '23505') return fail('That was already saved. Reload to see the latest.', 409);
    throw error;
  } finally { client.release(); }

  if (response.status === 200 && outbox.length) {
    // Mail goes out only after the invitation is saved. If it fails, the
    // invitation stays and is marked unsent, so it can be sent again.
    let sent = false;
    try { await sendInvitations(outbox); sent = true; } catch { /* reported below, without private details */ }
    if (sent) await pool.query('UPDATE exp_design_team_invitation SET sent_at=now() WHERE id=ANY($1::uuid[])', [outbox.map(mail => mail.id)]).catch(() => {});
    response.body.emailed = sent;
  }
  return response;

  async function slots(count) {
    return (await client.query(`INSERT INTO exp_design_team_limit AS l(user_id,window_start,count) VALUES($1,now(),$2)
      ON CONFLICT(user_id) DO UPDATE SET
        window_start=CASE WHEN l.window_start<=now()-interval '1 hour' THEN now() ELSE l.window_start END,
        count=CASE WHEN l.window_start<=now()-interval '1 hour' THEN $2 ELSE l.count+$2 END
      WHERE l.window_start<=now()-interval '1 hour' OR l.count+$2<=$3 RETURNING user_id`, [userId, count, hourlyLimit])).rowCount > 0;
  }
  function limited() { return fail('That’s a lot of changes in one hour. Please try again a little later.', 429); }

  // Locking the team makes every seat count and change wait its turn.
  async function open(id, lock = true) {
    const team = (await client.query(`SELECT t.*, p.name AS plan_name,
        coalesce(t.editor_limit,p.editor_limit) AS editors, coalesce(t.reviewer_limit,p.reviewer_limit) AS reviewers,
        coalesce(t.yearly_price_cents,p.yearly_price_cents) AS price
      FROM exp_design_team t JOIN exp_design_team_plan p ON p.id=t.plan_id WHERE t.id=$1 ${lock ? 'FOR UPDATE OF t' : ''}`, [id])).rows[0];
    if (!team) return null;
    const me = (await client.query('SELECT * FROM exp_design_team_member WHERE team_id=$1 AND user_id=$2', [id, userId])).rows[0];
    return me ? { team, me, owner: team.owner_id === userId, manages: team.owner_id === userId || me.can_manage } : null;
  }
  async function seats(team) {
    const rows = (await client.query(`SELECT level FROM exp_design_team_member WHERE team_id=$1
      UNION ALL SELECT level FROM exp_design_team_invitation WHERE team_id=$1 AND expires_at>now()`, [team.id])).rows;
    const used = { editor: 0, reviewer: 0 };
    for (const row of rows) used[seatOf(row.level)]++;
    return { editor: { used: used.editor, limit: team.editors }, reviewer: { used: used.reviewer, limit: team.reviewers } };
  }
  function full(kind, seat) {
    return fail(`All ${seat.limit} ${kind} seats are taken. Remove someone, cancel an invitation, or choose ${kind === 'editor' ? 'a reviewer' : 'an editor'} level.`, 409, 'level');
  }
  function letter(id, to, team) {
    outbox.push({ id, to, team: team.name, from: linkLike(user.name) ? '' : user.name });
  }

  async function perform(actor) {
    if (action === 'design-teams') {
      const teams = (await client.query(`SELECT t.id, t.name, t.owner_id=$1 AS owner, m.level FROM exp_design_team_member m
        JOIN exp_design_team t ON t.id=m.team_id WHERE m.user_id=$1 ORDER BY lower(t.name), t.id`, [userId])).rows;
      const invitations = (await client.query(`SELECT i.id, t.name AS team FROM exp_design_team_invitation i
        JOIN exp_design_team t ON t.id=i.team_id WHERE i.email=$1 AND i.expires_at>now() ORDER BY i.created_at DESC LIMIT 25`, [actor.email.toLowerCase()])).rows;
      const plans = (await client.query('SELECT id, name, editor_limit, reviewer_limit, yearly_price_cents FROM exp_design_team_plan WHERE offered ORDER BY position')).rows;
      return result({ ok: true, open: enabled, teams, invitations,
        plans: plans.map(row => ({ id: row.id, name: row.name, editors: row.editor_limit, reviewers: row.reviewer_limit, yearlyCents: row.yearly_price_cents })) });
    }
    if (action === 'create-design-team') {
      const existing = (await client.query('SELECT owner_id, name FROM exp_design_team WHERE id=$1', [body.id])).rows[0];
      if (existing) return existing.owner_id === userId && existing.name === body.name.trim() ? result({ ok: true, id: body.id }) : fail('Reload this page and try again.', 409);
      if (!(await client.query('SELECT 1 FROM exp_design_team_plan WHERE id=$1 AND offered', [body.plan])).rowCount) return fail('Choose a team size.', 400, 'plan');
      if ((await client.query('SELECT 1 FROM exp_design_team WHERE owner_id=$1', [userId])).rowCount >= ownedTeamLimit) return fail(`One person can own up to ${ownedTeamLimit} teams.`, 409);
      if (!await slots(1)) return limited();
      await client.query('INSERT INTO exp_design_team(id,name,owner_id,plan_id) VALUES($1,$2,$3,$4)', [body.id, body.name.trim(), userId, body.plan]);
      await client.query("INSERT INTO exp_design_team_member(team_id,user_id,level,can_approve,can_manage) VALUES($1,$2,'override',true,true)", [body.id, userId]);
      return result({ ok: true, id: body.id });
    }

    if (['team-invitation', 'accept-team-invitation', 'decline-team-invitation'].includes(action)) {
      const find = () => client.query(`SELECT i.*, i.expires_at<=now() AS expired, t.name AS team, u.name AS inviter FROM exp_design_team_invitation i
        JOIN exp_design_team t ON t.id=i.team_id LEFT JOIN exp_member_user u ON u.id=i.invited_by WHERE i.id=$1`, [body.invitation]);
      let invitation = (await find()).rows[0];
      if (invitation && action !== 'team-invitation') {
        // Same order as every other change: team first, then its rows.
        await client.query('SELECT id FROM exp_design_team WHERE id=$1 FOR UPDATE', [invitation.team_id]);
        invitation = (await find()).rows[0];
      }
      // Same answer for a wrong address and a cancelled invitation: no hints about who was invited.
      if (!invitation || invitation.email !== actor.email.toLowerCase()) return missing('This invitation isn’t available for the email you’re signed in with. It may have been cancelled, or sent to another address.');
      if (action === 'decline-team-invitation') {
        await client.query('DELETE FROM exp_design_team_invitation WHERE id=$1', [invitation.id]);
        return result({ ok: true });
      }
      if (invitation.expired) return fail(`This invitation to ${invitation.team} has expired. Ask the team for a new one.`, 410);
      if (action === 'team-invitation') return result({ ok: true, invitation: { id: invitation.id, team: invitation.team, from: invitation.inviter,
        level: invitation.level, canApprove: invitation.can_approve, canManage: invitation.can_manage } });
      if ((await client.query('SELECT paused_at FROM exp_design_team WHERE id=$1', [invitation.team_id])).rows[0].paused_at) return fail('This team is paused, so nobody can join right now.', 409);
      await client.query('DELETE FROM exp_design_team_invitation WHERE id=$1', [invitation.id]);
      await client.query(`INSERT INTO exp_design_team_member(team_id,user_id,level,can_approve,can_manage) VALUES($1,$2,$3,$4,$5)
        ON CONFLICT(team_id,user_id) DO NOTHING`, [invitation.team_id, userId, invitation.level, invitation.can_approve, invitation.can_manage]);
      return result({ ok: true, team: invitation.team_id });
    }

    const context = await open(body.team, action !== 'design-team');
    if (!context) return missing();
    const { team, me, owner, manages } = context;
    if (action === 'design-team') {
      // Addresses nobody answered are not kept: cleared 30 days after expiry.
      if (manages) await client.query("DELETE FROM exp_design_team_invitation WHERE expires_at<now()-interval '30 days'");
      const members = (await client.query(`SELECT m.*, u.name, u.email FROM exp_design_team_member m JOIN exp_member_user u ON u.id=m.user_id
        WHERE m.team_id=$1 ORDER BY m.user_id=$2 DESC, lower(u.name), m.id`, [team.id, team.owner_id])).rows;
      const invitations = manages ? (await client.query(`SELECT *, expires_at<=now() AS expired FROM exp_design_team_invitation
        WHERE team_id=$1 ORDER BY email`, [team.id])).rows : [];
      const editable = row => manages && row.user_id !== team.owner_id && row.user_id !== userId && (owner || !strong(row));
      return result({ ok: true, open: enabled, team: { id: team.id, name: team.name, paused: team.paused_at !== null, owner, manages,
        ...(manages ? { seats: await seats(team) } : {}),
        ...(owner ? { plan: { name: team.plan_name, editors: team.editors, reviewers: team.reviewers, yearlyCents: team.price } } : {}),
        members: members.map(row => ({ id: row.id, name: row.name, ...(manages || row.user_id === userId ? { email: row.email } : {}),
          you: row.user_id === userId, owner: row.user_id === team.owner_id, level: row.level, canApprove: row.can_approve, canManage: row.can_manage, editable: editable(row) })),
        invitations: invitations.map(row => ({ id: row.id, email: row.email, level: row.level, canApprove: row.can_approve, canManage: row.can_manage,
          expired: row.expired, emailed: row.sent_at !== null, editable: owner || !strong(row) })) } });
    }
    if (action === 'leave-design-team') {
      if (owner) return fail('You own this team. You can close it instead.', 409);
      await client.query('DELETE FROM exp_design_team_member WHERE id=$1', [me.id]);
      return result({ ok: true });
    }
    if (action === 'close-design-team') {
      if (!owner) return fail('Only the team’s owner can close it.', 403);
      await client.query('DELETE FROM exp_design_team WHERE id=$1', [team.id]);
      return result({ ok: true });
    }
    if (!manages) return fail('Ask the team’s owner to change who’s on the team.', 403);
    if (team.paused_at && ['invite-to-team', 'resend-team-invitation'].includes(action)) return fail('This team is paused, so new invitations are off for now.', 409);

    if (action === 'invite-to-team') {
      const wanted = access(body);
      if (!owner && (wanted.canManage || wanted.level === 'override')) return ownerOnly();
      const emails = [...new Set(body.emails.map(value => value.toLowerCase()))];
      const already = (await client.query(`SELECT lower(u.email) AS email FROM exp_design_team_member m JOIN exp_member_user u ON u.id=m.user_id
        WHERE m.team_id=$1 AND lower(u.email)=ANY($2::text[]) UNION SELECT email FROM exp_design_team_invitation
        WHERE team_id=$1 AND email=ANY($2::text[]) AND expires_at>now()`, [team.id, emails])).rows.map(row => row.email);
      if (already.length) return fail(`Already on the team or invited: ${already.join(', ')}. Take ${already.length === 1 ? 'that address' : 'those addresses'} out and try again.`, 409, 'emails');
      const kind = seatOf(wanted.level), seat = (await seats(team))[kind], left = Math.max(0, seat.limit - seat.used);
      if (!left) return full(kind, seat);
      if (emails.length > left) return fail(`You have ${left} ${kind} seat${left === 1 ? '' : 's'} left, and ${emails.length} addresses here.`, 409, 'emails');
      if (!await slots(emails.length)) return limited();
      for (const address of emails) {
        const row = (await client.query(`INSERT INTO exp_design_team_invitation(team_id,email,level,can_approve,can_manage,invited_by,expires_at)
          VALUES($1,$2,$3,$4,$5,$6,now()+$7*interval '1 day') ON CONFLICT(team_id,email) DO UPDATE SET level=EXCLUDED.level,
          can_approve=EXCLUDED.can_approve,can_manage=EXCLUDED.can_manage,invited_by=EXCLUDED.invited_by,expires_at=EXCLUDED.expires_at,
          created_at=now(),sent_at=NULL RETURNING id`, [team.id, address, wanted.level, wanted.canApprove, wanted.canManage, userId, inviteDays])).rows[0];
        letter(row.id, address, team);
      }
      return result({ ok: true, invited: emails.length });
    }
    if (['resend-team-invitation', 'cancel-team-invitation'].includes(action)) {
      const invitation = (await client.query(`SELECT *, expires_at<=now() AS expired, coalesce(sent_at>now()-interval '5 minutes',false) AS recent FROM exp_design_team_invitation WHERE id=$1 AND team_id=$2`, [body.invitation, team.id])).rows[0];
      if (!invitation) return missing('That invitation was already used or cancelled.');
      if (!owner && strong(invitation)) return ownerOnly();
      if (action === 'cancel-team-invitation') {
        await client.query('DELETE FROM exp_design_team_invitation WHERE id=$1', [invitation.id]);
        return result({ ok: true });
      }
      const kind = seatOf(invitation.level), seat = (await seats(team))[kind];
      if (invitation.expired && seat.used >= seat.limit) return full(kind, seat);
      if (invitation.recent) return fail('That invitation was sent a few minutes ago. Give it five minutes before sending it again.', 429);
      if (!await slots(1)) return limited();
      await client.query("UPDATE exp_design_team_invitation SET expires_at=now()+$2*interval '1 day', invited_by=$3 WHERE id=$1", [invitation.id, inviteDays, userId]);
      letter(invitation.id, invitation.email, team);
      return result({ ok: true });
    }

    const member = (await client.query('SELECT * FROM exp_design_team_member WHERE id=$1 AND team_id=$2', [body.member, team.id])).rows[0];
    if (!member) return missing('That person isn’t on this team any more.');
    if (member.user_id === team.owner_id) return fail('The owner’s access can’t be changed.', 409);
    if (member.user_id === userId) return fail('You can’t change your own access. Ask the team’s owner.', 409);
    if (!owner && strong(member)) return ownerOnly();
    if (action === 'remove-team-member') {
      await client.query('DELETE FROM exp_design_team_member WHERE id=$1', [member.id]);
      return result({ ok: true });
    }
    const wanted = access(body);
    if (!owner && (wanted.canManage || wanted.level === 'override')) return ownerOnly();
    const kind = seatOf(wanted.level);
    if (kind !== seatOf(member.level)) {
      const seat = (await seats(team))[kind];
      if (seat.used >= seat.limit) return full(kind, seat);
    }
    await client.query('UPDATE exp_design_team_member SET level=$2,can_approve=$3,can_manage=$4 WHERE id=$1', [member.id, wanted.level, wanted.canApprove, wanted.canManage]);
    return result({ ok: true });
  }
}

export function invitationLetter(mail, origin, from) {
  return { from, to: mail.to, subject: `You’re invited to ${mail.team} on EXP [design]`,
    text: `${mail.from || 'Someone'} invited you to join ${mail.team}, a design team on EXP [design].\n\nSee the invitation:\n${origin}/account/teams/join?invitation=${mail.id}\n\nSign in with this email address. If you don’t have a free EXP account yet, you can make one there. If you already do, your account and files stay exactly as they are. You never pay to be on a team.\n\nThe invitation lasts ${inviteDays} days. If you weren’t expecting it, you can ignore this email, and nothing will change. It doesn’t sign you up for news or offers.` };
}
export function createInvitationMailer({ apiKey, from, origin, fetcher = fetch }) {
  return async mails => {
    if (!apiKey || !from) throw new Error('Team mail unavailable');
    const response = await fetcher('https://api.resend.com/emails/batch', { method: 'POST', signal: AbortSignal.timeout(5000),
      headers: { Authorization: `Bearer ${apiKey}`, 'Content-Type': 'application/json' }, body: JSON.stringify(mails.map(mail => invitationLetter(mail, origin, from))) });
    const receipt = await response.json().catch(() => null);
    if (!response.ok || !Array.isArray(receipt?.data) || receipt.data.length !== mails.length || receipt.data.some(row => typeof row?.id !== 'string' || !row.id)) throw new Error('Team mail failed');
  };
}
