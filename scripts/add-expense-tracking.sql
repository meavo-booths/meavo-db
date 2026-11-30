-- Expense tracking schema (owner: gateway, meavo.app).
--   User.expenseAdmin: boolean flag granting access to the Expense Admin overview and event management.
--   ExpenseEvent: admin-created events/trips (e.g. offsites) employees can link expenses to.
--   Expense: individual employee expense claims with mandatory receipt metadata and status tracking.
-- Additive and idempotent: safe to run twice; existing rows and older clients are unaffected.
-- Apply: scripts/apply-sql.sh staging scripts/add-expense-tracking.sql

BEGIN;

DO $$ BEGIN
  CREATE TYPE "ExpenseEventStatus" AS ENUM ('OPEN', 'CLOSED');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  CREATE TYPE "ExpenseCurrency" AS ENUM ('GBP', 'EUR', 'BGN', 'USD');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  CREATE TYPE "ExpenseCategory" AS ENUM ('TRAVEL', 'ACCOMMODATION', 'MEALS', 'SUPPLIES', 'SOFTWARE', 'OTHER');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  CREATE TYPE "ExpensePaymentMethod" AS ENUM ('PERSONAL', 'COMPANY_CARD');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  CREATE TYPE "ExpenseStatus" AS ENUM ('SUBMITTED', 'APPROVED', 'REIMBURSED', 'REJECTED');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

ALTER TABLE "User" ADD COLUMN IF NOT EXISTS "expenseAdmin" BOOLEAN NOT NULL DEFAULT false;

CREATE TABLE IF NOT EXISTS "ExpenseEvent" (
    "id" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "description" TEXT,
    "startDate" DATE,
    "endDate" DATE,
    "status" "ExpenseEventStatus" NOT NULL DEFAULT 'OPEN',
    "createdById" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "ExpenseEvent_pkey" PRIMARY KEY ("id")
);

CREATE TABLE IF NOT EXISTS "Expense" (
    "id" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "eventId" TEXT,
    "expenseDate" DATE NOT NULL,
    "amount" DECIMAL(12,2) NOT NULL,
    "currency" "ExpenseCurrency" NOT NULL DEFAULT 'GBP',
    "category" "ExpenseCategory" NOT NULL DEFAULT 'OTHER',
    "paymentMethod" "ExpensePaymentMethod" NOT NULL DEFAULT 'PERSONAL',
    "description" TEXT NOT NULL DEFAULT '',
    "status" "ExpenseStatus" NOT NULL DEFAULT 'SUBMITTED',
    "reviewedById" TEXT,
    "reviewedAt" TIMESTAMP(3),
    "rejectionReason" TEXT,
    "reimbursedAt" TIMESTAMP(3),
    "receiptStorageKey" TEXT NOT NULL,
    "receiptFileName" TEXT NOT NULL,
    "receiptMimeType" TEXT NOT NULL,
    "receiptSize" INTEGER NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "Expense_pkey" PRIMARY KEY ("id")
);

CREATE INDEX IF NOT EXISTS "ExpenseEvent_status_startDate_idx" ON "ExpenseEvent"("status", "startDate");

CREATE INDEX IF NOT EXISTS "Expense_userId_expenseDate_idx" ON "Expense"("userId", "expenseDate");
CREATE INDEX IF NOT EXISTS "Expense_eventId_status_idx" ON "Expense"("eventId", "status");
CREATE INDEX IF NOT EXISTS "Expense_status_expenseDate_idx" ON "Expense"("status", "expenseDate");
CREATE INDEX IF NOT EXISTS "Expense_reviewedById_idx" ON "Expense"("reviewedById");

DO $$ BEGIN
  ALTER TABLE "ExpenseEvent" ADD CONSTRAINT "ExpenseEvent_createdById_fkey"
    FOREIGN KEY ("createdById") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  ALTER TABLE "Expense" ADD CONSTRAINT "Expense_userId_fkey"
    FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  ALTER TABLE "Expense" ADD CONSTRAINT "Expense_eventId_fkey"
    FOREIGN KEY ("eventId") REFERENCES "ExpenseEvent"("id") ON DELETE SET NULL ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  ALTER TABLE "Expense" ADD CONSTRAINT "Expense_reviewedById_fkey"
    FOREIGN KEY ("reviewedById") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

COMMIT;
