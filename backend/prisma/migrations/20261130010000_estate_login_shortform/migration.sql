ALTER TABLE "estates" ADD COLUMN IF NOT EXISTS "login_shortform" VARCHAR(40);
CREATE UNIQUE INDEX IF NOT EXISTS "estates_login_shortform_key" ON "estates"("login_shortform");
