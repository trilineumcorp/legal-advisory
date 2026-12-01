-- Removes the seeded reference data. Fails (by design, through RESTRICT
-- foreign keys) if any seeded row is already referenced by real data.

BEGIN;

DELETE FROM legal_services WHERE slug IN (
    'family-law-consultation', 'divorce-consultation', 'child-custody-consultation',
    'criminal-law-consultation', 'bail-consultation', 'property-law-consultation',
    'property-document-review', 'civil-litigation-consultation', 'business-law-consultation',
    'contract-review', 'employment-law-consultation', 'consumer-law-consultation',
    'tax-law-consultation', 'gst-notice-consultation', 'ip-consultation',
    'trademark-consultation', 'cyber-law-consultation', 'banking-law-consultation',
    'succession-consultation');

-- Children first, then top-level categories.
DELETE FROM legal_categories WHERE parent_id IS NOT NULL AND slug IN (
    'divorce', 'child-custody', 'maintenance-alimony', 'domestic-violence', 'marriage-registration',
    'bail', 'fir-police-complaints', 'cheque-bounce', 'criminal-defence',
    'property-disputes', 'title-verification', 'landlord-tenant', 'rera-builder-disputes',
    'money-recovery', 'civil-suits-injunctions',
    'company-formation', 'contracts-agreements', 'startup-advisory', 'business-compliance',
    'wrongful-termination', 'workplace-harassment-posh', 'salary-dues',
    'consumer-complaints', 'insurance-claims', 'income-tax', 'gst',
    'trademarks', 'copyright', 'patents',
    'cyber-fraud', 'online-harassment-defamation', 'data-privacy',
    'loan-disputes', 'debt-recovery-sarfaesi', 'will-drafting', 'succession-inheritance');

DELETE FROM legal_categories WHERE parent_id IS NULL AND slug IN (
    'family-law', 'criminal-law', 'property-real-estate', 'civil-litigation', 'corporate-business',
    'employment-labour', 'consumer-protection', 'taxation', 'intellectual-property', 'cyber-law',
    'banking-finance', 'wills-succession');

DELETE FROM roles WHERE code IN ('CLIENT', 'LAWYER', 'SUPPORT', 'ADMIN', 'SUPER_ADMIN');

COMMIT;
