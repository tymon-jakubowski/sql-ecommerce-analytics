"""
Generator syntetycznych danych dla projektu e-commerce analytics.
Deterministyczny (seed=42). Tworzy 6 plikow CSV w katalogu ../data.
Brak zaleznosci poza numpy/pandas. Dane sa fikcyjne.
"""
import numpy as np
import pandas as pd
from pathlib import Path

SEED = 42
rng = np.random.default_rng(SEED)
OUT = Path(__file__).resolve().parent.parent / "data"
OUT.mkdir(exist_ok=True)

# ---------------------------------------------------------------- categories
categories = [
    "Electronics", "Home & Kitchen", "Fashion", "Sports & Outdoor",
    "Beauty & Health", "Books & Media", "Toys & Baby", "Automotive",
    "Office", "Garden",
]
cat_df = pd.DataFrame({
    "category_id": range(1, len(categories) + 1),
    "category_name": categories,
})

# ------------------------------------------------------------------ products
N_PRODUCTS = 300
adjectives = ["Pro", "Max", "Lite", "Plus", "Eco", "Premium", "Smart", "Classic",
              "Ultra", "Mini", "Compact", "Deluxe"]
nouns = {
    1: ["Headphones", "Charger", "Speaker", "Monitor", "Keyboard", "Webcam", "Router"],
    2: ["Blender", "Kettle", "Pan Set", "Knife", "Mug", "Toaster", "Cookware"],
    3: ["T-Shirt", "Jacket", "Sneakers", "Backpack", "Cap", "Hoodie", "Belt"],
    4: ["Yoga Mat", "Dumbbell", "Bottle", "Tent", "Bike Light", "Gloves", "Rope"],
    5: ["Shampoo", "Cream", "Vitamin Pack", "Toothbrush", "Serum", "Lotion"],
    6: ["Notebook", "Novel", "Headset", "Cookbook", "Planner", "Atlas"],
    7: ["Building Blocks", "Puzzle", "Plush Toy", "Stroller", "Rattle", "Crayons"],
    8: ["Car Charger", "Phone Mount", "Wiper Set", "Floor Mat", "Air Freshener"],
    9: ["Desk Lamp", "Stapler", "Paper Ream", "Organizer", "Whiteboard"],
    10: ["Plant Pot", "Hose", "Shovel", "Seeds Pack", "Watering Can", "Gloves"],
}
prod_rows = []
for pid in range(1, N_PRODUCTS + 1):
    cid = int(rng.integers(1, len(categories) + 1))
    name = f"{rng.choice(adjectives)} {rng.choice(nouns[cid])}"
    cost = round(float(rng.uniform(5, 400)), 2)
    margin = float(rng.uniform(0.18, 0.55))
    price = round(cost * (1 + margin), 2)
    active = bool(rng.random() > 0.07)
    prod_rows.append((pid, name, cid, price, cost, active))
prod_df = pd.DataFrame(prod_rows, columns=[
    "product_id", "product_name", "category_id", "unit_price", "unit_cost", "is_active"])

# ----------------------------------------------------------------- customers
N_CUSTOMERS = 2000
countries = (["Poland"] * 70 + ["Germany"] * 10 + ["Czechia"] * 6 +
             ["France"] * 5 + ["Spain"] * 4 + ["Italy"] * 5)
cities = {
    "Poland": ["Lodz", "Warsaw", "Krakow", "Wroclaw", "Poznan", "Gdansk"],
    "Germany": ["Berlin", "Munich", "Hamburg"], "Czechia": ["Prague", "Brno"],
    "France": ["Paris", "Lyon"], "Spain": ["Madrid", "Barcelona"],
    "Italy": ["Rome", "Milan"],
}
first = ["Anna", "Piotr", "Maria", "Jan", "Katarzyna", "Tomasz", "Agnieszka",
         "Marek", "Ewa", "Pawel", "Magdalena", "Lukasz", "Julia", "Adam",
         "Zofia", "Michal", "Karolina", "Jakub", "Natalia", "Krzysztof"]
last = ["Nowak", "Kowalski", "Wisniewski", "Wojcik", "Kowalczyk", "Kaminski",
        "Lewandowski", "Zielinski", "Szymanski", "Wozniak", "Dabrowski",
        "Kozlowski", "Mazur", "Jankowski", "Wojciechowski", "Kwiatkowski"]

# signup dates: spread across 2023 with a ramp-up so cohorts differ in size
start = pd.Timestamp("2023-01-01")
signup_offsets = rng.integers(0, 540, N_CUSTOMERS)  # ~18 months of acquisition
signup_offsets = np.sort(signup_offsets)
cust_rows = []
for i in range(1, N_CUSTOMERS + 1):
    country = rng.choice(countries)
    city = rng.choice(cities[country])
    fn, ln = rng.choice(first), rng.choice(last)
    email = f"{fn.lower()}.{ln.lower()}{i}@example.com"
    signup = (start + pd.Timedelta(days=int(signup_offsets[i - 1]))).date()
    cust_rows.append((i, fn, ln, email, country, city, signup))
cust_df = pd.DataFrame(cust_rows, columns=[
    "customer_id", "first_name", "last_name", "email", "country", "city", "signup_date"])
signup_map = {r.customer_id: pd.Timestamp(r.signup_date) for r in cust_df.itertuples()}

# -------------------------------------------------------------------- orders
# Orders span 2023-01 .. 2024-12. Volume grows over time + Nov/Dec seasonality.
END = pd.Timestamp("2024-12-31")
channels = ["web", "mobile", "marketplace"]
chan_p = [0.55, 0.32, 0.13]

# active customers place repeat orders; build an order stream
order_rows = []
order_id = 1
# weight: more orders later in the period
for cust in cust_df.itertuples():
    su = signup_map[cust.customer_id]
    # number of lifetime orders (heavy tail; many one-time buyers)
    n_orders = int(rng.choice([1, 1, 1, 2, 2, 3, 4, 6, 9], p=[.30, .18, .12, .15, .08, .07, .05, .03, .02]))
    # order gaps in days
    t = su + pd.Timedelta(days=int(rng.integers(0, 25)))
    for _ in range(n_orders):
        if t > END:
            break
        # seasonal bump
        month = t.month
        if month in (11, 12) and rng.random() < 0.5:
            pass  # keep date, just higher chance of being placed (already placed)
        status = "completed" if rng.random() > 0.05 else "cancelled"
        channel = rng.choice(channels, p=chan_p)
        order_rows.append((order_id, cust.customer_id, t.date(), status, channel, cust.country))
        order_id += 1
        gap = int(rng.gamma(shape=2.0, scale=70))  # avg ~140 days, skewed
        t = t + pd.Timedelta(days=max(7, gap))
orders_df = pd.DataFrame(order_rows, columns=[
    "order_id", "customer_id", "order_date", "status", "channel", "shipping_country"])

# --------------------------------------------------------------- order_items
active_products = prod_df.copy()
prices = dict(zip(prod_df.product_id, prod_df.unit_price))
prod_ids = prod_df.product_id.to_numpy()
# popularity weights (some products sell a lot more)
pop = rng.dirichlet(np.ones(len(prod_ids)) * 0.5)
item_rows = []
item_id = 1
for o in orders_df.itertuples():
    n_items = int(rng.choice([1, 1, 2, 2, 3, 4], p=[.34, .22, .20, .12, .08, .04]))
    chosen = rng.choice(prod_ids, size=n_items, replace=False, p=pop)
    for pid in chosen:
        qty = int(rng.choice([1, 1, 1, 2, 2, 3], p=[.50, .20, .12, .10, .05, .03]))
        base = prices[int(pid)]
        # occasional discount
        disc = float(rng.choice([0, 0, 0, 0.05, 0.10, 0.15, 0.20],
                                p=[.55, .12, .08, .10, .07, .05, .03]))
        item_rows.append((item_id, o.order_id, int(pid), qty, base, round(disc, 2)))
        item_id += 1
items_df = pd.DataFrame(item_rows, columns=[
    "order_item_id", "order_id", "product_id", "quantity", "unit_price", "discount"])

# -------------------------------------------------------------------- returns
# ~6.5% of completed orders are (partially) returned
completed = orders_df[orders_df.status == "completed"]
order_dates = dict(zip(orders_df.order_id, orders_df.order_date))
reasons = ["damaged", "wrong item", "no longer needed", "size/fit", "late delivery", "defective"]
ret_rows = []
ret_id = 1
order_revenue = (items_df.assign(line=lambda d: d.quantity * d.unit_price * (1 - d.discount))
                 .groupby("order_id").line.sum())
for oid in completed.order_id:
    if rng.random() < 0.065:
        od = pd.Timestamp(order_dates[oid])
        rdate = (od + pd.Timedelta(days=int(rng.integers(3, 30)))).date()
        rev = float(order_revenue.get(oid, 0.0))
        refund = round(rev * float(rng.uniform(0.3, 1.0)), 2)
        ret_rows.append((ret_id, oid, rdate, rng.choice(reasons), refund))
        ret_id += 1
returns_df = pd.DataFrame(ret_rows, columns=[
    "return_id", "order_id", "return_date", "reason", "refund_amount"])

# ----------------------------------------------------------------------- save
cat_df.to_csv(OUT / "categories.csv", index=False)
prod_df.to_csv(OUT / "products.csv", index=False)
cust_df.to_csv(OUT / "customers.csv", index=False)
orders_df.to_csv(OUT / "orders.csv", index=False)
items_df.to_csv(OUT / "order_items.csv", index=False)
returns_df.to_csv(OUT / "returns.csv", index=False)

print("categories ", len(cat_df))
print("products   ", len(prod_df))
print("customers  ", len(cust_df))
print("orders     ", len(orders_df))
print("order_items", len(items_df))
print("returns    ", len(returns_df))
print("date range ", orders_df.order_date.min(), "->", orders_df.order_date.max())
