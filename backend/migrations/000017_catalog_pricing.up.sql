-- 000017_catalog_pricing: completes the default catalogue and seeds the
-- pricing policy used to calculate client prices on the server.
--
-- Reference data only (no users or lawyers). Admins manage categories and
-- service templates through /api/v1/admin/categories and /admin/services.
-- Renames apply only while a row still has its original seeded name, so an
-- admin edit is never overwritten.

BEGIN;

-- Display names aligned with the product catalogue. Slugs stay stable.
UPDATE legal_categories c SET name = v.new_name
  FROM (VALUES
    ('property-real-estate', 'Property & Real Estate', 'Property Law'),
    ('civil-litigation',     'Civil Litigation',       'Civil Law'),
    ('corporate-business',   'Corporate & Business',   'Corporate Law'),
    ('employment-labour',    'Employment & Labour',    'Employment Law'),
    ('consumer-protection',  'Consumer Protection',    'Consumer Law'),
    ('taxation',             'Taxation',               'Tax Law')
  ) AS v(slug, old_name, new_name)
 WHERE c.slug = v.slug AND c.name = v.old_name;

INSERT INTO legal_categories (slug, name, description, sort_order) VALUES
    ('documentation', 'Documentation', 'Drafting and review of agreements, affidavits, notices and other legal documents.', 130),
    ('immigration',   'Immigration',   'Visas, OCI and passport matters, and overseas residency questions.',                 140),
    ('other',         'Other',         'Legal questions that do not fit another category.',                                  1000)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO legal_services (category_id, slug, name, description, allowed_modes, allowed_durations,
                            min_price_amount, max_price_amount, sort_order)
SELECT cat.id, s.slug, s.name, s.description, s.modes::text[], s.durations::smallint[], s.min_price, s.max_price, s.sort_order
  FROM (VALUES
    ('documentation', 'document-drafting-consultation', 'Document drafting consultation', 'Drafting or review of an agreement, affidavit, notice or other document.', '{VIDEO,AUDIO,CHAT,IN_PERSON}', '{30,45,60,90}', 49900, 5000000, 10),
    ('immigration',   'immigration-consultation',       'Immigration consultation',       'Advice on visas, OCI, passports and residency.',                            '{VIDEO,AUDIO,CHAT}',           '{15,30,45,60}', 29900, 2500000, 10),
    ('other',         'general-legal-consultation',     'General legal consultation',     'A first consultation on any legal question.',                               '{VIDEO,AUDIO,CHAT,IN_PERSON}', '{15,30,45,60}', 29900, 2500000, 10)
  ) AS s(category_slug, slug, name, description, modes, durations, min_price, max_price, sort_order)
  JOIN legal_categories cat ON cat.slug = s.category_slug
ON CONFLICT (slug) DO NOTHING;

-- Pricing policy (basis points). PLACEHOLDERS pending decision D-03:
--   commission on the consultation fee (kept by the platform),
--   client convenience fee on top of the consultation fee (0 = none),
--   GST charged on the convenience fee.
INSERT INTO platform_settings (key, value, description, is_financial) VALUES
    ('pricing.commission_rate_bps', '1500', 'Platform commission on the consultation fee, in basis points.', true),
    ('pricing.client_fee_rate_bps', '0',    'Client convenience fee on the consultation fee, in basis points.', true),
    ('pricing.tax_rate_bps',        '1800', 'GST on the client convenience fee, in basis points.', true)
ON CONFLICT (key) DO NOTHING;

COMMIT;
