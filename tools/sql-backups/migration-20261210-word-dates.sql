-- Migration: add played-date + game# to daily word leaderboard; last-played date for free words.
-- 42P13: Postgres rejects in-place return-shape changes => DROP + CREATE both functions.
DROP FUNCTION IF EXISTS public.tw_dashboard_stats(text);
DROP FUNCTION IF EXISTS public.tw_dashboard_stats_impl();

CREATE OR REPLACE FUNCTION public.tw_dashboard_stats_impl()
 RETURNS TABLE(total_visits bigint, daily_games bigint, daily_wins bigint, daily_solve_rate numeric, daily_hard_share numeric, daily_guess_distribution jsonb, daily_counts jsonb, daily_words jsonb, free_games bigint, free_wins bigint, free_solve_rate numeric, free_hard_share numeric, free_guess_distribution jsonb, free_words jsonb)
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT
    (SELECT count(*) FROM tw_events WHERE event = 'visit')::bigint,
    (SELECT count(*) FROM tw_events WHERE event = 'game_end' AND mode = 'daily')::bigint,
    (SELECT count(*) FROM tw_events WHERE event = 'game_end' AND mode = 'daily' AND won)::bigint,
    COALESCE((SELECT round(100.0 * count(*) FILTER (WHERE won) / count(*), 1)
      FROM tw_events WHERE event = 'game_end' AND mode = 'daily'), 0)::numeric,
    COALESCE((SELECT round(100.0 * count(*) FILTER (WHERE hard_mode) / count(*), 1)
      FROM tw_events WHERE event = 'game_end' AND mode = 'daily'), 0)::numeric,
    (SELECT COALESCE(jsonb_object_agg(t, n), '{}'::jsonb) FROM (
      SELECT tries AS t, count(*) AS n FROM tw_events
      WHERE event = 'game_end' AND mode = 'daily' AND won GROUP BY tries ORDER BY tries) d),
    (SELECT COALESCE(jsonb_object_agg(g, n ORDER BY g), '{}'::jsonb) FROM (
      SELECT game_number::text AS g, count(DISTINCT (ts::date, user_agent)) AS n
      FROM tw_events WHERE event = 'game_end' AND mode = 'daily' AND game_number IS NOT NULL
      GROUP BY game_number::text) c),
    (SELECT COALESCE(jsonb_object_agg(answer, jsonb_build_object(
      'plays', p, 'wins', w, 'avg_tries', round(a::numeric, 2), 'date', played_on, 'game', g)), '{}'::jsonb) FROM (
      SELECT answer, count(*) AS p, count(*) FILTER (WHERE won) AS w, avg(tries) AS a,
             max(game_number) AS g,
             to_char(date '2026-11-01' + (max(game_number) - 1) * interval '1 day', 'YYYY-MM-DD') AS played_on
      FROM tw_events WHERE event = 'game_end' AND mode = 'daily' AND answer IS NOT NULL GROUP BY answer) f),
    (SELECT count(*) FROM tw_events WHERE event = 'game_end' AND mode = 'free')::bigint,
    (SELECT count(*) FROM tw_events WHERE event = 'game_end' AND mode = 'free' AND won)::bigint,
    COALESCE((SELECT round(100.0 * count(*) FILTER (WHERE won) / count(*), 1)
      FROM tw_events WHERE event = 'game_end' AND mode = 'free'), 0)::numeric,
    COALESCE((SELECT round(100.0 * count(*) FILTER (WHERE hard_mode) / count(*), 1)
      FROM tw_events WHERE event = 'game_end' AND mode = 'free'), 0)::numeric,
    (SELECT COALESCE(jsonb_object_agg(t, n), '{}'::jsonb) FROM (
      SELECT tries AS t, count(*) AS n FROM tw_events
      WHERE event = 'game_end' AND mode = 'free' AND won GROUP BY tries ORDER BY tries) d),
    (SELECT COALESCE(jsonb_object_agg(answer, jsonb_build_object(
      'plays', p, 'wins', w, 'avg_tries', round(a::numeric, 2), 'date', played_on)), '{}'::jsonb) FROM (
      SELECT answer, count(*) AS p, count(*) FILTER (WHERE won) AS w, avg(tries) AS a,
             to_char(max(ts) AT TIME ZONE 'America/New_York', 'YYYY-MM-DD') AS played_on
      FROM tw_events WHERE event = 'game_end' AND mode = 'free' AND answer IS NOT NULL GROUP BY answer) f)
$function$;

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
$function$;
