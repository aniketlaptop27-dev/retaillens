"""Generate the RetailLens report pages (PBIR format) into RetailLens.Report/definition.

Writes the 3 pages and their visuals (fields, positions, titles, sorting, filters,
colours) as JSON, so the report layout lives in code and can be rebuilt exactly.

    1. Close Power BI Desktop (it would overwrite the files on save).
    2. python powerbi/build_report_pages.py powerbi/RetailLens.Report/definition
    3. Open powerbi/RetailLens.pbip.

Positions follow the layout grid in BUILD_GUIDE.md (1280 x 720 canvas, 24 px edges,
16 px gutters). The state map on page 1 was added in Power BI Desktop. It lives in its
own visual folder, so rerunning this script leaves it in place.
"""
import hashlib, json, os, sys

DEF = sys.argv[1]  # path to RetailLens.Report/definition
FIRST_PAGE = "5d5ac03a0d61b542b404"
FIRST_VISUAL = "378252fa4205c7493aa6"
SCHEMA_V = "https://developer.microsoft.com/json-schemas/fabric/item/report/definition/visualContainer/2.16.0/schema.json"
SCHEMA_P = "https://developer.microsoft.com/json-schemas/fabric/item/report/definition/page/2.2.0/schema.json"
SCHEMA_PS = "https://developer.microsoft.com/json-schemas/fabric/item/report/definition/pagesMetadata/1.1.0/schema.json"

def hid(s):
    return hashlib.sha1(s.encode()).hexdigest()[:20]

def lit(v):
    return {"expr": {"Literal": {"Value": v}}}

def s(text):  # string literal
    return lit("'" + text.replace("'", "''") + "'")

def col(entity, prop):
    return {"Column": {"Expression": {"SourceRef": {"Entity": entity}}, "Property": prop}}

def meas(prop, entity="fact_order_items"):
    return {"Measure": {"Expression": {"SourceRef": {"Entity": entity}}, "Property": prop}}

def proj(field, display=None, active=False):
    kind = "Column" if "Column" in field else "Measure"
    e = field[kind]["Expression"]["SourceRef"]["Entity"]
    p = field[kind]["Property"]
    d = {"field": field, "queryRef": f"{e}.{p}", "nativeQueryRef": display or p}
    if display:
        d["displayName"] = display
    if active:
        d["active"] = True
    return d

def src(alias, field):
    kind = "Column" if "Column" in field else "Measure"
    return {kind: {"Expression": {"SourceRef": {"Source": alias}}, "Property": field[kind]["Property"]}}

def ent(field):
    kind = "Column" if "Column" in field else "Measure"
    return field[kind]["Expression"]["SourceRef"]["Entity"]

def f_in(name, field, values, negate=False):
    a = "a"
    cond = {"In": {"Expressions": [src(a, field)], "Values": [[{"Literal": {"Value": v}}] for v in values]}}
    if negate:
        cond = {"Not": {"Expression": cond}}
    return {"name": name, "field": field, "type": "Categorical",
            "filter": {"Version": 2, "From": [{"Name": a, "Entity": ent(field), "Type": 0}],
                       "Where": [{"Condition": cond}]}}

def f_cmp(name, field, conds):
    """conds: list of (kind, literal). kind 2 >=, 4 <=. Joined with And."""
    a = "a"
    parts = [{"Comparison": {"ComparisonKind": k, "Left": src(a, field), "Right": {"Literal": {"Value": v}}}} for k, v in conds]
    cond = parts[0]
    for p in parts[1:]:
        cond = {"And": {"Left": cond, "Right": p}}
    return {"name": name, "field": field, "type": "Advanced",
            "filter": {"Version": 2, "From": [{"Name": a, "Entity": ent(field), "Type": 0}],
                       "Where": [{"Condition": cond}]}}

def f_topn(name, field, by_measure, n):
    return {"name": name, "field": field, "type": "TopN",
            "filter": {"Version": 2,
                       "From": [{"Name": "subquery", "Expression": {"Subquery": {"Query": {
                                    "Version": 2,
                                    "From": [{"Name": "d", "Entity": ent(field), "Type": 0},
                                             {"Name": "f", "Entity": ent(by_measure), "Type": 0}],
                                    "Select": [{**src("d", field), "Name": "field"}],
                                    "OrderBy": [{"Direction": 2, "Expression": src("f", by_measure)}],
                                    "Top": n}}}, "Type": 2},
                                {"Name": "d", "Entity": ent(field), "Type": 0}],
                       "Where": [{"Condition": {"In": {"Expressions": [src("d", field)],
                                                        "Table": {"SourceRef": {"Source": "subquery"}}}}}]}}

def title_objs(text, show=True):
    props = {"show": lit("true" if show else "false")}
    if text:
        props["text"] = s(text)
    return {"title": [{"properties": props}], "subTitle": [{"properties": {"show": lit("false")}}]}

def container(name, x, y, w, h, z, visual, filters=None, vco=None):
    d = {"$schema": SCHEMA_V, "name": name,
         "position": {"x": x, "y": y, "z": z, "height": h, "width": w, "tabOrder": z},
         "visual": visual}
    if vco:
        d["visual"]["visualContainerObjects"] = vco
    if filters:
        d["filterConfig"] = {"filters": filters}
    return d

def textbox(line1, line2):
    return {"visualType": "textbox", "objects": {"general": [{"properties": {"paragraphs": [
        {"textRuns": [{"value": line1, "textStyle": {"fontFamily": "Segoe UI Semibold", "fontSize": "18pt", "color": "#191919"}}]},
        {"textRuns": [{"value": line2, "textStyle": {"fontFamily": "Segoe UI", "fontSize": "10pt", "color": "#666666"}}]}]}}]},
        "drillFilterOtherVisuals": True}

def card(measure, label=None, entity="fact_order_items"):
    return {"visualType": "card",
            "query": {"queryState": {"Values": {"projections": [proj(meas(measure, entity), label)]}}},
            "objects": {"labels": [{"properties": {"fontSize": lit("24D")}}],
                        "categoryLabels": [{"properties": {"show": lit("true"), "fontSize": lit("10D")}}]},
            "drillFilterOtherVisuals": True}

def slicer(field, mode, label):
    return {"visualType": "slicer",
            "query": {"queryState": {"Values": {"projections": [proj(field, label, active=True)]}}},
            "objects": {"data": [{"properties": {"mode": s(mode)}}],
                        "header": [{"properties": {"show": lit("true"), "fontSize": lit("9D")}}]},
            "drillFilterOtherVisuals": True}

def chart(vtype, category, ys, tooltips=(), sort=None, objects=None):
    qs = {"Category": {"projections": [proj(category, active=True)]},
          "Y": {"projections": [proj(y) for y in ys]}}
    if tooltips:
        qs["Tooltips"] = {"projections": [proj(t) for t in tooltips]}
    q = {"queryState": qs}
    if sort:
        q["sortDefinition"] = {"sort": [{"field": sort[0], "direction": sort[1]}], "isDefaultSort": False}
    v = {"visualType": vtype, "query": q, "drillFilterOtherVisuals": True}
    if objects:
        v["objects"] = objects
    return v

def fill(color, selector=None):
    d = {"properties": {"fill": {"solid": {"color": s(color)}}}}
    if selector:
        d["selector"] = selector
    return d

def cat_selector(field, value):
    return {"data": [{"scopeId": {"Comparison": {"ComparisonKind": 0, "Left": field,
                                                    "Right": {"Literal": {"Value": "'" + value + "'"}}}}}]}

BLUE, RED, GREY = "#257DE0", "#DC3C3D", "#8A8A8A"
axes_clean = {"categoryAxis": [{"properties": {"showAxisTitle": lit("false")}}],
              "valueAxis": [{"properties": {"showAxisTitle": lit("false")}}]}

pages = []

# ---------------- Page 1: Executive overview ----------------
p1 = []
p1.append(("title", 24, 6, 640, 76, textbox("RetailLens · Executive overview",
          "Delivered orders, Olist marketplace, Sep 2016 to Aug 2018"), None, title_objs(None, False)))
p1.append(("date_slicer", 680, 8, 360, 68, slicer(col("dim_date", "date"), "Between", "Purchase date"), None, title_objs(None, False)))
p1.append(("cat_slicer", 1056, 8, 200, 68, slicer(col("dim_product", "category"), "Dropdown", "Category"), None, title_objs(None, False)))
for i, (m, label) in enumerate([("Total Revenue", "Revenue"), ("Orders", "Orders"), ("Average Order Value", "Average order value"),
                                 ("Customers", "Customers"), ("Revenue YoY Label", "YoY revenue growth"),
                                 ("Late Delivery %", "Late deliveries")]):
    p1.append((f"kpi{i}", 24 + i * 208, 88, 192, 96, card(m, label), None, title_objs(None, False)))
p1.append(("trend", 512, 200, 744, 164,
           chart("lineChart", col("dim_date", "year_month"), [meas("Total Revenue")],
                 tooltips=[meas("Orders"), meas("Revenue MoM %"), meas("Revenue YoY %")],
                 sort=(col("dim_date", "year_month"), "Ascending"),
                 objects={"categoryAxis": [{"properties": {"axisType": s("Categorical"), "showAxisTitle": lit("false")}}],
                          "valueAxis": [{"properties": {"showAxisTitle": lit("false")}}],
                          "dataPoint": [fill(BLUE)],
                          "lineStyles": [{"properties": {"strokeWidth": lit("2D"), "showMarker": lit("false")}}]}),
           [f_in("window", col("dim_date", "in_analysis_window"), ["true"])],
           title_objs("Revenue by month (Feb 2017 – Aug 2018)")))
p1.append(("topcat", 512, 380, 744, 316,
           chart("clusteredBarChart", col("dim_product", "category"), [meas("Total Revenue")],
                 tooltips=[meas("Revenue % of Total"), meas("Orders")],
                 sort=(meas("Total Revenue"), "Descending"),
                 objects={**axes_clean, "dataPoint": [fill(BLUE)],
                          "labels": [{"properties": {"show": lit("true"), "labelDisplayUnits": lit("1000000D"), "labelPrecision": lit("2L"), "fontSize": lit("8D")}}],
                          "categoryAxis": [{"properties": {"showAxisTitle": lit("false"), "fontSize": lit("8D")}}],
                          "valueAxis": [{"properties": {"show": lit("false")}}]}),
           [f_topn("top10", col("dim_product", "category"), meas("Total Revenue"), 10)],
           title_objs("Top 10 categories by revenue (62% of the total)")))
pages.append((FIRST_PAGE, "Executive overview", p1))

# ---------------- Page 2: Customers ----------------
p2 = []
p2.append(("title", 24, 6, 800, 76, textbox("Customers · Retention and value",
          "Customer = a person; repeat = bought again on a later day"), None, title_objs(None, False)))
for i, (m, label) in enumerate([("Customers", "Customers"), ("Repeat Customer %", "Came back on a later day"),
                                 ("Average Order Value", "Average order value"),
                                 ("Revenue % of Total", "Revenue from lapsed big spenders")]):
    flt = [f_in("lapsed", col("dim_customer", "rfm_segment"), ["'Lapsed big spenders'"])] if i == 3 else None
    p2.append((f"kpi{i}", 24 + i * 312, 88, 296, 96, card(m, label), flt, title_objs(None, False)))
matrix = {"visualType": "pivotTable",
          "query": {"queryState": {"Rows": {"projections": [proj(col("dim_customer", "cohort"), active=True)]},
                                   "Columns": {"projections": [proj(col("fact_order_items", "months_since_first_order"), active=True)]},
                                   "Values": {"projections": [proj(meas("Cohort Retention %"))]}},
                    "sortDefinition": {"sort": [{"field": col("dim_customer", "cohort"), "direction": "Ascending"}], "isDefaultSort": False}},
          "objects": {"subTotals": [{"properties": {"rowSubtotals": lit("false"), "columnSubtotals": lit("false")}}],
                      "values": [{"properties": {"fontSize": lit("9D")}},
                                 {"properties": {"backColor": {"solid": {"color": {"expr": {"FillRule": {
                                     "Input": meas("Cohort Retention %"),
                                     "FillRule": {"linearGradient2": {
                                         "min": {"color": {"Literal": {"Value": "'#FFFFFF'"}}},
                                         "max": {"color": {"Literal": {"Value": "'#257DE0'"}}},
                                         "nullColoringStrategy": {"strategy": {"Literal": {"Value": "'noColor'"}}}}}}}}}}},
                                  "selector": {"data": [{"dataViewWildcard": {"matchingOption": 1}}],
                                               "metadata": "fact_order_items.Cohort Retention %"}}],
                      "columnHeaders": [{"properties": {"fontSize": lit("9D")}}],
                      "rowHeaders": [{"properties": {"fontSize": lit("9D")}}]},
          "drillFilterOtherVisuals": True}
p2.append(("cohort", 24, 200, 744, 496, matrix,
           [f_in("cohorts", col("dim_customer", "cohort"), ["null", "'2016-09'", "'2016-10'", "'2016-12'", "'2017-01'"], negate=True),
            f_cmp("months", col("fact_order_items", "months_since_first_order"), [(2, "1L"), (4, "12L")])],
           title_objs("Share of each monthly cohort that bought again, by months since first order")))
p2.append(("rfm", 784, 200, 472, 240,
           chart("clusteredBarChart", col("dim_customer", "rfm_segment"), [meas("Revenue % of Total")],
                 tooltips=[meas("Customers"), meas("Total Revenue"), meas("Average Order Value")],
                 sort=(col("dim_customer", "rfm_segment"), "Ascending"),
                 objects={**axes_clean, "dataPoint": [fill(BLUE)],
                          "labels": [{"properties": {"show": lit("true"), "labelPrecision": lit("1L")}}]}),
           None, title_objs("Share of revenue by customer segment")))
p2.append(("returning", 784, 456, 472, 240,
           chart("lineChart", col("dim_date", "year_month"), [meas("Returning Customer %")],
                 sort=(col("dim_date", "year_month"), "Ascending"),
                 objects={"categoryAxis": [{"properties": {"axisType": s("Categorical"), "showAxisTitle": lit("false")}}],
                          "valueAxis": [{"properties": {"showAxisTitle": lit("false")}}],
                          "dataPoint": [fill(BLUE)],
                          "lineStyles": [{"properties": {"strokeWidth": lit("2D"), "showMarker": lit("false")}}]}),
           [f_in("window", col("dim_date", "in_analysis_window"), ["true"])],
           title_objs("Share of each month's customers who had bought before")))
pages.append((hid("customers"), "Customers", p2))

# ---------------- Page 3: Operations ----------------
p3 = []
p3.append(("title", 24, 6, 800, 76, textbox("Operations · Delivery and reviews",
          "Late = delivered after the estimated date"), None, title_objs(None, False)))
for i, (m, label, e) in enumerate([("Late Delivery %", "Late deliveries", "fact_order_items"),
                                    ("Late Orders", "Late orders", "fact_order_items"),
                                    ("Average Delivery Days", "Average delivery days", "fact_order_items"),
                                    ("Average Review Score", "Average review score", "fact_order_items")]):
    p3.append((f"kpi{i}", 24 + i * 312, 88, 296, 96, card(m, label, e), None, title_objs(None, False)))
p3.append(("late_state", 24, 200, 376, 496,
           chart("clusteredBarChart", col("dim_customer", "state_name"), [meas("Late Delivery %")],
                 tooltips=[meas("Delivered Orders Measured"), meas("Average Delivery Days")],
                 sort=(meas("Late Delivery %"), "Descending"),
                 objects={**axes_clean, "dataPoint": [fill(RED)],
                          "labels": [{"properties": {"show": lit("true"), "labelPrecision": lit("1L"), "fontSize": lit("8D")}}]}),
           None, title_objs("Late delivery rate by customer state (overall 6.8%)")))
band = col("fact_reviews", "delivery_band")
band_colors = [fill(BLUE)] + [fill(RED, cat_selector(band, b)) for b in
               ["Late: 1-3 days", "Late: 4-7 days", "Late: 8-14 days", "Late: 15+ days"]] + \
              [fill(GREY, cat_selector(band, "Never delivered"))]
p3.append(("review_band", 416, 200, 416, 296,
           chart("clusteredBarChart", band, [meas("Average Review Score")],
                 tooltips=[meas("Negative Review %")],
                 sort=(band, "Ascending"),
                 objects={**axes_clean, "dataPoint": band_colors,
                          "valueAxis": [{"properties": {"showAxisTitle": lit("false"), "start": lit("0D"), "end": lit("5D")}}],
                          "labels": [{"properties": {"show": lit("true"), "labelPrecision": lit("2L")}}]}),
           [f_in("band", band, ["'Delivered, no date'"], negate=True)],
           title_objs("Review score falls with every day late")))
p3.append(("days_dist", 416, 512, 416, 184,
           chart("clusteredColumnChart", col("fact_order_items", "delivery_days"), [meas("Delivered Orders Measured")],
                 sort=(col("fact_order_items", "delivery_days"), "Ascending"),
                 objects={"categoryAxis": [{"properties": {"axisType": s("Scalar"), "showAxisTitle": lit("false")}}],
                          "valueAxis": [{"properties": {"showAxisTitle": lit("false")}}],
                          "dataPoint": [fill(BLUE)]}),
           [f_cmp("days", col("fact_order_items", "delivery_days"), [(2, "0L"), (4, "60L")])],
           title_objs("How long delivery takes (days from purchase, up to 60)")))
table = {"visualType": "tableEx",
         "query": {"queryState": {"Values": {"projections": [
             proj(col("dim_seller", "seller_id"), "Seller"), proj(col("dim_seller", "state"), "State"),
             proj(meas("Delivered Orders Measured"), "Orders"), proj(meas("Late Delivery %"), "Late %")]}},
                   "sortDefinition": {"sort": [{"field": meas("Late Delivery %"), "direction": "Descending"}], "isDefaultSort": False}},
         "objects": {"values": [{"properties": {"fontSize": lit("9D")}}],
                     "columnHeaders": [{"properties": {"fontSize": lit("9D")}}],
                     "total": [{"properties": {"totals": lit("false")}}]},
         "drillFilterOtherVisuals": True}
p3.append(("sellers", 848, 200, 408, 496, table,
           [f_cmp("min50", meas("Delivered Orders Measured"), [(2, "50L")])],
           title_objs("Sellers with 50+ orders, most often late first")))
pages.append((hid("operations"), "Operations", p3))

# ---------------- write ----------------
order = []
for page_name, display, visuals in pages:
    pdir = os.path.join(DEF, "pages", page_name)
    os.makedirs(os.path.join(pdir, "visuals"), exist_ok=True)
    with open(os.path.join(pdir, "page.json"), "w", encoding="utf-8") as fh:
        json.dump({"$schema": SCHEMA_P, "name": page_name, "displayName": display,
                   "displayOption": "FitToPage", "height": 720, "width": 1280}, fh, indent=2, ensure_ascii=False)
    for z, (key, x, y, w, h, visual, filters, vco) in enumerate(visuals):
        vname = FIRST_VISUAL if (page_name == FIRST_PAGE and key == "title") else hid(page_name + key)
        vdir = os.path.join(pdir, "visuals", vname)
        os.makedirs(vdir, exist_ok=True)
        with open(os.path.join(vdir, "visual.json"), "w", encoding="utf-8") as fh:
            json.dump(container(vname, x, y, w, h, z * 1000, visual, filters, vco), fh, indent=2, ensure_ascii=False)
    order.append(page_name)
with open(os.path.join(DEF, "pages", "pages.json"), "w", encoding="utf-8") as fh:
    json.dump({"$schema": SCHEMA_PS, "pageOrder": order, "activePageName": order[0]}, fh, indent=2)
print("pages:", len(order), "visuals:", sum(len(p[2]) for p in pages))
