-- 000014_seed_permissions: staff permissions and the default role → permission
-- matrix (docs/SECURITY.md §3.1). Reference data; idempotent.
-- CLIENT and LAWYER have no staff permissions: their access is decided by
-- role checks plus resource ownership in the service layer.

BEGIN;

INSERT INTO permissions (code, description) VALUES
    ('dashboard.read',            'View the admin dashboard'),
    ('user.read',                 'View users'),
    ('user.manage',               'Suspend, reinstate and process deletion of users'),
    ('lawyer.read',               'View lawyer profiles'),
    ('lawyer.manage',             'Suspend, reinstate and feature lawyers'),
    ('lawyer.verify',             'Review and decide lawyer verifications'),
    ('catalog.manage',            'Manage legal categories and service templates'),
    ('booking.read',              'View bookings'),
    ('booking.manage',            'Cancel bookings and resolve disputes'),
    ('payment.read',              'View payments and provider events'),
    ('payment.manage',            'Reconcile payments'),
    ('refund.read',               'View refunds'),
    ('refund.create',             'Create refunds up to the configured threshold'),
    ('refund.create.unlimited',   'Create refunds above the threshold'),
    ('payout.read',               'View payouts'),
    ('payout.manage',             'Create, approve and settle payout batches'),
    ('review.moderate',           'Hide, restore and dismiss reports on reviews'),
    ('document.read_private',     'Access private documents (reason required, audited)'),
    ('conversation.read_private', 'Read booking conversations (reason required, audited)'),
    ('notification.manage',       'Manage notification templates'),
    ('support.read',              'View support tickets'),
    ('support.manage',            'Reply to and manage support tickets'),
    ('report.read',               'View and export reports'),
    ('settings.read',             'View platform settings'),
    ('settings.update',           'Change non-financial platform settings'),
    ('settings.financial.update', 'Change financial platform settings'),
    ('audit_log.read',            'View audit logs'),
    ('admin_user.manage',         'Invite, change and deactivate staff accounts'),
    ('role.manage',               'Manage staff roles and permissions')
ON CONFLICT (code) DO NOTHING;

-- SUPER_ADMIN: everything.
INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id FROM roles r CROSS JOIN permissions p
 WHERE r.code = 'SUPER_ADMIN'
ON CONFLICT DO NOTHING;

-- ADMIN: everything except unlimited refunds, payout management, financial
-- settings and staff/role administration.
INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id FROM roles r CROSS JOIN permissions p
 WHERE r.code = 'ADMIN'
   AND p.code NOT IN ('refund.create.unlimited', 'payout.manage', 'settings.financial.update',
                      'admin_user.manage', 'role.manage')
ON CONFLICT DO NOTHING;

-- SUPPORT: read-only operations plus support tickets and review moderation.
INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id FROM roles r JOIN permissions p ON p.code IN (
        'dashboard.read', 'user.read', 'lawyer.read', 'booking.read', 'payment.read', 'refund.read',
        'review.moderate', 'support.read', 'support.manage')
 WHERE r.code = 'SUPPORT'
ON CONFLICT DO NOTHING;

COMMIT;
