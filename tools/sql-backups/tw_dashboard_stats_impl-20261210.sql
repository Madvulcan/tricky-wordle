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
    (SELECT COALESCE(jsonb_object_agg(answer, jsonb_build_object('plays', p, 'wins', w, 'avg_tries', round(a::numeric, 2))), '{}'::jsonb) FROM (
      SELECT answer, count(*) AS p, count(*) FILTER (WHERE won) AS w, avg(tries) AS a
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
    (SELECT COALESCE(jsonb_object_agg(answer, jsonb_build_object('plays', p, 'wins', w, 'avg_tries', round(a::numeric, 2))), '{}'::jsonb) FROM (
      SELECT answer, count(*) AS p, count(*) FILTER (WHERE won) AS w, avg(tries) AS a
      FROM tw_events WHERE event = 'game_end' AND mode = 'free' AND answer IS NOT NULL GROUP BY answer) f)
$function$

