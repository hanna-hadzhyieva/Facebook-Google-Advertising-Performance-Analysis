CREATE OR REPLACE FUNCTION pg_temp.decode_url_part(p varchar)
RETURNS varchar AS
$$
SELECT convert_from(
        CAST(
          E'\\x' ||
          string_agg(
            CASE
              WHEN length(r.m[1]) = 1
                THEN encode(convert_to(r.m[1], 'SQL_ASCII'), 'hex')
              ELSE substring(r.m[1] from 2 for 2)
            END,
            ''
          ) AS bytea
        ),
        'UTF8'
      )
FROM regexp_matches(
      replace($1, '+', ' '),
      '%[0-9a-f][0-9a-f]|.',
      'gi'
    ) AS r(m);
$$ LANGUAGE SQL IMMUTABLE STRICT;

--------

with all_joined_data as (
select 
  fabd.ad_date as ad_date,
  fabd.url_parameters as url_parameters,
  'facebook' as source,
  fc.campaign_name as campaign_name,
  fa.adset_name as adset_name,
  coalesce(sum (fabd.spend),0) as total_spend,
  coalesce(SUM(fabd.impressions),0) as total_impressions,
  coalesce(SUM(fabd.reach),0) as total_reach,
  coalesce(SUM(fabd.clicks),0) as total_clicks,
  coalesce(SUM(fabd.leads),0) as total_leads,
  coalesce(SUM(fabd.value),0) as total_value
from public.facebook_ads_basic_daily as fabd
left join public.facebook_campaign as fc
on fabd.campaign_id = fc.campaign_id 
left join public.facebook_adset as fa
on fabd.adset_id = fa.adset_id
where ad_date is not null
group by ad_date, campaign_name, adset_name, url_parameters 
union all
select 
  ad_date,
  url_parameters,
  'google' as source,
  campaign_name,
  adset_name,
  coalesce(sum(spend),0) as total_spend,
  coalesce(SUM(impressions),0) as total_impressions,
  coalesce(SUM(reach),0) as total_reach,
  coalesce(SUM(clicks),0) as total_clicks,
  coalesce(SUM(leads),0) as total_leads,
  coalesce(SUM(value),0) as total_value
from public.google_ads_basic_daily
where ad_date is not null
group by ad_date, campaign_name, adset_name, url_parameters),
decoded_data as(
select 
  ad_date,
  nullif(lower(pg_temp.decode_url_part(
    substring(url_parameters FROM 'utm_campaign=([^&]*)'))),'nan') AS utm_campaign,
  source,
  campaign_name,
  adset_name,
  total_spend,
  total_impressions,
  total_reach,
  total_clicks,
  total_leads,
  total_value
  from all_joined_data)
select 
  ad_date,
  source,
  campaign_name,
  adset_name,
  utm_campaign,
  total_spend,
  total_impressions,
  total_reach,
  total_clicks,
  total_leads,
  total_value
from decoded_data;






























