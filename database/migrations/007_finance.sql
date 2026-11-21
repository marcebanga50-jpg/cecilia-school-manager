
BEGIN;

-- =========================================================
-- CECILIA SCHOOL MANAGER
-- MIGRATION 007 : FINANCIAL MANAGEMENT
-- Devise par defaut : XAF
-- =========================================================

-- ---------------------------------------------------------
-- 1. TYPES DE FRAIS SCOLAIRES
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.fee_types (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    fee_code VARCHAR(40) NOT NULL,
    fee_name VARCHAR(150) NOT NULL,
    description TEXT,
    is_mandatory BOOLEAN NOT NULL DEFAULT FALSE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fee_types_school_code_unique UNIQUE (school_id, fee_code),
    CONSTRAINT fee_types_id_school_unique UNIQUE (id, school_id),
    CONSTRAINT fee_types_name_check CHECK (LENGTH(TRIM(fee_name)) > 0)
);

-- ---------------------------------------------------------
-- 2. GRILLE TARIFAIRE
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.fee_schedules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    academic_year_id UUID NOT NULL,
    grade_level_id UUID NOT NULL,
    fee_type_id UUID NOT NULL,

    amount NUMERIC(14,2) NOT NULL CHECK (amount >= 0),
    currency CHAR(3) NOT NULL DEFAULT 'XAF'
        CHECK (currency ~ '^[A-Z]{3}$'),

    due_date DATE,
    installment_allowed BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fee_schedule_year_fk
        FOREIGN KEY (academic_year_id, school_id)
        REFERENCES public.academic_years(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT fee_schedule_grade_fk
        FOREIGN KEY (grade_level_id, school_id)
        REFERENCES public.grade_levels(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT fee_schedule_type_fk
        FOREIGN KEY (fee_type_id, school_id)
        REFERENCES public.fee_types(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT fee_schedule_unique
        UNIQUE (school_id, academic_year_id, grade_level_id, fee_type_id),

    CONSTRAINT fee_schedule_id_school_unique UNIQUE (id, school_id)
);

-- ---------------------------------------------------------
-- 3. FACTURES SCOLAIRES
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.invoices (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    enrollment_id UUID NOT NULL,

    invoice_number VARCHAR(60) NOT NULL,
    issue_date DATE NOT NULL DEFAULT CURRENT_DATE,
    due_date DATE,

    subtotal NUMERIC(14,2) NOT NULL DEFAULT 0 CHECK (subtotal >= 0),
    discount_total NUMERIC(14,2) NOT NULL DEFAULT 0 CHECK (discount_total >= 0),
    tax_total NUMERIC(14,2) NOT NULL DEFAULT 0 CHECK (tax_total >= 0),
    total_amount NUMERIC(14,2) NOT NULL DEFAULT 0 CHECK (total_amount >= 0),

    currency CHAR(3) NOT NULL DEFAULT 'XAF'
        CHECK (currency ~ '^[A-Z]{3}$'),

    status VARCHAR(20) NOT NULL DEFAULT 'draft'
        CHECK (status IN (
            'draft',
            'issued',
            'partially_paid',
            'paid',
            'overdue',
            'cancelled'
        )),

    notes TEXT,

    created_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    cancelled_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    cancelled_at TIMESTAMPTZ,
    cancellation_reason TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT invoice_enrollment_fk
        FOREIGN KEY (enrollment_id, school_id)
        REFERENCES public.enrollments(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT invoice_number_unique UNIQUE (school_id, invoice_number),
    CONSTRAINT invoice_id_school_unique UNIQUE (id, school_id),

    CONSTRAINT invoice_amounts_check
        CHECK (total_amount = subtotal - discount_total + tax_total),

    CONSTRAINT invoice_discount_check
        CHECK (discount_total <= subtotal),

    CONSTRAINT invoice_cancellation_check
        CHECK (
            (status = 'cancelled' AND cancelled_at IS NOT NULL)
            OR
            (status <> 'cancelled' AND cancelled_at IS NULL)
        )
);

-- ---------------------------------------------------------
-- 4. LIGNES DE FACTURES
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.invoice_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL,
    invoice_id UUID NOT NULL,
    fee_type_id UUID,

    description VARCHAR(250) NOT NULL,
    quantity NUMERIC(10,2) NOT NULL DEFAULT 1 CHECK (quantity > 0),
    unit_price NUMERIC(14,2) NOT NULL CHECK (unit_price >= 0),
    discount_amount NUMERIC(14,2) NOT NULL DEFAULT 0
        CHECK (discount_amount >= 0),
    line_total NUMERIC(14,2) NOT NULL CHECK (line_total >= 0),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT invoice_item_invoice_fk
        FOREIGN KEY (invoice_id, school_id)
        REFERENCES public.invoices(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT invoice_item_fee_type_fk
        FOREIGN KEY (fee_type_id, school_id)
        REFERENCES public.fee_types(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT invoice_item_id_school_unique UNIQUE (id, school_id),

    CONSTRAINT invoice_item_total_check
        CHECK (line_total = quantity * unit_price - discount_amount),

    CONSTRAINT invoice_item_discount_check
        CHECK (discount_amount <= quantity * unit_price)
);

-- ---------------------------------------------------------
-- 5. BOURSES, EXONERATIONS ET REDUCTIONS
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.student_financial_aid (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL,
    enrollment_id UUID NOT NULL,

    aid_name VARCHAR(150) NOT NULL,

    aid_type VARCHAR(20) NOT NULL
        CHECK (aid_type IN (
            'discount',
            'scholarship',
            'exemption',
            'other'
        )),

    calculation_type VARCHAR(20) NOT NULL
        CHECK (calculation_type IN ('fixed', 'percentage')),

    amount NUMERIC(14,2) NOT NULL CHECK (amount >= 0),
    currency CHAR(3) NOT NULL DEFAULT 'XAF',

    reason TEXT,
    start_date DATE NOT NULL,
    end_date DATE,

    status VARCHAR(20) NOT NULL DEFAULT 'pending'
        CHECK (status IN (
            'pending',
            'approved',
            'rejected',
            'expired',
            'cancelled'
        )),

    approved_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    approved_at TIMESTAMPTZ,
    created_by UUID REFERENCES public.users(id) ON DELETE SET NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT financial_aid_enrollment_fk
        FOREIGN KEY (enrollment_id, school_id)
        REFERENCES public.enrollments(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT financial_aid_dates_check
        CHECK (end_date IS NULL OR end_date >= start_date),

    CONSTRAINT financial_aid_percentage_check
        CHECK (calculation_type <> 'percentage' OR amount <= 100),

    CONSTRAINT financial_aid_approval_check
        CHECK (
            (status = 'approved' AND approved_at IS NOT NULL)
            OR
            (status <> 'approved' AND approved_at IS NULL)
        ),

    CONSTRAINT financial_aid_id_school_unique UNIQUE (id, school_id)
);

-- ---------------------------------------------------------
-- 6. PAIEMENTS
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.payments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,

    payment_number VARCHAR(60) NOT NULL,
    payment_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    amount NUMERIC(14,2) NOT NULL CHECK (amount > 0),
    currency CHAR(3) NOT NULL DEFAULT 'XAF'
        CHECK (currency ~ '^[A-Z]{3}$'),

    payment_method VARCHAR(30) NOT NULL
        CHECK (payment_method IN (
            'cash',
            'bank_transfer',
            'mobile_money',
            'card',
            'cheque',
            'other'
        )),

    transaction_reference VARCHAR(150),
    payer_name VARCHAR(200),
    payer_phone VARCHAR(30),

    status VARCHAR(20) NOT NULL DEFAULT 'confirmed'
        CHECK (status IN (
            'pending',
            'confirmed',
            'failed',
            'cancelled',
            'refunded'
        )),

    received_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    notes TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT payment_number_unique UNIQUE (school_id, payment_number),
    CONSTRAINT payment_id_school_unique UNIQUE (id, school_id)
);

-- ---------------------------------------------------------
-- 7. REPARTITION DES PAIEMENTS SUR LES FACTURES
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.payment_allocations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL,
    payment_id UUID NOT NULL,
    invoice_id UUID NOT NULL,

    allocated_amount NUMERIC(14,2) NOT NULL
        CHECK (allocated_amount > 0),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT allocation_payment_fk
        FOREIGN KEY (payment_id, school_id)
        REFERENCES public.payments(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT allocation_invoice_fk
        FOREIGN KEY (invoice_id, school_id)
        REFERENCES public.invoices(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT allocation_id_school_unique UNIQUE (id, school_id),

    CONSTRAINT allocation_payment_invoice_unique
        UNIQUE (payment_id, invoice_id)
);

-- ---------------------------------------------------------
-- 8. RECUS DE PAIEMENT
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.payment_receipts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL,
    payment_id UUID NOT NULL,

    receipt_number VARCHAR(60) NOT NULL,
    issued_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    issued_by UUID REFERENCES public.users(id) ON DELETE SET NULL,

    document_url TEXT,

    status VARCHAR(20) NOT NULL DEFAULT 'issued'
        CHECK (status IN ('issued', 'cancelled')),

    cancellation_reason TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT receipt_payment_fk
        FOREIGN KEY (payment_id, school_id)
        REFERENCES public.payments(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT receipt_payment_unique UNIQUE (payment_id),
    CONSTRAINT receipt_number_unique UNIQUE (school_id, receipt_number)
);

-- ---------------------------------------------------------
-- 9. CATEGORIES DE DEPENSES
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.expense_categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,

    category_name VARCHAR(120) NOT NULL,
    description TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT expense_category_unique
        UNIQUE (school_id, category_name),

    CONSTRAINT expense_category_id_school_unique UNIQUE (id, school_id)
);

-- ---------------------------------------------------------
-- 10. DEPENSES DE L'ETABLISSEMENT
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.expenses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL,
    category_id UUID NOT NULL,

    expense_number VARCHAR(60) NOT NULL,
    expense_date DATE NOT NULL DEFAULT CURRENT_DATE,

    description TEXT NOT NULL,
    supplier_name VARCHAR(200),

    amount NUMERIC(14,2) NOT NULL CHECK (amount > 0),
    currency CHAR(3) NOT NULL DEFAULT 'XAF',

    payment_method VARCHAR(30) NOT NULL
        CHECK (payment_method IN (
            'cash',
            'bank_transfer',
            'mobile_money',
            'card',
            'cheque',
            'other'
        )),

    receipt_document_url TEXT,

    status VARCHAR(20) NOT NULL DEFAULT 'pending'
        CHECK (status IN (
            'pending',
            'approved',
            'paid',
            'rejected',
            'cancelled'
        )),

    created_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    approved_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    approved_at TIMESTAMPTZ,
    paid_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    paid_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT expense_category_fk
        FOREIGN KEY (category_id, school_id)
        REFERENCES public.expense_categories(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT expense_number_unique UNIQUE (school_id, expense_number),
    CONSTRAINT expense_id_school_unique UNIQUE (id, school_id),

    CONSTRAINT expense_approval_check
        CHECK (
            (status IN ('approved', 'paid') AND approved_at IS NOT NULL)
            OR
            (status NOT IN ('approved', 'paid') AND approved_at IS NULL)
        ),

    CONSTRAINT expense_payment_date_check
        CHECK (
            (status = 'paid' AND paid_at IS NOT NULL)
            OR
            (status <> 'paid' AND paid_at IS NULL)
        )
);

-- ---------------------------------------------------------
-- 11. SESSIONS DE CAISSE
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.cash_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,

    session_number VARCHAR(60) NOT NULL,

    opened_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    opened_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    opening_balance NUMERIC(14,2) NOT NULL DEFAULT 0
        CHECK (opening_balance >= 0),

    expected_closing_balance NUMERIC(14,2),
    actual_closing_balance NUMERIC(14,2),
    difference NUMERIC(14,2),

    closed_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    closed_at TIMESTAMPTZ,

    status VARCHAR(20) NOT NULL DEFAULT 'open'
        CHECK (status IN ('open', 'closed', 'reconciled')),

    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT cash_session_number_unique UNIQUE (school_id, session_number),
    CONSTRAINT cash_session_id_school_unique UNIQUE (id, school_id),

    CONSTRAINT cash_session_closing_check
        CHECK (
            (status = 'open' AND closed_at IS NULL)
            OR
            (status IN ('closed', 'reconciled') AND closed_at IS NOT NULL)
        )
);

-- ---------------------------------------------------------
-- 12. MOUVEMENTS DE CAISSE
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.cash_transactions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL,
    cash_session_id UUID NOT NULL,

    transaction_type VARCHAR(20) NOT NULL
        CHECK (transaction_type IN ('income', 'expense', 'adjustment')),

    source_type VARCHAR(30),
    source_id UUID,

    description TEXT NOT NULL,
    amount NUMERIC(14,2) NOT NULL CHECK (amount > 0),
    currency CHAR(3) NOT NULL DEFAULT 'XAF',

    recorded_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT cash_transaction_session_fk
        FOREIGN KEY (cash_session_id, school_id)
        REFERENCES public.cash_sessions(id, school_id)
        ON DELETE RESTRICT
);

-- ---------------------------------------------------------
-- 13. REMBOURSEMENTS
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.payment_refunds (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL,
    payment_id UUID NOT NULL,

    refund_number VARCHAR(60) NOT NULL,
    refund_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    amount NUMERIC(14,2) NOT NULL CHECK (amount > 0),
    currency CHAR(3) NOT NULL DEFAULT 'XAF',

    reason TEXT NOT NULL,
    refund_method VARCHAR(30) NOT NULL,

    status VARCHAR(20) NOT NULL DEFAULT 'pending'
        CHECK (status IN (
            'pending',
            'approved',
            'completed',
            'rejected',
            'cancelled'
        )),

    requested_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    approved_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    completed_by UUID REFERENCES public.users(id) ON DELETE SET NULL,

    approved_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT refund_payment_fk
        FOREIGN KEY (payment_id, school_id)
        REFERENCES public.payments(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT refund_number_unique UNIQUE (school_id, refund_number),

    CONSTRAINT refund_id_school_unique UNIQUE (id, school_id),

    CONSTRAINT refund_approval_check
        CHECK (
            (status IN ('approved', 'completed') AND approved_at IS NOT NULL)
            OR
            (status NOT IN ('approved', 'completed') AND approved_at IS NULL)
        ),

    CONSTRAINT refund_completion_check
        CHECK (
            (status = 'completed' AND completed_at IS NOT NULL)
            OR
            (status <> 'completed' AND completed_at IS NULL)
        )
);

-- ---------------------------------------------------------
-- 14. CONTROLES DES AFFECTATIONS DE PAIEMENTS
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION public.check_payment_allocation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
    v_payment_amount NUMERIC(14,2);
    v_payment_status TEXT;
    v_allocated NUMERIC(14,2);
BEGIN
    SELECT amount, status
    INTO v_payment_amount, v_payment_status
    FROM public.payments
    WHERE id = NEW.payment_id
      AND school_id = NEW.school_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Paiement introuvable pour cette ecole';
    END IF;

    IF v_payment_status <> 'confirmed' THEN
        RAISE EXCEPTION 'Seuls les paiements confirmes peuvent etre affectes';
    END IF;

    SELECT COALESCE(SUM(allocated_amount), 0)
    INTO v_allocated
    FROM public.payment_allocations
    WHERE payment_id = NEW.payment_id
      AND school_id = NEW.school_id
      AND id <> NEW.id;

    IF v_allocated + NEW.allocated_amount > v_payment_amount THEN
        RAISE EXCEPTION 'Le total affecte depasse le montant du paiement';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_check_payment_allocation
ON public.payment_allocations;

CREATE TRIGGER trg_check_payment_allocation
BEFORE INSERT OR UPDATE ON public.payment_allocations
FOR EACH ROW
EXECUTE FUNCTION public.check_payment_allocation();

-- ---------------------------------------------------------
-- 15. CONTROLE DU TOTAL DES REMBOURSEMENTS
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION public.check_payment_refund_total()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
    v_payment_amount NUMERIC(14,2);
    v_refunded NUMERIC(14,2);
BEGIN
    SELECT amount
    INTO v_payment_amount
    FROM public.payments
    WHERE id = NEW.payment_id
      AND school_id = NEW
