from flask import Blueprint,render_template,request
from db import get_connection

bp = Blueprint("listings",__name__)

PAGE_SIZE = 20
BUSINESS_TYPES = ["restaurant", "cafe", "bakery", "market"]
# whitelist: the user picks a key, never writes SQL
SORTS = {
    "discount": "discount_pct DESC, l.best_before, l.listing_id",
    "price": "l.discounted_price ASC, l.best_before, l.listing_id",
    "expiry": "l.best_before ASC, l.listing_id",
}

def to_number(text):
    """'150' -> 150.0, '' or 'abc' -> None"""
    try:
        return float(text)
    except (TypeError, ValueError):
        return None


@bp.route("/listings") #if someone someone get in to listings address call that function
def search():
    #First read the filter from URL
    district = request.args.get("district", "")
    category_id = request.args.get("category_id", type=int)
    business_type = request.args.get("business_type", "")
    min_price = to_number(request.args.get("min_price"))
    max_price = to_number(request.args.get("max_price"))
    hours = request.args.get("hours", type=int)
    excluded = request.args.getlist("allergen", type=int)
    sort = request.args.get("sort", "discount")
    page = max(request.args.get("page", 1, type=int), 1)

    #Build WHERE clause:an empty filter is simply not added
    conditions = []
    params = []
    if district:
        conditions.append("b.district = %s")
        params.append(district)
    if category_id:
        conditions.append("f.category_id = %s")
        params.append(category_id)
    if business_type in BUSINESS_TYPES:
        conditions.append("b.business_type = %s")
        params.append(business_type)
    if min_price is not None:
        conditions.append("l.discounted_price >= %s")
        params.append(min_price)
    if max_price is not None:
        conditions.append("l.discounted_price <= %s")
        params.append(max_price)
    if excluded:
        placeholders = ", ".join(["%s"] * len(excluded))
        conditions.append(
            "f.allergens_known = TRUE AND NOT EXISTS ("
            " SELECT 1 FROM food_item_allergens fa"
            " WHERE fa.item_id = f.item_id"
            f" AND fa.allergen_id IN ({placeholders}))"
        )
        params.extend(excluded)
    slot_window = ""
    if hours in (3, 6, 24, 48):
        slot_window = "AND s.start_time <= NOW() + INTERVAL %s HOUR"
        params.append(hours)
    extra_where = "".join(f"\n  AND {c}" for c in conditions)
    order_by = SORTS.get(sort, SORTS["discount"])



    sql = f"""
        SELECT l.listing_id, f.name AS item, c.name AS category,
               b.name AS business, b.district,
               f.original_price, l.discounted_price,
               ROUND(100 * (1 - l.discounted_price / f.original_price)) AS discount_pct,
               l.quantity_available, l.best_before
        FROM listings l
        JOIN food_items f ON f.item_id = l.item_id
        JOIN businesses b ON b.business_id = f.business_id
        JOIN categories c ON c.category_id = f.category_id
        JOIN users o ON o.user_id = b.owner_id
        WHERE b.approval_status = 'approved'
          AND o.status = 'active'
          AND f.is_active = TRUE
          AND l.status = 'active'
          AND l.quantity_available > 0
          AND l.best_before > NOW(){extra_where}
          AND EXISTS (SELECT 1 FROM v_slot_capacity s
                      WHERE s.business_id = b.business_id
                        AND s.status = 'open'
                        AND s.start_time > NOW()
                        AND s.end_time <= l.best_before
                        AND s.remaining > 0
                        {slot_window})
        ORDER BY {order_by}
        LIMIT %s OFFSET %s
    """
    params += [PAGE_SIZE, (page - 1) * PAGE_SIZE]

    connection = get_connection()
    try:
        with connection.cursor() as cursor:
            cursor.execute(sql, params)
            listings = cursor.fetchall()
                        # options for the filter form
            cursor.execute("SELECT DISTINCT district FROM businesses"
                           " WHERE approval_status = 'approved' ORDER BY district")
            districts = [row["district"] for row in cursor.fetchall()]
            cursor.execute("SELECT category_id, name FROM categories ORDER BY name")
            categories = cursor.fetchall()
            cursor.execute("SELECT allergen_id, name FROM allergens ORDER BY name")
            allergens = cursor.fetchall()
    finally:
        connection.close()

    return render_template(
        "listings/search.html",
        listings=listings, districts=districts, categories=categories,
        allergens=allergens, business_types=BUSINESS_TYPES,
        args=request.args, excluded=excluded, page=page, page_size=PAGE_SIZE,
    )#args=request.args, kullanıcının seçtiği değerleri şablona geri gönderiyor. Böylece "Search" butonuna basınca form sıfırlanmıyor, seçimler yerinde kalıyor.