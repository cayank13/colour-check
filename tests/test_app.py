"""Component tests: exercise the web routes without a real server."""

import pytest

from app.main import create_app


@pytest.fixture
def client(monkeypatch):
    monkeypatch.setenv("APP_VERSION", "abcdef1234567")
    return create_app().test_client()


def test_home_page_shows_every_colour_and_the_version(client):
    page = client.get("/").get_data(as_text=True)
    for colour in ("Red", "Blue", "Green", "Yellow", "Purple", "Teal"):
        assert colour in page
    assert "Version abcdef1" in page


def test_api_returns_a_result(client):
    response = client.get("/api/contrast", query_string={"background": "#0000ff"})
    assert response.status_code == 200
    assert response.get_json()["best_text"] == "white"


def test_api_rejects_bad_input(client):
    response = client.get("/api/contrast", query_string={"background": "<script>"})
    assert response.status_code == 400


def test_health_reports_the_deployed_commit(client):
    body = client.get("/health").get_json()
    assert body == {"status": "ok", "version": "abcdef1234567"}
