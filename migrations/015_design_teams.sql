-- FEAT-086 design teams: membership only. Apply manually after 003, before ACCOUNT_TEAMS_ENABLED.
-- No payment, entitlement or repository access is created here. Unrelated to the
-- account-free research survey (exp_team_research) in 013/014.
BEGIN;
-- Limits and price are separate columns so each can change on its own. A team
-- can also have its own value for any of them (NULL means "use the plan's").
CREATE TABLE exp_design_team_plan (
  id text PRIMARY KEY CHECK (id ~ '^[a-z][a-z0-9-]{0,29}$'),
  name text NOT NULL,
  editor_limit integer NOT NULL CHECK (editor_limit > 0),
  reviewer_limit integer NOT NULL CHECK (reviewer_limit >= 0),
  yearly_price_cents integer NOT NULL CHECK (yearly_price_cents >= 0),
  position integer NOT NULL DEFAULT 0,
  offered boolean NOT NULL DEFAULT true
);
INSERT INTO exp_design_team_plan(id,name,editor_limit,reviewer_limit,yearly_price_cents,position) VALUES
  ('small','Small',5,10,94800,1), ('medium','Medium',15,25,238800,2);

CREATE TABLE exp_design_team (
  id uuid PRIMARY KEY,
  name text NOT NULL CHECK (length(trim(name)) BETWEEN 1 AND 60),
  -- RESTRICT: deleting an account must never silently remove a team others use.
  owner_id uuid NOT NULL REFERENCES exp_member_user(id) ON DELETE RESTRICT,
  plan_id text NOT NULL REFERENCES exp_design_team_plan(id),
  editor_limit integer CHECK (editor_limit > 0),
  reviewer_limit integer CHECK (reviewer_limit >= 0),
  yearly_price_cents integer CHECK (yearly_price_cents >= 0),
  paused_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX exp_design_team_owner_idx ON exp_design_team(owner_id);

CREATE TABLE exp_design_team_member (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  team_id uuid NOT NULL REFERENCES exp_design_team(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES exp_member_user(id) ON DELETE CASCADE,
  level text NOT NULL CHECK (level IN ('comment','approve','propose','publish','override')),
  can_approve boolean NOT NULL,
  can_manage boolean NOT NULL DEFAULT false,
  joined_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (team_id, user_id),
  CHECK (level <> 'comment' OR NOT can_approve),
  CHECK (level NOT IN ('approve','override') OR can_approve)
);
CREATE INDEX exp_design_team_member_user_idx ON exp_design_team_member(user_id);

-- No link secret: joining needs a signed-in account whose verified email matches.
CREATE TABLE exp_design_team_invitation (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  team_id uuid NOT NULL REFERENCES exp_design_team(id) ON DELETE CASCADE,
  email text NOT NULL CHECK (email = lower(email) AND length(email) <= 254),
  level text NOT NULL CHECK (level IN ('comment','approve','propose','publish','override')),
  can_approve boolean NOT NULL,
  can_manage boolean NOT NULL DEFAULT false,
  invited_by uuid REFERENCES exp_member_user(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  sent_at timestamptz,
  expires_at timestamptz NOT NULL,
  UNIQUE (team_id, email),
  CHECK (level <> 'comment' OR NOT can_approve),
  CHECK (level NOT IN ('approve','override') OR can_approve)
);
CREATE INDEX exp_design_team_invitation_email_idx ON exp_design_team_invitation(email);
CREATE INDEX exp_design_team_invitation_expiry_idx ON exp_design_team_invitation(expires_at);
CREATE INDEX exp_design_team_invitation_inviter_idx ON exp_design_team_invitation(invited_by);

CREATE TABLE exp_design_team_limit (
  user_id uuid PRIMARY KEY REFERENCES exp_member_user(id) ON DELETE CASCADE,
  window_start timestamptz NOT NULL,
  count integer NOT NULL CHECK (count > 0)
);
REVOKE ALL ON exp_design_team_plan, exp_design_team, exp_design_team_member,
  exp_design_team_invitation, exp_design_team_limit FROM PUBLIC;
COMMIT;
