-- 000013_seed_reference_data: roles, legal categories and service templates.
--
-- This is production reference data, not sample data. No users, lawyers or
-- other personal data are seeded. Inserts are idempotent (ON CONFLICT DO
-- NOTHING) so that admin edits made later are never overwritten.
--
-- Service price bounds are in paise and are PLACEHOLDERS pending the pricing
-- decision (README, decision D-03). Admins can change them in the console.

BEGIN;

-- ---------------------------------------------------------------------------
-- Roles
-- ---------------------------------------------------------------------------
INSERT INTO roles (code, name, description, is_system, is_staff) VALUES
    ('CLIENT',      'Client',      'Person seeking legal advice through the mobile app.',                  true, false),
    ('LAWYER',      'Lawyer',      'Advocate offering consultations through the mobile app.',              true, false),
    ('SUPPORT',     'Support',     'Handles support tickets; read-only access to bookings and payments.',   true, true),
    ('ADMIN',       'Admin',       'Operates the platform: verification, catalogue, moderation, refunds.',  true, true),
    ('SUPER_ADMIN', 'Super admin', 'Full access, including staff management and financial settings.',      true, true)
ON CONFLICT (code) DO NOTHING;

-- ---------------------------------------------------------------------------
-- Legal categories (two levels)
-- ---------------------------------------------------------------------------
INSERT INTO legal_categories (slug, name, description, sort_order) VALUES
    ('family-law',            'Family Law',                 'Marriage, divorce, child custody, maintenance and domestic disputes.',               10),
    ('criminal-law',          'Criminal Law',               'Bail, FIRs, criminal complaints and defence.',                                       20),
    ('property-real-estate',  'Property & Real Estate',     'Property disputes, title checks, tenancy and builder disputes.',                    30),
    ('civil-litigation',      'Civil Litigation',           'Civil suits, recovery of money and injunctions.',                                    40),
    ('corporate-business',    'Corporate & Business',       'Company formation, contracts, compliance and startup advice.',                       50),
    ('employment-labour',     'Employment & Labour',        'Termination, workplace harassment, salary and labour disputes.',                     60),
    ('consumer-protection',   'Consumer Protection',        'Consumer complaints against goods, services and insurers.',                          70),
    ('taxation',              'Taxation',                   'Income tax and GST notices, filings and disputes.',                                  80),
    ('intellectual-property', 'Intellectual Property',      'Trademarks, copyright and patents.',                                                 90),
    ('cyber-law',             'Cyber Law',                  'Online fraud, cyber harassment, defamation and data privacy.',                       100),
    ('banking-finance',       'Banking & Finance',          'Loan disputes, debt recovery and SARFAESI proceedings.',                            110),
    ('wills-succession',      'Wills, Trusts & Succession', 'Wills, inheritance, succession certificates and family trusts.',                     120)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO legal_categories (parent_id, slug, name, description, sort_order)
SELECT p.id, c.slug, c.name, c.description, c.sort_order
  FROM (VALUES
    ('family-law',            'divorce',                    'Divorce',                          'Mutual consent and contested divorce.',                     10),
    ('family-law',            'child-custody',              'Child Custody',                    'Custody, guardianship and visitation rights.',              20),
    ('family-law',            'maintenance-alimony',        'Maintenance & Alimony',            'Maintenance claims for spouses, children and parents.',     30),
    ('family-law',            'domestic-violence',          'Domestic Violence',                'Protection orders and complaints under the DV Act.',        40),
    ('family-law',            'marriage-registration',      'Marriage Registration',            'Marriage registration and related formalities.',            50),
    ('criminal-law',          'bail',                       'Bail',                             'Regular and anticipatory bail.',                            10),
    ('criminal-law',          'fir-police-complaints',      'FIR & Police Complaints',          'Filing FIRs, complaints and quashing petitions.',           20),
    ('criminal-law',          'cheque-bounce',              'Cheque Bounce',                    'Cases under Section 138 of the Negotiable Instruments Act.',30),
    ('criminal-law',          'criminal-defence',           'Criminal Defence',                 'Defence in criminal trials and appeals.',                   40),
    ('property-real-estate',  'property-disputes',          'Property Disputes',                'Partition, possession and ownership disputes.',             10),
    ('property-real-estate',  'title-verification',         'Title Verification',               'Due diligence and title search before buying property.',    20),
    ('property-real-estate',  'landlord-tenant',            'Landlord & Tenant',                'Rent agreements, eviction and rent disputes.',              30),
    ('property-real-estate',  'rera-builder-disputes',      'RERA & Builder Disputes',          'Delayed possession and builder complaints under RERA.',     40),
    ('civil-litigation',      'money-recovery',             'Money Recovery',                   'Recovery suits and summary suits.',                         10),
    ('civil-litigation',      'civil-suits-injunctions',    'Civil Suits & Injunctions',        'Injunctions, declarations and other civil suits.',          20),
    ('corporate-business',    'company-formation',          'Company Formation',                'Incorporation of companies, LLPs and partnerships.',        10),
    ('corporate-business',    'contracts-agreements',       'Contracts & Agreements',           'Drafting and review of commercial contracts.',              20),
    ('corporate-business',    'startup-advisory',           'Startup Advisory',                 'Founder agreements, ESOPs and fundraising documents.',      30),
    ('corporate-business',    'business-compliance',        'Business Compliance',              'Corporate, regulatory and licensing compliance.',           40),
    ('employment-labour',     'wrongful-termination',       'Wrongful Termination',             'Illegal termination and settlement negotiations.',          10),
    ('employment-labour',     'workplace-harassment-posh',  'Workplace Harassment (POSH)',      'Sexual harassment complaints under the POSH Act.',          20),
    ('employment-labour',     'salary-dues',                'Salary & Dues',                    'Unpaid salary, gratuity and provident fund.',               30),
    ('consumer-protection',   'consumer-complaints',        'Consumer Complaints',              'Complaints before consumer commissions.',                   10),
    ('consumer-protection',   'insurance-claims',           'Insurance Claims',                 'Rejected or delayed insurance claims.',                     20),
    ('taxation',              'income-tax',                 'Income Tax',                       'Income tax notices, assessments and appeals.',              10),
    ('taxation',              'gst',                        'GST',                              'GST registration, notices and disputes.',                   20),
    ('intellectual-property', 'trademarks',                 'Trademarks',                       'Trademark search, registration and opposition.',            10),
    ('intellectual-property', 'copyright',                  'Copyright',                        'Copyright registration, licensing and infringement.',       20),
    ('intellectual-property', 'patents',                    'Patents',                          'Patentability, filing and prosecution.',                    30),
    ('cyber-law',             'cyber-fraud',                'Cyber Fraud',                      'Online financial fraud and cyber crime complaints.',        10),
    ('cyber-law',             'online-harassment-defamation','Online Harassment & Defamation',  'Online harassment, defamation and content takedown.',       20),
    ('cyber-law',             'data-privacy',               'Data Privacy',                     'Data protection compliance and privacy breaches.',          30),
    ('banking-finance',       'loan-disputes',              'Loan Disputes',                    'Disputes with banks and lenders over loans.',               10),
    ('banking-finance',       'debt-recovery-sarfaesi',     'Debt Recovery & SARFAESI',         'DRT proceedings and SARFAESI notices.',                     20),
    ('wills-succession',      'will-drafting',              'Will Drafting',                    'Drafting and registering wills.',                           10),
    ('wills-succession',      'succession-inheritance',     'Succession & Inheritance',         'Succession certificates, probate and inheritance.',         20)
  ) AS c(parent_slug, slug, name, description, sort_order)
  JOIN legal_categories p ON p.slug = c.parent_slug
ON CONFLICT (slug) DO NOTHING;

-- ---------------------------------------------------------------------------
-- Service templates (price bounds in paise; placeholders, see header)
--   general consultation: ₹299 – ₹25,000
--   document review:      ₹499 – ₹50,000
-- ---------------------------------------------------------------------------
INSERT INTO legal_services (category_id, slug, name, description, allowed_modes, allowed_durations,
                            min_price_amount, max_price_amount, sort_order)
SELECT cat.id, s.slug, s.name, s.description, s.modes::text[], s.durations::smallint[], s.min_price, s.max_price, s.sort_order
  FROM (VALUES
    ('family-law',            'family-law-consultation',        'Family law consultation',          'Advice on marriage, divorce, custody or maintenance.',            '{VIDEO,AUDIO,CHAT,IN_PERSON}', '{15,30,45,60}', 29900, 2500000, 10),
    ('divorce',               'divorce-consultation',           'Divorce consultation',             'Options, process and timelines for mutual or contested divorce.', '{VIDEO,AUDIO,IN_PERSON}',      '{30,45,60}',    29900, 2500000, 10),
    ('child-custody',         'child-custody-consultation',     'Child custody consultation',       'Custody, guardianship and visitation questions.',                 '{VIDEO,AUDIO,IN_PERSON}',      '{30,45,60}',    29900, 2500000, 10),
    ('criminal-law',          'criminal-law-consultation',      'Criminal law consultation',        'Advice on criminal complaints, FIRs and proceedings.',            '{VIDEO,AUDIO,CHAT,IN_PERSON}', '{15,30,45,60}', 29900, 2500000, 20),
    ('bail',                  'bail-consultation',              'Bail consultation',                'Eligibility and process for regular or anticipatory bail.',       '{VIDEO,AUDIO,IN_PERSON}',      '{15,30,45,60}', 29900, 2500000, 10),
    ('property-real-estate',  'property-law-consultation',      'Property law consultation',        'Advice on property disputes, tenancy and purchases.',             '{VIDEO,AUDIO,CHAT,IN_PERSON}', '{15,30,45,60}', 29900, 2500000, 30),
    ('title-verification',    'property-document-review',       'Property document review',         'Review of sale deeds, title chains and property documents.',      '{VIDEO,CHAT,IN_PERSON}',       '{30,60,90}',    49900, 5000000, 10),
    ('civil-litigation',      'civil-litigation-consultation',  'Civil litigation consultation',    'Advice on civil suits, recovery and injunctions.',                '{VIDEO,AUDIO,CHAT,IN_PERSON}', '{15,30,45,60}', 29900, 2500000, 40),
    ('corporate-business',    'business-law-consultation',      'Business law consultation',        'Advice on company formation, compliance and disputes.',           '{VIDEO,AUDIO,CHAT}',           '{15,30,45,60}', 29900, 2500000, 50),
    ('contracts-agreements',  'contract-review',                'Contract review',                  'Review of an agreement with risks and suggested changes.',        '{VIDEO,CHAT}',                 '{30,60,90}',    49900, 5000000, 10),
    ('employment-labour',     'employment-law-consultation',    'Employment law consultation',      'Advice on termination, harassment, salary and labour issues.',   '{VIDEO,AUDIO,CHAT}',           '{15,30,45,60}', 29900, 2500000, 60),
    ('consumer-protection',   'consumer-law-consultation',      'Consumer law consultation',        'Advice on consumer complaints and insurance claims.',             '{VIDEO,AUDIO,CHAT}',           '{15,30,45}',    29900, 2500000, 70),
    ('taxation',              'tax-law-consultation',           'Tax law consultation',             'Advice on income tax and GST notices and disputes.',              '{VIDEO,AUDIO,CHAT}',           '{15,30,45,60}', 29900, 2500000, 80),
    ('gst',                   'gst-notice-consultation',        'GST notice consultation',          'Review of and response strategy for a GST notice.',               '{VIDEO,AUDIO,CHAT}',           '{30,45,60}',    29900, 2500000, 10),
    ('intellectual-property', 'ip-consultation',                'Intellectual property consultation','Advice on trademarks, copyright and patents.',                   '{VIDEO,AUDIO,CHAT}',           '{15,30,45,60}', 29900, 2500000, 90),
    ('trademarks',            'trademark-consultation',         'Trademark consultation',           'Trademark search, filing strategy and objections.',               '{VIDEO,AUDIO,CHAT}',           '{15,30,45}',    29900, 2500000, 10),
    ('cyber-law',             'cyber-law-consultation',         'Cyber law consultation',           'Advice on online fraud, harassment and data privacy.',            '{VIDEO,AUDIO,CHAT}',           '{15,30,45,60}', 29900, 2500000, 100),
    ('banking-finance',       'banking-law-consultation',       'Banking & finance consultation',   'Advice on loan disputes, recovery and SARFAESI notices.',        '{VIDEO,AUDIO,CHAT}',           '{15,30,45,60}', 29900, 2500000, 110),
    ('wills-succession',      'succession-consultation',        'Wills & succession consultation',  'Advice on wills, inheritance and succession.',                    '{VIDEO,AUDIO,CHAT,IN_PERSON}', '{15,30,45,60}', 29900, 2500000, 120)
  ) AS s(category_slug, slug, name, description, modes, durations, min_price, max_price, sort_order)
  JOIN legal_categories cat ON cat.slug = s.category_slug
ON CONFLICT (slug) DO NOTHING;

COMMIT;
