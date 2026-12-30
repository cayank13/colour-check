"""Colour Contrast Checker: a small Flask app used to demonstrate the pipeline."""

import os

from flask import Flask, jsonify, render_template, request

from app.contrast import check_background

COLOURS = {
    "Red": "#ff0000",
    "Blue": "#0000ff",
    "Green": "#008000",
    "Yellow": "#ffff00",
    "Purple": "#800080",
    "Teal": "008080",
}


def create_app() -> Flask:
    """Build the Flask application."""
    flask_app = Flask(__name__)
    # The pipeline sets APP_VERSION to the Git commit, so the page shows what is live.
    version = os.environ.get("APP_VERSION", "local")

    @flask_app.get("/")
    def index():
        return render_template("index.html", colours=COLOURS, version=version[:7])

    @flask_app.get("/api/contrast")
    def contrast():
        try:
            return jsonify(check_background(request.args.get("background", "")))
        except ValueError as error:
            return jsonify(error=str(error)), 400

    @flask_app.get("/health")
    def health():
        return jsonify(status="ok", version=version)

    return flask_app
