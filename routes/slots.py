"""Pickup slots (Ali): FR-07. An owner manages the pickup slots of their businesses."""
from datetime import datetime

import pymysql
from flask import Blueprint, abort, flash, redirect, render_template, request, session, url_for

from auth import role_required
from db import get_connection
from routes.businesses import own_business_or_404

bp = Blueprint("slots", __name__)


def own_slot_or_404(cursor, slot_id, lock=False):
    """Return the slot only if its business belongs to the logged-in owner, otherwise 404.

    lock=True adds FOR UPDATE OF s: the slot row stays locked until commit/rollback.
    """
    cursor.execute("""
        SELECT s.*, b.name AS business_name, b.opening_time, b.closing_time
        FROM pickup_slots s
        JOIN businesses b ON b.business_id = s.business_id
        WHERE s.slot_id = %s AND b.owner_id = %s
    """ + (" FOR UPDATE OF s" if lock else ""), (slot_id, session["user_id"]))
    slot = cursor.fetchone()
    if slot is None:
        abort(404)
    return slot


def read_slot_form(business):
    """Read the slot form (one date, two times) and check it (NFR-09). Returns (data, errors).

    business must have opening_time and closing_time (a slot must be inside them).
    """
    form = request.form
    data = {"start_time": None, "end_time": None,
            "capacity": form.get("capacity", type=int)}
    errors = []
    try:
        day = form.get("date", "")
        data["start_time"] = datetime.strptime(day + " " + form.get("start", ""), "%Y-%m-%d %H:%M")
        data["end_time"] = datetime.strptime(day + " " + form.get("end", ""), "%Y-%m-%d %H:%M")
    except ValueError:
        errors.append("Enter a valid date, start time and end time.")
    else:
        # One date field for both times, so the slot is always on one day.
        if data["end_time"] <= data["start_time"]:
            errors.append("End time must be later than start time.")
        if data["start_time"] <= datetime.now():
            errors.append("The slot must start in the future.")
        # MySQL TIME comes as a timedelta ("9:30:00"); turn it into "09:30" to compare.
        opening = str(business["opening_time"]).zfill(8)[:5]
        closing = str(business["closing_time"]).zfill(8)[:5]
        if data["start_time"].strftime("%H:%M") < opening or \
                data["end_time"].strftime("%H:%M") > closing:
            errors.append(f"The slot must be within opening hours ({opening}-{closing}).")
    if data["capacity"] is None or not 1 <= data["capacity"] <= 200:
        errors.append("Capacity must be a whole number between 1 and 200.")
    return data, errors


@bp.route("/owner/businesses/<int:business_id>/slots")
@role_required("owner")
def list_slots(business_id):
    connection = get_connection()
    try:
        with connection.cursor() as cursor:
            business = own_business_or_404(cursor, business_id)
            # v_slot_capacity: remaining = capacity - non-cancelled reservations.
            # Order: upcoming slots first, then past ones; nearest to now first in both.
            cursor.execute("""
                SELECT slot_id, start_time, end_time, capacity, status,
                       capacity - remaining AS used, remaining,
                       start_time > NOW() AS upcoming
                FROM v_slot_capacity
                WHERE business_id = %s
                ORDER BY upcoming DESC, ABS(TIMESTAMPDIFF(SECOND, NOW(), start_time))
            """, (business_id,))
            slots = cursor.fetchall()
    finally:
        connection.close()
    return render_template("slots/list.html", business=business, slots=slots)