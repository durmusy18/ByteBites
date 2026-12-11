from flask import Blueprint, flash, redirect, render_template, request, session, url_for
from werkzeug.security import check_password_hash

from db import execute, query

bp = Blueprint("auth", __name__)


@bp.route("/login", methods=["GET", "POST"])
def login():
    if request.method == "POST":
        email = request.form["email"].strip().lower()
        user = query("SELECT user_id, full_name, password_hash, role, status "
                     "FROM users WHERE email = %s", (email,), one=True)
        if user and user["status"] == "active" and \
                check_password_hash(user["password_hash"], request.form["password"]):
            execute("UPDATE users SET last_login_at = NOW() WHERE user_id = %s",
                    (user["user_id"],))
            session.clear()
            session["user_id"] = user["user_id"]
            session["role"] = user["role"]
            session["name"] = user["full_name"]
            return redirect(url_for("index"))
        flash("Invalid e-mail or password.")
    return render_template("auth/login.html")


@bp.route("/logout")
def logout():
    session.clear()
    return redirect(url_for("index"))
