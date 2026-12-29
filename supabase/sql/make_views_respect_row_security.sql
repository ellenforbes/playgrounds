-- Makes these two views follow the permissions and Row-Level Security of whoever is reading them,
-- instead of the view's owner. The tables behind them are publicly readable, so the data shown
-- should be the same. Safe to run more than once.

ALTER VIEW public.playgrounds_search SET (security_invoker = on);
ALTER VIEW public.childcare_qld_with_url SET (security_invoker = on);

-- Check: reads both views as the public would. It should show row counts and no error.
BEGIN;
SET LOCAL ROLE anon;
SELECT (SELECT count(*) FROM public.playgrounds_search) AS playgrounds_search,
       (SELECT count(*) FROM public.childcare_qld_with_url) AS childcare_qld_with_url;
COMMIT;
