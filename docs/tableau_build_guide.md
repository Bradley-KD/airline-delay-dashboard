# Tableau build guide (Phase 8)

A step-by-step guide to building the dashboard in Tableau Public from the CSVs in `data/processed/`. Field names below match the CSV headers exactly. Tableau shows them in title case (`delayed_flights` appears as *Delayed Flights*).

**Target values for checking.** With no filters applied, the dashboard must show:

| On-time % | Avg arrival delay | Delay minutes | Est. cost (at $98.41) |
| ---: | ---: | ---: | ---: |
| 77.7% | 8.5 min | 118,781,929 | $11.69B |

## 1. Connect the data

1. Open Tableau Public → **Connect → Text file**, and open `data/processed/carrier_summary.csv`.
2. Add each other CSV as its **own data source** (Data → New Data Source): `route_summary.csv`, `cause_by_month.csv`, `time_heatmap.csv`, `airport_summary.csv` and `kpi.csv`. They have different levels of detail, so don't join them into one table.
3. In every data source, set the field types:
   - `month`, `dow` and `dep_hour` → **Number (whole)**, then right-click → **Convert to Dimension**
   - `latitude` and `longitude` → **Geographic Role → Latitude / Longitude**
   - `state` → **Geographic Role → State/Province**
   - `airport` → **Geographic Role → Airport**
4. Rename the data sources (right-click → Rename) to `Carrier`, `Route`, `Cause`, `Time`, `Airport` and `KPI check`.

## 2. Shared calculated fields

Create these in the data source named in brackets. Right-click in the Data pane → **Create Calculated Field**.

**Month Name** (every source that has `month`):
```
DATENAME('month', MAKEDATE(2025, [Month], 1))
```
Sort it by `month`: right-click → Sort → by field `Month`, ascending.

**Day Name** (`Time`):
```
CASE [Dow] WHEN 0 THEN "Sun" WHEN 1 THEN "Mon" WHEN 2 THEN "Tue" WHEN 3 THEN "Wed"
WHEN 4 THEN "Thu" WHEN 5 THEN "Fri" WHEN 6 THEN "Sat" END
```

**On-Time %** (`Carrier`, `Route`, `Time`, `Airport`). Format it as a percentage with 1 decimal:
```
1 - SUM([Delayed Flights]) / SUM([Flights])
```

**Delay Rate** (same sources, same format):
```
SUM([Delayed Flights]) / SUM([Flights])
```

**Avg Arrival Delay** (`Carrier`, `Route`). Format as a number with 1 decimal and the suffix " min":
```
SUM([Sum Arr Delay]) / SUM([Flights])
```

**Cancel Rate** (`Carrier`). Format as a percentage with 2 decimals:
```
SUM([Cancelled Flights]) / SUM([Scheduled Flights])
```

**Late Aircraft Share** (`Time`):
```
SUM([Late Aircraft Delay Min]) / SUM([Attributed Delay Min])
```

**Cause Share** (`Cause`). This is a table calculation, so set Compute Using to the cause dimension:
```
SUM([Minutes]) / TOTAL(SUM([Minutes]))
```

## 3. Parameters

Create these from the Data pane menu → **Create Parameter**:

| Parameter | Type | Current value | Range |
| --- | --- | --- | --- |
| Cost per Minute | Float | 98.41 | 50 to 200, step 1. Display format: currency |
| Top N | Integer | 10 | 5 to 25, step 1 |

Right-click each parameter → **Show Parameter**.

Then add **Delay Cost** to `Carrier`, `Route` and `Airport`. Format it as currency in billions or millions (Format → Numbers → Currency (Custom) → Display units):
```
SUM([Delay Minutes]) * [Cost per Minute]
```

## 4. Cause colours

Use one colour per cause on every sheet. This palette is colour-blind safe (Okabe–Ito):

| Cause | Colour |
| --- | --- |
| Late aircraft | `#D55E00` (vermillion) |
| Carrier | `#0072B2` (blue) |
| NAS | `#009E73` (green) |
| Weather | `#56B4E9` (sky blue) |
| Security | `#999999` (grey) |

Assign them once in the `Cause` source: drag `Cause` to Colour → Edit Colours. Then reuse the same hex codes in the measure-based sheets.

## 5. Build the sheets

Name each sheet exactly as below; the dashboard layout refers to these names.

**1. KPI tiles** (`Carrier`)
- Build one sheet per tile so each can be sized independently: `KPI – On-time`, `KPI – Avg delay`, `KPI – Delay minutes`, `KPI – Cost`.
- On each sheet, drop the measure (On-Time %, Avg Arrival Delay, SUM(Delay Minutes) or Delay Cost) on **Text**.
- Mark type: **Text**. Font size 28, bold.
- Add a small label above the number, such as "On-time arrivals".
- Optional fifth tile: Cancel Rate.

**2. Top routes** (`Route`)
- Rows: `Route`. Columns: SUM(`Delay Minutes`). Sort descending.
- Drag `Route` to Filters → **Top** tab → By field → Top **[Top N]** by SUM(`Delay Minutes`).
- Colour: Delay Rate, sequential orange.
- Tooltip:
  ```
  <Origin City> → <Dest City>
  Flights: <SUM(Flights)>
  Delayed: <AGG(Delay Rate)>
  Delay minutes: <SUM(Delay Minutes)>
  Estimated cost: <AGG(Delay Cost)>
  ```
- On the Carrier and Month filters for this sheet, right-click → **Add to Context**. Otherwise Top N is calculated before the filters are applied.

**3. Cause mix by month** (`Cause`)
- Columns: `Month Name`. Rows: SUM(`Minutes`). Colour: `Cause` (the colours above).
- Mark type: Bar (stacked).
- Tooltip: Cause, minutes, Cause Share.
- Alternative: a treemap of `Cause` sized by SUM(`Minutes`).

**4. Delay heatmap** (`Time`)
- Columns: `Day Name`, ordered Sun to Sat (right-click → Sort → Manual). Rows: `Month Name`.
- Mark type: **Square**. Colour: Delay Rate, sequential, 1 decimal.
- Label: Delay Rate (optional).
- This shows the summer and December peaks and the Sunday peak.

**5. Delay by hour of day** (`Time`)
- Columns: `Dep Hour` (continuous, 0–23). Rows: Delay Rate.
- Add Late Aircraft Share as a second axis: drag it to Rows, then right-click → **Dual Axis**. Do **not** synchronise the axes.
- Mark types: line for Delay Rate, line with a dashed pattern for Late Aircraft Share.
- Add an annotation at 19:00: "Delay rate peaks at 32.6%; half of the delay is knock-on from late aircraft".

**6. Airport map** (`Airport`)
- Double-click `Longitude` and `Latitude`.
- Detail: `Airport`. Size: SUM(`Delay Minutes`). Colour: Delay Rate.
- Tooltip: airport name, city, flights, delay rate, delay minutes, Delay Cost.
- Map → Background Maps → **Light**.
- Hawaii, Alaska and the territories will be off-screen; set the default view to the lower 48 states.

**7. Carrier comparison** (`Carrier`)
- Rows: `Carrier Name`, sorted by On-Time %. Columns: On-Time %.
- Mark type: Bar. Add a reference line at the overall average (Analytics pane → Average Line).
- Tooltip: flights, avg delay, delay minutes, Delay Cost, Cancel Rate.

## 6. Make the filters work across sheets

The data sources share field names (`carrier`, `month` and, where present, `origin`), so Tableau can filter across them.

1. On any sheet, add `Carrier Name` (or `Carrier`) and `Month Name` to Filters → right-click → **Show Filter**.
2. On each filter: drop-down menu → **Apply to Worksheets → All Using Related Data Sources**.
3. Check that the related fields are linked: Data → **Edit Blend Relationships** → choose **Automatic**, or add `Carrier` and `Month` as custom links.
4. Filter actions (Dashboard → Actions → Add Action → Filter):
   - **Route click:** source *Top routes*, targets *Cause mix by month* and *Delay heatmap*, run on Select, clearing the selection shows all values.
   - **Carrier click:** source *Carrier comparison*, target all sheets.
   - **Airport click:** source *Airport map*, target *Top routes*, field mapping `airport` → `origin`.

## 7. Assemble the dashboard

1. New Dashboard. Size: **Fixed, 1200 × 1100** (it fits Tableau Public's embed well).
2. Layout, top to bottom:
   - **Title row:** a text box with "US Airline Delays 2025: what drives them and what they cost". Subtitle: "6.9M completed US domestic flights · Source: BTS On-Time Performance, 2025 · Cost at an adjustable $/minute (A4A 2025: $98.41)".
   - **KPI row:** a horizontal container holding the KPI tiles, plus the *Cost per Minute* parameter control on the right.
   - **Middle row:** *Top routes* (left, with the *Top N* control above it) and *Cause mix by month* (right).
   - **Bottom row:** *Delay heatmap*, *Delay by hour of day* and *Carrier comparison*.
   - **Optional second dashboard tab:** *Airport map* full width.
3. Add a "How to read this" text box:
   - A delayed flight arrives 15 or more minutes late.
   - Delay minutes ignore early arrivals.
   - Click a route, carrier or airport to filter the other charts.
   - Change *Cost per Minute* to test other cost assumptions.
4. Add a **Key findings** text box with the five findings from the README, shortened to one line each.

## 8. Phone layout

1. Dashboard pane → **Device Preview → Phone → Add Phone Layout**.
2. Stack the sheets vertically in this order: KPI tiles, Top routes, Cause mix, Delay by hour, Carrier comparison. Hide the heatmap and the map on phone.
3. Put the filters in a collapsible container at the top.

## 9. Quality check before publishing

- [ ] With no filters, the KPI tiles show **77.7% / 8.5 min / 118,781,929 / $11.69B**. Cross-check against `kpi.csv`.
- [ ] Number formats: thousands separators, percentages to 1 decimal, cost in $B or $M.
- [ ] Each cause has the same colour on every sheet.
- [ ] Every filter and click action works without leaving an empty sheet. Try selecting a single carrier, a single month, and both together.
- [ ] Top N responds to the carrier and month filters (they are context filters).
- [ ] Changing Cost per Minute updates the cost tile and every cost tooltip.
- [ ] The phone layout fits without horizontal scrolling.
- [ ] Every tooltip uses plain-language labels ("Delayed", not "AGG(Delay Rate)").

## 10. Publish (Phase 10)

1. **File → Save to Tableau Public**, sign in, and name the workbook *US Airline Delays 2025*.
2. Open the published link in a private browser window and check that it loads and the filters work.
3. Export screenshots (Dashboard → Export Image) into `tableau/screenshots/`: `dashboard.png` plus one image per key view.
4. Save a copy of the packaged workbook (**File → Save As… → .twbx**) into `tableau/`.
5. In `README.md`, fill in the three `TODO` comments: the live link, the screenshot line, and your LinkedIn/portfolio links. Also add a `LICENSE` file.
6. Commit, push, then tag: `git tag v1.0` and `git push --tags`.
