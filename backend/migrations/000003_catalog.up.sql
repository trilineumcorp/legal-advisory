-- 000003_catalog: legal categories and service templates.
-- Owning modules: categories (legal_categories), services (legal_services).

BEGIN;

CREATE TABLE legal_categories (
    id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    parent_id       uuid REFERENCES legal_categories (id) ON DELETE RESTRICT,
    slug            citext      NOT NULL,
    name            text        NOT NULL,
    description     text,
    icon_object_key text,
    sort_order      integer     NOT NULL DEFAULT 0,
    is_active       boolean     NOT NULL DEFAULT true,
    created_at      timestamptz NOT NULL DEFAULT now(),
    updated_at      timestamptz NOT NULL DEFAULT now(),
    deleted_at      timestamptz,

    CONSTRAINT ux_legal_categories_slug UNIQUE (slug),
    CONSTRAINT ck_legal_categories_slug CHECK (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$' AND length(slug) <= 80),
    CONSTRAINT ck_legal_categories_name CHECK (length(btrim(name)) BETWEEN 1 AND 100),
    CONSTRAINT ck_legal_categories_description CHECK (description IS NULL OR length(description) <= 1000),
    CONSTRAINT ck_legal_categories_not_own_parent CHECK (parent_id IS NULL OR parent_id <> id),
    CONSTRAINT ck_legal_categories_deleted_inactive CHECK (deleted_at IS NULL OR NOT is_active)
);
-- Category tree for the app: children of a parent in display order.
CREATE INDEX ix_legal_categories_parent_sort ON legal_categories (parent_id, sort_order)
    WHERE is_active AND deleted_at IS NULL;
SELECT attach_updated_at_trigger('legal_categories');

-- The tree is at most two levels deep: a parent must itself be top-level,
-- and a category with children cannot become a child.
CREATE FUNCTION check_legal_category_depth() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.parent_id IS NOT NULL THEN
        IF EXISTS (SELECT 1 FROM legal_categories WHERE id = NEW.parent_id AND parent_id IS NOT NULL) THEN
            RAISE EXCEPTION 'legal categories may be nested at most two levels deep'
                USING ERRCODE = 'check_violation';
        END IF;
        IF EXISTS (SELECT 1 FROM legal_categories WHERE parent_id = NEW.id) THEN
            RAISE EXCEPTION 'a category with subcategories cannot become a subcategory'
                USING ERRCODE = 'check_violation';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_legal_categories_depth
    BEFORE INSERT OR UPDATE OF parent_id ON legal_categories
    FOR EACH ROW EXECUTE FUNCTION check_legal_category_depth();

-- Service templates define what lawyers may offer and the allowed price range.
CREATE TABLE legal_services (
    id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    category_id       uuid        NOT NULL REFERENCES legal_categories (id) ON DELETE RESTRICT,
    slug              citext      NOT NULL,
    name              text        NOT NULL,
    description       text,
    allowed_modes     text[]      NOT NULL,
    allowed_durations smallint[]  NOT NULL,
    min_price_amount  bigint      NOT NULL,
    max_price_amount  bigint      NOT NULL,
    currency          char(3)     NOT NULL DEFAULT 'INR',
    sort_order        integer     NOT NULL DEFAULT 0,
    is_active         boolean     NOT NULL DEFAULT true,
    created_at        timestamptz NOT NULL DEFAULT now(),
    updated_at        timestamptz NOT NULL DEFAULT now(),
    deleted_at        timestamptz,

    CONSTRAINT ux_legal_services_slug UNIQUE (slug),
    CONSTRAINT ck_legal_services_slug CHECK (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$' AND length(slug) <= 80),
    CONSTRAINT ck_legal_services_name CHECK (length(btrim(name)) BETWEEN 1 AND 120),
    CONSTRAINT ck_legal_services_description CHECK (description IS NULL OR length(description) <= 2000),
    CONSTRAINT ck_legal_services_modes CHECK (
        cardinality(allowed_modes) > 0
        AND allowed_modes <@ ARRAY['VIDEO', 'AUDIO', 'CHAT', 'IN_PERSON']::text[]),
    CONSTRAINT ck_legal_services_durations CHECK (
        cardinality(allowed_durations) > 0
        AND allowed_durations <@ ARRAY[15, 30, 45, 60, 90, 120]::smallint[]),
    CONSTRAINT ck_legal_services_price_range CHECK (min_price_amount > 0 AND max_price_amount >= min_price_amount),
    CONSTRAINT ck_legal_services_currency CHECK (currency = 'INR'),
    CONSTRAINT ck_legal_services_deleted_inactive CHECK (deleted_at IS NULL OR NOT is_active)
);
-- Templates offered within a category.
CREATE INDEX ix_legal_services_category ON legal_services (category_id, sort_order)
    WHERE is_active AND deleted_at IS NULL;
SELECT attach_updated_at_trigger('legal_services');

COMMIT;
