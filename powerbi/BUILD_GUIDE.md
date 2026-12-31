# Power BI build guide

This guide builds the 3-page RetailLens report in Power BI Desktop, from an empty file to a finished report, one click at a time. Plan on 2 to 3 hours the first time.

Keep [CHECKLIST.md](CHECKLIST.md) open next to it. Tick each step there as you finish it, and use its last section to check that the numbers match the SQL.

**Files you will use (all in `powerbi/`)**
- `measures.dax`: every measure to paste, each with its format.
- `retaillens_theme.json`: the colours and fonts.
- `CHECKLIST.md`: the tick list, the number checks and the export list.

**Words used in this guide**

| Word | Where it is in Power BI Desktop |
|---|---|
| **Report view / Table view / Model view** | the three icons on the far left edge, top to bottom |
| **Data pane** | right side: your tables and their fields |
| **Visualizations pane** | right side: the visual icons, and below them the field "wells" (X-axis, Y-axis, Values, ...) |
| **Format visual** | the paintbrush icon in the Visualizations pane |
| **Filters pane** | the panel between the canvas and Visualizations. "Filters on this visual" applies only to the selected visual |

---

## Step 0. Before you start

1. Start Docker Desktop. In the project folder, run:
   ```powershell
   cd C:\Users\ianik\Downloads\RetailLens_Day1\retaillens
   docker compose up -d
   .venv\Scripts\activate
   python scripts\run_all.py
   ```
   It must end with `All 32 checks passed.` and `All steps finished.` Power BI reads the `analytics` tables this builds.
2. Install **Power BI Desktop** from the Microsoft Store (search "Power BI Desktop"). The Store version updates itself. It runs on Windows only.
3. Open `powerbi\CHECKLIST.md` in Cursor so you can tick as you go.

## Step 1. Set three options (once)

Open Power BI Desktop and close the start screen. Then go to **File → Options and settings → Options**.

1. **Global → Security:** tick **Use Azure Maps visual**. This enables the map used on page 1. The older Bing map visual is being retired.
2. **Current file → Data Load:**
   - Untick **Import relationships from data sources on first load**.
   - Untick **Autodetect new relationships after data is loaded**.
   - Untick **Auto date/time**.

   You will create the relationships yourself in step 4, so each one is exactly right. Auto date/time would add hidden date tables we don't need, because we have our own (`dim_date`).
3. Click **OK**. If Power BI asks to restart, save the file first as `RetailLens.pbix` in the project's `powerbi` folder, then restart and reopen it.

## Step 2. Connect to PostgreSQL and load the tables

1. **Home → Get data → More… → Database → PostgreSQL database → Connect.**
2. Fill in:
   - **Server:** `localhost:5433`
   - **Database:** `retaillens`
   - **Data Connectivity mode:** Import

   Click **OK**.
3. Power BI asks for credentials. Choose the **Database** tab (on the left of the dialog).
   - **User name:** `retaillens`
   - **Password:** the `POSTGRES_PASSWORD` value from your `.env` file.

   Click **Connect**. The password stays on your PC; never paste it anywhere else.
4. **If you see an encryption or certificate error** ("The remote certificate is invalid…", "SSL…", or a dialog saying the connection is not encrypted): your local Docker database doesn't use SSL, so this is expected.
   - If the dialog offers **OK** to connect without encryption, click it.
   - Otherwise go to **File → Options and settings → Data source settings**. Select `localhost:5433;retaillens`, click **Edit Permissions…**, untick **Encrypt connections**, and click **OK**. Then repeat from 1.
5. The **Navigator** opens. Expand the list and tick exactly these **7** tables:

   | Tick | Don't tick |
   |---|---|
   | `analytics.dim_customer` | `analytics.category_map` |
   | `analytics.dim_date` | `analytics.state_names` |
   | `analytics.dim_product` | `analytics.zip_location` |
   | `analytics.dim_seller` | anything starting with `raw.` |
   | `analytics.fact_order_items` | |
   | `analytics.fact_payments` | |
   | `analytics.fact_reviews` | |

6. Click **Transform Data**, not Load. Power Query Editor opens.
7. **Rename each query.** In the Queries list on the left, double-click each name and delete the `analytics` prefix. The names must be exactly:
   `dim_customer`, `dim_date`, `dim_product`, `dim_seller`, `fact_order_items`, `fact_payments`, `fact_reviews`.
   The measures refer to these names, and a single wrong character breaks them.
8. **Check one data type.** Click `dim_date` and look at the icon in the `date` column header. It must be a calendar (Date). If it shows a calendar with a clock (Date/Time), click the icon and choose **Date**.
9. **Home → Close & Apply.** Loading takes about a minute. The Data pane should then list the 7 tables.

## Step 3. Check the row counts

Go to **Table view** (second icon on the left) and click each table. The row count appears at the bottom left of the window.

| Table | Rows |
|---|---|
| fact_order_items | 112,650 |
| fact_payments | 103,886 |
| fact_reviews | 98,673 |
| dim_customer | 96,096 |
| dim_product | 32,951 |
| dim_seller | 3,095 |
| dim_date | 1,096 |

If a count is different, rerun `python scripts\run_all.py`, then go to **Home → Refresh** in Power BI.

## Step 4. Build the model: relationships, date table, sorting

### 4a. Create 8 relationships

Go to **Model view** (third icon). Drag the boxes so the four `dim_` tables sit around the three `fact_` tables; Day 2's [model.md](../docs/model.md) has the picture.

To create a relationship, drag a field from the dimension box and drop it on the matching field in the fact box. In the dialog, check that **Cardinality = One to many (1:*)**, **Cross filter direction = Single**, and **Make this relationship active** is ticked. Then click **OK**.

| # | From (the "one" side) | To (the "many" side) |
|---|---|---|
| 1 | `dim_customer[customer_key]` | `fact_order_items[customer_key]` |
| 2 | `dim_product[product_key]` | `fact_order_items[product_key]` |
| 3 | `dim_seller[seller_key]` | `fact_order_items[seller_key]` |
| 4 | `dim_date[date_key]` | `fact_order_items[purchase_date_key]` |
| 5 | `dim_customer[customer_key]` | `fact_payments[customer_key]` |
| 6 | `dim_date[date_key]` | `fact_payments[purchase_date_key]` |
| 7 | `dim_customer[customer_key]` | `fact_reviews[customer_key]` |
| 8 | `dim_date[date_key]` | `fact_reviews[purchase_date_key]` |

Every date in the report means the purchase date. Don't connect `delivered_date_key`, `estimated_date_key` or `review_date_key`; they stay as plain columns. When you're done, **Home → Manage relationships** should list exactly these 8, all active.

### 4b. Mark the date table

Select `dim_date` in the Data pane, then go to **Table tools → Mark as date table**. Turn it on, choose the `date` column, and click **OK**.

Without this, *Revenue MoM %* and *Revenue YoY %* return wrong values.

### 4c. Sort text columns in the right order

Text columns sort A→Z by default, which puts April before January. Fix that by sorting each column by a number column:

| Column | Select it, then **Column tools → Sort by column →** |
|---|---|
| `dim_date[month_name]` | `month` |
| `dim_date[weekday_name]` | `weekday` |
| `dim_customer[rfm_segment]` | `rfm_segment_sort` |
| `fact_reviews[delivery_band]` | `delivery_band_sort` |

### 4d. Stop Power BI from adding up the wrong columns

Power BI wants to **sum** every number column, which is wrong for IDs, scores and coordinates. Select each column below in the Data pane, and in **Column tools** set **Summarization = Don't summarize**:

- `dim_customer[state_lat]`: also set **Data category = Latitude**
- `dim_customer[state_lng]`: also set **Data category = Longitude**
- `fact_order_items[delivery_days]` and `fact_order_items[months_since_first_order]`
- `fact_reviews[review_score]`
- every column whose name ends in `_key`. Optionally, right-click them and choose **Hide in report view** to tidy the Data pane.

## Step 5. Add the measures

1. **Home → Enter data.** Name the table `_Measures` and click **Load**. The underscore keeps it at the top of the Data pane.
2. Open `powerbi\measures.dax` in Cursor. For each measure, in the order of the file:
   1. In the Data pane, select `_Measures`, then **Home → New measure**.
   2. Copy the block from the measure's name (for example `Total Revenue =`) down to the line before the next `// ---`. Paste it into the formula bar and press **Enter**.
   3. With the measure still selected, go to **Measure tools** and set the format in its `// Format:` line:
      - **Currency:** pick `R$ Portuguese (Brazil)`.
      - **Percentage:** click the **%** button and set the decimals.
3. Once you have created all 21, right-click `_Measures` and delete its leftover `Column1`. The table icon changes to a calculator.
4. Optional: in **Model view**, select a measure and type its folder (`1 Sales`, `2 Customers`, `3 Operations`, `9 Helpers`) in **Properties → Display folder**.

**Test before you build pages:** drop a **Card** on the canvas and put *Total Revenue* in it. It must show **R$13,221,498** (formatted as R$13.22M). If it shows (Blank) or an error, check the table names from step 2.7.

## Step 6. Apply the theme and canvas

1. **View → Themes (the dropdown arrow) → Browse for themes** and pick `powerbi\retaillens_theme.json`. Visuals now get white tiles with rounded corners on a light grey page, and charts use the blue/orange palette.
2. Click on an empty part of the canvas. In **Format page → Canvas settings**, check **Type = 16:9**, which is 1280 × 720. All positions below assume this size.
3. Rename the page (double-click the tab at the bottom) to `Executive overview`. Add two more pages with the **+** button and name them `Customers` and `Operations`.

## Colour and layout guide

Follow these rules on every page and the report will look consistent and professional.

**Colours.** The theme sets them; use them only for these jobs:

| Colour | Hex | Use it for |
|---|---|---|
| Blue | `#257DE0` | the default for every single-series chart, and "on time" |
| Blue ramp | `#CCE3FD` → `#0E3D7E` | magnitude: cohort heat map cells, map bubble size |
| Red | `#DC3C3D` | "late", bad and negative only. Never for a normal series |
| Grey | `#8A8A8A` | "never delivered", and anything de-emphasised |
| Text | `#191919` titles and values, `#666666` axis labels and notes | text is never in a series colour |
| Page / tile | `#F4F5F7` page, `#FFFFFF` tiles, `#E3E5E8` tile border | set by the theme |

**Layout grid.** The canvas is 1280 × 720. Leave **24 px** around the edge and **16 px** between visuals. Every page uses the same frame:
- a header at the top (title on the left, slicers on the right), y = 12 to 72;
- a row of KPI cards, y = 88, height 96;
- the charts below, y = 200 to 696.

To place a visual exactly, select it and go to **Format visual → General → Properties → Size / Position**, then type the numbers from the tables below.

**Text**
- Page title: Segoe UI Semibold 20, `#191919`.
- Under it, an 11 pt `#666666` subtitle saying what the page covers.
- Visual titles: 12 pt (the theme sets this). Write them as the takeaway, for example "Revenue has been flat since January 2018", or as a clear label like "Revenue by month". Don't leave the default "Sum of price by year_month".

**Chart rules**
- Sort bar charts largest first.
- One measure per axis. Never use a second y-axis.
- Show data labels only where they add something (top categories, RFM segments). Don't label every point on a line.
- No pie charts, no 3D, no gradients or shadows. The theme turns shadows off.
- Turn off the axis title when the visual title already says what the axis is.

---

## Step 7. Page 1: Executive overview

**Question it answers:** how big is the business, is it growing, and what sells where?

| # | Visual | X | Y | Width | Height |
|---|---|---|---|---|---|
| A | Text box: title | 24 | 12 | 600 | 60 |
| B | Slicer: purchase date | 680 | 12 | 360 | 60 |
| C | Slicer: category | 1056 | 12 | 200 | 60 |
| D–I | 6 KPI cards | 24, 232, 440, 648, 856, 1064 | 88 | 192 each | 96 |
| J | Azure map: revenue by state | 24 | 200 | 472 | 496 |
| K | Line chart: revenue trend | 512 | 200 | 744 | 240 |
| L | Bar chart: top 10 categories | 512 | 456 | 744 | 240 |

**A. Title.** **Insert → Text box.**
- Line 1: `RetailLens · Executive overview`, Segoe UI Semibold 20.
- Line 2: `Delivered orders, Olist marketplace, Sep 2016 to Aug 2018`, 11 pt, grey `#666666`.

**B. Date slicer.**
1. Click empty canvas, then click the **Slicer** icon.
2. Drag `dim_date[date]` into **Field**.
3. In **Format visual → Slicer settings → Style**, choose **Between**.
4. Turn the slicer header off and type the title `Purchase date` in **General → Title**.

**C. Category slicer.**
1. Add a new Slicer with `dim_product[category]`.
2. Set **Style = Dropdown**.
3. Under **Selection**, turn on **Show "Select all" option**. Multi-select stays on.
4. Title it `Category`.

**D–I. KPI cards.** For each card, click empty canvas, pick **Card**, and drop the measure into **Fields**:

| Card | Measure | Shows (no filters) |
|---|---|---|
| D | Total Revenue | R$13.22M |
| E | Orders | 96K (96,478) |
| F | Average Order Value | R$137.04 |
| G | Customers | 93K (93,358) |
| H | Revenue YoY % | blank until ≤ 12 months is selected; then e.g. 141.1% |
| I | Late Delivery % | 6.77% |

- Set callout display units to **Auto** for D, E and G, and to **None** for the others.
- For card **H**: if your Card has **Callout value → Show blank as**, type `pick ≤ 12 months`. Also add the subtitle `vs same period last year` (**General → Title → Subtitle**). The measure is blank on purpose when the period is longer than a year.

**J. Revenue by state map** (Azure Maps).
1. Click empty canvas and pick the **Azure Maps** icon (a globe with a pin). If you don't see it, redo step 1.1 and restart Power BI Desktop.
2. Drag the fields in:
   - **Latitude** = `dim_customer[state_lat]`
   - **Longitude** = `dim_customer[state_lng]`
   - **Size** = *Total Revenue*
   - **Tooltips** = `dim_customer[state_name]`, *Orders*, *Revenue % of Total*
3. If Latitude or Longitude shows as "Sum of …" or "Average of …", click the field's dropdown in the well and choose **Don't summarize**. Each state is then one bubble. With exact coordinates, no "SP is in Spain" mistakes are possible.
4. In **Format visual → Bubble layer**:
   - Fill colour `#257DE0`, transparency about 30%.
   - Size: min 4, max 40.
5. Zoom and drag the map so Brazil fills the tile, then turn off **Auto zoom** in **Map settings → View** so it stays put.
6. Title: `Revenue by customer state`.

Check: São Paulo is by far the biggest bubble, with 38% of revenue in its tooltip.

*If Azure Maps isn't available at all:* use a **Clustered bar chart** with Y = `dim_customer[state_name]`, X = *Total Revenue*, sorted descending, in the same position.

**K. Revenue trend.**
1. Pick **Line chart**. Set X-axis = `dim_date[year_month]` and Y-axis = *Total Revenue*.
2. Drag *Orders*, *Revenue MoM %* and *Revenue YoY %* into **Tooltips**.
3. In **Filters on this visual**, add `dim_date[in_analysis_window]` and tick only **True**. This hides the thin months before February 2017 (cleaning rule 6).
4. Click the visual's **…** menu → **Sort axis** → **year_month** → **Sort ascending**.
5. In **Format visual**:
   - **X-axis → Type = Categorical**, and turn off the axis titles.
   - Line colour `#257DE0`, width 2. Markers off.
6. Title: `Revenue by month (Feb 2017 – Aug 2018)`.

Check: the highest point is **2017-11**, and its tooltip shows *Revenue MoM %* **52.4%**.

**L. Top 10 categories.**
1. Pick **Clustered bar chart**. Set Y-axis = `dim_product[category]`, X-axis = *Total Revenue*, Tooltips = *Revenue % of Total* and *Orders*.
2. In **Filters on this visual**, expand `category` and set **Filter type = Top N**, **Show items = Top 10**, **By value =** *Total Revenue*. Click **Apply filter**.
3. Sort: **…** → **Sort axis → Total Revenue → Sort descending**.
4. **Format visual → Data labels:** on, display units Millions, 2 decimals. Bars `#257DE0`.
5. Title: `Top 10 categories by revenue (62% of the total)`.

Check: Health Beauty comes first, with *Revenue % of Total* **9.33%** in its tooltip.

**Slicers only on this page.** The date and category slicers filter this page only. That's the default as long as you don't use **View → Sync slicers**.

## Step 8. Page 2: Customers

**Question it answers:** do customers come back, and who holds the value?

There are no slicers here on purpose. The cohort matrix only makes sense across the full date range.

| # | Visual | X | Y | Width | Height |
|---|---|---|---|---|---|
| A | Text box: title | 24 | 12 | 800 | 60 |
| B–E | 4 KPI cards | 24, 336, 648, 960 | 88 | 296 each | 96 |
| F | Matrix: cohort retention | 24 | 200 | 744 | 496 |
| G | Bar chart: RFM segments | 784 | 200 | 472 | 240 |
| H | Line chart: returning customer trend | 784 | 456 | 472 | 240 |

**A. Title.**
- Line 1: `Customers · Retention and value`.
- Line 2: `Customer = a person; repeat = bought again on a later day`.

**B–E. Cards.**

| Card | Measure | Shows | Card title |
|---|---|---|---|
| B | Customers | 93K (93,358) | `Customers` |
| C | Repeat Customer % | 2.16% | `Came back on a later day` |
| D | Average Order Value | R$137.04 | `Average order value` |
| E | Revenue % of Total | 42.87% | `Revenue from lapsed big spenders` |

For card **E**, add `dim_customer[rfm_segment]` to **Filters on this visual** and tick only **Lapsed big spenders**.

**F. Cohort retention matrix.**
1. Pick **Matrix**. Set:
   - **Rows** = `dim_customer[cohort]`
   - **Columns** = `fact_order_items[months_since_first_order]`
   - **Values** = *Cohort Retention %*
2. **Filters on this visual:**
   - `dim_customer[cohort]`: Basic filtering. Tick **Select all**, then untick `(Blank)`, `2016-09`, `2016-10`, `2016-12` and `2017-01`, so cohorts start at 2017-02 (the analysis window).
   - `fact_order_items[months_since_first_order]`: **Advanced filtering**, *is greater than or equal to* `1` **And** *is less than or equal to* `12`.

     Month 0 is always 100%, so it's hidden.
3. **Format visual:**
   - **Row subtotals:** off. **Column subtotals:** off. The totals would average over months some cohorts haven't reached yet.
   - **Cell elements → Background color:** on. Click **fx** and set Format style **Gradient**, Minimum **Lowest value** `#FFFFFF`, Maximum **Highest value** `#257DE0`. Darker cells mean more customers came back.
   - **Values:** font 9. **Column headers:** font 9.
4. Title: `Share of each monthly cohort that bought again, by months since first order`.

Empty cells after August 2018 are months the data hasn't reached, not zeros.

Check: row **2017-05**, column **1** shows **0.46%**. No cell is above 1%.

**G. RFM segments.**
1. Pick **Clustered bar chart**. Set Y-axis = `dim_customer[rfm_segment]`, X-axis = *Revenue % of Total*, Tooltips = *Customers*, *Total Revenue* and *Average Order Value*.
2. Sort by the segment (it follows `rfm_segment_sort`): **…** → **Sort axis → rfm_segment → Sort ascending**.
3. Data labels on, 1 decimal. Bars `#257DE0`.
4. Title: `Share of revenue by customer segment`.

Check: Lapsed big spenders shows **42.9%**. "No delivered order" doesn't appear, because it has no revenue.

**H. Returning-customer trend.**
1. Pick **Line chart**. Set X-axis = `dim_date[year_month]` and Y-axis = *Returning Customer %*.
2. **Filters on this visual:** `dim_date[in_analysis_window]` = True.
3. Sort the axis ascending, use a categorical X-axis, line `#257DE0`.
4. Title: `Share of each month's customers who had bought before`.

Check: the line rises from about **0.5%** in early 2017 to about **3%** by mid-2018 (August 2018: **2.98%**). The share grows as there are more past customers who could return, yet it stays tiny.

## Step 9. Page 3: Operations

**Question it answers:** where is delivery late, and what does it cost in reviews?

| # | Visual | X | Y | Width | Height |
|---|---|---|---|---|---|
| A | Text box: title | 24 | 12 | 800 | 60 |
| B–E | 4 KPI cards | 24, 336, 648, 960 | 88 | 296 each | 96 |
| F | Bar chart: late % by state | 24 | 200 | 376 | 496 |
| G | Column chart: review score by delivery | 416 | 200 | 416 | 240 |
| H | Column chart: delivery days distribution | 416 | 456 | 416 | 240 |
| I | Table: late % by seller | 848 | 200 | 408 | 496 |

**A. Title.**
- Line 1: `Operations · Delivery and reviews`.
- Line 2: `Late = delivered after the estimated date`.

**B–E. Cards.**

| Card | Measure | Shows |
|---|---|---|
| B | Late Delivery % | 6.77% |
| C | Late Orders | 6,534 |
| D | Average Delivery Days | 12.5 |
| E | Average Review Score | 4.09 |

**F. Late delivery rate by state.**
1. Pick **Clustered bar chart**. Set Y-axis = `dim_customer[state_name]`, X-axis = *Late Delivery %*, Tooltips = *Delivered Orders Measured* and *Average Delivery Days*.
2. Sort by *Late Delivery %*, descending.
3. Bars `#DC3C3D` (red: this chart is about a bad outcome). Data labels on, 1 decimal, font 8.
4. Title: `Late delivery rate by customer state (overall 6.8%)`.

Check: Alagoas is first at **21.4%**. São Paulo is near the bottom at **4.5%**, and Rio de Janeiro is at **12.1%**.

**G. Review score by delivery outcome.**
1. Pick **Clustered column chart**. Set X-axis = `fact_reviews[delivery_band]` and Y-axis = *Average Review Score*. Tooltips = *Negative Review %*.
2. **Filters on this visual:** `delivery_band`, untick `Delivered, no date` (8 orders).
3. Sort: **…** → **Sort axis → delivery_band → Sort ascending**. This follows `delivery_band_sort`: early, then on time, then later and later, then never delivered.
4. **Format visual → Columns → Colors:** turn on **Show all** and colour each bar by hand:
   - the three `On time` bars `#257DE0`;
   - the four `Late` bars `#DC3C3D`;
   - `Never delivered` `#8A8A8A`.
5. Y-axis from 0 to 5 (**Y-axis → Range**, min 0, max 5). Data labels on, 2 decimals.
6. Title: `Review score falls with every day late`.

Check: the on-time bars are about **4.2–4.3**. `Late: 1-3 days` is **3.29**, and `Late: 8-14 days` is **1.67**.

**H. Delivery days distribution.**
1. Pick **Clustered column chart**. Set X-axis = `fact_order_items[delivery_days]` and Y-axis = *Delivered Orders Measured*.
2. **Filters on this visual:** `delivery_days`, Advanced filtering, *is less than or equal to* `60`, **And** *is not blank*. This drops 298 extreme orders that would flatten the chart.
3. **X-axis → Type = Continuous.** Bars `#257DE0`. No data labels.
4. Title: `How long delivery takes (days from purchase, up to 60)`.

Check: the peak is at **7 days** (7,480 orders). The median order takes 10 days, and a long tail runs past 30.

**I. Late delivery by seller.**
1. Pick **Table**. Add these columns in this order:
   - `dim_seller[seller_id]`
   - `dim_seller[state]`
   - *Delivered Orders Measured*
   - *Late Orders*
   - *Late Delivery %*
   - *Average Delivery Days*
2. **Filters on this visual:** drag *Delivered Orders Measured* into the visual's filters and set *is greater than or equal to* `50`. Sellers with only a few orders swing wildly.
3. Sort by clicking the *Late Delivery %* column header until it sorts descending.
4. *Late Delivery %* → **Cell elements → Data bars:** on, positive bar colour `#DC3C3D`.
5. Font 9. Rename the column headers by double-clicking them in the Columns well: `Seller`, `State`, `Orders`, `Late`, `Late %`, `Avg days`.
6. Title: `Sellers with 50+ orders, most often late first`.

Check: the first row is seller `54965bbe…` (PR) with **30.14%**, and the table has **425** rows.

## Step 10. Check the numbers

Work through the **"Check every KPI against SQL"** section of [CHECKLIST.md](CHECKLIST.md). It takes about 15 minutes, and every number must match before you export.

## Step 11. Save

**File → Save** as `powerbi\RetailLens.pbix` in the project. The file contains the imported data (about 15–25 MB). That's fine to commit, since the Olist data is public.

Then follow the **Export** section in CHECKLIST.md.

## If something goes wrong

| Problem | Fix |
|---|---|
| A measure is underlined red / "Cannot find table" | A table name differs. Rename the table in the Data pane to exactly the names in step 2.7. |
| *Revenue MoM %* or *YoY %* is blank or wrong everywhere | `dim_date` isn't marked as a date table (step 4b), or the `date` column is Date/Time instead of Date (step 2.8). |
| A card shows a much bigger number than the checklist | It's summing items instead of using the measure. Remove the field and drop the measure in instead. |
| The cohort matrix shows 100% everywhere | `months_since_first_order` is set to Sum. Set it to **Don't summarize** (step 4d), then re-add it to Columns. |
| Bars are in the wrong order (April before January, segments A→Z) | Set **Sort by column** (step 4c), then sort the axis again in the visual. |
| The map shows one bubble in the sea | Latitude or longitude is summarized. Set both to **Don't summarize** in the field wells. |
| "Couldn't connect to the server" when refreshing | Docker Desktop isn't running. Start it and run `docker compose up -d`. |
