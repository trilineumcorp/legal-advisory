BEGIN;

DELETE FROM platform_settings
 WHERE key IN ('pricing.commission_rate_bps', 'pricing.client_fee_rate_bps', 'pricing.tax_rate_bps');

-- Templates and categories are removed only while nothing references them.
DELETE FROM legal_services s
 WHERE s.slug IN ('document-drafting-consultation', 'immigration-consultation', 'general-legal-consultation')
   AND NOT EXISTS (SELECT 1 FROM lawyer_services ls WHERE ls.legal_service_id = s.id);

DELETE FROM legal_categories c
 WHERE c.slug IN ('documentation', 'immigration', 'other')
   AND NOT EXISTS (SELECT 1 FROM legal_services s WHERE s.category_id = c.id)
   AND NOT EXISTS (SELECT 1 FROM legal_categories ch WHERE ch.parent_id = c.id)
   AND NOT EXISTS (SELECT 1 FROM lawyer_practice_areas pa WHERE pa.category_id = c.id);

UPDATE legal_categories c SET name = v.old_name
  FROM (VALUES
    ('property-real-estate', 'Property & Real Estate', 'Property Law'),
    ('civil-litigation',     'Civil Litigation',       'Civil Law'),
    ('corporate-business',   'Corporate & Business',   'Corporate Law'),
    ('employment-labour',    'Employment & Labour',    'Employment Law'),
    ('consumer-protection',  'Consumer Protection',    'Consumer Law'),
    ('taxation',             'Taxation',               'Tax Law')
  ) AS v(slug, old_name, new_name)
 WHERE c.slug = v.slug AND c.name = v.new_name;

COMMIT;
