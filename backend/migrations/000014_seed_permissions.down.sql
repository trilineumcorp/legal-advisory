BEGIN;
-- role_permissions rows are removed by ON DELETE CASCADE.
DELETE FROM permissions WHERE code IN (
    'dashboard.read', 'user.read', 'user.manage', 'lawyer.read', 'lawyer.manage', 'lawyer.verify',
    'catalog.manage', 'booking.read', 'booking.manage', 'payment.read', 'payment.manage',
    'refund.read', 'refund.create', 'refund.create.unlimited', 'payout.read', 'payout.manage',
    'review.moderate', 'document.read_private', 'conversation.read_private', 'notification.manage',
    'support.read', 'support.manage', 'report.read', 'settings.read', 'settings.update',
    'settings.financial.update', 'audit_log.read', 'admin_user.manage', 'role.manage');
COMMIT;
