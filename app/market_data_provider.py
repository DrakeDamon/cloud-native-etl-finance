"""Market-data provider boundary and CoinGecko implementation."""

from __future__ import annotations

import logging
import time
from typing import Any, Callable, Dict, List, Optional, Protocol, runtime_checkable

import requests


@runtime_checkable
class MarketDataProvider(Protocol):
    """Provider operations consumed by the ETL orchestration."""

    def ping(self) -> bool: ...

    def fetch_asset(
        self, asset_id: str, vs_currency: str = "usd", days: str = "max"
    ) -> Optional[Dict]: ...

    def list_coins(self) -> List[Dict]: ...

    def supported_vs(self) -> List[str]: ...

    def markets(self, vs: str, ids_csv: str, per_page: int = 250) -> List[Dict]: ...

    def history(self, asset_id: str, date_dmy: str, vs: str = "usd") -> Dict: ...

    def ohlc(self, asset_id: str, vs: str, days: str) -> List[List[float]]: ...


class CoinGeckoMarketDataProvider:
    """CoinGecko API client with rate limiting, retry, and Demo key support."""

    def __init__(
        self,
        base_url: str,
        rate_limit: float = 1.0,
        timeout: int = 30,
        max_retries: int = 3,
        demo_api_key: Optional[str] = None,
        session: Optional[Any] = None,
        sleep: Callable[[float], None] = time.sleep,
    ):
        self.base_url = base_url.rstrip("/")
        self.rate_limit = rate_limit
        self.timeout = timeout
        self.max_retries = max_retries
        self.demo_api_key = (demo_api_key or "").strip()
        self.session = session if session is not None else requests.Session()
        self.sleep = sleep

        self.headers = {}
        if self.demo_api_key:
            self.headers["x-cg-demo-api-key"] = self.demo_api_key
        self.headers["User-Agent"] = "cloud-native-etl-finance/1.0"
        self.session.headers.update(
            {
                "Accept": "application/json",
                "User-Agent": "cloud-native-etl-finance/1.0 (+github.com/anthropics/claude-code)",
            }
        )
        self.logger = logging.getLogger(__name__)

    def ping(self) -> bool:
        """Optionally verify access with the ping endpoint."""
        try:
            url = f"{self.base_url}/ping"
            resp = self.session.get(url, headers=self.headers, timeout=self.timeout)
            resp.raise_for_status()
            self.logger.info("CoinGecko ping OK")
            return True
        except requests.RequestException as error:
            self.logger.warning("CoinGecko ping failed: %s", error)
            return False

    def fetch_asset(
        self, asset_id: str, vs_currency: str = "usd", days: str = "max"
    ) -> Optional[Dict]:
        """Fetch historical price data for an asset with retry logic."""
        url = f"{self.base_url}/coins/{asset_id}/market_chart"
        params = {"vs_currency": vs_currency, "days": days}

        try:
            if days != "max" and int(days) <= 90:
                pass
        except (TypeError, ValueError):
            pass

        for attempt in range(self.max_retries):
            try:
                if self.rate_limit and attempt == 0:
                    self.sleep(self.rate_limit)

                self.logger.info(
                    "GET %s params=%s (attempt %d/%d)",
                    url,
                    params,
                    attempt + 1,
                    self.max_retries,
                )
                resp = self.session.get(
                    url, params=params, headers=self.headers, timeout=self.timeout
                )

                if resp.status_code in (401, 403):
                    self.logger.error(
                        "Auth error (%s) from CoinGecko. Check COINGECKO_DEMO_API_KEY and base URL.",
                        resp.status_code,
                    )
                    self.logger.debug("Response body: %s", resp.text[:500])
                    resp.raise_for_status()

                resp.raise_for_status()
                data = resp.json()

                if not all(key in data for key in ("prices", "market_caps", "total_volumes")):
                    raise ValueError("Missing required arrays in response.")

                self.logger.info(
                    "Fetched %d points for %s", len(data.get("prices", [])), asset_id
                )
                return data

            except requests.RequestException as error:
                wait = 2**attempt
                self.logger.warning(
                    "Request failed for %s: %s. Retry in %ss", asset_id, error, wait
                )
                self.sleep(wait)
            except ValueError as error:
                self.logger.error("Invalid response for %s: %s", asset_id, error)
                return None

        self.logger.error(
            "Failed to fetch %s after %d attempts", asset_id, self.max_retries
        )
        return None

    def list_coins(self) -> List[Dict]:
        """Get the full supported-coin list."""
        url = f"{self.base_url}/coins/list"
        resp = self.session.get(url, headers=self.headers, timeout=self.timeout)
        resp.raise_for_status()
        return resp.json()

    def supported_vs(self) -> List[str]:
        """Get the supported quote-currency list."""
        url = f"{self.base_url}/simple/supported_vs_currencies"
        resp = self.session.get(url, headers=self.headers, timeout=self.timeout)
        resp.raise_for_status()
        return resp.json()

    def markets(self, vs: str, ids_csv: str, per_page: int = 250) -> List[Dict]:
        """Get market data for specified coins."""
        url = f"{self.base_url}/coins/markets"
        params = {"vs_currency": vs, "ids": ids_csv, "per_page": per_page, "page": 1}
        resp = self.session.get(url, params=params, headers=self.headers, timeout=self.timeout)
        resp.raise_for_status()
        return resp.json()

    def history(self, asset_id: str, date_dmy: str, vs: str = "usd") -> Dict:
        """Get historical data for a specific date (DD-MM-YYYY)."""
        url = f"{self.base_url}/coins/{asset_id}/history"
        params = {"date": date_dmy, "localization": "false"}
        resp = self.session.get(url, params=params, headers=self.headers, timeout=self.timeout)
        resp.raise_for_status()
        return resp.json()

    def ohlc(self, asset_id: str, vs: str, days: str) -> List[List[float]]:
        """Get OHLC data for specified asset."""
        url = f"{self.base_url}/coins/{asset_id}/ohlc"
        params = {"vs_currency": vs, "days": days}
        resp = self.session.get(url, params=params, headers=self.headers, timeout=self.timeout)
        resp.raise_for_status()
        return resp.json()
