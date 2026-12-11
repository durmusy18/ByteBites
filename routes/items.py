"""Owner's food items (Arda): FR-09.

GET       /owner/items       the owner's catalog with allergens and active listing count
GET, POST /owner/items/new   add an item and its allergens in one transaction
"""
import pymysql
from flask import Blueprint, flash, redirect, render_template, request, session, url_for

from auth import role_required
from db import get_connection

bp = Blueprint("items", __name__)


def owner_business_id(cursor):
    """The business of the logged-in owner (one business per owner: UNIQUE owner_id)."""
    cursor.execute("SELECT business_id FROM businesses WHERE owner_id = %s",
                   (session["user_id"],))
    row = cursor.fetchone()
    return row["business_id"] if row else None


@bp.route("/owner/items")
@role_required("owner")
def list_items():
    connection = get_connection()
    try:
        with connection.cursor() as cursor:
            business_id = owner_business_id(cursor)
            # LEFT JOIN: an item without allergen rows must still be listed.
            # GROUP_CONCAT turns the allergen rows of one item into one text cell.
            cursor.execute("""
                SELECT f.item_id, f.name, c.name AS category, f.original_price,
                       f.is_active, f.allergens_known,
                       GROUP_CONCAT(a.name ORDER BY a.name SEPARATOR ', ') AS allergens,
                       (SELECT COUNT(*) FROM listings l
                         WHERE l.item_id = f.item_id AND l.status = 'active'
                           AND l.best_before > NOW()) AS active_listings
                FROM food_items f
                JOIN categories c ON c.category_id = f.category_id
                LEFT JOIN food_item_allergens fa ON fa.item_id = f.item_id
                LEFT JOIN allergens a ON a.allergen_id = fa.allergen_id
                WHERE f.business_id = %s
                GROUP BY f.item_id
                ORDER BY f.is_active DESC, f.name
            """, (business_id,))
            items = cursor.fetchall()
    finally:
        connection.close()
    return render_template("items/list.html", items=items)


@bp.route("/owner/items/new", methods=["GET", "POST"])
@role_required("owner")
def new_item():
    connection = get_connection()
    try:
        with connection.cursor() as cursor:
            cursor.execute("SELECT category_id, name FROM categories ORDER BY name")
            categories = cursor.fetchall()
            cursor.execute("SELECT allergen_id, name FROM allergens ORDER BY name")
            allergens = cursor.fetchall()

            if request.method == "POST":
                # Server-side validation (NFR-09): never trust the browser
                name = request.form.get("name", "").strip()
                description = request.form.get("description", "").strip() or None
                category_id = request.form.get("category_id", type=int)
                price = request.form.get("original_price", type=float)
                chosen = request.form.getlist("allergen", type=int)
                valid_ids = {a["allergen_id"] for a in allergens}
                # The owner must answer explicitly whether the list is complete.
                # Only "yes" sets allergens_known = TRUE, so the allergen filter
                # (NOT EXISTS) never trusts a partial or missing list (fail-safe).
                known_answer = request.form.get("allergens_known")  # "yes" or "no"
                allergens_known = known_answer == "yes"

                errors = []
                if not name or len(name) > 120:
                    errors.append("Name is required (at most 120 characters).")
                if category_id not in {c["category_id"] for c in categories}:
                    errors.append("Choose a category.")
                business_id = owner_business_id(cursor)
                if business_id is None:
                    errors.append("You have no business yet.")
                if price is None or not (0 < price <= 999999.99):
                    errors.append("Original price must be between 0.01 and 999999.99.")
                if len(chosen) != len(request.form.getlist("allergen")) or not set(chosen) <= valid_ids:
                    errors.append("Unknown allergen.")
                if known_answer not in ("yes", "no"):  # same rule as 'required' in the form
                    errors.append("Say whether the allergen list is complete.")

                if not errors:
                    try:
                        # One transaction: the item and its allergen rows are saved
                        # together or not at all (atomicity).
                        cursor.execute("""
                            INSERT INTO food_items (business_id, category_id, name,
                                                    description, original_price, allergens_known)
                            VALUES (%s, %s, %s, %s, %s, %s)
                        """, (business_id, category_id, name, description, price, allergens_known))
                        item_id = cursor.lastrowid  # the new AUTO_INCREMENT id
                        cursor.executemany(
                            "INSERT INTO food_item_allergens (item_id, allergen_id) VALUES (%s, %s)",
                            [(item_id, a) for a in chosen])
                        connection.commit()
                        flash(f"'{name}' was added.")
                        return redirect(url_for("items.list_items"))
                    except pymysql.err.IntegrityError as e:
                        connection.rollback()
                        if e.args[0] == 1062:  # UNIQUE (business_id, name)
                            errors.append("You already have an item with this name.")
                        else:
                            raise
                for message in errors:
                    flash(message)
    finally:
        connection.close()
    return render_template("items/form.html", categories=categories,
                           allergens=allergens, form=request.form)