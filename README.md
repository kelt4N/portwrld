# portwrld landing page

The early-access page for portwrld: animated, game-style portfolio worlds for visual artists. Its job is to get artists to apply.

Plain static files, hosted on GitHub Pages. No build step.

| Path | What it is |
| --- | --- |
| `index.html` | The whole page: markup, styles and scripts |
| `vendor/three.min.js` | three.js r128 (MIT), used for the 3D adventurer |
| `fonts/` | Archivo and Gochi Hand (SIL Open Font License), served from this site |
| `supabase/setup.sql` | Creates the tables and access rules the page writes to |

## Settings

Near the bottom of `index.html`:

```js
window.PW={url:'',key:''};
```

`url` is the Supabase project URL and `key` is its **publishable** key. Both are public by design: the database only lets the page add rows, never read them. Never put a secret or service-role key here.

While either value is empty, the form tells applicants that applications aren't open and nothing is counted.

## What gets saved

- `applications`: email, what they make, link to their work, world, timing, traffic source.
- `events`: one row per step of a page load (`visit`, `demo_used`, `cta_click`, `form_started`, `applied`) with the traffic source, device size and referring site. No cookies, no browser storage, no personal details.

## Traffic sources

Add `?from=` to any link you share, for example `?from=pinterest`. It is saved with the visit and the application. `utm_source` works too. Links with neither are saved as `direct`.

## Reading the numbers

In the Supabase dashboard, open the Table Editor (or run these in the SQL Editor):

```sql
select * from experiment_totals;   -- visits, applications, rate
select * from funnel_by_source;    -- the same, per channel, with each step
select * from applications order by created_at desc;
```

Automated browsers and page reloads are not counted as visits.
