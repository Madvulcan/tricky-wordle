CREATE OR REPLACE FUNCTION public.tw_dashboard_stats(dashboard_key text DEFAULT ''::text)
 RETURNS TABLE(total_visits bigint, daily_games bigint, daily_wins bigint, daily_solve_rate numeric, daily_hard_share numeric, daily_guess_distribution jsonb, daily_counts jsonb, daily_words jsonb, free_games bigint, free_wins bigint, free_solve_rate numeric, free_hard_share numeric, free_guess_distribution jsonb, free_words jsonb)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF dashboard_key IS NULL OR dashboard_key <> (SELECT secret FROM public.tw_dashboard_keys LIMIT 1) THEN
    RAISE EXCEPTION 'invalid dashboard key';
  END IF;
  RETURN QUERY SELECT * FROM public.tw_dashboard_stats_impl();
END;
$function$

