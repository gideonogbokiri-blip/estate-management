-- Platform-wide configuration (for example the resident payment fee rate).
CREATE TABLE IF NOT EXISTS "platform_settings" (
    "key" VARCHAR(80) NOT NULL,
    "value" VARCHAR(500) NOT NULL,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "platform_settings_pkey" PRIMARY KEY ("key")
);
