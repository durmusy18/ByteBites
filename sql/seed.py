import argparse
import hashlib
import os
import random
import re
import string
import sys
from collections import defaultdict
from datetime import date, datetime, time, timedelta

SEED = 42
DEMO_PASSWORD = "Demo1234!"
DB_NAME = "bytebites"  
DORMANT_DAYS = 30  

ISTANBUL_DISTRICTS = [
    "Adalar", "Arnavutköy", "Ataşehir", "Avcılar", "Bağcılar", "Bahçelievler",
    "Bakırköy", "Başakşehir", "Bayrampaşa", "Beşiktaş", "Beykoz", "Beylikdüzü",
    "Beyoğlu", "Büyükçekmece", "Çatalca", "Çekmeköy", "Esenler", "Esenyurt",
    "Eyüpsultan", "Fatih", "Gaziosmanpaşa", "Güngören", "Kadıköy", "Kağıthane",
    "Kartal", "Küçükçekmece", "Maltepe", "Pendik", "Sancaktepe", "Sarıyer",
    "Silivri", "Sultanbeyli", "Sultangazi", "Şile", "Şişli", "Tuzla",
    "Ümraniye", "Üsküdar", "Zeytinburnu",
]
SMALL_DISTRICTS = ["Kadıköy", "Beşiktaş", "Şişli", "Üsküdar", "Ataşehir",
                   "Bakırköy", "Fatih", "Beyoğlu", "Sarıyer", "Maltepe"]

PRESETS = {
    "small": dict(customers=150, owners=20, admins=2, districts=SMALL_DISTRICTS,
                  past_days=14, future_days=5, items=(6, 10),
                  reservations=600, last_chance=5),
    "full": dict(customers=1000, owners=180, admins=5, districts=ISTANBUL_DISTRICTS,
                 past_days=60, future_days=7, items=(10, 20),
                 reservations=10000, last_chance=10),
}

ALLERGENS = ["gluten", "crustaceans", "eggs", "fish", "peanuts", "soy", "milk",
             "nuts", "celery", "mustard", "sesame", "sulphites", "lupin", "molluscs"]

CATALOG = {
    "Bakery": ("Bread, simit, pastries and savory börek varieties", [
        ("Whole Wheat Bread", (25, 45), ["gluten"]),
        ("Rye Bread", (30, 55), ["gluten"]),
        ("Simit (4 pcs)", (40, 70), ["gluten", "sesame"]),
        ("Assorted Pastries (6 pcs)", (60, 110), ["gluten", "eggs", "milk"]),
        ("Açma Rolls (4 pcs)", (50, 90), ["gluten", "milk", "eggs"]),
        ("Cheese Börek (portion)", (70, 130), ["gluten", "milk", "eggs"]),
        ("Crescent Sesame Rolls (4 pcs)", (60, 110), ["gluten", "milk", "eggs", "sesame"]),
        ("Plain Croissant", (45, 80), ["gluten", "milk", "eggs"]),
        ("Baguette", (25, 45), ["gluten"]),
    ]),
    "Pastry & Dessert": ("Desserts, cakes and syrupy pastries", [
        ("Rice Pudding", (60, 110), ["milk"]),
        ("Pistachio Baklava (6 pcs)", (180, 320), ["gluten", "nuts"]),
        ("Profiteroles", (90, 160), ["gluten", "milk", "eggs"]),
        ("Tiramisu", (100, 180), ["gluten", "milk", "eggs"]),
        ("Cheesecake Slice", (90, 160), ["gluten", "milk", "eggs"]),
        ("Brownie", (70, 130), ["gluten", "eggs", "nuts", "milk"]),
        ("Kazandibi", (70, 120), ["milk"]),
        ("Chocolate Muffin", (50, 90), ["gluten", "eggs", "milk"]),
        ("Künefe", (130, 220), ["gluten", "milk", "nuts"]),
        ("Tres Leches Cake", (80, 140), ["gluten", "milk", "eggs"]),
    ]),
    "Main Dishes": ("Hot meals prepared daily", [
        ("Chicken Sauté + Rice", (150, 260), ["milk"]),
        ("Beef and Chickpea Stew", (140, 230), ["celery"]),
        ("Karnıyarık (Stuffed Eggplant)", (160, 260), []),
        ("İskender Plate", (280, 400), ["gluten", "milk"]),
        ("White Beans + Rice", (130, 210), ["celery"]),
        ("Mantı (Turkish Dumplings)", (160, 260), ["gluten", "eggs", "milk"]),
        ("Grilled Meatball Menu", (220, 380), ["gluten", "eggs", "mustard"]),
        ("Grilled Sea Bass", (300, 400), ["fish"]),
        ("Lahmacun (2 pcs)", (120, 210), ["gluten"]),
    ]),
    "Soup": ("Daily soup varieties", [
        ("Lentil Soup", (50, 90), []),
        ("Ezogelin Soup", (50, 95), ["gluten"]),
        ("Tomato Soup", (50, 95), ["gluten", "milk"]),
        ("Tarhana Soup", (55, 100), ["gluten", "milk"]),
        ("Yogurt Soup", (55, 100), ["milk", "eggs"]),
        ("Chicken Broth Soup", (60, 110), ["gluten", "celery"]),
        ("Vegetable Soup", (50, 95), ["celery"]),
        ("Cream of Mushroom Soup", (70, 120), ["milk", "gluten"]),
    ]),
    "Salad": ("Freshly prepared salads", [
        ("Shepherd's Salad", (60, 110), []),
        ("Caesar Salad", (120, 200), ["gluten", "eggs", "fish", "milk", "mustard"]),
        ("Seasonal Salad", (70, 120), ["mustard"]),
        ("Mediterranean Salad", (100, 170), ["milk"]),
        ("Tuna Salad", (130, 210), ["fish", "eggs"]),
        ("Chicken Salad", (120, 200), ["mustard"]),
        ("Quinoa Salad", (110, 190), ["sesame"]),
        ("Smoked Eggplant Salad", (70, 120), []),
    ]),
    "Sandwich & Wrap": ("Toasties, sandwiches and wraps", [
        ("Chicken Wrap", (110, 190), ["gluten", "eggs", "mustard"]),
        ("Meatball Sandwich", (120, 200), ["gluten", "sesame", "mustard"]),
        ("Cheese Toastie", (60, 110), ["gluten", "milk"]),
        ("Tuna Sandwich", (110, 180), ["gluten", "fish", "eggs"]),
        ("Smoked Turkey Sandwich", (100, 170), ["gluten", "milk", "mustard"]),
        ("Falafel Wrap", (100, 170), ["gluten", "sesame"]),
        ("Sucuk Toastie", (80, 140), ["gluten", "milk"]),
        ("Club Sandwich", (140, 230), ["gluten", "eggs", "milk", "mustard"]),
    ]),
    "Pizza & Pasta": ("Oven-baked pizza and pasta varieties", [
        ("Margherita Pizza", (150, 250), ["gluten", "milk"]),
        ("Mixed Pizza", (180, 300), ["gluten", "milk"]),
        ("Penne Arrabbiata", (130, 210), ["gluten"]),
        ("Fettuccine Alfredo", (160, 260), ["gluten", "milk", "eggs"]),
        ("Spaghetti Bolognese", (150, 250), ["gluten", "celery"]),
        ("Lasagna", (170, 280), ["gluten", "milk", "eggs"]),
        ("Baked Pasta", (120, 200), ["gluten", "milk", "eggs"]),
        ("Pesto Pasta", (150, 240), ["gluten", "nuts", "milk"]),
    ]),
    "Beverages": ("Cold and hot drinks", [
        ("Fresh Squeezed Orange Juice", (60, 110), []),
        ("Ayran (1 L)", (30, 60), ["milk"]),
        ("Iced Latte", (70, 130), ["milk"]),
        ("Lemonade", (50, 100), []),
        ("Filter Coffee", (40, 80), []),
        ("Iced Tea (1 L)", (30, 60), []),
        ("Salep", (60, 110), ["milk"]),
        ("Strawberry Banana Smoothie", (80, 140), ["milk"]),
    ]),
    "Breakfast": ("Breakfast plates and breakfast staples", [
        ("Turkish Breakfast Box", (220, 380), ["gluten", "eggs", "milk", "sesame"]),
        ("Menemen", (100, 170), ["eggs"]),
        ("Cheese Plate", (120, 210), ["milk"]),
        ("Honey & Clotted Cream Set", (110, 190), ["milk"]),
        ("Assorted Olives", (70, 130), ["sulphites"]),
        ("Hazelnut Chocolate Spread", (90, 170), ["nuts", "milk", "soy"]),
        ("Eggs with Sucuk", (110, 180), ["eggs"]),
        ("Boiled Egg Pack", (40, 70), ["eggs"]),
    ]),
    "Dairy": ("Milk, yogurt, cheese and related products", [
        ("Whole Milk (1 L)", (35, 60), ["milk"]),
        ("Strained Yogurt (1 kg)", (70, 130), ["milk"]),
        ("White Cheese (500 g)", (120, 220), ["milk"]),
        ("Kashar Cheese (400 g)", (150, 260), ["milk"]),
        ("Butter (250 g)", (110, 190), ["milk"]),
        ("Kefir (1 L)", (50, 90), ["milk"]),
        ("Labneh (200 g)", (60, 110), ["milk"]),
        ("Cream (200 ml)", (40, 80), ["milk"]),
    ]),
    "Fruit & Vegetables": ("Fresh fruit and vegetables", [
        ("Seasonal Fruit Crate", (120, 260), []),
        ("Tomatoes (1 kg)", (40, 90), []),
        ("Green Salad Pack", (30, 60), []),
        ("Bananas (1 kg)", (50, 90), []),
        ("Apples (2 kg)", (60, 110), []),
        ("Potatoes (5 kg)", (70, 130), []),
        ("Arugula and Parsley Bunch", (20, 40), []),
        ("Chopped Vegetable Box", (60, 110), ["celery"]),
    ]),
    "Snacks": ("Packaged and ready-to-eat snacks", [
        ("Chocolate Wafer", (20, 40), ["gluten", "milk", "soy", "nuts"]),
        ("Mixed Nuts (250 g)", (90, 170), ["nuts", "peanuts"]),
        ("Granola Bar (6 pcs)", (80, 140), ["gluten", "nuts", "milk"]),
        ("Potato Chips (large)", (40, 80), []),
        ("Biscuit Pack", (30, 60), ["gluten", "milk", "soy"]),
        ("Dried Fruit Mix", (70, 130), ["sulphites"]),
        ("Hummus (200 g)", (50, 90), ["sesame"]),
        ("Peanut Butter", (110, 190), ["peanuts"]),
    ]),
}

TYPE_CATEGORIES = {
    "bakery": ["Bakery", "Pastry & Dessert", "Breakfast"],
    "cafe": ["Pastry & Dessert", "Beverages", "Sandwich & Wrap", "Snacks", "Breakfast"],
    "restaurant": ["Main Dishes", "Soup", "Salad", "Pizza & Pasta", "Sandwich & Wrap"],
    "market": ["Dairy", "Fruit & Vegetables", "Snacks", "Bakery",
               "Beverages", "Breakfast"],
}
NAME_PREFIX = ["Golden", "Fresh", "Corner", "Warm", "New", "Neighborhood", "Anatolian", "Bosphorus",
               "Tulip", "Plane Tree", "Rose", "Sunny", "Sea", "Star", "Pomegranate"]
NAME_SUFFIX = {
    "bakery": ["Bakery", "Bread House", "Patisserie"],
    "cafe": ["Cafe", "Coffee House", "Coffee"],
    "restaurant": ["Eatery", "Kitchen Table", "Kitchen", "Restaurant"],
    "market": ["Market", "Grocery", "Corner Shop"],
}
BUSINESS_DESC = [
    "A beloved neighborhood spot; we offer our end-of-day surplus at a discount.",
    "Fresh production every day, with affordable surprise bags in the evening.",
    "To reduce food waste, we sell the day's surplus products at half price.",
]
REJECTION_REASONS = [
    "Address could not be verified.", "Business license is missing.",
    "Could not reach the business by phone.", "Duplicate application for the same business.",
]
COMMENTS = {
    5: ["The products were very fresh and the pickup went smoothly. Thank you!",
        "Great quality for this price, I will definitely buy again.",
        "The staff were very friendly and the bag was ready right on time.",
        "It reduces waste and saves us money. Great idea!",
        "There was far more food than I expected, very happy."],
    4: ["Generally good, the products were fresh and tasty.",
        "Good value for money, I waited a little at pickup.",
        "The packaging could have been neater, but the food was good.",
        "A good experience, I will try again."],
    3: ["Not bad, but the products were not as fresh as I expected.",
        "An average experience; the portions were a bit small.",
        "There was a short wait at pickup, the products were acceptable."],
    2: ["Some of the products were stale.",
        "I was given different products than the ones I reserved.",
        "The wait was long, I was not satisfied."],
    1: ["The products were inedible, very disappointing.",
        "The business was closed when I arrived, I could not pick up my order.",
        "A very bad experience, I do not recommend it."],
}
REPLIES_GOOD = ["Thank you for your kind review, we look forward to seeing you again!",
                "Your feedback is valuable to us, we are glad you enjoyed it.",
                "Thanks! Don't miss our new products."]
REPLIES_BAD = ["We apologize for the bad experience, we will be more careful.",
               "Thank you for your feedback, we will improve our packaging."]
RATING_WEIGHTS = {"good": [2, 3, 10, 30, 55], "avg": [4, 8, 20, 35, 33], "poor": [12, 15, 25, 28, 20]}

SLOT_START_HOURS = [17, 18, 19, 20]
BEST_BEFORE_TIMES = [(21, 30), (22, 0), (22, 30), (23, 0)]
EMAIL_DOMAINS = ["example.com", "example.org", "example.net"]
CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
FUTURE_SHARE = 0.07

TABLE_ORDER = ["users", "categories", "businesses", "pickup_slots", "allergens",
               "food_items", "food_item_allergens", "listings", "reservations",
               "reservation_items", "reviews", "favorites"]
COLUMNS = {
    "users": ["user_id", "full_name", "email", "phone", "password_hash", "role", "district",
              "status", "created_at", "last_login_at"],
    "categories": ["category_id", "name", "description", "created_at"],
    "businesses": ["business_id", "owner_id", "reviewed_by", "name", "business_type", "description",
                   "address", "district", "phone", "email", "opening_time", "closing_time",
                   "approval_status", "reviewed_at", "rejection_reason", "created_at", "updated_at"],
    "pickup_slots": ["slot_id", "business_id", "start_time", "end_time", "capacity", "status",
                     "created_at"],
    "allergens": ["allergen_id", "name"],
    "food_items": ["item_id", "business_id", "category_id", "name", "description",
                   "original_price", "allergens_known", "is_active", "created_at"],
    "food_item_allergens": ["item_id", "allergen_id"],
    "listings": ["listing_id", "item_id", "discounted_price", "quantity_total", "quantity_available",
                 "best_before", "status", "created_at", "updated_at"],
    "reservations": ["reservation_id", "customer_id", "slot_id", "pickup_code", "pickup_address",
                     "status", "created_at", "updated_at", "picked_up_at"],
    "reservation_items": ["reservation_id", "listing_id", "quantity", "unit_price",
                          "original_unit_price"],
    "reviews": ["review_id", "reservation_id", "removed_by", "rating", "comment", "owner_reply",
                "replied_at", "status", "created_at", "updated_at"],
    "favorites": ["customer_id", "business_id", "created_at"],
}

_TR_MAP = str.maketrans("çğıöşüÇĞİÖŞÜâîû", "cgiosuCGIOSUaiu")


def ascii_plain(s):
    return re.sub(r"[^a-z0-9]", "", s.translate(_TR_MAP).lower())


def ascii_slug(s):
    return re.sub(r"[^a-z0-9]+", "-", s.translate(_TR_MAP).lower()).strip("-")


def make_hash(password, rng, iterations=600_000):
    salt = "".join(rng.choices(string.ascii_letters + string.digits, k=16))
    dk = hashlib.pbkdf2_hmac("sha256", password.encode(), salt.encode(), iterations)
    return f"pbkdf2:sha256:{iterations}${salt}${dk.hex()}"


def build(cfg, NOW, rng, fake):
    today = NOW.date()
    min1, min5 = timedelta(minutes=1), timedelta(minutes=5)

    def rdt(a, b):
        if b <= a:
            return a
        return a + timedelta(seconds=rng.randint(0, int((b - a).total_seconds())))

    def street():
        try:
            return fake.street_name()
        except Exception:
            return f"{fake.last_name()} Sokak"

    def phone():
        return (f"05{rng.choice(['32','33','34','35','36','42','43','44','45','46','52','53','54','55'])} "
                f"{rng.randint(100, 999)} {rng.randint(10, 99)} {rng.randint(10, 99)}")

    districts = cfg["districts"]
    pw_hash = make_hash(DEMO_PASSWORD, rng)

    categories = []
    for i, (name, (desc, _)) in enumerate(CATALOG.items(), start=1):
        categories.append(dict(category_id=i, name=name, description=desc,
                               created_at=NOW - timedelta(days=800) + timedelta(minutes=i)))
    cat_id = {c["name"]: c["category_id"] for c in categories}
    allergens = [dict(allergen_id=i, name=n) for i, n in enumerate(ALLERGENS, start=1)]
    allergen_id = {a["name"]: a["allergen_id"] for a in allergens}

    users = []

    def new_user(role, created, demo=None):
        uid = len(users) + 1
        if demo:
            full_name, email = demo
        else:
            first, last = fake.first_name(), fake.last_name()
            full_name = f"{first} {last}"
            email = f"{ascii_plain(first)}.{ascii_plain(last)}.{uid}@{rng.choice(EMAIL_DOMAINS)}"
        u = dict(user_id=uid, full_name=full_name, email=email,
                 phone=phone() if rng.random() > 0.10 else None,
                 password_hash=pw_hash, role=role, district=rng.choice(districts),
                 status="active", created_at=created, last_login_at=None,
                 _flaky=False, _inactive=False)
        users.append(u)
        return u

    admins, owners, customers = [], [], []
    for i in range(cfg["admins"]):
        admins.append(new_user("admin", NOW - timedelta(days=rng.randint(900, 1200)),
                               ("Demo Admin", "admin@bytebites.test") if i == 0 else None))
    for i in range(cfg["owners"]):
        owners.append(new_user("owner", NOW - timedelta(days=rng.randint(cfg["past_days"] + 120,
                                                                         cfg["past_days"] + 600)),
                               ("Demo Business Owner", "owner@bytebites.test") if i == 0 else None))
    for i in range(cfg["customers"]):
        customers.append(new_user("customer", NOW - timedelta(days=rng.randint(cfg["past_days"] + 3,
                                                                              cfg["past_days"] + 400),
                                                              minutes=rng.randint(0, 1439)),
                                  ("Demo Customer", "customer@bytebites.test") if i == 0 else None))

    others = customers[1:]
    rng.shuffle(others)
    n_inactive = max(2, int(len(customers) * 0.06))
    n_flaky = max(2, int(len(customers) * 0.06))
    inactive, flaky = others[:n_inactive], others[n_inactive:n_inactive + n_flaky]
    for c in inactive:
        c["_inactive"] = True
        c["created_at"] = min(c["created_at"], NOW - timedelta(days=rng.randint(DORMANT_DAYS * 2, 400)))
        if rng.random() < 0.3:
            c["status"] = "deleted"
    for c in flaky:
        c["_flaky"] = True
        if rng.random() < 0.35:
            c["status"] = "suspended"

    businesses = []
    for i, owner in enumerate(owners):
        drawn = rng.choices(["approved", "pending", "rejected"], [0.85, 0.10, 0.05])[0]
        status = {0: "approved", 1: "pending", 2: "rejected"}.get(i, drawn)
        btype = rng.choices(["restaurant", "cafe", "bakery", "market"], [0.3, 0.3, 0.2, 0.2])[0]
        if rng.random() < 0.5:
            name = f"{rng.choice(NAME_PREFIX)} {rng.choice(NAME_SUFFIX[btype])}"
        else:
            name = f"{fake.last_name()} {rng.choice(NAME_SUFFIX[btype])}"
        if status == "approved":
            created = owner["created_at"] + timedelta(days=rng.randint(0, 20), minutes=rng.randint(0, 1439))
        elif status == "pending":
            created = NOW - timedelta(days=rng.randint(1, 25), minutes=rng.randint(0, 1439))
        else:
            created = NOW - timedelta(days=rng.randint(10, 120), minutes=rng.randint(0, 1439))
        reviewed_at = reviewed_by = reason = None
        if status != "pending":
            reviewed_at = created + timedelta(hours=rng.randint(1, 120))
            reviewed_by = rng.choice(admins)["user_id"]
        if status == "rejected":
            reason = rng.choice(REJECTION_REASONS)
        open_h, close_h = rng.choice([7, 8, 9, 10]), rng.choice([21, 22, 23, 23])
        slug = ascii_slug(name)
        b = dict(business_id=i + 1, owner_id=owner["user_id"], reviewed_by=reviewed_by, name=name,
                 business_type=btype, description=rng.choice(BUSINESS_DESC) if rng.random() < 0.8 else None,
                 address=f"{street()} No: {rng.randint(1, 150)}, {owner['district']}/Istanbul",
                 district=owner["district"], phone=phone(),
                 email=f"iletisim@{slug}.example.com" if rng.random() < 0.7 else None,
                 opening_time=f"{open_h:02d}:00:00", closing_time=f"{close_h:02d}:00:00",
                 approval_status=status, reviewed_at=reviewed_at, rejection_reason=reason,
                 created_at=created, updated_at=None,
                 _quality=rng.choices(["good", "avg", "poor"], [0.25, 0.55, 0.20])[0])
        if reviewed_at and rng.random() < 0.15:
            b["updated_at"] = rdt(reviewed_at, NOW)
        businesses.append(b)
    approved = [b for b in businesses if b["approval_status"] == "approved"]
    approved_ids = [b["business_id"] for b in approved]
    by_district = defaultdict(list)
    for b in approved:
        by_district[b["district"]].append(b["business_id"])
    biz_by_id = {b["business_id"]: b for b in businesses}

    slots, slot_k = [], 0
    for b in approved:
        for d in range(-cfg["past_days"], cfg["future_days"] + 1):
            day = today + timedelta(days=d)
            for h in rng.sample(SLOT_START_HOURS, rng.choice([1, 2])):
                start = datetime.combine(day, time(h, 0))
                created = min(start - timedelta(days=rng.randint(1, 5), minutes=rng.randint(0, 600)),
                              NOW - timedelta(hours=1))
                slots.append(dict(slot_id=None, business_id=b["business_id"], start_time=start,
                                  end_time=start + timedelta(hours=1), capacity=rng.randint(5, 30),
                                  status="cancelled" if rng.random() < 0.04 else "open",
                                  created_at=created, _k=slot_k, _day=day))
                slot_k += 1
    slots.sort(key=lambda s: s["created_at"])
    for i, s in enumerate(slots, start=1):
        s["slot_id"] = i

    def allergens_known(alg):
        # No junction rows can mean "no allergens" or "unknown"; this flag tells them apart.
        return bool(alg) or rng.random() > 0.15

    food_items, item_allergens = [], []
    for b in approved:
        pool = [(c, p) for c in TYPE_CATEGORIES[b["business_type"]] for p in CATALOG[c][1]]
        n = min(rng.randint(*cfg["items"]), len(pool))
        for cat, (pname, (pmin, pmax), alg) in rng.sample(pool, n):
            price = max(20, round(rng.uniform(pmin, pmax) / 5) * 5)
            food_items.append(dict(
                item_id=None, business_id=b["business_id"], category_id=cat_id[cat], name=pname,
                description=f"{pname}, prepared from the freshest products of the day." if rng.random() < 0.7 else None,
                original_price=float(price), allergens_known=allergens_known(alg),
                is_active=rng.random() > 0.06,
                created_at=b["reviewed_at"] + timedelta(hours=rng.randint(1, 96)),
                _allergens=alg, _cat=cat))
    used = {fi["_cat"] for fi in food_items}
    for cat in CATALOG:
        if cat in used:
            continue
        b = next(x for x in approved if cat in TYPE_CATEGORIES[x["business_type"]])
        have = {fi["name"] for fi in food_items if fi["business_id"] == b["business_id"]}
        pname, (pmin, pmax), alg = next(p for p in CATALOG[cat][1] if p[0] not in have)
        food_items.append(dict(
            item_id=None, business_id=b["business_id"], category_id=cat_id[cat], name=pname,
            description=None, original_price=float(max(20, round(rng.uniform(pmin, pmax) / 5) * 5)),
            allergens_known=allergens_known(alg), is_active=True, created_at=b["reviewed_at"] + timedelta(hours=rng.randint(1, 96)),
            _allergens=alg, _cat=cat))
    food_items.sort(key=lambda f: f["created_at"])
    for i, fi in enumerate(food_items, start=1):
        fi["item_id"] = i
        for a in fi["_allergens"]:
            item_allergens.append(dict(item_id=i, allergen_id=allergen_id[a]))
    items_by_biz = defaultdict(list)
    for fi in food_items:
        if fi["is_active"]:
            items_by_biz[fi["business_id"]].append(fi)

    open_days = defaultdict(set)
    for s in slots:
        if s["status"] == "open":
            open_days[s["business_id"]].add(s["_day"])
    listings = []
    listings_by_bd = defaultdict(list)

    def make_listing(item, day, best_before, created, qty):
        disc = rng.uniform(0.30, 0.70)
        price = round(item["original_price"] * (1 - disc), 2)
        return dict(listing_id=None, item_id=None, discounted_price=price, quantity_total=qty,
                    quantity_available=qty, best_before=best_before, status="active",
                    created_at=created, updated_at=None,
                    _item=item, _day=day, _avail=qty, _nc_qty=0, _last_res=None,
                    _last_any=None)

    for b in approved:
        items = items_by_biz[b["business_id"]]
        if not items:
            continue
        for day in sorted(open_days[b["business_id"]]):
            k = rng.choices([0, 1, 2, 3], [0.30, 0.35, 0.25, 0.10])[0]
            for item in rng.sample(items, min(k, len(items))):
                h, m = rng.choice(BEST_BEFORE_TIMES)
                created = datetime.combine(day, time(8, 0)) + timedelta(minutes=rng.randint(0, 210))
                if created > NOW - timedelta(hours=1):
                    created = NOW - timedelta(minutes=rng.randint(60, 20 * 60))
                created = max(created, item["created_at"] + min5)
                lst = make_listing(item, day, datetime.combine(day, time(h, m)), created,
                                   rng.randint(3, 15))
                lst["_biz"] = b["business_id"]
                listings.append(lst)
                listings_by_bd[(b["business_id"], day)].append(lst)

    slots_past, slots_future = defaultdict(list), defaultdict(list)
    for s in slots:
        if s["status"] != "open":
            continue
        (slots_past if s["end_time"] <= NOW else slots_future)[s["business_id"]].append(s)

    pool = [c for c in customers if not c["_inactive"]] + flaky
    slot_load, seen_pairs, used_codes = defaultdict(int), set(), set()
    reservations = []
    target, attempts = cfg["reservations"], 0
    while len(reservations) < target and attempts < target * 40:
        attempts += 1
        cust = rng.choice(pool)
        if rng.random() < 0.55 and by_district.get(cust["district"]):
            bid = rng.choice(by_district[cust["district"]])
        else:
            bid = rng.choice(approved_ids)
        cand = (slots_future if rng.random() < FUTURE_SHARE else slots_past)[bid]
        if not cand:
            continue
        slot = rng.choice(cand)
        if slot_load[slot["_k"]] >= slot["capacity"] or (cust["user_id"], slot["_k"]) in seen_pairs:
            continue
        day_listings = listings_by_bd.get((bid, slot["_day"]))
        if not day_listings:
            continue
        if slot["end_time"] <= NOW:
            w = [0.45, 0.45, 0.10] if cust["_flaky"] else [0.75, 0.10, 0.15]
            status = rng.choices(["picked_up", "no_show", "cancelled"], w)[0]
        elif slot["start_time"] <= NOW:
            status = "confirmed"
        else:
            status = rng.choices(["pending", "confirmed", "cancelled"], [0.4, 0.5, 0.1])[0]

        lines = []
        for lst in rng.sample(day_listings, min(rng.choices([1, 2, 3], [0.3, 0.4, 0.3])[0],
                                                len(day_listings))):
            q = rng.choices([1, 2], [0.75, 0.25])[0]
            if status != "cancelled":
                q = min(q, lst["_avail"])
                if q <= 0:
                    continue
            lines.append((lst, q))
        if not lines:
            continue

        lo = max(l["created_at"] for l, _ in lines) + min5
        hi = min(slot["start_time"] - timedelta(minutes=20), NOW - timedelta(minutes=10))
        created = rdt(lo, hi)
        if status == "picked_up":
            updated = rdt(slot["start_time"], slot["end_time"])
        elif status == "no_show":
            updated = rdt(slot["end_time"], min(NOW, slot["end_time"] + timedelta(minutes=30)))
        elif status == "confirmed":
            updated = rdt(created + min1, min(NOW, slot["start_time"] - min5))
        elif status == "cancelled":
            updated = rdt(created + min1, min(NOW, slot["start_time"] - timedelta(minutes=10)))
        else:
            updated = None
        code = "".join(rng.choices(CODE_ALPHABET, k=8))
        while code in used_codes:
            code = "".join(rng.choices(CODE_ALPHABET, k=8))
        used_codes.add(code)

        for lst, _ in lines:
            lst["_last_any"] = max(lst["_last_any"] or created, created)
        if status != "cancelled":
            slot_load[slot["_k"]] += 1
            for lst, q in lines:
                lst["_avail"] -= q
                lst["_nc_qty"] += q
                lst["_last_res"] = max(lst["_last_res"] or created, created)
        seen_pairs.add((cust["user_id"], slot["_k"]))
        reservations.append(dict(reservation_id=None, customer_id=cust["user_id"], slot_id=slot["slot_id"],
                                 pickup_code=code, status=status, created_at=created, updated_at=updated,
                                 picked_up_at=updated if status == "picked_up" else None,
                                 pickup_address=biz_by_id[bid]["address"],
                                 _lines=lines, _slot=slot, _biz=bid, _cust=cust))

    reservations.sort(key=lambda r: r["created_at"])
    for i, r in enumerate(reservations, start=1):
        r["reservation_id"] = i

    for lst in listings:
        lst["quantity_available"] = lst["quantity_total"] - lst["_nc_qty"]
        # status is only 'active' or 'cancelled'; sold out / expired are derived from
        # quantity_available and best_before. Cancelling a listing never touches its
        # existing reservations, so they stay valid.
        if rng.random() < 0.03:
            lst["status"] = "cancelled"
            lo = max(lst["created_at"] + min5, lst["_last_any"] or lst["created_at"])
            lst["updated_at"] = rdt(lo, min(lst["best_before"], NOW))
        elif lst["quantity_available"] == 0:
            lst["updated_at"] = lst["_last_res"]
        elif lst["best_before"] > NOW and rng.random() < 0.08:
            lst["updated_at"] = rdt(lst["created_at"] + min5, NOW)

    for b in rng.sample(approved, min(cfg["last_chance"], len(approved))):
        items = items_by_biz[b["business_id"]]
        if not items:
            continue
        lst = make_listing(rng.choice(items), today, NOW + timedelta(minutes=rng.randint(20, 110)),
                           NOW - timedelta(minutes=rng.randint(60, 240)), rng.randint(2, 6))
        lst["_biz"] = b["business_id"]
        listings.append(lst)

    listings.sort(key=lambda l: l["created_at"])
    for i, l in enumerate(listings, start=1):
        l["listing_id"] = i
        l["item_id"] = l["_item"]["item_id"]

    reservation_items = []
    for r in reservations:
        for lst, q in r["_lines"]:
            reservation_items.append(dict(reservation_id=r["reservation_id"], listing_id=lst["listing_id"],
                                          quantity=q, unit_price=lst["discounted_price"],
                                          original_unit_price=lst["_item"]["original_price"]))

    reviews = []
    for r in reservations:
        if r["status"] != "picked_up" or rng.random() >= 0.40:
            continue
        slot = r["_slot"]
        created = rdt(slot["end_time"], min(NOW, slot["end_time"] + timedelta(days=3)))
        rating = rng.choices([1, 2, 3, 4, 5], RATING_WEIGHTS[biz_by_id[r["_biz"]]["_quality"]])[0]
        reply = replied_at = None
        if rng.random() < 0.5 and created + timedelta(hours=1) <= NOW:
            reply = rng.choice(REPLIES_GOOD if rating >= 4 else REPLIES_BAD)
            replied_at = rdt(created + timedelta(hours=1), min(NOW, created + timedelta(days=2)))
        status, removed_by, updated = "visible", None, replied_at
        if rng.random() < 0.02:
            status, removed_by = "removed", rng.choice(admins)["user_id"]
            updated = rdt(replied_at or created, NOW)
        reviews.append(dict(review_id=None, reservation_id=r["reservation_id"], removed_by=removed_by,
                            rating=rating,
                            comment=rng.choice(COMMENTS[rating]) if rng.random() < 0.85 else None,
                            owner_reply=reply, replied_at=replied_at, status=status,
                            created_at=created, updated_at=updated))
    reviews.sort(key=lambda v: v["created_at"])
    for i, v in enumerate(reviews, start=1):
        v["review_id"] = i

    first_res = {}
    last_res = {}
    biz_of_cust = defaultdict(set)
    for r in reservations:
        first_res.setdefault((r["customer_id"], r["_biz"]), r["created_at"])
        last_res[r["customer_id"]] = r["created_at"]
        biz_of_cust[r["customer_id"]].add(r["_biz"])
    favorites = []
    for c in customers:
        if c["_inactive"]:
            continue
        k = rng.choices(range(7), [10, 15, 20, 20, 15, 10, 10])[0]
        mine = sorted(biz_of_cust[c["user_id"]]) if k else []
        rng.shuffle(mine)
        chosen = set(mine[:k])
        while len(chosen) < k and rng.random() < 0.5:
            chosen.add(rng.choice(approved_ids))
        for bid in sorted(chosen):
            lo = first_res.get((c["user_id"], bid), c["created_at"])
            favorites.append(dict(customer_id=c["user_id"], business_id=bid, created_at=rdt(lo, NOW)))

    dormant_cutoff = NOW - timedelta(days=DORMANT_DAYS + 1)
    for u in users:
        if u["_inactive"]:
            if rng.random() < 0.7:
                u["last_login_at"] = rdt(u["created_at"], dormant_cutoff)
        elif rng.random() < 0.9:
            u["last_login_at"] = rdt(max(u["created_at"], last_res.get(u["user_id"], u["created_at"])), NOW)

    return dict(users=users, categories=categories, businesses=businesses, pickup_slots=slots,
                allergens=allergens, food_items=food_items, food_item_allergens=item_allergens,
                listings=listings, reservations=reservations, reservation_items=reservation_items,
                reviews=reviews, favorites=favorites)


def verify(D, NOW):
    def ids(t, col):
        return {r[col] for r in D[t]}

    def uniq(t, col):
        vals = [r[col] for r in D[t]]
        assert len(vals) == len(set(vals)), f"{t}.{col} is not unique"

    uniq("users", "email")
    uniq("reservations", "pickup_code")
    uniq("reviews", "reservation_id")
    assert len({(s["business_id"], s["start_time"]) for s in D["pickup_slots"]}) == len(D["pickup_slots"])
    assert len({(f["business_id"], f["name"]) for f in D["food_items"]}) == len(D["food_items"])
    users = {u["user_id"]: u for u in D["users"]}
    biz = {b["business_id"]: b for b in D["businesses"]}
    slots = {s["slot_id"]: s for s in D["pickup_slots"]}
    items = {i["item_id"]: i for i in D["food_items"]}
    lst = {l["listing_id"]: l for l in D["listings"]}
    res = {r["reservation_id"]: r for r in D["reservations"]}
    assert all(u["role"] in ("admin", "owner", "customer") for u in D["users"]), "ISA: invalid role"
    alg_rows = defaultdict(int)
    for fa in D["food_item_allergens"]:
        alg_rows[fa["item_id"]] += 1

    for b in D["businesses"]:
        assert users[b["owner_id"]]["role"] == "owner"
        assert b["closing_time"] > b["opening_time"]
        if b["approval_status"] == "pending":
            assert b["reviewed_at"] is None and b["reviewed_by"] is None
        else:
            assert b["reviewed_at"] is not None and users[b["reviewed_by"]]["role"] == "admin"
        assert b["rejection_reason"] is None or b["approval_status"] == "rejected"
    for s in D["pickup_slots"]:
        assert s["end_time"] > s["start_time"] and s["end_time"].date() == s["start_time"].date()
        assert 1 <= s["capacity"] <= 200 and biz[s["business_id"]]["approval_status"] == "approved"
    for i in D["food_items"]:
        assert i["original_price"] > 0 and biz[i["business_id"]]["approval_status"] == "approved"
        assert i["allergens_known"] or alg_rows[i["item_id"]] == 0, "allergens listed but not known"
    for l in D["listings"]:
        assert 0 < l["discounted_price"] < items[l["item_id"]]["original_price"]
        assert 0 <= l["quantity_available"] <= l["quantity_total"]
        assert l["created_at"] <= NOW, "listing creation time is in the future"
        assert l["status"] in ("active", "cancelled"), "invalid listing status"
        assert l["best_before"] > l["created_at"], "best_before must be after created_at"
    reserved = defaultdict(int)
    load = defaultdict(int)
    for r in D["reservations"]:
        assert users[r["customer_id"]]["role"] == "customer"
        assert r["created_at"] <= NOW and (r["updated_at"] is None or r["updated_at"] <= NOW)
        s = slots[r["slot_id"]]
        assert r["created_at"] < s["start_time"] and s["status"] == "open"
        if r["status"] in ("picked_up", "no_show"):
            assert s["end_time"] <= NOW
        if s["end_time"] <= NOW:
            assert r["status"] in ("picked_up", "no_show", "cancelled"), "past slot still pending/confirmed"
        if r["status"] == "pending":
            assert s["start_time"] > NOW
        assert (r["status"] == "picked_up") == (r["picked_up_at"] is not None), "picked_up_at mismatch"
        if r["picked_up_at"] is not None:
            assert s["start_time"] <= r["picked_up_at"] <= NOW
        assert r["pickup_address"] == biz[s["business_id"]]["address"], "pickup_address snapshot"
        if r["status"] != "cancelled":
            load[r["slot_id"]] += 1
    for sid, n in load.items():
        assert n <= slots[sid]["capacity"], "slot capacity exceeded"
    for ri in D["reservation_items"]:
        r, l = res[ri["reservation_id"]], lst[ri["listing_id"]]
        assert items[l["item_id"]]["business_id"] == slots[r["slot_id"]]["business_id"], "different business"
        assert ri["unit_price"] == l["discounted_price"] and ri["quantity"] > 0
        assert ri["original_unit_price"] > ri["unit_price"], "original_unit_price must exceed unit_price"
        assert ri["original_unit_price"] == items[l["item_id"]]["original_price"]
        assert slots[r["slot_id"]]["end_time"] <= l["best_before"], "slot ends after best_before"
        assert l["created_at"] < r["created_at"]
        if l["status"] == "cancelled":
            assert r["created_at"] <= l["updated_at"], "reservation made after listing was cancelled"
        if r["status"] != "cancelled":
            reserved[ri["listing_id"]] += ri["quantity"]
    for l in D["listings"]:
        assert l["quantity_total"] - reserved[l["listing_id"]] == l["quantity_available"], "stock does not add up"
    for v in D["reviews"]:
        assert res[v["reservation_id"]]["status"] == "picked_up"
        assert v["created_at"] <= NOW and 1 <= v["rating"] <= 5
        assert v["owner_reply"] is None or v["replied_at"] is not None
        assert (v["status"] == "removed") == (v["removed_by"] is not None)
        assert v["removed_by"] is None or users[v["removed_by"]]["role"] == "admin"
    for f in D["favorites"]:
        assert users[f["customer_id"]]["role"] == "customer" and f["business_id"] in biz
        assert f["created_at"] <= NOW
    assert {c["category_id"] for c in D["categories"]} <= {i["category_id"] for i in D["food_items"]}, \
        "unused category exists"


def bulk_insert(cur, table, rows, chunk=1000):
    cols = COLUMNS[table]
    sql = f"INSERT INTO {table} ({', '.join(cols)}) VALUES ({', '.join(['%s'] * len(cols))})"
    data = [tuple(r[c] for c in cols) for r in rows]
    for i in range(0, len(data), chunk):
        cur.executemany(sql, data[i:i + chunk])


def write_db(args, D):
    import pymysql
    conn = pymysql.connect(host=args.host, port=args.port, user=args.user, password=args.password,
                           database=args.database, charset="utf8mb4", autocommit=False)
    try:
        with conn.cursor() as cur:
            cur.execute("SET @seeding = 1")
            if args.reset:
                cur.execute("SET FOREIGN_KEY_CHECKS = 0")
                for t in reversed(TABLE_ORDER):
                    cur.execute(f"TRUNCATE TABLE {t}")
                cur.execute("SET FOREIGN_KEY_CHECKS = 1")
            else:
                for t in TABLE_ORDER:
                    cur.execute(f"SELECT COUNT(*) FROM {t}")
                    if cur.fetchone()[0]:
                        sys.exit(f"Table '{t}' is not empty. Use --reset to empty it.")
            cur.execute("SET @seeding = 1")
            for t in TABLE_ORDER:
                bulk_insert(cur, t, D[t])
                print(f"  {t:<20} {len(D[t]):>7} rows")
            cur.execute("SET @seeding = 0")
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


def main():
    ap = argparse.ArgumentParser(description="ByteBites sample data loader")
    ap.add_argument("--size", choices=PRESETS, default="small")
    ap.add_argument("--seed", type=int, default=SEED)
    ap.add_argument("--anchor", help="YYYY-MM-DD: fixes 'today' (at 12:00); defaults to now")
    ap.add_argument("--dry-run", action="store_true", help="do not connect to the DB; generate and verify only")
    ap.add_argument("--reset", action="store_true", help="empty all tables before loading")
    ap.add_argument("--host", default=os.getenv("MYSQL_HOST", "localhost"))
    ap.add_argument("--port", type=int, default=int(os.getenv("MYSQL_PORT", "3306")))
    ap.add_argument("--user", default=os.getenv("MYSQL_USER", "root"))
    ap.add_argument("--password", default=os.getenv("MYSQL_PASSWORD", ""))
    ap.add_argument("--database", default=os.getenv("MYSQL_DATABASE", DB_NAME))
    args = ap.parse_args()

    from faker import Faker
    Faker.seed(args.seed)
    fake = Faker("tr_TR")
    rng = random.Random(args.seed)
    NOW = (datetime.combine(date.fromisoformat(args.anchor), time(12, 0)) if args.anchor
           else datetime.now().replace(second=0, microsecond=0))

    cfg = PRESETS[args.size]
    print(f"Size: {args.size} | seed: {args.seed} | reference time: {NOW:%Y-%m-%d %H:%M}")
    D = build(cfg, NOW, rng, fake)
    verify(D, NOW)
    print("Consistency checks passed.")
    if args.dry_run:
        for t in TABLE_ORDER:
            print(f"  {t:<20} {len(D[t]):>7} rows")
        return
    write_db(args, D)
    print("Done.")


if __name__ == "__main__":
    main()
