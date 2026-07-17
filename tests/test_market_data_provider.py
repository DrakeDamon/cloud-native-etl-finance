import importlib
import inspect
import subprocess
import sys
from pathlib import Path


class FakeResponse:
    def __init__(self, payload, status_code=200):
        self._payload = payload
        self.status_code = status_code
        self.text = "fake response"
        self.raise_for_status_called = False

    def raise_for_status(self):
        self.raise_for_status_called = True

    def json(self):
        return self._payload


class FakeSession:
    def __init__(self, response):
        self.headers = {}
        self.response = response
        self.calls = []

    def get(self, url, **kwargs):
        self.calls.append((url, kwargs))
        return self.response


def test_coingecko_adapter_runtime_conforms_to_market_data_provider(monkeypatch):
    provider_module = importlib.import_module("app.market_data_provider")
    session = FakeSession(FakeResponse({}))
    monkeypatch.setattr(provider_module.requests, "Session", lambda: session)

    provider = provider_module.CoinGeckoMarketDataProvider("https://api.example.test")

    assert isinstance(provider, provider_module.MarketDataProvider)


def test_main_keeps_coingecko_extractor_as_adapter_alias():
    main = importlib.import_module("app.main")
    provider_module = importlib.import_module("app.market_data_provider")

    assert main.CoinGeckoExtractor is provider_module.CoinGeckoMarketDataProvider


def test_main_has_no_direct_requests_dependency():
    main = importlib.import_module("app.main")

    assert not hasattr(main, "requests")
    assert "requests" not in inspect.getsource(main)


def test_main_script_entrypoint_remains_runnable():
    result = subprocess.run(
        [sys.executable, "app/main.py", "--help"],
        cwd=Path(__file__).parents[1],
        capture_output=True,
        text=True,
        check=False,
    )

    assert result.returncode == 0, result.stderr
    assert "CoinGecko ETL Pipeline" in result.stdout


def test_adapter_preserves_fetch_asset_headers_rate_limit_and_request_shape(monkeypatch):
    provider_module = importlib.import_module("app.market_data_provider")
    payload = {
        "prices": [[1, 2]],
        "market_caps": [[1, 3]],
        "total_volumes": [[1, 4]],
    }
    response = FakeResponse(payload)
    session = FakeSession(response)
    sleeps = []
    monkeypatch.setattr(provider_module.requests, "Session", lambda: session)
    monkeypatch.setattr(provider_module.time, "sleep", sleeps.append)

    provider = provider_module.CoinGeckoMarketDataProvider(
        "https://api.example.test/",
        rate_limit=0.25,
        timeout=17,
        max_retries=3,
        demo_api_key=" demo-key ",
    )

    assert provider.fetch_asset("bitcoin", "usd", "30") == payload
    assert sleeps == [0.25]
    assert session.headers == {
        "Accept": "application/json",
        "User-Agent": "cloud-native-etl-finance/1.0 (+github.com/anthropics/claude-code)",
    }
    assert session.calls == [
        (
            "https://api.example.test/coins/bitcoin/market_chart",
            {
                "params": {"vs_currency": "usd", "days": "30"},
                "headers": {
                    "x-cg-demo-api-key": "demo-key",
                    "User-Agent": "cloud-native-etl-finance/1.0",
                },
                "timeout": 17,
            },
        )
    ]
    assert response.raise_for_status_called
