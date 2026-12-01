-- AI connector / MCP sign-in and usage log (owner: sales, sales.meavo.app).
--   McpOAuthClient: AI apps (Claude, ChatGPT, Gemini) allowed to start the connector sign-in.
--   McpOAuthCode:   one-time sign-in codes (stored hashed).
--   McpOAuthToken:  access and refresh tokens (stored hashed).
--   McpToolCallLog: one row per connector tool call (who asked what, through which AI app).
-- Additive and idempotent: safe to run twice; existing rows and older clients are unaffected.
-- Apply: scripts/apply-sql.sh staging scripts/add-mcp-connector.sql

BEGIN;

CREATE TABLE IF NOT EXISTS "McpOAuthClient" (
    "id" TEXT NOT NULL,
    "clientId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "redirectUris" TEXT[],
    "registration" TEXT NOT NULL,
    "secretHash" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    "lastUsedAt" TIMESTAMP(3),

    CONSTRAINT "McpOAuthClient_pkey" PRIMARY KEY ("id")
);

CREATE TABLE IF NOT EXISTS "McpOAuthCode" (
    "id" TEXT NOT NULL,
    "codeHash" TEXT NOT NULL,
    "clientRowId" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "redirectUri" TEXT NOT NULL,
    "codeChallenge" TEXT NOT NULL,
    "resource" TEXT NOT NULL,
    "scope" TEXT NOT NULL DEFAULT '',
    "expiresAt" TIMESTAMP(3) NOT NULL,
    "usedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "McpOAuthCode_pkey" PRIMARY KEY ("id")
);

CREATE TABLE IF NOT EXISTS "McpOAuthToken" (
    "id" TEXT NOT NULL,
    "grantId" TEXT NOT NULL,
    "accessTokenHash" TEXT NOT NULL,
    "refreshTokenHash" TEXT NOT NULL,
    "clientRowId" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "resource" TEXT NOT NULL,
    "scope" TEXT NOT NULL DEFAULT '',
    "accessExpiresAt" TIMESTAMP(3) NOT NULL,
    "refreshExpiresAt" TIMESTAMP(3) NOT NULL,
    "revokedAt" TIMESTAMP(3),
    "lastUsedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "McpOAuthToken_pkey" PRIMARY KEY ("id")
);

CREATE TABLE IF NOT EXISTS "McpToolCallLog" (
    "id" TEXT NOT NULL,
    "app" TEXT NOT NULL,
    "userId" TEXT,
    "clientName" TEXT,
    "tool" TEXT NOT NULL,
    "arguments" JSONB,
    "rowCount" INTEGER,
    "durationMs" INTEGER NOT NULL,
    "error" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "McpToolCallLog_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX IF NOT EXISTS "McpOAuthClient_clientId_key" ON "McpOAuthClient"("clientId");
CREATE UNIQUE INDEX IF NOT EXISTS "McpOAuthCode_codeHash_key" ON "McpOAuthCode"("codeHash");
CREATE INDEX IF NOT EXISTS "McpOAuthCode_clientRowId_idx" ON "McpOAuthCode"("clientRowId");
CREATE INDEX IF NOT EXISTS "McpOAuthCode_userId_idx" ON "McpOAuthCode"("userId");
CREATE INDEX IF NOT EXISTS "McpOAuthCode_expiresAt_idx" ON "McpOAuthCode"("expiresAt");
CREATE UNIQUE INDEX IF NOT EXISTS "McpOAuthToken_accessTokenHash_key" ON "McpOAuthToken"("accessTokenHash");
CREATE UNIQUE INDEX IF NOT EXISTS "McpOAuthToken_refreshTokenHash_key" ON "McpOAuthToken"("refreshTokenHash");
CREATE INDEX IF NOT EXISTS "McpOAuthToken_grantId_idx" ON "McpOAuthToken"("grantId");
CREATE INDEX IF NOT EXISTS "McpOAuthToken_clientRowId_idx" ON "McpOAuthToken"("clientRowId");
CREATE INDEX IF NOT EXISTS "McpOAuthToken_userId_idx" ON "McpOAuthToken"("userId");
CREATE INDEX IF NOT EXISTS "McpOAuthToken_refreshExpiresAt_idx" ON "McpOAuthToken"("refreshExpiresAt");
CREATE INDEX IF NOT EXISTS "McpToolCallLog_createdAt_idx" ON "McpToolCallLog"("createdAt");
CREATE INDEX IF NOT EXISTS "McpToolCallLog_userId_createdAt_idx" ON "McpToolCallLog"("userId", "createdAt");
CREATE INDEX IF NOT EXISTS "McpToolCallLog_tool_createdAt_idx" ON "McpToolCallLog"("tool", "createdAt");

DO $$ BEGIN
  ALTER TABLE "McpOAuthCode" ADD CONSTRAINT "McpOAuthCode_clientRowId_fkey"
    FOREIGN KEY ("clientRowId") REFERENCES "McpOAuthClient"("id") ON DELETE CASCADE ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  ALTER TABLE "McpOAuthCode" ADD CONSTRAINT "McpOAuthCode_userId_fkey"
    FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  ALTER TABLE "McpOAuthToken" ADD CONSTRAINT "McpOAuthToken_clientRowId_fkey"
    FOREIGN KEY ("clientRowId") REFERENCES "McpOAuthClient"("id") ON DELETE CASCADE ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  ALTER TABLE "McpOAuthToken" ADD CONSTRAINT "McpOAuthToken_userId_fkey"
    FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  ALTER TABLE "McpToolCallLog" ADD CONSTRAINT "McpToolCallLog_userId_fkey"
    FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

COMMIT;
