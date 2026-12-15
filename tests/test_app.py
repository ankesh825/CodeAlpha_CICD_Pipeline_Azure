import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "src"))

import app as flask_module


def test_app_exists():
    assert flask_module.app is not None


def test_home_page():
    client = flask_module.app.test_client()
    response = client.get("/")
    assert response.status_code == 200
    assert b"CodeAlpha" in response.data
    assert b"Math.random" not in response.data
    assert b"99.9%" not in response.data


def test_health_endpoint():
    client = flask_module.app.test_client()
    response = client.get("/health")
    assert response.status_code == 200
    assert response.headers.get("Access-Control-Allow-Origin") == "*"
    data = response.get_json()
    assert data["status"] == "healthy"
    assert data["uptime_seconds"] >= 0
    assert "started_at" in data


def test_info_endpoint():
    client = flask_module.app.test_client()
    response = client.get("/api/info")
    assert response.status_code == 200
    data = response.get_json()
    assert "app" in data
    assert "version" in data
    assert "build_id" in data
    assert "hostname" in data
    assert "registry" in data
    assert isinstance(data["azure_configured"], bool)


def test_metrics_endpoint():
    client = flask_module.app.test_client()
    client.get("/health")
    response = client.get("/api/metrics")
    assert response.status_code == 200
    data = response.get_json()
    assert data["avg_response_ms"] >= 0
    assert data["cpu_percent"] >= 0
    assert data["memory_percent"] >= 0
    assert data["requests_per_min"] >= 1
    assert data["total_requests"] >= 1


def test_api_not_found_returns_json():
    client = flask_module.app.test_client()
    response = client.get("/api/nonexistent")
    assert response.status_code == 404
    data = response.get_json()
    assert data["error"] == "Endpoint not found"
