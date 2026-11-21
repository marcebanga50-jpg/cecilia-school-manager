
BEGIN;

-- =====================================================
-- 007 : GESTION FINANCIERE
-- CECILIA SCHOOL MANAGER
-- =====================================================

-- 1. TYPES DE FRAIS
CREATE TABLE IF NOT EXISTS public.fee_types (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    fee_code VARCHAR(40) NOT NULL,
    fee_name VARCHAR(150) NOT NULL,
    description TEXT,
    is_mandatory BOOLEAN NOT NULL DEFAULT FALSE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fee_types_school_code_unique
        UNIQUE (school_id, fee_code),

    CONSTRAINT fee_types_id_school_unique
        UNIQUE (id, school_id)
);


-- 2. GRILLE TARIFAIRE PAR ANNEE ET NIVEAU
CREATE TABLE IF NOT EXISTS public.fee_schedules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    academic_year_id UUID NOT NULL,
    grade_level_id UUID NOT NULL,
    fee_type_id UUID NOT NULL,
    amount NUMERIC(14,2) NOT NULL CHECK (amount >= 0),
    currency CHAR(3) NOT NULL DEFAULT 'XAF',
    due_date DATE,
    installment_allowed BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fee_schedule_year_fk
        FOREIGN KEY (academic_year_id, school_id)
        REFERENCES public.academic_years(id, school_id),

    CONSTRAINT fee_schedule_grade_fk
        FOREIGN KEY (grade_level_id, school_id)
        REFERENCES public.grade_levels(id, school_id),

    CONSTRAINT fee_schedule_type_fk
        FOREIGN KEY (fee_type_id, school_id)
        REFERENCES public.fee_types(id, school_id),

    CONSTRAINT fee_schedule_unique
        UNIQUE (
            school_id,
            academic_year_id,
            grade_level_id,
            fee_type_id
        ),

    CONSTRAINT fee_schedule_id_school_unique
        UNIQUE (id, school_id)
);


-- 3. FACTURES
CREATE TABLE IF NOT EXISTS public.invoices (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    enrollment_id UUID NOT NULL,
    invoice_number VARCHAR(60) NOT NULL,
    issue_date DATE NOT NULL DEFAULT CURRENT_DATE,
    due_date DATE,
    subtotal NUMERIC(14,2) NOT NULL DEFAULT 0,
    discount_total NUMERIC(14,2) NOT NULL DEFAULT 0,
    tax_total NUMERIC(14,2) NOT NULL DEFAULT 0,
    total_amount NUMERIC(14,2) NOT NULL DEFAULT 0,
    currency CHAR(3) NOT NULL DEFAULT 'XAF',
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
    created_by UUID REFERENCES public.users(id),
    cancelled_by UUID REFERENCES public.users(id),
    cancelled_at TIMESTAMPTZ,
    cancellation_reason TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT invoice_enrollment_fk
        FOREIGN KEY (enrollment_id, school_id)
        REFERENCES public.enrollments(id, school_id),

    CONSTRAINT invoice_number_unique
        UNIQUE (school_id, invoice_number),

    CONSTRAINT invoice_amounts_check
        CHECK (
            subtotal >= 0
            AND discount_total >= 0
            AND tax_total >= 0
            AND total_amount >= 0
        ),

    CONSTRAINT invoice_id_school_unique
        UNIQUE (id, school_id)
);


-- 4. LIGNES DE FACTURES
CREATE TABLE IF NOT EXISTS public.invoice_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    invoice_id UUID NOT NULL,
    fee_type_id UUID,
    description VARCHAR(250) NOT NULL,
    quantity NUMERIC(10,2) NOT NULL DEFAULT 1
        CHECK (quantity > 0),
    unit_price NUMERIC(14,2) NOT NULL
        CHECK (unit_price >= 0),
    discount_amount NUMERIC(14,2) NOT NULL DEFAULT 0
        CHECK (discount_amount >= 0),
    line_total NUMERIC(14,2) NOT NULL
        CHECK (line_total >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT invoice_item_invoice_fk
        FOREIGN KEY (invoice_id, school_id)
        REFERENCES public.invoices(id, school_id),

    CONSTRAINT invoice_item_fee_type_fk
        FOREIGN KEY (fee_type_id, school_id)
        REFERENCES public.fee_types(id, school_id)
);


-- 5. REDUCTIONS ET BOURSES
CREATE TABLE IF NOT EXISTS public.student_financial_aid (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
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
    approved_by UUID REFERENCES public.users(id),
    approved_at TIMESTAMPTZ,
    created_by UUID REFERENCES public.users(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT financial_aid_enrollment_fk
        FOREIGN KEY (enrollment_id, school_id)
        REFERENCES public.enrollments(id, school_id),

    CONSTRAINT financial_aid_dates_check
        CHECK (end_date IS NULL OR end_date >= start_date),

    CONSTRAINT financial_aid_percentage_check
        CHECK (
            calculation_type <> 'percentage'
            OR amount <= 100
        ),

    CONSTRAINT financial_aid_id_school_unique
        UNIQUE (id, school_id)
);


-- 6. PAIEMENTS
CREATE TABLE IF NOT EXISTS public.payments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    payment_number VARCHAR(60) NOT NULL,
    payment_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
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
    received_by UUID REFERENCES public.users(id),
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT payment_number_unique
        UNIQUE (school_id, payment_number),

    CONSTRAINT payment_id_school_unique
        UNIQUE (id, school_id)
);


-- 7. AFFECTATION DES PAIEMENTS AUX FACTURES
-- Permet les paiements partiels et les paiements
-- couvrant plusieurs factures.

CREATE TABLE IF NOT EXISTS public.payment_allocations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    payment_id UUID NOT NULL,
    invoice_id UUID NOT NULL,
    allocated_amount NUMERIC(14,2) NOT NULL
        CHECK (allocated_amount > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT allocation_payment_fk
        FOREIGN KEY (payment_id, school_id)
        REFERENCES public.payments(id, school_id),

    CONSTRAINT allocation_invoice_fk
        FOREIGN KEY (invoice_id, school_id)
        REFERENCES public.invoices(id, school_id),

    CONSTRAINT allocation_id_school_unique
        UNIQUE (id, school_id)
);


-- 8. REÇUS DE PAIEMENT
CREATE TABLE IF NOT EXISTS public.payment_receipts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    payment_id UUID NOT NULL,
    receipt_number VARCHAR(60) NOT NULL,
    issued_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    issued_by UUID REFERENCES public.users(id),
    document_url TEXT,
    status VARCHAR(20) NOT NULL DEFAULT 'issued'
        CHECK (status IN ('issued', 'cancelled')),
    cancellation_reason TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT receipt_payment_fk
        FOREIGN KEY (payment_id, school_id)
        REFERENCES public.payments(id, school_id),

    CONSTRAINT receipt_payment_unique
        UNIQUE (payment_id),

    CONSTRAINT receipt_number_unique
        UNIQUE (school_id, receipt_number)
);


-- 9. CATEGORIES DE DEPENSES
CREATE TABLE IF NOT EXISTS public.expense_categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    category_name VARCHAR(120) NOT NULL,
    description TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT expense_category_unique
        UNIQUE (school_id, category_name),

    CONSTRAINT expense_category_id_school_unique
        UNIQUE (id, school_id)
);


-- 10. DEPENSES DE L'ETABLISSEMENT
CREATE TABLE IF NOT EXISTS public.expenses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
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
    created_by UUID REFERENCES public.users(id),
    approved_by UUID REFERENCES public.users(id),
    approved_at TIMESTAMPTZ,
    paid_by UUID REFERENCES public.users(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT expense_category_fk
        FOREIGN KEY (category_id, school_id)
        REFERENCES public.expense_categories(id, school_id),

    CONSTRAINT expense_number_unique
        UNIQUE (school_id, expense_number),

    CONSTRAINT expense_id_school_unique
        UNIQUE (id, school_id)
);


-- 11. SESSIONS DE CAISSE
CREATE TABLE IF NOT EXISTS public.cash_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    session_number VARCHAR(60) NOT NULL,
    opened_by UUID NOT NULL REFERENCES public.users(id),
    opened_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    opening_balance NUMERIC(14,2) NOT NULL DEFAULT 0
        CHECK (opening_balance >= 0),
    expected_closing_balance NUMERIC(14,2),
    actual_closing_balance NUMERIC(14,2),
    difference NUMERIC(14,2),
    closed_by UUID REFERENCES public.users(id),
    closed_at TIMESTAMPTZ,
    status VARCHAR(20) NOT NULL DEFAULT 'open'
        CHECK (status IN ('open', 'closed', 'reconciled')),
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT cash_session_number_unique
        UNIQUE (school_id, session_number),

    CONSTRAINT cash_session_id_school_unique
        UNIQUE (id, school_id)
);


-- 12. MOUVEMENTS DE CAISSE
CREATE TABLE IF NOT EXISTS public.cash_transactions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
    cash_session_id UUID NOT NULL,
    transaction_type VARCHAR(20) NOT NULL
        CHECK (transaction_type IN (
            'income',
            'expense',
            'adjustment'
        )),
    source_type VARCHAR(30),
    source_id UUID,
    description TEXT NOT NULL,
    amount NUMERIC(14,2) NOT NULL CHECK (amount > 0),
    currency CHAR(3) NOT NULL DEFAULT 'XAF',
    recorded_by UUID REFERENCES public.users(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT cash_transaction_session_fk
        FOREIGN KEY (cash_session_id, school_id)
        REFERENCES public.cash_sessions(id, school_id)
);


-- 13. REMBOURSEMENTS
CREATE TABLE IF NOT EXISTS public.payment_refunds (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    school_id UUID NOT NULL REFERENCES public.schools(id),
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
    requested_by UUID REFERENCES public.users(id),
    approved_by UUID REFERENCES public.users(id),
    completed_by UUID REFERENCES public.users(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT refund_payment_fk
        FOREIGN KEY (payment_id, school_id)
        REFERENCES public.payments(id, school_id),

    CONSTRAINT refund_number_unique
        UNIQUE (school_id, refund_number)
);


-- 14. INDEX DE RECHERCHE
CREATE INDEX IF NOT EXISTS idx_fee_schedules_year
ON public.fee_schedules(school_id, academic_year_id);

CREATE INDEX IF NOT EXISTS idx_invoices_enrollment
ON public.invoices(school_id, enrollment_id);

CREATE INDEX IF NOT EXISTS idx_invoices_status
ON public.invoices(school_id, status);

CREATE INDEX IF NOT EXISTS idx_invoice_items_invoice
ON public.invoice_items(school_id, invoice_id);

CREATE INDEX IF NOT EXISTS idx_financial_aid_enrollment
ON public.student_financial_aid(school_id, enrollment_id);

CREATE INDEX IF NOT EXISTS idx_payments_date
ON public.payments(school_id, payment_date);

CREATE INDEX IF NOT EXISTS idx_payment_allocations_invoice
ON public.payment_allocations(school_id, invoice_id);

CREATE INDEX IF NOT EXISTS idx_expenses_date
ON public.expenses(school_id, expense_date);

CREATE INDEX IF NOT EXISTS idx_cash_sessions_status
ON public.cash_sessions(school_id, status);

CREATE INDEX IF NOT EXISTS idx_cash_transactions_session
ON public.cash_transactions(school_id, cash_session_id);

CREATE INDEX IF NOT EXISTS idx_payment_refunds_payment
ON public.payment_refunds(school_id, payment_id);


-- 15. MISE A JOUR AUTOMATIQUE DES DATES
DROP TRIGGER IF EXISTS update_fee_schedules_updated_at
ON public.fee_schedules;

CREATE TRIGGER update_fee_schedules_updated_at
BEFORE UPDATE ON public.fee_schedules
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS update_invoices_updated_at
ON public.invoices;

CREATE TRIGGER update_invoices_updated_at
BEFORE UPDATE ON public.invoices
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS update_payments_updated_at
ON public.payments;

CREATE TRIGGER update_payments_updated_at
BEFORE UPDATE ON public.payments
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS update_expenses_updated_at
ON public.expenses;

CREATE TRIGGER update_expenses_updated_at
BEFORE UPDATE ON public.expenses
FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

COMMIT;
  
