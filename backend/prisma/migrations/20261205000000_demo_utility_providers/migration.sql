-- Demo-only utility and mobile provider catalogue for the Terra Crest estate.
-- All definitions are ACTIVE and demo: ordering them posts to the internal
-- clearing account only. No real meter, STS token or network provider is contacted.

INSERT INTO "estate_service_definitions"
  ("id", "estate_id", "code", "name", "description", "category", "provider", "amount", "currency", "demo", "status", "created_by_id", "created_at", "updated_at")
SELECT
  v.id::uuid,
  e.id,
  v.code,
  v.name,
  v.description,
  v.category,
  v.provider,
  v.amount,
  'NGN',
  true,
  'ACTIVE',
  COALESCE(
    (SELECT m.user_id FROM estate_memberships m WHERE m.estate_id = e.id ORDER BY m.created_at LIMIT 1),
    (SELECT id FROM users LIMIT 1)
  ),
  CURRENT_TIMESTAMP,
  CURRENT_TIMESTAMP
FROM estates e
CROSS JOIN (VALUES
  ('a1000000-0000-4000-8000-000000000001', 'ELEC-DEMO', 'Demo Electricity Token', 'Simulated prepaid electricity top-up. No real meter is credited.', 'utilities', 'DEMO-EKEDC', 10000),
  ('a1000000-0000-4000-8000-000000000006', 'ELEC-BDEC', 'Demo BDEC Electricity', 'Simulated BDEC prepaid electricity top-up. No real meter is credited.', 'utilities', 'BDEC', 10000),
  ('a1000000-0000-4000-8000-000000000002', 'AIRTIME-MTN', 'Demo MTN Airtime', 'Simulated MTN airtime top-up for the household.', 'airtime', 'MTN', 2000),
  ('a1000000-0000-4000-8000-000000000003', 'AIRTIME-GLO', 'Demo Glo Airtime', 'Simulated Glo airtime top-up for the household.', 'airtime', 'GLO', 2000),
  ('a1000000-0000-4000-8000-000000000004', 'AIRTIME-AIRTEL', 'Demo Airtel Airtime', 'Simulated Airtel airtime top-up for the household.', 'airtime', 'AIRTEL', 2000),
  ('a1000000-0000-4000-8000-000000000005', 'AIRTIME-9MOBILE', 'Demo 9mobile Airtime', 'Simulated 9mobile airtime top-up for the household.', 'airtime', '9MOBILE', 2000)
) AS v(id, code, name, description, category, provider, amount)
WHERE e.name = 'Terra Crest'
ON CONFLICT ("estate_id", "code") DO NOTHING;
