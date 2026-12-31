import React, { createContext, useContext, useEffect, useId, useRef, useState } from 'react';
import accountRequest from './account-request.js';
import { levels, levelOf, levelLabel, hasApprovalChoice, canApprove, buttonsFor, previewNote, dollars, emailsFrom, messages, help } from './design-team-copy.js';
import './design-teams.css';

const root = '/account/teams';
const Team = createContext(null);
const errorText = error => error.name === 'TimeoutError' ? 'That took too long. Please try again.' : error.message;

// Everything lives on its own page, so nothing important happens in a pop-up.
export default function DesignTeams({ onSignedOut, headingRef }) {
  const [place, setPlace] = useState(() => window.location.pathname + window.location.search);
  const [message, setMessage] = useState('');
  const moved = useRef(false);
  useEffect(() => {
    const back = () => { moved.current = true; setMessage(''); setPlace(window.location.pathname + window.location.search); };
    window.addEventListener('popstate', back);
    return () => window.removeEventListener('popstate', back);
  }, []);
  function go(to, says = '') {
    window.history.pushState(null, '', to); moved.current = true;
    setMessage(says); setPlace(to); window.scrollTo(0, 0);
  }
  const url = new URL(place, window.location.origin), [id, part, member, remove] = url.pathname.slice(root.length + 1).split('/').filter(Boolean);
  const view = !id ? <TeamList /> : id === 'new' ? <NewTeam /> : id === 'join' ? <Join invitation={url.searchParams.get('invitation') || ''} />
    : part === 'invite' ? <Invite team={id} /> : part === 'people' && member ? remove ? <Remove team={id} member={member} /> : <Access team={id} member={member} />
      : ['close', 'leave'].includes(part) ? <Goodbye team={id} leaving={part === 'leave'} /> : <TeamHome team={id} />;
  return <Team.Provider value={{ go, setMessage, onSignedOut, headingRef, moved }}>
    <div className="design-teams"><p className="account-status design-team-status" role="status">{message}</p><React.Fragment key={place}>{view}</React.Fragment></div>
  </Team.Provider>;
}

function Page({ title, lead, back, children }) {
  const { headingRef, moved } = useContext(Team);
  useEffect(() => {
    document.title = `${title} — EXP [design]`;
    // After moving between these screens, start at the new page's heading.
    if (moved.current) { moved.current = false; headingRef.current?.focus(); }
  }, []);
  return <>
    <p className="design-team-back">{back ? <Go to={back.to}>{back.label}</Go> : <a href="/account">Your account</a>}</p>
    <h1 id="account-title" tabIndex={-1} ref={headingRef}>{title}</h1>
    {lead && <p className="account-lead">{lead}</p>}
    {children}
  </>;
}
function Go({ to, className, children, ...rest }) {
  const { go } = useContext(Team);
  return <a href={to} className={className} {...rest} onClick={event => {
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey || event.button) return;
    event.preventDefault(); go(to);
  }}>{children}</a>;
}
// Loads what a page needs, and says plainly when it can't.
function useLoaded(body) {
  const { onSignedOut } = useContext(Team);
  const [state, setState] = useState({ data: null, error: '' }), [turn, setTurn] = useState(0);
  useEffect(() => {
    let active = true;
    accountRequest(body).then(data => { if (active) setState({ data, error: '' }); })
      .catch(error => { if (!active) return; if (error.status === 401) onSignedOut(); else setState({ data: null, error: errorText(error) }); });
    return () => { active = false; };
  }, [turn]);
  return { ...state, reload: () => setTurn(value => value + 1) };
}
function Waiting({ error, reload }) {
  if (!error) return <p>Loading…</p>;
  return <Page title="We can’t show this" lead={error} back={{ to: root, label: 'Your teams' }}><button type="button" onClick={reload}>Try again</button></Page>;
}
// One change at a time. The button keeps focus while it works.
function useChange() {
  const { onSignedOut, setMessage } = useContext(Team);
  const [busy, setBusy] = useState(false), [error, setError] = useState(null), working = useRef(false);
  async function change(body, done) {
    if (working.current) return;
    working.current = true; setBusy(true); setError(null); setMessage('');
    try { const reply = await accountRequest(body); working.current = false; setBusy(false); done(reply); }
    catch (problem) {
      working.current = false; setBusy(false);
      if (problem.status === 401) onSignedOut(); else setError({ text: errorText(problem), field: problem.field });
    }
  }
  return { busy, error, change, setError };
}
const Problem = ({ error, id }) => <p id={id} role="alert" className="design-team-error">{error?.text}</p>;
const Card = ({ title, children, className = '' }) => <section className={`account-card ${className}`}>{title && <h2>{title}</h2>}{children}</section>;
const Points = ({ items, mark = '✓' }) => <ul className="design-team-points">{items.map((item, i) => <li key={i}><span aria-hidden="true">{mark}</span><span>{item}</span></li>)}</ul>;
const homeOf = team => `${root}/${team}`;

function Engineering({ links, where, lines }) {
  const id = useId(), [open, setOpen] = useState(false), [copied, setCopied] = useState('');
  const text = lines.join('\n\n');
  useEffect(() => setCopied(''), [text]);
  async function copy() {
    try { await navigator.clipboard.writeText(text); setCopied('Copied.'); }
    catch { setCopied('Couldn’t copy. Select the text instead.'); }
  }
  return <div className="design-team-help">
    <ul className="design-team-links">{links.map(([label, href]) => <li key={href}><a href={href}>{label}</a></li>)}</ul>
    <button type="button" className="account-secondary" aria-expanded={open} aria-controls={id} onClick={() => setOpen(!open)}>
      <svg aria-hidden="true" viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round"><circle cx="12" cy="12" r="9" /><path d="M9.3 9.3a2.8 2.8 0 1 1 4 2.7c-.9.5-1.3 1-1.3 1.9M12 17h.01" /></svg>
      Not the person who does this?</button>
    <div id={id} hidden={!open} className="design-team-message">
      <h3>Send this to engineering</h3><p>{where}</p>
      <div className="design-team-letter">{lines.map(line => <p key={line}>{line}</p>)}</div>
      <button type="button" onClick={copy}>Copy message</button><span role="status">{copied}</span>
    </div>
  </div>;
}

function TeamList() {
  const { go } = useContext(Team), loaded = useLoaded({ action: 'design-teams' });
  if (!loaded.data) return <Waiting {...loaded} />;
  const { teams, invitations, open } = loaded.data;
  return <Page title="Your teams" lead="Review library changes together. Only the team’s owner pays.">
    {invitations.length > 0 && <Card title="Invitations for you"><ul className="design-team-people">{invitations.map(item => <li key={item.id}><strong className="design-team-name">{item.team}</strong>
      <Go to={`${root}/join?invitation=${item.id}`} aria-label={`See the invitation to ${item.team}`}>See the invitation</Go></li>)}</ul></Card>}
    {teams.length > 0 && <Card title="Teams you’re on"><ul className="design-team-people">{teams.map(team => <li key={team.id}>
      <Go to={homeOf(team.id)} className="design-team-name">{team.name}</Go><span>{team.owner ? 'Owner' : levelLabel(team.level)}</span></li>)}</ul></Card>}
    {!teams.length && !invitations.length && <Card title="You’re not on a team yet"><p>If someone is adding you, they’ll send an invitation to the email address on this account. It will show up here too.</p></Card>}
    {open ? <Card title="Leading a design team?"><p>Start a team, invite people, and decide what each person can do.</p><button type="button" onClick={() => go(`${root}/new`)}>Start a team</button></Card>
      : <p>Starting a team isn’t open yet.</p>}
  </Page>;
}

function NewTeam() {
  const { go } = useContext(Team), loaded = useLoaded({ action: 'design-teams' }), { busy, error, change, setError } = useChange();
  const [name, setName] = useState(''), [plan, setPlan] = useState('small'), id = useRef(null), nameRef = useRef(null);
  useEffect(() => { if (error?.field === 'name') nameRef.current?.focus(); }, [error]);
  if (!loaded.data) return <Waiting {...loaded} />;
  if (!loaded.data.open) return <Page title="Start a team" lead="Teams aren’t open yet." back={{ to: root, label: 'Your teams' }} />;
  const chosen = loaded.data.plans.find(item => item.id === plan);
  return <Page title="Start a team" lead="You pay for the team. The people you invite never pay or make a second account." back={{ to: root, label: 'Your teams' }}>
    <div className="design-team-grid"><form className="account-card" onSubmit={event => {
      event.preventDefault(); id.current ??= crypto.randomUUID();
      change({ action: 'create-design-team', id: id.current, name, plan }, () => go(homeOf(id.current), `${name.trim()} is ready. Invite your first person.`));
    }}>
      <div className="design-team-field"><label htmlFor="team-name">Team name</label>
        <input id="team-name" ref={nameRef} required maxLength={60} autoComplete="organization" value={name} onChange={event => { id.current = null; setError(null); setName(event.target.value); }} aria-invalid={error?.field === 'name' || undefined} aria-describedby="team-create-error" /></div>
      <fieldset><legend>Team size</legend>{loaded.data.plans.map(item => <Choice key={item.id} type="radio" name="plan" checked={plan === item.id} onChange={() => { id.current = null; setPlan(item.id); }}
        title={item.name} aside={`${dollars(item.yearlyCents / 12)} a month`}>Up to {item.editors} editors and {item.reviewers} reviewers.</Choice>)}</fieldset>
      <p>Need more than that? <a href="/account/tickets">Talk to us</a>.</p>
      {chosen && <p className="design-team-total"><span>Billed once a year</span> <strong>{dollars(chosen.yearlyCents)}</strong></p>}
      <p><strong>Payment isn’t open yet.</strong> Nothing is charged when you create a team.</p>
      <Problem error={error} id="team-create-error" />
      <button type="submit">{busy ? 'Creating…' : 'Create team'}</button>
    </form>
    <div><Card title="Who counts as what?"><Points mark="•" items={[<><strong>Editors</strong> suggest or publish changes. You’re one of them.</>, <><strong>Reviewers</strong> comment and approve. They’re included in the price.</>]} /></Card>
      <Card title="Working alone? Stay on free."><p>Editing, exports, library import and syncing with your own code stay free. You don’t need a team for any of it.</p></Card></div></div>
  </Page>;
}

// The name and its explanation are announced separately, so the name stays short.
function Choice({ title, aside, children, className = '', ...input }) {
  const id = useId();
  return <label className={`design-team-choice ${className}`}><input {...input} aria-labelledby={`${id}n`} aria-describedby={`${id}d`} />
    <span><span className="design-team-choice-name" id={`${id}n`}><strong>{title}</strong>{aside && <> <span>{aside}</span></>}</span><span id={`${id}d`} className="design-team-choice-does">{children}</span></span></label>;
}

function TeamHome({ team: id }) {
  const { go, setMessage, headingRef } = useContext(Team), loaded = useLoaded({ action: 'design-team', team: id }), { busy, error, change } = useChange();
  if (!loaded.data) return <Waiting {...loaded} />;
  const { team, open } = loaded.data, seats = team.seats, canInvite = team.manages && open && !team.paused;
  const say = (kind, seat) => `${kind}: ${seat.used} of ${seat.limit}`;
  const waiting = body => reply => { loaded.reload(); setMessage(body(reply)); headingRef.current?.focus(); };
  return <Page title={team.name} lead={team.manages ? 'You decide what each person can do with your library in EXP.' : 'The people you review library changes with.'} back={{ to: root, label: 'Your teams' }}>
    {team.paused && <Card title="This team is paused"><p>Past reviews stay readable. New proposals, approvals, publishing and invitations are off for now. Everyone keeps their own files.</p></Card>}
    <Card><div className="design-team-top"><div><h2>People</h2>{seats && <p>{say('Editors', seats.editor)}. {say('Reviewers', seats.reviewer)}. Open invitations are counted.</p>}</div>
      {canInvite && <button type="button" onClick={() => go(`${homeOf(id)}/invite`)}>Invite people</button>}</div>
      <ul className="design-team-people">{team.members.map(person => <li key={person.id}>
        <span className="design-team-who"><strong>{person.name}{person.you && ' (you)'}</strong>{person.email && <span>{person.email}</span>}</span>
        <span className="design-team-role">{person.owner ? 'Owner' : levelLabel(person.level)}{!person.owner && hasApprovalChoice(person.level) && !person.canApprove && <span>Can’t approve</span>}{!person.owner && person.canManage && <span>Can add and remove people</span>}</span>
        {team.manages && <span className="design-team-actions">{person.editable && <>{open && <Go to={`${homeOf(id)}/people/${person.id}`} aria-label={`Change what ${person.name} can do`}>Change</Go>}
          <Go to={`${homeOf(id)}/people/${person.id}/remove`} aria-label={`Remove ${person.name}`}>Remove</Go></>}</span>}</li>)}</ul>
      {team.invitations.length > 0 && <><h3>Invited, not joined yet</h3><Problem error={error} /><ul className="design-team-people design-team-waiting">{team.invitations.map(item => <li key={item.id}>
        <span className="design-team-who"><strong>{item.email}</strong><span>{item.expired ? 'This invitation expired.' : item.emailed ? 'Email sent.' : 'The email didn’t go out. Send it again.'}</span></span>
        <span className="design-team-role">{levelLabel(item.level)}</span>
        <span className="design-team-actions">{item.editable && <>{canInvite && <button type="button" className="design-team-link" aria-label={`Send again to ${item.email}`} onClick={() => change({ action: 'resend-team-invitation', team: id, invitation: item.id },
          waiting(reply => reply.emailed ? `Sent again to ${item.email}.` : `The email to ${item.email} didn’t go out. Please try again.`))}>Send again</button>}
        <button type="button" className="design-team-link" aria-label={`Cancel the invitation to ${item.email}`} onClick={() => change({ action: 'cancel-team-invitation', team: id, invitation: item.id }, waiting(() => `The invitation to ${item.email} is cancelled.`))}>Cancel</button></>}</span></li>)}</ul></>}
      {busy && <p>Working…</p>}
    </Card>
    <div className="design-team-grid">
      {team.manages && <Card title="Library access"><p>GitHub or GitLab still has the final say. Someone needs access there as well as here, and the stricter one always wins.</p>
        <Engineering links={help.access} where="For a team lead who doesn’t manage the code, or isn’t sure where it lives." lines={messages.connect} /></Card>}
      {team.plan && <Card title="Plan"><p><strong>{team.plan.name} team.</strong> Up to {team.plan.editors} editors and {team.plan.reviewers} reviewers. {dollars(team.plan.yearlyCents / 12)} a month, billed yearly.</p>
        <p>Payment isn’t open yet, so nothing is being charged.</p><p><Go to={`${homeOf(id)}/close`}>Close this team</Go></p></Card>}
      {!team.owner && <Card title="Leaving?"><p>You keep your account and your files.</p><p><Go to={`${homeOf(id)}/leave`}>Leave {team.name}</Go></p></Card>}
    </div>
  </Page>;
}

function Invite({ team: id }) {
  const { go } = useContext(Team), loaded = useLoaded({ action: 'design-team', team: id }), { busy, error, change } = useChange();
  const [text, setText] = useState(''), [level, setLevel] = useState('propose'), [approve, setApprove] = useState(true), [manage, setManage] = useState(false);
  const emailsRef = useRef(null), levelRef = useRef(null);
  useEffect(() => { if (error?.field) (error.field === 'level' ? levelRef : emailsRef).current?.focus(); }, [error]);
  if (!loaded.data) return <Waiting {...loaded} />;
  const { team, open } = loaded.data, back = { to: homeOf(id), label: `Back to ${team.name}` };
  if (!team.manages || !open || team.paused) return <Page title="Invite people" lead={!team.manages ? 'Ask the team’s owner to invite people.' : 'Invitations are off for now.'} back={back} />;
  const emails = emailsFrom(text), kind = levelOf(level).seat, seat = team.seats[kind], count = emails.length;
  return <Page title="Invite people" lead="They get an email with a link. If they already use EXP, their account and files stay exactly as they are." back={back}>
    <div className="design-team-grid"><form className="account-card" onSubmit={event => {
      event.preventDefault();
      change({ action: 'invite-to-team', team: id, emails, level, canApprove: canApprove(level, approve), canManage: manage }, reply => go(homeOf(id),
        reply.emailed ? `${reply.invited === 1 ? 'Invitation sent.' : `${reply.invited} invitations sent.`}` : 'The invitations are saved, but the email didn’t go out. Use Send again below.'));
    }}>
      <div className="design-team-field"><label htmlFor="team-emails">Email addresses</label>
        <textarea id="team-emails" ref={emailsRef} rows={3} required spellCheck={false} autoCapitalize="none" value={text} onChange={event => setText(event.target.value)} aria-invalid={error?.field === 'emails' || undefined} aria-describedby="team-emails-help team-invite-error" />
        <span id="team-emails-help" className="design-team-hint">One on each line, up to 10.</span></div>
      <div className="design-team-field"><label htmlFor="team-level">What can they do?</label>
        <select id="team-level" ref={levelRef} value={level} onChange={event => setLevel(event.target.value)} aria-invalid={error?.field === 'level' || undefined} aria-describedby="team-level-help team-invite-error">
          {['reviewer', 'editor'].map(group => <optgroup key={group} label={group === 'editor' ? 'Editor' : 'Reviewer'}>{levels.filter(item => item.seat === group && (team.owner || item.id !== 'override')).map(item => <option key={item.id} value={item.id}>{item.name}</option>)}</optgroup>)}</select>
        <span id="team-level-help" className="design-team-hint">{levelOf(level).does}</span>
        <span role="status">{seat.limit - seat.used > 0 ? `${seat.limit - seat.used} of ${seat.limit} ${kind} seats are free.` : `All ${seat.limit} ${kind} seats are taken.`}</span></div>
      <Switches {...{ level, approve, setApprove, manage, setManage }} owner={team.owner} />
      <Problem error={error} id="team-invite-error" />
      <button type="submit">{busy ? 'Sending…' : count > 1 ? `Send ${count} invitations` : 'Send invitation'}</button>
    </form>
    <Card title="What they’ll need"><Points mark="•" items={[<><strong>The email address you invite.</strong> They sign in with it, or make a free account when they join.</>, <><strong>Access to your library on GitHub or GitLab.</strong> EXP can’t give them this. Without it they can join, but can’t open the library.</>]} />
      <Engineering links={help.access} where="It says what they need for the level you chose." lines={messages.access(emails, level)} /></Card></div>
  </Page>;
}
function Switches({ level, approve, setApprove, manage, setManage, owner }) {
  return <>{hasApprovalChoice(level) && <Choice className="design-team-switch" type="checkbox" checked={approve} onChange={event => setApprove(event.target.checked)} title="Can approve teammates’ changes">Nobody can approve their own.</Choice>}
    {owner && <Choice className="design-team-switch" type="checkbox" checked={manage} onChange={event => setManage(event.target.checked)} title="Can also add and remove people">Works with any level. Only the owner sees billing, and only the owner can give this or Override.</Choice>}</>;
}

function Access({ team: id, member }) {
  const loaded = useLoaded({ action: 'design-team', team: id });
  if (!loaded.data) return <Waiting {...loaded} />;
  const { team } = loaded.data, person = team.members.find(item => item.id === member);
  if (!person?.editable) return <NoPerson team={team} />;
  return <AccessForm team={team} person={person} />;
}
const NoPerson = ({ team }) => <Page title="You can’t change this person" lead="They may have left the team, or only the owner can change them." back={{ to: homeOf(team.id), label: `Back to ${team.name}` }} />;
function AccessForm({ team, person }) {
  const { go } = useContext(Team), { busy, error, change } = useChange();
  const [level, setLevel] = useState(person.level), [approve, setApprove] = useState(hasApprovalChoice(person.level) ? person.canApprove : true), [manage, setManage] = useState(person.canManage);
  const group = seat => <fieldset><legend>{seat === 'editor' ? 'Editor' : 'Reviewer'} <span>{seat === 'editor' ? 'also suggests and publishes' : 'comments and approves'}</span></legend>
    {levels.filter(item => item.seat === seat && (team.owner || item.id !== 'override')).map(item => <Choice key={item.id} type="radio" name="level" checked={level === item.id} onChange={() => setLevel(item.id)} title={item.name}>{item.does}</Choice>)}</fieldset>;
  return <Page title={`What can ${person.name} do?`} lead="Each level adds to the one above it." back={{ to: homeOf(team.id), label: `Back to ${team.name}` }}>
    <form onSubmit={event => { event.preventDefault(); change({ action: 'change-team-member', team: team.id, member: person.id, level, canApprove: canApprove(level, approve), canManage: manage }, () => go(homeOf(team.id), `Saved. ${person.name} is now ${levelLabel(level).replace(':', ',')}.`)); }}>
      <div className="design-team-grid"><Card><fieldset className="design-team-levels"><legend>Level</legend>{group('reviewer')}{group('editor')}</fieldset><Switches {...{ level, approve, setApprove, manage, setManage }} owner={team.owner} /></Card>
        <div><Card title={`What ${person.name} sees in a review`}><ul className="design-team-buttons" aria-label={`Buttons ${person.name} sees`}>{buttonsFor(level, approve).map(name => <li key={name}>{name}</li>)}</ul><p role="status">{previewNote(level)}</p></Card>
          <Card title="Two locks, not one"><Points items={[<><strong>This level</strong> decides which buttons exist for {person.name} in EXP.</>, <><strong>GitHub or GitLab</strong> decides what’s allowed into the code.</>]} />
            <p>EXP can only make things stricter. It can’t stop someone working directly on GitHub or GitLab, so ask engineering to protect the main branch.</p><Engineering links={help.protect} where="For the second lock." lines={messages.protect} /></Card></div></div>
      <Problem error={error} />
      <div className="account-options"><button type="submit">{busy ? 'Saving…' : 'Save'}</button><Go to={homeOf(team.id)} className="design-team-button">Cancel</Go></div>
    </form>
  </Page>;
}

function Remove({ team: id, member }) {
  const { go } = useContext(Team), loaded = useLoaded({ action: 'design-team', team: id }), { busy, error, change } = useChange();
  if (!loaded.data) return <Waiting {...loaded} />;
  const { team } = loaded.data, person = team.members.find(item => item.id === member);
  if (!person?.editable) return <NoPerson team={team} />;
  return <Page title={`Remove ${person.name} from ${team.name}?`} lead={`${person.name} keeps their account and their own work. Only the team’s things stop.`} back={{ to: homeOf(id), label: `Back to ${team.name}` }}>
    <div className="design-team-grid"><Card title="Stops right away"><Points mark="–" items={[`${team.name}’s reviews, history and updates in EXP`, 'Sending changes to the team', `Their ${levelOf(person.level).seat} seat, which opens up for someone else`]} /></Card>
      <Card title={`Stays with ${person.name}`}><Points items={['Their free EXP account', 'Design files on their Mac, which still open, edit and export', 'Copies of components already in those files']} /></Card></div>
    <Card title="GitHub and GitLab are separate" className="design-team-important"><p>Removing {person.name} here doesn’t remove them from your library on GitHub or GitLab. If they shouldn’t see the code any more, take them off there too.</p>
      <Engineering links={help.access} where="Ready to paste into an email or chat." lines={messages.remove(person)} /></Card>
    <Problem error={error} />
    <div className="account-options"><button type="button" onClick={() => change({ action: 'remove-team-member', team: id, member }, () => go(homeOf(id), `${person.name} is no longer on ${team.name}.`))}>{busy ? 'Removing…' : `Remove ${person.name}`}</button>
      <Go to={homeOf(id)} className="design-team-button">Keep {person.name} on the team</Go></div>
  </Page>;
}

function Join({ invitation }) {
  const { go, onSignedOut } = useContext(Team), loaded = useLoaded({ action: 'team-invitation', invitation }), { busy, error, change } = useChange();
  async function signOut() { try { await accountRequest({ action: 'sign-out' }); } finally { onSignedOut(); } }
  if (loaded.error) return <Page title="We can’t open this invitation" lead={loaded.error} back={{ to: root, label: 'Your teams' }}><button type="button" onClick={signOut}>Sign in with another email</button></Page>;
  if (!loaded.data) return <Waiting {...loaded} />;
  const item = loaded.data.invitation;
  return <Page title={item.from ? `${item.from} invited you to ${item.team}` : `You’re invited to ${item.team}`} lead={`You’d join as ${levelLabel(item.level).replace(':', ',')}. ${levelOf(item.level).does}`} back={{ to: root, label: 'Your teams' }}>
    <div className="design-team-grid"><Card title="Join with the account you have"><p>There’s nothing to pay and no second account to make.</p><Problem error={error} />
      <div className="account-options"><button type="button" onClick={() => change({ action: 'accept-team-invitation', invitation }, reply => go(homeOf(reply.team), `You’re on ${item.team}.`))}>{busy ? 'Working…' : `Join ${item.team}`}</button>
        <button type="button" className="account-secondary" onClick={() => change({ action: 'decline-team-invitation', invitation }, () => go(root, `You said no to ${item.team}.`))}>No thanks</button></div></Card>
      <Card title="What changes for you"><Points items={[`You can see and take part in ${item.team}’s reviews.`, 'The team’s owner can see your name and email address. Teammates see your name.', 'Your files stay on your Mac. Nothing is shared until you send it.', 'If you leave, you keep your account and your files.']} /></Card></div>
  </Page>;
}

function Goodbye({ team: id, leaving }) {
  const { go } = useContext(Team), loaded = useLoaded({ action: 'design-team', team: id }), { busy, error, change } = useChange();
  const [typed, setTyped] = useState(''), input = useRef(null);
  useEffect(() => { if (error?.field === 'confirmation') input.current?.focus(); }, [error]);
  if (!loaded.data) return <Waiting {...loaded} />;
  const { team } = loaded.data, back = { to: homeOf(id), label: `Back to ${team.name}` };
  if (leaving === team.owner) return <Page title={leaving ? 'Owners close the team instead' : 'Only the owner can close this team'} back={back} />;
  if (leaving) return <Page title={`Leave ${team.name}?`} lead="You keep your account, your files and the component copies in them. You stop seeing the team’s reviews." back={back}>
    <p>To come back, you’d need a new invitation.</p><Problem error={error} />
    <div className="account-options"><button type="button" onClick={() => change({ action: 'leave-design-team', team: id }, () => go(root, `You left ${team.name}.`))}>{busy ? 'Leaving…' : `Leave ${team.name}`}</button><Go to={homeOf(id)} className="design-team-button">Stay on the team</Go></div></Page>;
  return <Page title={`Close ${team.name}?`} lead="This removes everyone from the team and cancels its invitations. It can’t be undone." back={back}>
    <Card title="What stays"><Points items={['Everyone keeps their account and their own files.', 'Your library stays on GitHub or GitLab. Nothing there changes.']} /></Card>
    <form className="account-card" onSubmit={event => { event.preventDefault(); change({ action: 'close-design-team', team: id, confirmation: typed }, () => go(root, `${team.name} is closed.`)); }}>
      <div className="design-team-field"><label htmlFor="team-close">Type CLOSE to confirm</label><input id="team-close" ref={input} required autoComplete="off" value={typed} onChange={event => setTyped(event.target.value)} aria-invalid={error?.field === 'confirmation' || undefined} aria-describedby="team-close-error" /></div>
      <Problem error={error} id="team-close-error" />
      <div className="account-options"><button type="submit">{busy ? 'Closing…' : `Close ${team.name}`}</button><Go to={homeOf(id)} className="design-team-button">Keep the team</Go></div></form>
  </Page>;
}
