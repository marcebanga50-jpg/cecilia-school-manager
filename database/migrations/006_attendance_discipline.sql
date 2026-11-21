
BEGIN;

-- =========================================================
-- 007_FINANCE
-- Frais scolaires, factures, paiements, dépenses et caisses
-- Devise par défaut : XAF
-- =========================================================

-- ---------------------------------------------------------
-- 1. TYPES DE FRAIS
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.fee_types (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    name TEXT NOT NULL,
    description TEXT,
    is_mandatory BOOLEAN NOT NULL DEFAULT TRUE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT fee_type_name_unique UNIQUE (school_id, name),
    CONSTRAINT fee_type_id_school_unique UNIQUE (id, school_id)
);

-- ---------------------------------------------------------
-- 2. GRILLE DES FRAIS PAR ANNEE ET PAR CLASSE
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.fee_schedules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    academic_year_id UUID NOT NULL,
    grade_level_id UUID,
    fee_type_id UUID NOT NULL,
    amount NUMERIC(14,2) NOT NULL CHECK (amount >= 0),
    currency CHAR(3) NOT NULL DEFAULT 'XAF'
        CHECK (currency ~ '^[A-Z]{3}$'),
    due_date DATE,
    installment_number INTEGER NOT NULL DEFAULT 1
        CHECK (installment_number > 0),
    description TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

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

    CONSTRAINT fee_schedule_id_school_unique
        UNIQUE (id, school_id)
);

-- ---------------------------------------------------------
-- 3. AIDES FINANCIERES, BOURSES ET REDUCTIONS
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.student_financial_aid (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    student_id UUID NOT NULL,
    academic_year_id UUID NOT NULL,
    aid_type TEXT NOT NULL
        CHECK (aid_type IN (
            'discount',
            'scholarship',
            'exemption',
            'other'
        )),
    calculation_type TEXT NOT NULL
        CHECK (calculation_type IN ('fixed', 'percentage')),
    amount NUMERIC(14,2) NOT NULL CHECK (amount >= 0),
    currency CHAR(3) NOT NULL DEFAULT 'XAF'
        CHECK (currency ~ '^[A-Z]{3}$'),
    start_date DATE NOT NULL,
    end_date DATE,
    reason TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'approved', 'rejected', 'cancelled')),
    requested_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    approved_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    approved_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT financial_aid_student_fk
        FOREIGN KEY (student_id, school_id)
        REFERENCES public.students(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT financial_aid_year_fk
        FOREIGN KEY (academic_year_id, school_id)
        REFERENCES public.academic_years(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT financial_aid_dates_check
        CHECK (end_date IS NULL OR end_date >= start_date),

    CONSTRAINT financial_aid_amount_check
        CHECK (
            calculation_type <> 'percentage'
            OR amount <= 100
        ),

    CONSTRAINT financial_aid_approval_check
        CHECK (
            (status = 'approved' AND approved_at IS NOT NULL)
            OR
            (status <> 'approved' AND approved_at IS NULL)
        ),

    CONSTRAINT financial_aid_id_school_unique
        UNIQUE (id, school_id)
);

-- ---------------------------------------------------------
-- 4. FACTURES
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.invoices (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    enrollment_id UUID NOT NULL,
    student_id UUID NOT NULL,
    academic_year_id UUID NOT NULL,
    invoice_number TEXT NOT NULL,
    issue_date DATE NOT NULL DEFAULT CURRENT_DATE,
    due_date DATE,
    subtotal NUMERIC(14,2) NOT NULL DEFAULT 0 CHECK (subtotal >= 0),
    discount_amount NUMERIC(14,2) NOT NULL DEFAULT 0
        CHECK (discount_amount >= 0),
    tax_amount NUMERIC(14,2) NOT NULL DEFAULT 0
        CHECK (tax_amount >= 0),
    total_amount NUMERIC(14,2) NOT NULL CHECK (total_amount >= 0),
    currency CHAR(3) NOT NULL DEFAULT 'XAF'
        CHECK (currency ~ '^[A-Z]{3}$'),
    status TEXT NOT NULL DEFAULT 'draft'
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
    issued_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT invoice_enrollment_fk
        FOREIGN KEY (enrollment_id, school_id, student_id)
        REFERENCES public.enrollments(id, school_id, student_id)
        ON DELETE RESTRICT,

    CONSTRAINT invoice_year_fk
        FOREIGN KEY (academic_year_id, school_id)
        REFERENCES public.academic_years(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT invoice_number_unique
        UNIQUE (school_id, invoice_number),

    CONSTRAINT invoice_total_check
        CHECK (
            total_amount = subtotal - discount_amount + tax_amount
            AND discount_amount <= subtotal
        ),

    CONSTRAINT invoice_due_date_check
        CHECK (due_date IS NULL OR due_date >= issue_date),

    CONSTRAINT invoice_id_school_student_unique
        UNIQUE (id, school_id, student_id),

    CONSTRAINT invoice_id_school_unique
        UNIQUE (id, school_id)
);

-- ---------------------------------------------------------
-- 5. LIGNES DE FACTURE
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.invoice_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    invoice_id UUID NOT NULL,
    fee_type_id UUID,
    description TEXT NOT NULL,
    quantity NUMERIC(12,2) NOT NULL DEFAULT 1 CHECK (quantity > 0),
    unit_price NUMERIC(14,2) NOT NULL CHECK (unit_price >= 0),
    discount_amount NUMERIC(14,2) NOT NULL DEFAULT 0
        CHECK (discount_amount >= 0),
    line_total NUMERIC(14,2) NOT NULL CHECK (line_total >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT invoice_item_invoice_fk
        FOREIGN KEY (invoice_id, school_id)
        REFERENCES public.invoices(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT invoice_item_fee_type_fk
        FOREIGN KEY (fee_type_id, school_id)
        REFERENCES public.fee_types(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT invoice_item_calculation_check
        CHECK (
            line_total = quantity * unit_price - discount_amount
            AND discount_amount <= quantity * unit_price
        )
);

-- ---------------------------------------------------------
-- 6. PAIEMENTS
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.payments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    student_id UUID NOT NULL,
    enrollment_id UUID,
    payment_number TEXT NOT NULL,
    payment_date TIMESTAMPTZ NOT NULL DEFAULT now(),
    amount NUMERIC(14,2) NOT NULL CHECK (amount > 0),
    currency CHAR(3) NOT NULL DEFAULT 'XAF'
        CHECK (currency ~ '^[A-Z]{3}$'),
    payment_method TEXT NOT NULL
        CHECK (payment_method IN (
            'cash',
            'bank_transfer',
            'mobile_money',
            'card',
            'cheque',
            'other'
        )),
    transaction_reference TEXT,
    payer_name TEXT,
    payer_phone TEXT,
    status TEXT NOT NULL DEFAULT 'pending'
        CHECK (status IN (
            'pending',
            'confirmed',
            'failed',
            'cancelled',
            'partially_refunded',
            'refunded'
        )),
    notes TEXT,
    received_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    confirmed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT payment_student_fk
        FOREIGN KEY (student_id, school_id)
        REFERENCES public.students(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT payment_enrollment_fk
        FOREIGN KEY (enrollment_id, school_id, student_id)
        REFERENCES public.enrollments(id, school_id, student_id)
        ON DELETE RESTRICT,

    CONSTRAINT payment_number_unique
        UNIQUE (school_id, payment_number),

    CONSTRAINT payment_confirmation_check
        CHECK (
            (status IN ('confirmed', 'partially_refunded', 'refunded')
                AND confirmed_at IS NOT NULL)
            OR
            (status IN ('pending', 'failed', 'cancelled')
                AND confirmed_at IS NULL)
        ),

    CONSTRAINT payment_id_school_student_unique
        UNIQUE (id, school_id, student_id),

    CONSTRAINT payment_id_school_unique
        UNIQUE (id, school_id)
);

-- ---------------------------------------------------------
-- 7. REPARTITION DES PAIEMENTS ENTRE LES FACTURES
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.payment_allocations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    payment_id UUID NOT NULL,
    invoice_id UUID NOT NULL,
    student_id UUID NOT NULL,
    amount NUMERIC(14,2) NOT NULL CHECK (amount > 0),
    allocated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    allocated_by UUID REFERENCES public.users(id) ON DELETE SET NULL,

    CONSTRAINT allocation_payment_fk
        FOREIGN KEY (payment_id, school_id, student_id)
        REFERENCES public.payments(id, school_id, student_id)
        ON DELETE RESTRICT,

    CONSTRAINT allocation_invoice_fk
        FOREIGN KEY (invoice_id, school_id, student_id)
        REFERENCES public.invoices(id, school_id, student_id)
        ON DELETE RESTRICT,

    CONSTRAINT allocation_payment_invoice_unique
        UNIQUE (payment_id, invoice_id)
);

-- ---------------------------------------------------------
-- 8. CONTROLE DES MONTANTS ALLOUES
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION public.check_payment_allocation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
    v_payment_amount NUMERIC(14,2);
    v_payment_status TEXT;
    v_invoice_total NUMERIC(14,2);
    v_invoice_status TEXT;
    v_allocated_payment NUMERIC(14,2);
    v_allocated_invoice NUMERIC(14,2);
BEGIN
    -- Verrouillage du paiement et de la facture
    PERFORM pg_catalog.pg_advisory_xact_lock(
        pg_catalog.hashtextextended(NEW.payment_id::TEXT, 701)
    );

    PERFORM pg_catalog.pg_advisory_xact_lock(
        pg_catalog.hashtextextended(NEW.invoice_id::TEXT, 702)
    );

    SELECT amount, status
    INTO v_payment_amount, v_payment_status
    FROM public.payments
    WHERE id = NEW.payment_id
      AND school_id = NEW.school_id
      AND student_id = NEW.student_id
    FOR UPDATE;

    SELECT total_amount, status
    INTO v_invoice_total, v_invoice_status
    FROM public.invoices
    WHERE id = NEW.invoice_id
      AND school_id = NEW.school_id
      AND student_id = NEW.student_id
    FOR UPDATE;

    IF v_payment_status <> 'confirmed'
       AND v_payment_status <> 'partially_refunded'
       AND v_payment_status <> 'refunded' THEN
        RAISE EXCEPTION 'Le paiement doit être confirmé avant allocation.';
    END IF;

    IF v_invoice_status IN ('draft', 'cancelled') THEN
        RAISE EXCEPTION 'Cette facture ne peut pas recevoir de paiement.';
    END IF;

    SELECT COALESCE(SUM(amount), 0)
    INTO v_allocated_payment
    FROM public.payment_allocations
    WHERE payment_id = NEW.payment_id
      AND id <> NEW.id;

    SELECT COALESCE(SUM(amount), 0)
    INTO v_allocated_invoice
    FROM public.payment_allocations
    WHERE invoice_id = NEW.invoice_id
      AND id <> NEW.id;

    IF v_allocated_payment + NEW.amount > v_payment_amount THEN
        RAISE EXCEPTION 'Le montant alloué dépasse le paiement.';
    END IF;

    IF v_allocated_invoice + NEW.amount > v_invoice_total THEN
        RAISE EXCEPTION 'Le montant alloué dépasse le total de la facture.';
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
-- 9. CONTROLE DES MODIFICATIONS DE MONTANTS
-- ---------------------------------------------------------

CREATE OR REPLACE FUNCTION public.check_financial_amount_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
    v_allocated NUMERIC(14,2);
BEGIN
    IF TG_TABLE_NAME = 'payments' THEN
        IF NEW.amount < OLD.amount THEN
            SELECT COALESCE(SUM(amount), 0)
            INTO v_allocated
            FROM public.payment_allocations
            WHERE payment_id = OLD.id;

            IF v_allocated > NEW.amount THEN
                RAISE EXCEPTION
                    'Impossible de réduire ce paiement sous le montant déjà alloué.';
            END IF;
        END IF;

    ELSIF TG_TABLE_NAME = 'invoices' THEN
        IF NEW.total_amount < OLD.total_amount THEN
            SELECT COALESCE(SUM(amount), 0)
            INTO v_allocated
            FROM public.payment_allocations
            WHERE invoice_id = OLD.id;

            IF v_allocated > NEW.total_amount THEN
                RAISE EXCEPTION
                    'Impossible de réduire cette facture sous les paiements alloués.';
            END IF;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_check_payment_amount_change
ON public.payments;

CREATE TRIGGER trg_check_payment_amount_change
BEFORE UPDATE OF amount ON public.payments
FOR EACH ROW
EXECUTE FUNCTION public.check_financial_amount_change();

DROP TRIGGER IF EXISTS trg_check_invoice_amount_change
ON public.invoices;

CREATE TRIGGER trg_check_invoice_amount_change
BEFORE UPDATE OF total_amount ON public.invoices
FOR EACH ROW
EXECUTE FUNCTION public.check_financial_amount_change();

-- ---------------------------------------------------------
-- 10. RECUS DE PAIEMENT
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.payment_receipts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    payment_id UUID NOT NULL,
    receipt_number TEXT NOT NULL,
    issued_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    issued_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    document_url TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT receipt_payment_fk
        FOREIGN KEY (payment_id, school_id)
        REFERENCES public.payments(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT receipt_payment_unique UNIQUE (payment_id),
    CONSTRAINT receipt_number_unique UNIQUE (school_id, receipt_number)
);

-- ---------------------------------------------------------
-- 11. CATEGORIES DE DEPENSES
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.expense_categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    name TEXT NOT NULL,
    description TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT expense_category_name_unique
        UNIQUE (school_id, name),

    CONSTRAINT expense_category_id_school_unique
        UNIQUE (id, school_id)
);

-- ---------------------------------------------------------
-- 12. DEPENSES
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.expenses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    category_id UUID,
    expense_number TEXT NOT NULL,
    expense_date DATE NOT NULL DEFAULT CURRENT_DATE,
    description TEXT NOT NULL,
    supplier_name TEXT,
    amount NUMERIC(14,2) NOT NULL CHECK (amount > 0),
    currency CHAR(3) NOT NULL DEFAULT 'XAF'
        CHECK (currency ~ '^[A-Z]{3}$'),
    payment_method TEXT
        CHECK (
            payment_method IS NULL
            OR payment_method IN (
                'cash',
                'bank_transfer',
                'mobile_money',
                'card',
                'cheque',
                'other'
            )
        ),
    status TEXT NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'approved', 'paid', 'rejected', 'cancelled')),
    receipt_url TEXT,
    requested_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    approved_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    approved_at TIMESTAMPTZ,
    paid_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT expense_category_fk
        FOREIGN KEY (category_id, school_id)
        REFERENCES public.expense_categories(id, school_id)
        ON DELETE RESTRICT,

    CONSTRAINT expense_number_unique
        UNIQUE (school_id, expense_number),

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
        ),

    CONSTRAINT expense_id_school_unique UNIQUE (id, school_id)
);

-- ---------------------------------------------------------
-- 13. SESSIONS DE CAISSE
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.cash_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id) ON DELETE RESTRICT,
    opened_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    closed_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    opened_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    closed_at TIMESTAMPTZ,
    opening_balance NUMERIC(14,2) NOT NULL DEFAULT 0
        CHECK (opening_balance >= 0),
    closing_balance NUMERIC(14,2)
        CHECK (closing_balance >= 0),
    expected_balance NUMERIC(14,2)
        CHECK (expected_balance >= 0),
    currency CHAR(3) NOT NULL D
