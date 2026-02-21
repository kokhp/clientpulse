-- ClientPulse: Product-specific tables

-- Clients
CREATE TABLE IF NOT EXISTS clients (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  email TEXT,
  company TEXT,
  phone TEXT,
  notes TEXT,
  default_silence_days INTEGER DEFAULT 3,
  created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
  updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

CREATE INDEX idx_clients_user_id ON clients(user_id);
CREATE TRIGGER clients_updated_at BEFORE UPDATE ON clients
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- Projects
CREATE TABLE IF NOT EXISTS projects (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  client_id UUID NOT NULL REFERENCES clients(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  description TEXT,
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'waiting', 'paused', 'at_risk', 'completed')),
  budget DECIMAL(12, 2),
  currency TEXT DEFAULT 'USD',
  deadline TIMESTAMPTZ,
  last_client_response_at TIMESTAMPTZ,
  silence_threshold_warning INTEGER DEFAULT 3,
  silence_threshold_danger INTEGER DEFAULT 7,
  silence_threshold_critical INTEGER DEFAULT 14,
  health_score INTEGER DEFAULT 100 CHECK (health_score >= 0 AND health_score <= 100),
  created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
  updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

CREATE INDEX idx_projects_user_id ON projects(user_id);
CREATE INDEX idx_projects_client_id ON projects(client_id);
CREATE INDEX idx_projects_status ON projects(user_id, status);
CREATE TRIGGER projects_updated_at BEFORE UPDATE ON projects
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- Timeline entries (communication log)
CREATE TABLE IF NOT EXISTS timeline_entries (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  entry_type TEXT NOT NULL CHECK (entry_type IN ('message_sent', 'message_received', 'deliverable_submitted', 'deliverable_acknowledged', 'note', 'status_change', 'nudge_sent', 'alert_triggered', 'scope_change', 'milestone_update', 'invoice_update', 'payment_received')),
  title TEXT NOT NULL,
  description TEXT,
  metadata JSONB DEFAULT '{}',
  created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

CREATE INDEX idx_timeline_project_id ON timeline_entries(project_id);
CREATE INDEX idx_timeline_created_at ON timeline_entries(project_id, created_at DESC);

-- Deliverables
CREATE TABLE IF NOT EXISTS deliverables (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  description TEXT,
  file_name TEXT,
  file_size INTEGER,
  file_hash TEXT,
  receipt_token TEXT UNIQUE DEFAULT encode(gen_random_bytes(32), 'hex'),
  delivered_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
  acknowledged_at TIMESTAMPTZ,
  acknowledged_by_name TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

CREATE INDEX idx_deliverables_project_id ON deliverables(project_id);
CREATE INDEX idx_deliverables_receipt_token ON deliverables(receipt_token);

-- Ghost alerts
CREATE TABLE IF NOT EXISTS ghost_alerts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  alert_level TEXT NOT NULL CHECK (alert_level IN ('warning', 'danger', 'critical')),
  days_silent INTEGER NOT NULL,
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'snoozed', 'dismissed', 'resolved')),
  snoozed_until TIMESTAMPTZ,
  dismissed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

CREATE INDEX idx_ghost_alerts_project_id ON ghost_alerts(project_id);
CREATE INDEX idx_ghost_alerts_user_status ON ghost_alerts(user_id, status);

-- Nudge templates
CREATE TABLE IF NOT EXISTS nudge_templates (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES users(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  subject TEXT NOT NULL,
  body TEXT NOT NULL,
  alert_level TEXT NOT NULL CHECK (alert_level IN ('warning', 'danger', 'critical')),
  is_default BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
  updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

CREATE INDEX idx_nudge_templates_user_id ON nudge_templates(user_id);
CREATE TRIGGER nudge_templates_updated_at BEFORE UPDATE ON nudge_templates
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- Contract clauses
CREATE TABLE IF NOT EXISTS contract_clauses (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES users(id) ON DELETE CASCADE,
  category TEXT NOT NULL CHECK (category IN ('pause', 'kill_fee', 'scope_freeze', 'payment_on_silence', 'communication_sla')),
  title TEXT NOT NULL,
  clause_text TEXT NOT NULL,
  explanation TEXT NOT NULL,
  variables JSONB DEFAULT '[]',
  is_system BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
  updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

CREATE INDEX idx_contract_clauses_category ON contract_clauses(category);
CREATE INDEX idx_contract_clauses_user_id ON contract_clauses(user_id);
CREATE TRIGGER contract_clauses_updated_at BEFORE UPDATE ON contract_clauses
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- Milestones
CREATE TABLE IF NOT EXISTS milestones (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  description TEXT,
  amount DECIMAL(12, 2),
  due_date TIMESTAMPTZ,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'in_progress', 'completed', 'cancelled')),
  completed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
  updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

CREATE INDEX idx_milestones_project_id ON milestones(project_id);
CREATE TRIGGER milestones_updated_at BEFORE UPDATE ON milestones
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- Invoices
CREATE TABLE IF NOT EXISTS invoices (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
  milestone_id UUID REFERENCES milestones(id) ON DELETE SET NULL,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  invoice_number TEXT NOT NULL,
  amount DECIMAL(12, 2) NOT NULL,
  currency TEXT DEFAULT 'USD',
  status TEXT NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'sent', 'viewed', 'paid', 'overdue')),
  due_date TIMESTAMPTZ,
  sent_at TIMESTAMPTZ,
  paid_at TIMESTAMPTZ,
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
  updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

CREATE INDEX idx_invoices_project_id ON invoices(project_id);
CREATE INDEX idx_invoices_user_status ON invoices(user_id, status);
CREATE TRIGGER invoices_updated_at BEFORE UPDATE ON invoices
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- Project parties (multi-party chain)
CREATE TABLE IF NOT EXISTS project_parties (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  role TEXT NOT NULL,
  email TEXT,
  phone TEXT,
  position_in_chain INTEGER NOT NULL DEFAULT 0,
  last_response_at TIMESTAMPTZ,
  health_score INTEGER DEFAULT 100 CHECK (health_score >= 0 AND health_score <= 100),
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
  updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

CREATE INDEX idx_project_parties_project_id ON project_parties(project_id);
CREATE TRIGGER project_parties_updated_at BEFORE UPDATE ON project_parties
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- Scope items
CREATE TABLE IF NOT EXISTS scope_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id UUID NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  description TEXT,
  original_description TEXT,
  requested_by TEXT,
  version INTEGER DEFAULT 1,
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'modified', 'removed')),
  changed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
  updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

CREATE INDEX idx_scope_items_project_id ON scope_items(project_id);
CREATE TRIGGER scope_items_updated_at BEFORE UPDATE ON scope_items
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- In-app notifications
CREATE TABLE IF NOT EXISTS notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  project_id UUID REFERENCES projects(id) ON DELETE CASCADE,
  type TEXT NOT NULL,
  title TEXT NOT NULL,
  message TEXT,
  read_at TIMESTAMPTZ,
  action_url TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

CREATE INDEX idx_notifications_user_id ON notifications(user_id, read_at);
CREATE INDEX idx_notifications_created_at ON notifications(user_id, created_at DESC);

-- Seed system contract clauses
INSERT INTO contract_clauses (category, title, clause_text, explanation, variables, is_system) VALUES
('pause', 'Project Pause Clause', 'If Client fails to respond to any communication from Contractor within {{silence_days}} business days, the project shall be considered paused. During a pause, Contractor reserves the right to reallocate resources to other projects. Resumption of work after a pause is subject to Contractor''s availability and may require a rescheduling fee of {{reschedule_fee}}.', 'Protects you when clients go silent by formally defining inactivity as a pause, allowing you to take other work without breach of contract.', '[{"name": "silence_days", "label": "Days before auto-pause", "default": "7"}, {"name": "reschedule_fee", "label": "Rescheduling fee", "default": "$250"}]', true),
('pause', 'Maximum Pause Duration', 'Any project pause exceeding {{max_pause_days}} calendar days shall be treated as a project cancellation, triggering the kill fee provisions outlined in this agreement. Client may avoid cancellation by providing written confirmation of intent to resume within the pause period.', 'Prevents indefinite limbo by setting a hard deadline on pauses. If they don''t come back, the project auto-cancels with your kill fee.', '[{"name": "max_pause_days", "label": "Max pause duration (days)", "default": "30"}]', true),
('kill_fee', 'Kill Fee on Cancellation', 'In the event of project cancellation by Client after work has commenced, Client shall pay a kill fee equal to {{kill_fee_percent}}% of the total project value, or the value of all completed work, whichever is greater. Kill fee is due within {{payment_days}} days of cancellation notice.', 'Ensures you get paid for work done and opportunity cost when a client pulls the plug mid-project.', '[{"name": "kill_fee_percent", "label": "Kill fee percentage", "default": "25"}, {"name": "payment_days", "label": "Payment due (days)", "default": "14"}]', true),
('kill_fee', 'Abandonment Kill Fee', 'If Client becomes unreachable for {{abandonment_days}} consecutive calendar days despite documented contact attempts by Contractor, the project shall be deemed abandoned. Upon abandonment, the full remaining project balance becomes immediately due as a kill fee.', 'The nuclear option for ghosting clients. If they truly disappear, you''re owed the full remaining balance.', '[{"name": "abandonment_days", "label": "Days until abandonment", "default": "45"}]', true),
('scope_freeze', 'Scope Freeze Clause', 'The project scope is defined in the attached scope document. Any additions, modifications, or expansions to the scope require a signed Change Order specifying the additional cost and timeline impact. Work on scope changes will not begin until the Change Order is approved and any additional deposit of {{change_deposit_percent}}% is received.', 'Prevents scope creep by requiring formal sign-off and additional payment before any new work begins.', '[{"name": "change_deposit_percent", "label": "Change order deposit %", "default": "50"}]', true),
('scope_freeze', 'Scope Revision Limit', 'This agreement includes up to {{revision_rounds}} rounds of revisions per deliverable. Additional revision rounds will be billed at {{hourly_rate}} per hour. A revision is defined as a set of changes submitted within a single communication.', 'Caps free revisions to prevent endless tweaking. Clear definition of what counts as one revision.', '[{"name": "revision_rounds", "label": "Included revision rounds", "default": "2"}, {"name": "hourly_rate", "label": "Hourly rate for extra revisions", "default": "$150"}]', true),
('payment_on_silence', 'Payment Acceleration on Silence', 'If Client fails to respond to Contractor communications for {{silence_days}} consecutive business days while an invoice is outstanding, all outstanding invoices shall become immediately due and payable, regardless of original payment terms.', 'If a client ghosts while owing you money, all their invoices become due immediately instead of waiting for net-30 or whatever terms you agreed to.', '[{"name": "silence_days", "label": "Silence days to trigger", "default": "10"}]', true),
('payment_on_silence', 'Retainer Forfeiture', 'Monthly retainer payments are non-refundable once the billing period has begun. If Client fails to utilize retainer hours or respond to scheduling attempts within the billing period, the retainer is considered earned and no credits or rollovers shall apply.', 'Protects retainer income when clients pay but then go silent and don''t use their hours.', '[]', true),
('communication_sla', 'Response Time SLA', 'Both parties agree to respond to project-related communications within {{response_hours}} business hours. Repeated failure to meet this SLA ({{violation_count}} or more violations) constitutes a material breach and may trigger the pause or cancellation provisions of this agreement.', 'Sets mutual expectations for response times and creates consequences for chronic non-responsiveness.', '[{"name": "response_hours", "label": "Max response time (hours)", "default": "48"}, {"name": "violation_count", "label": "Violations before breach", "default": "3"}]', true),
('communication_sla', 'Designated Communication Channels', 'All project communications shall be conducted via {{channels}}. Communications sent through other channels are not guaranteed to be received and shall not count toward response time obligations. Client agrees to monitor designated channels during business hours.', 'Keeps communication in trackable channels so nothing gets lost in DMs, texts, or hallway conversations.', '[{"name": "channels", "label": "Approved channels", "default": "email and project management tool"}]', true),
('communication_sla', 'Weekly Status Update Requirement', 'Client shall provide a brief written status update or acknowledgment at least once every {{update_frequency}} business days during active project phases. Failure to provide updates shall be treated as per the Project Pause Clause.', 'Requires regular check-ins from the client, tying silence directly to the pause clause consequences.', '[{"name": "update_frequency", "label": "Update frequency (days)", "default": "5"}]', true),
('pause', 'Pause Day-Rate Reservation Fee', 'During any project pause, Client shall pay a reservation fee of {{daily_rate}} per business day to retain Contractor''s availability. If Client declines the reservation fee, Contractor may accept other engagements and resume timing is subject to availability.', 'Charges clients for keeping you on hold. Either they pay to reserve your time or accept you might not be available when they come back.', '[{"name": "daily_rate", "label": "Daily reservation rate", "default": "$100"}]', true);

-- Seed default nudge templates
INSERT INTO nudge_templates (name, subject, body, alert_level, is_default) VALUES
('Gentle Check-In (3 days)', 'Quick check-in on {{project_name}}', 'Hi {{client_name}},\n\nJust wanted to touch base on {{project_name}}. I submitted {{last_deliverable}} {{days_waiting}} days ago and wanted to make sure you had a chance to review it.\n\nNo rush — just want to make sure we stay on track. Let me know if you have any questions or feedback!\n\nBest,\n{{my_name}}', 'warning', true),
('Follow-Up (7 days)', 'Following up on {{project_name}}', 'Hi {{client_name}},\n\nI hope all is well! I wanted to follow up on {{project_name}} — it''s been {{days_waiting}} days since my last message and I want to make sure nothing has fallen through the cracks.\n\nCould you let me know the status on your end? If priorities have shifted, I completely understand — I just need to plan my schedule accordingly.\n\nThanks,\n{{my_name}}', 'danger', true),
('Urgent Status Request (14 days)', 'Urgent: {{project_name}} status needed', 'Hi {{client_name}},\n\nI''m reaching out regarding {{project_name}}. It has been {{days_waiting}} days since our last communication, and I need to understand the current status of this project.\n\nPer our agreement, extended periods without communication may affect the project timeline and terms. I''d appreciate a brief response at your earliest convenience so we can determine next steps together.\n\nPlease let me know how you''d like to proceed.\n\nRegards,\n{{my_name}}', 'critical', true);