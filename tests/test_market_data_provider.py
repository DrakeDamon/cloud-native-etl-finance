"""Deterministic coverage for the isolated market-data provider boundary."""

from __future__ import annotations

import sys
import subprocess
from pathlib import Path

import requests

from app import main as app_main
from app.market_data_provider import CoinGeckoMarketDataProvider, MarketDataProvider


class FakeResponse:
    def __init__(self, payload, status_code=200, error=None, json_error=None):
        self.payload = payload
        self.status_code = status_code
        self.error = error
        self.json_error = json_error
        self.text = "fake response"

    def raise_for_status(self):
        if self.error:
            raise self.error

    def json(self):
        if self.json_error:
            raise self.json_error
        return self.payload


class FakeSession:
    def __init__(self, outcomes):
        self.headers = {}
        self.outcomes = list(outcomes)
        self.calls = []

    def get(self, url, params=None, headers=None, timeout=None):
        self.calls.append(
            {
                "url": url,
                "params": params,
                "headers": headers,
                "timeout": timeout,
            }
        )
        outcome = self.outcomes.pop(0)
        if isinstance(outcome, Exception):
            raise outcome
        return outcome


def test_provider_is_runtime_checkable_and_main_keeps_alias_compatibility():
    provider = CoinGeckoMarketDataProvider(
        "https://provider.invalid/api/v3", session=FakeSession([])
    )

    assert isinstance(provider, MarketDataProvider)
    assert app_main.CoinGeckoExtractor is CoinGeckoMarketDataProvider
    assert "requests" not in Path(app_main.__file__).read_text()


def test_ping_sends_demo_authentication_headers_without_network():
    session = FakeSession([FakeResponse({"gecko_says": "(V3) To the Moon!"})])
    provider = CoinGeckoMarketDataProvider(
        "https://provider.invalid/api/v3",
        timeout=17,
        demo_api_key="not-a-real-key",
        session=session,
    )

    assert provider.ping() is True
    assert session.headers == {
        "Accept": "application/json",
        "User-Agent": "cloud-native-etl-finance/1.0 (+github.com/anthropics/claude-code)",
    }
    assert session.calls == [
        {
            "url": "https://provider.invalid/api/v3/ping",
            "params": None,
            "headers": {
                "x-cg-demo-api-key": "not-a-real-key",
                "User-Agent": "cloud-native-etl-finance/1.0",
            },
            "timeout": 17,
        }
    ]


def test_fetch_asset_retries_request_failure_and_returns_valid_payload():
    payload = {
        "prices": [[1, 2]],
        "market_caps": [[1, 3]],
        "total_volumes": [[1, 4]],
    }
    session = FakeSession([requests.RequestException("temporary"), FakeResponse(payload)])
    sleeps = []
    provider = CoinGeckoMarketDataProvider(
        "https://provider.invalid/api/v3",
        rate_limit=0,
        max_retries=3,
        session=session,
        sleep=sleeps.append,
    )

    assert provider.fetch_asset("bitcoin", "eur", "30") == payload
    assert sleeps == [1]
    assert [call["params"] for call in session.calls] == [
        {"vs_currency": "eur", "days": "30"},
        {"vs_currency": "eur", "days": "30"},
    ]


def test_fetch_asset_rejects_response_without_required_arrays():
    session = FakeSession([FakeResponse({"prices": [], "market_caps": []})])
    provider = CoinGeckoMarketDataProvider(
        "https://provider.invalid/api/v3", rate_limit=0, session=session
    )

    assert provider.fetch_asset("bitcoin") is None


def test_provider_uses_expected_endpoints_for_currency_and_market_calls():
    coins = [{"id": "bitcoin", "symbol": "btc", "name": "Bitcoin"}]
    markets = [{"id": "bitcoin", "current_price": 1}]
    history = {"market_data": {"current_price": {"eur": 1}}}
    candles = [[1, 1, 2, 0, 1]]
    session = FakeSession(
        [
            FakeResponse(coins),
            FakeResponse(["usd", "eur"]),
            FakeResponse(markets),
            FakeResponse(history),
            FakeResponse(candles),
        ]
    )
    provider = CoinGeckoMarketDataProvider(
        "https://provider.invalid/api/v3", timeout=11, session=session
    )

    assert provider.list_coins() == coins
    assert provider.supported_vs() == ["usd", "eur"]
    assert provider.markets("eur", "bitcoin,ethereum", per_page=42) == markets
    assert provider.history("bitcoin", "16-07-2026", "eur") == history
    assert provider.ohlc("bitcoin", "eur", "7") == candles
    assert [(call["url"], call["params"]) for call in session.calls] == [
        ("https://provider.invalid/api/v3/coins/list", None),
        ("https://provider.invalid/api/v3/simple/supported_vs_currencies", None),
        (
            "https://provider.invalid/api/v3/coins/markets",
            {
                "vs_currency": "eur",
                "ids": "bitcoin,ethereum",
                "per_page": 42,
                "page": 1,
            },
        ),
        (
            "https://provider.invalid/api/v3/coins/bitcoin/history",
            {"date": "16-07-2026", "localization": "false"},
        ),
        (
            "https://provider.invalid/api/v3/coins/bitcoin/ohlc",
            {"vs_currency": "eur", "days": "7"},
        ),
    ]


def test_main_orchestrates_markets_mode_through_compatible_provider_alias(
    monkeypatch, tmp_path
):
    class RecordingProvider:
        instances = []

        def __init__(self, **kwargs):
            self.kwargs = kwargs
            self.calls = []
            self.__class__.instances.append(self)

        def ping(self):
            self.calls.append(("ping",))
            return True

        def supported_vs(self):
            self.calls.append(("supported_vs",))
            return ["eur"]

        def markets(self, vs, ids_csv, per_page=250):
            self.calls.append(("markets", vs, ids_csv, per_page))
            return [
                {
                    "id": "bitcoin",
                    "current_price": 1,
                    "market_cap": 2,
                    "total_volume": 3,
                    "market_cap_rank": 1,
                    "price_change_24h": 0.5,
                }
            ]

    monkeypatch.setattr(app_main, "CoinGeckoExtractor", RecordingProvider)
    monkeypatch.setattr(
        app_main,
        "load_config",
        lambda _: {
            "api": {
                "coingecko_base_url": "https://configured.invalid/api/v3",
                "rate_limit_delay": 2.5,
                "timeout": 44,
                "retry_attempts": 5,
            },
            "extract": {
                "assets": "config-asset",
                "vs_currency": "usd",
                "days": "max",
                "output_dir": "ignored-by-cli",
                "mode": "market_chart",
                "enable_validations": True,
            },
        },
    )
    monkeypatch.setattr(
        sys,
        "argv",
        [
            "main.py",
            "--assets",
            "bitcoin,ethereum",
            "--vs",
            "eur",
            "--mode",
            "markets",
            "--out",
            str(tmp_path),
        ],
    )

    app_main.main()

    provider = RecordingProvider.instances[0]
    assert provider.kwargs == {
        "base_url": "https://configured.invalid/api/v3",
        "rate_limit": 2.5,
        "timeout": 44,
        "max_retries": 5,
        "demo_api_key": "",
    }
    assert provider.calls == [
        ("ping",),
        ("supported_vs",),
        ("markets", "eur", "bitcoin,ethereum", 250),
    ]
    assert list((tmp_path / "raw" / "coingecko" / "markets").glob("*.json"))
    assert list((tmp_path / "normalized" / "coingecko" / "markets").glob("*.csv"))


def test_direct_script_cli_remains_available():
    result = subprocess.run(
        [sys.executable, str(Path(app_main.__file__)), "--help"],
        cwd=Path(app_main.__file__).parents[1],
        capture_output=True,
        text=True,
        check=False,
    )

    assert result.returncode == 0
    assert "usage: main.py" in result.stdout
