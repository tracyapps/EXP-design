-- Operator only, after 015. Plans are read-only to the website, and a team's own
-- limits, price and paused state can only be changed by the operator.
GRANT SELECT ON exp_design_team_plan TO exp_account_app;
GRANT SELECT, DELETE ON exp_design_team TO exp_account_app;
GRANT INSERT (id, name, owner_id, plan_id) ON exp_design_team TO exp_account_app;
-- Row locking (SELECT ... FOR UPDATE) needs UPDATE on at least one column.
GRANT UPDATE (name) ON exp_design_team TO exp_account_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON exp_design_team_member,
  exp_design_team_invitation, exp_design_team_limit TO exp_account_app;
