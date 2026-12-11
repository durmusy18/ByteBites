"""Businesses (Ali): FR-05 owner pages, FR-06 admin review, FR-08 public profile."""
from datetime import datetime

import pymysql
from flask import Blueprint, abort, flash, redirect, render_template, request, session, url_for

from auth import role_required
from db import get_connection

bp = Blueprint("businesses", __name__)

# Same values as the ENUM of businesses.business_type.
BUSINESS_TYPES = ["restaurant", "cafe", "bakery", "market"]

# Same list as in sql/seed.py, so every business uses the same spelling.
ISTANBUL_DISTRICTS = [
    "Adalar", "Arnavutköy", "Ataşehir", "Avcılar", "Bağcılar", "Bahçelievler",
    "Bakırköy", "Başakşehir", "Bayrampaşa", "Beşiktaş", "Beykoz", "Beylikdüzü",
    "Beyoğlu", "Büyükçekmece", "Çatalca", "Çekmeköy", "Esenler", "Esenyurt",
    "Eyüpsultan", "Fatih", "Gaziosmanpaşa", "Güngören", "Kadıköy", "Kağıthane",
    "Kartal", "Küçükçekmece", "Maltepe", "Pendik", "Sancaktepe", "Sarıyer",
    "Silivri", "Sultanbeyli", "Sultangazi", "Şile", "Şişli", "Tuzla",
    "Ümraniye", "Üsküdar", "Zeytinburnu",
]


def own_business_or_404(cursor, business_id):
    """Return the business only if it belongs to the logged-in owner, otherwise 404."""
    cursor.execute("SELECT * FROM businesses WHERE business_id = %s AND owner_id = %s",
                   (business_id, session["user_id"]))
    business = cursor.fetchone()
    if business is None:
        abort(404)
    return business


def read_business_form():
    """Read the business form and check it (NFR-09). Returns (data, errors)."""
    form = request.form
    data = {
        "name": form.get("name", "").strip(),
        "business_type": form.get("business_type", ""),
        "description": form.get("description", "").strip() or None,
        "address": form.get("address", "").strip(),
        "district": form.get("district", ""),
        "phone": form.get("phone", "").strip(),
        "email": form.get("email", "").strip() or None,
        "opening_time": form.get("opening_time", ""),
        "closing_time": form.get("closing_time", ""),
    }
    errors = []
    if len(data["name"].replace(" ", "")) < 2 or len(data["name"]) > 120:
        errors.append("Name must have at least 2 characters (at most 120).")
    if data["business_type"] not in BUSINESS_TYPES:
        errors.append("Choose a business type.")
    if not data["address"] or len(data["address"]) > 255:
        errors.append("Address is required (at most 255 characters).")
    if data["district"] not in ISTANBUL_DISTRICTS:
        errors.append("Choose a district.")
    if not 10 <= len(data["phone"]) <= 20:
        errors.append("Phone must be 10-20 characters.")
    if data["email"] and ("@" not in data["email"] or len(data["email"]) > 255):
        errors.append("Enter a valid e-mail address, or leave it empty.")
    try:
        opening = datetime.strptime(data["opening_time"], "%H:%M")
        closing = datetime.strptime(data["closing_time"], "%H:%M")
        if closing <= opening:
            errors.append("Closing time must be later than opening time.")
    except ValueError:
        errors.append("Enter valid opening and closing times.")
    return data, errors

@bp.route("/owner/businesses")
@role_required("owner")
def owner_list():
    connection = get_connection()
    try:
        with connection.cursor() as cursor:
            cursor.execute("""
                SELECT business_id, name, business_type, district,
                       approval_status, rejection_reason, created_at
                FROM businesses
                WHERE owner_id = %s
                ORDER BY created_at DESC
            """, (session["user_id"],))
            businesses = cursor.fetchall()
    finally:
        connection.close()
    return render_template("businesses/owner_list.html", businesses=businesses)


@bp.route("/owner/businesses/new", methods=["GET", "POST"])
@role_required("owner")
def new_business():
    if request.method == "POST":
        data, errors = read_business_form()
        if not errors:
            connection = get_connection()
            try:
                with connection.cursor() as cursor:
                    # approval_status is not given, so it gets its default value 'pending'.
                    cursor.execute("""
                        INSERT INTO businesses (owner_id, name, business_type, description,
                                                address, district, phone, email,
                                                opening_time, closing_time)
                        VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
                    """, (session["user_id"], data["name"], data["business_type"],
                          data["description"], data["address"], data["district"],
                          data["phone"], data["email"],
                          data["opening_time"], data["closing_time"]))
                connection.commit()
                flash(f"'{data['name']}' was added and is waiting for admin approval.")
                return redirect(url_for("businesses.owner_list"))
            except pymysql.MySQLError as e:
                # The database is the last check (CHECK, trigger, FK). Undo and explain.
                connection.rollback()
                errors.append(f"The business could not be saved (database error {e.args[0]}).")
            finally:
                connection.close()
        for message in errors:
            flash(message)
    return render_template("businesses/form.html", business=None, form=request.form, business_types=BUSINESS_TYPES, districts=ISTANBUL_DISTRICTS)