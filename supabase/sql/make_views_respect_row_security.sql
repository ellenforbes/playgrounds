-- Makes these two views follow the permissions and Row-Level Security of whoever is reading them,
-- instead of the view's owner. The tables behind them are publicly readable, so the data shown
-- should be the same. Safe to run more than once.

ALTER VIEW public.playgrounds_search SET (security_invoker = on);
ALTER VIEW public.childcare_qld_with_url SET (security_invoker = on);

-- Check: reads both views as the public would. Both "fixed" columns should be true, and the counts
-- shouldn't be 0.
BEGIN;
SET LOCAL ROLE anon;
SELECT (SELECT 'security_invoker=on' = ANY (reloptions) FROM pg_class WHERE oid = 'public.playgrounds_search'::regclass) AS playgrounds_fixed,
       (SELECT 'security_invoker=on' = ANY (reloptions) FROM pg_class WHERE oid = 'public.childcare_qld_with_url'::regclass) AS childcare_fixed,
       (SELECT count(*) FROM public.playgrounds_search) AS playgrounds,
       (SELECT count(*) FROM public.childcare_qld_with_url) AS childcare_centres;
COMMIT;
