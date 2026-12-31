// Words and rules shared by the team screens. The server enforces the same rules.
export const levels = [
  { id: 'comment', name: 'Comment only', seat: 'reviewer', does: 'Reads reviews and comments on them. Nothing else.', need: 'Read on GitHub, or Reporter on GitLab.' },
  { id: 'approve', name: 'Approve', seat: 'reviewer', does: 'Approves or declines other people’s changes.', need: 'Write on GitHub, or Developer on GitLab.' },
  { id: 'propose', name: 'Propose', seat: 'editor', does: 'Suggests changes and answers requests.', need: 'Write on GitHub, or Developer on GitLab.' },
  { id: 'publish', name: 'Publish', seat: 'editor', does: 'Sends approved changes to the code.', need: 'Write on GitHub, or Developer on GitLab. They also need to be allowed to merge into the main branch.' },
  { id: 'override', name: 'Override', seat: 'editor', does: 'Skips, closes or reopens a stuck review, with a reason.', need: 'Maintain on GitHub, or Maintainer on GitLab.' }
];
export const levelOf = id => levels.find(level => level.id === id);
export const levelLabel = id => `${levelOf(id).seat === 'editor' ? 'Editor' : 'Reviewer'}: ${levelOf(id).name}`;
export const hasApprovalChoice = id => id === 'propose' || id === 'publish';
export const canApprove = (id, choice) => ['approve', 'override'].includes(id) || (hasApprovalChoice(id) && choice);

export function buttonsFor(id, choice) {
  const order = ['comment', 'approve', 'propose', 'publish', 'override'];
  return ['Comment', 'Approve', 'Request a change', 'Publish', 'Override…'].slice(0, order.indexOf(id) + 1)
    .filter(name => name !== 'Approve' || canApprove(id, choice));
}
export function previewNote(id) {
  if (id === 'override') return 'Every override needs a reason, and nobody can override their own work.';
  if (id === 'publish') return 'Publish works only once a change has its approvals.';
  return 'There’s no Publish button at this level, not even a dimmed one.';
}
export const dollars = cents => new Intl.NumberFormat('en-US', { style: 'currency', currency: 'USD', maximumFractionDigits: cents % 100 ? 2 : 0 }).format(cents / 100);
export const emailsFrom = text => [...new Set(text.split(/[\s,;]+/).map(value => value.trim()).filter(Boolean))];

const safe = 'What EXP does: it makes branches that start with exp-review/, and opens, comments on, approves and merges pull or merge requests as the person signed in. It never skips your rules.';
const repository = 'Repository: [paste the link, or ask engineering which one]';
export const messages = {
  connect: ['Hi! Our design team uses EXP to review design system changes. Could you help us connect it?', '1. Which GitHub or GitLab repository holds our design system? Please send the link.', '2. Who can give our designers access to it?',
    '3. On GitHub, please allow the app “EXP Design for Mac” for that repository. An organization owner may need to do this.', '4. Please protect the main branch, so nothing goes in without an approved request.', safe],
  access: (emails, level) => [`Hi! Could you give ${emails.length > 1 ? 'these people' : 'this person'} access to our design system’s code? They’ll work on it through EXP, our design tool.`,
    `${emails.length > 1 ? 'People' : 'Person'}: ${emails.join(', ') || '[email address]'}`, 'GitHub or GitLab username: [ask them]', repository, `Access needed: ${levelOf(level).need}`,
    'Please also check that the main branch is protected, so nothing goes in without an approved request.', safe],
  protect: ['Hi! Our design team sends design system changes through EXP. Could you protect the main branch of our design system repository?', 'Please turn on: changes only through a pull or merge request, with at least one approval.', 'If you can: limit who is allowed to merge.', safe],
  remove: person => [`Hi! ${person.name} is no longer on our design team. Could you remove their access to our design system’s code?`, `Person: ${person.email}`, 'GitHub or GitLab username: [add it if you know it]', repository,
    'Please also check for access that comes through a team or group. Removing them in EXP doesn’t change GitHub or GitLab.']
};
export const help = {
  access: [['How access works on GitHub', 'https://docs.github.com/en/organizations/managing-user-access-to-your-organizations-repositories/managing-repository-roles/repository-roles-for-an-organization'], ['How access works on GitLab', 'https://docs.gitlab.com/user/project/members/']],
  protect: [['Protect a branch on GitHub', 'https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/managing-a-branch-protection-rule'], ['Protect a branch on GitLab', 'https://docs.gitlab.com/user/project/repository/branches/protected/']]
};
