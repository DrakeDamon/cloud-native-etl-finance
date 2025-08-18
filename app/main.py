#!/usr/bin/env python3
"""
Cloud-Native ETL Finance Pipeline

Implements:
- CoinGecko extractor with retry + rate limiting
- Auth via CoinGecko Public Demo Plan (x_cg_demo_api_key)
- Data normalization (JSON -> CSV)
- Local file management (GCS upload stub)
- Config loading with ${VAR:-default} env substitution
- CLI precedence: CLI > ENV > config.yml > hardcoded defaults
"""

import argparse
import csv
import json
import logging
import os
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Dict, List, Optional

import requests
import yaml
from dotenv import load_dotenv

# Load .env into environment (if present) — must be BEFORE reading env vars
load_dotenv()

# -----------------------------
# Config helpers
# -----------------------------
def _resolve_env_placeholders(value: str) -> str:
    """
    Resolve ${VAR} and ${VAR:-default} patterns using os.environ.
    If no match, returns the original string unchanged.
    """
    if not isinstance(value, str) or "${" not in value:
        return value

    def _sub_one(token: str) -> str:
        # token like ${VAR} or ${VAR:-default}
        inner = token[2:-1]  # strip ${ and }
        if ":-" in inner:
            var, default = inner.split(":-", 1)
            return os.getenv(var, default)
        else:
            return os.getenv(inner, "")

    out = value
    start = out.find("${")
    while start != -1:
        end = out.find("}", start + 2)
        if end == -1:
            break
        token = out[start : end + 1]
        out = out.replace(token, _sub_one(token), 1)
        start = out.find("${", start + 1)
    return out


def load_config(config_path: str = "app/config.yml") -> Dict:
    """Load YAML config and resolve ${VAR:-default} placeholders."""
    cfg: Dict = {}
    try:
        with open(config_path, "r") as f:
            cfg = yaml.safe_load(f) or {}
    except FileNotFoundError:
        logging.warning("Config file not found at %s; using env/hardcoded defaults.", config_path)
        return {}

    def walk(node):
        if isinstance(node, dict):
            return {k: walk(v) for k, v in node.items()}
        if isinstance(node, list):
            return [walk(v) for v in node]
        if isinstance(node, str):
            return _resolve_env_placeholders(node)
        return node

    return walk(cfg)


# -----------------------------
# Extract / Transform / Load
# -----------------------------
class CoinGeckoExtractor:
    """CoinGecko API client with rate limiting, retry, and Demo key support."""

    def __init__(
        self,
        base_url: str,
        rate_limit: float = 1.0,
        timeout: int = 30,
        max_retries: int = 3,
        demo_api_key: Optional[str] = None,
    ):
        self.base_url = base_url.rstrip("/")
        self.rate_limit = rate_limit
        self.timeout = timeout
        self.max_retries = max_retries
        self.demo_api_key = (demo_api_key or "").strip()
        self.session = requests.Session()
        
        # 🔐 Add header + a friendly UA (some APIs dislike the default python-requests UA)
        if self.demo_api_key:
            self.session.headers.update({"x-cg-demo-api-key": self.demo_api_key})
        self.session.headers.update({
            "Accept": "application/json",
            "User-Agent": "cloud-native-etl-finance/1.0 (+github.com/anthropics/claude-code)"
        })
        self.logger = logging.getLogger(__name__)

    def ping(self) -> bool:
        """Optional: sanity check auth using /ping."""
        try:
            url = f"{self.base_url}/ping"
            params = {}
            if self.demo_api_key:
                params["x_cg_demo_api_key"] = self.demo_api_key
            resp = self.session.get(url, params=params, timeout=self.timeout)
            resp.raise_for_status()
            self.logger.info("CoinGecko ping OK")
            return True
        except requests.RequestException as e:
            self.logger.warning("CoinGecko ping failed: %s", e)
            return False

    def fetch_asset(self, asset_id: str, vs_currency: str = "usd", days: str = "max") -> Optional[Dict]:
        """Fetch historical price data for an asset with retry logic."""
        url = f"{self.base_url}/coins/{asset_id}/market_chart"

        # Interval selection
        interval = "daily"
        try:
            if days != "max" and int(days) <= 90:
                interval = "hourly"
        except (TypeError, ValueError):
            interval = "daily"

        params = {"vs_currency": vs_currency, "days": days, "interval": interval}

        # Public Demo Plan key (as query param), per docs
        if self.demo_api_key:
            params["x_cg_demo_api_key"] = self.demo_api_key

        for attempt in range(self.max_retries):
            try:
                # polite rate limiting before first call
                if self.rate_limit and attempt == 0:
                    time.sleep(self.rate_limit)

                safe_params = dict(params)
                if "x_cg_demo_api_key" in safe_params:
                    safe_params["x_cg_demo_api_key"] = "***redacted***"
                self.logger.info(
                    "GET %s params=%s (attempt %d/%d)",
                    url,
                    safe_params,
                    attempt + 1,
                    self.max_retries,
                )
                resp = self.session.get(url, params=params, timeout=self.timeout)

                # If 401 and we sent the key in query, retry once with header-only (no query key)
                if resp.status_code == 401 and "x_cg_demo_api_key" in params:
                    self.logger.warning("401 with query param; retrying with header-only auth")
                    params_no_key = dict(params)
                    params_no_key.pop("x_cg_demo_api_key", None)
                    time.sleep(0.5)
                    resp = self.session.get(url, params=params_no_key, timeout=self.timeout)

                # Clearer 401/403 diagnostics
                if resp.status_code in (401, 403):
                    self.logger.error(
                        "Auth error (%s) from CoinGecko. Check COINGECKO_DEMO_API_KEY and base URL.",
                        resp.status_code,
                    )
                    self.logger.debug("Response body: %s", resp.text[:500])
                    resp.raise_for_status()

                resp.raise_for_status()
                data = resp.json()

                # Validate essential arrays
                if not all(k in data for k in ("prices", "market_caps", "total_volumes")):
                    raise ValueError("Missing required arrays in response.")

                self.logger.info("Fetched %d points for %s", len(data.get("prices", [])), asset_id)
                return data

            except requests.RequestException as e:
                wait = 2 ** attempt
                self.logger.warning("Request failed for %s: %s. Retry in %ss", asset_id, e, wait)
                time.sleep(wait)
            except ValueError as e:
                self.logger.error("Invalid response for %s: %s", asset_id, e)
                return None

        self.logger.error("Failed to fetch %s after %d attempts", asset_id, self.max_retries)
        return None

    def list_coins(self) -> List[Dict]:
        """Get list of all supported coins."""
        url = f"{self.base_url}/coins/list"
        params = {}
        if self.demo_api_key:
            params["x_cg_demo_api_key"] = self.demo_api_key
        resp = self.session.get(url, params=params, timeout=self.timeout)
        resp.raise_for_status()
        return resp.json()

    def supported_vs(self) -> List[str]:
        """Get list of supported vs currencies."""
        url = f"{self.base_url}/simple/supported_vs_currencies"
        params = {}
        if self.demo_api_key:
            params["x_cg_demo_api_key"] = self.demo_api_key
        resp = self.session.get(url, params=params, timeout=self.timeout)
        resp.raise_for_status()
        return resp.json()

    def markets(self, vs: str, ids_csv: str, per_page: int = 250) -> List[Dict]:
        """Get market data for specified coins."""
        url = f"{self.base_url}/coins/markets"
        params = {
            "vs_currency": vs,
            "ids": ids_csv,
            "per_page": per_page,
            "page": 1
        }
        if self.demo_api_key:
            params["x_cg_demo_api_key"] = self.demo_api_key
        resp = self.session.get(url, params=params, timeout=self.timeout)
        resp.raise_for_status()
        return resp.json()

    def history(self, asset_id: str, date_dmy: str, vs: str = "usd") -> Dict:
        """Get historical data for a specific date (DD-MM-YYYY)."""
        url = f"{self.base_url}/coins/{asset_id}/history"
        params = {
            "date": date_dmy,
            "localization": "false"
        }
        if self.demo_api_key:
            params["x_cg_demo_api_key"] = self.demo_api_key
        resp = self.session.get(url, params=params, timeout=self.timeout)
        resp.raise_for_status()
        return resp.json()

    def ohlc(self, asset_id: str, vs: str, days: str) -> List[List[float]]:
        """Get OHLC data for specified asset."""
        url = f"{self.base_url}/coins/{asset_id}/ohlc"
        params = {
            "vs_currency": vs,
            "days": days
        }
        if self.demo_api_key:
            params["x_cg_demo_api_key"] = self.demo_api_key
        resp = self.session.get(url, params=params, timeout=self.timeout)
        resp.raise_for_status()
        return resp.json()


class DataProcessor:
    """Process and normalize CoinGecko data."""

    def __init__(self):
        self.logger = logging.getLogger(__name__)

    def normalize_rows(self, raw_data: Dict, asset_id: str) -> List[Dict]:
        """Convert CoinGecko JSON to normalized rows."""
        prices = raw_data.get("prices", [])
        volumes = raw_data.get("total_volumes", [])
        caps = raw_data.get("market_caps", [])

        # Build timestamp -> value dicts (timestamps are ms)
        vol_map = {t: v for t, v in volumes if isinstance(t, (int, float))}
        cap_map = {t: v for t, v in caps if isinstance(t, (int, float))}

        rows: List[Dict] = []
        for rec in prices:
            if not isinstance(rec, list) or len(rec) < 2:
                continue
            ts_ms, price = rec[0], rec[1]
            try:
                ts = datetime.fromtimestamp(ts_ms / 1000.0, tz=timezone.utc)
            except Exception:
                continue
            rows.append(
                {
                    "timestamp": ts.isoformat(),
                    "asset_id": asset_id,
                    "price": price,
                    "volume": vol_map.get(ts_ms),
                    "market_cap": cap_map.get(ts_ms),
                }
            )

        self.logger.info("Normalized %d rows for %s", len(rows), asset_id)
        return rows


class FileManager:
    """Handle file operations and directory management."""

    def __init__(self, output_dir: str = "./data"):
        self.output_dir = Path(output_dir)
        self.logger = logging.getLogger(__name__)

    def write_raw(self, data: Dict, asset_id: str) -> str:
        ts = datetime.now(timezone.utc).strftime("%Y%m%d_%H%M%S")
        out_dir = self.output_dir / "raw" / "coingecko" / asset_id
        out_dir.mkdir(parents=True, exist_ok=True)
        path = out_dir / f"{ts}.json"
        with open(path, "w") as f:
            json.dump(data, f, indent=2)
        self.logger.info("Raw -> %s", path)
        return str(path)

    def write_csv(self, rows: List[Dict], asset_id: str) -> str:
        if not rows:
            self.logger.warning("No rows to write for %s", asset_id)
            return ""
        ts = datetime.now(timezone.utc).strftime("%Y%m%d_%H%M%S")
        out_dir = self.output_dir / "normalized" / "coingecko" / asset_id
        out_dir.mkdir(parents=True, exist_ok=True)
        path = out_dir / f"{ts}.csv"
        fields = ["timestamp", "asset_id", "price", "volume", "market_cap"]
        with open(path, "w", newline="") as f:
            w = csv.DictWriter(f, fieldnames=fields)
            w.writeheader()
            w.writerows(rows)
        self.logger.info("CSV (%d rows) -> %s", len(rows), path)
        return str(path)

    def upload_to_gcs(self, local_path: str, gcs_path: str, bucket_name: str = None) -> bool:
        """Upload file to Google Cloud Storage."""
        try:
            # Import here to handle environments without GCS library
            from google.cloud import storage
            
            # Default bucket name based on project
            if not bucket_name:
                project_id = os.getenv('GCP_PROJECT_ID', os.getenv('PROJECT_ID'))
                if project_id:
                    bucket_name = f"fin-etl-raw-{project_id}"
                else:
                    self.logger.warning("No bucket name or project ID found, skipping GCS upload")
                    return False
            
            # Initialize client (uses default credentials)
            client = storage.Client()
            bucket = client.bucket(bucket_name)
            blob = bucket.blob(gcs_path)
            
            # Upload the file
            blob.upload_from_filename(local_path)
            self.logger.info("GCS upload: %s -> gs://%s/%s", local_path, bucket_name, gcs_path)
            return True
            
        except ImportError:
            self.logger.warning("google-cloud-storage not available, skipping GCS upload")
            return False
        except Exception as e:
            self.logger.error("GCS upload failed: %s", str(e))
            return False
    
    def upload_to_gcs_stub(self, local_path: str, gcs_path: str) -> bool:
        """Legacy stub method for backward compatibility."""
        return self.upload_to_gcs(local_path, gcs_path)


# -----------------------------
# App wiring
# -----------------------------
def setup_logging(level: str = "INFO") -> None:
    logging.basicConfig(
        level=getattr(logging, level.upper(), logging.INFO),
        format="%(asctime)s %(levelname)s %(name)s: %(message)s",
        datefmt="%Y-%m-%d %H:%M:%S",
    )


def main():
    """Main entrypoint (CLI > ENV > config.yml > defaults)."""
    setup_logging(os.getenv("LOG_LEVEL", "INFO"))
    logger = logging.getLogger(__name__)

    cfg = load_config("app/config.yml")
    api_cfg = cfg.get("api", {})
    ext_cfg = cfg.get("extract", {})

    # Defaults from env/config
    default_assets = os.getenv("ASSETS", ext_cfg.get("assets", "bitcoin,ethereum"))
    default_vs = os.getenv("VS", ext_cfg.get("vs_currency", "usd"))
    default_days = os.getenv("DAYS", ext_cfg.get("days", "max"))
    default_out = os.getenv("OUT", ext_cfg.get("output_dir", "./data"))
    default_mode = os.getenv("MODE", ext_cfg.get("mode", "market_chart"))

    parser = argparse.ArgumentParser(description="CoinGecko ETL Pipeline")
    parser.add_argument("--assets", default=default_assets, help="Comma-separated asset IDs")
    parser.add_argument("--out", default=default_out, help="Output directory")
    parser.add_argument("--vs", default=default_vs, help="Vs currency (e.g., usd)")
    parser.add_argument("--days", default=default_days, help="Days of history (e.g., max, 365)")
    parser.add_argument("--mode", default=default_mode, 
                        choices=["market_chart", "markets", "history", "ohlc"],
                        help="Which endpoint family to use")
    parser.add_argument("--log-level", default=os.getenv("LOG_LEVEL", "INFO"), help="Log level")
    args = parser.parse_args()

    setup_logging(args.log_level)

    demo_key = api_cfg.get("demo_api_key") or os.getenv("COINGECKO_DEMO_API_KEY", "")

    extractor = CoinGeckoExtractor(
        base_url=api_cfg.get("coingecko_base_url", os.getenv("COINGECKO_API_BASE", "https://api.coingecko.com/api/v3")),
        rate_limit=float(api_cfg.get("rate_limit_delay", 1.0)),
        timeout=int(api_cfg.get("timeout", 30)),
        max_retries=int(api_cfg.get("retry_attempts", 3)),
        demo_api_key=demo_key,
    )

    # Optional: auth/ping check (won't fail the run; just logs)
    extractor.ping()

    processor = DataProcessor()
    files = FileManager(args.out)

    assets = [a.strip() for a in str(args.assets).split(",") if a.strip()]
    total_rows = 0
    total_files = 0

    # Optional validations on startup
    if ext_cfg.get("enable_validations", True):
        try:
            valid_vs = set(extractor.supported_vs())
            if args.vs not in valid_vs:
                logger.warning("vs=%s not in supported list (%d items)", args.vs, len(valid_vs))
        except Exception as e:
            logger.warning("VS validation skipped: %s", e)

    logger.info("Starting ETL for assets=%s vs=%s days=%s mode=%s out=%s", assets, args.vs, args.days, args.mode, args.out)

    mode = args.mode

    if mode == "market_chart":
        # Existing market chart extraction
        for asset in assets:
            raw = extractor.fetch_asset(asset, args.vs, args.days)
            if not raw:
                logger.error("Skipping %s: no data", asset)
                continue

            raw_path = files.write_raw(raw, asset)
            rows = processor.normalize_rows(raw, asset)
            csv_path = files.write_csv(rows, asset) if rows else ""

            if raw_path:
                total_files += 1
            if csv_path:
                total_files += 1
                total_rows += len(rows)

            if raw_path and csv_path:
                files.upload_to_gcs(raw_path, f"raw/coingecko/{asset}/{Path(raw_path).name}")
                files.upload_to_gcs(csv_path, f"normalized/coingecko/{asset}/{Path(csv_path).name}")

    elif mode == "markets":
        # Snapshot for many coins at once
        try:
            data = extractor.markets(args.vs, ",".join(assets))
            
            # Write raw JSON snapshot per run
            raw_data = {
                "timestamp": datetime.now(timezone.utc).isoformat(),
                "data": data
            }
            raw_path = files.write_raw(raw_data, "markets")
            if raw_path:
                total_files += 1

            # Normalize and write CSV
            rows = []
            for d in data:
                rows.append({
                    "timestamp": datetime.now(timezone.utc).isoformat(),
                    "asset_id": d.get("id"),
                    "price": d.get("current_price"),
                    "market_cap": d.get("market_cap"),
                    "volume": d.get("total_volume"),
                    "rank": d.get("market_cap_rank"),
                    "price_change_24h": d.get("price_change_24h"),
                })

            if rows:
                # Write CSV under normalized/markets/
                out_dir = Path(args.out) / "normalized" / "coingecko" / "markets"
                out_dir.mkdir(parents=True, exist_ok=True)
                ts = datetime.now(timezone.utc).strftime("%Y%m%d_%H%M%S")
                csv_path = out_dir / f"{ts}.csv"
                
                with open(csv_path, "w", newline="") as f:
                    writer = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
                    writer.writeheader()
                    writer.writerows(rows)
                
                logger.info("Markets CSV (%d rows) -> %s", len(rows), csv_path)
                total_files += 1
                total_rows += len(rows)

        except Exception as e:
            logger.error("Markets mode failed: %s", e)

    elif mode == "history":
        # Strict daily snapshot per asset (yesterday's data)
        target_date = datetime.now(timezone.utc).strftime("%d-%m-%Y")  # DD-MM-YYYY
        for asset in assets:
            try:
                data = extractor.history(asset, target_date, args.vs)
                
                raw_path = files.write_raw(data, f"history/{asset}")
                if raw_path:
                    total_files += 1

                # Normalize one row if possible
                market_data = data.get("market_data", {})
                row = {
                    "date": datetime.now(timezone.utc).date().isoformat(),
                    "asset_id": asset,
                    "price": (market_data.get("current_price") or {}).get(args.vs),
                    "market_cap": (market_data.get("market_cap") or {}).get(args.vs),
                    "volume": (market_data.get("total_volume") or {}).get(args.vs),
                }

                if any(row.values()):  # Only write if we have some data
                    out_dir = Path(args.out) / "normalized" / "coingecko" / "history" / asset
                    out_dir.mkdir(parents=True, exist_ok=True)
                    ts = datetime.now(timezone.utc).strftime("%Y%m%d_%H%M%S")
                    csv_path = out_dir / f"{ts}.csv"
                    
                    with open(csv_path, "w", newline="") as f:
                        writer = csv.DictWriter(f, fieldnames=list(row.keys()))
                        writer.writeheader()
                        writer.writerow(row)
                    
                    logger.info("History CSV (1 row) -> %s", csv_path)
                    total_files += 1
                    total_rows += 1

            except Exception as e:
                logger.error("History mode failed for %s: %s", asset, e)

    elif mode == "ohlc":
        # OHLC candles for each asset
        for asset in assets:
            try:
                candles = extractor.ohlc(asset, args.vs, args.days)  # [[ts, o,h,l,c], ...]
                
                raw_path = files.write_raw({"candles": candles}, f"ohlc/{asset}")
                if raw_path:
                    total_files += 1

                rows = []
                for candle in candles:
                    if len(candle) >= 5:  # [timestamp, open, high, low, close]
                        ts_ms, open_price, high, low, close = candle[:5]
                        rows.append({
                            "timestamp": datetime.fromtimestamp(ts_ms / 1000.0, tz=timezone.utc).isoformat(),
                            "asset_id": asset,
                            "open": open_price,
                            "high": high,
                            "low": low,
                            "close": close
                        })

                if rows:
                    out_dir = Path(args.out) / "normalized" / "coingecko" / "ohlc" / asset
                    out_dir.mkdir(parents=True, exist_ok=True)
                    ts = datetime.now(timezone.utc).strftime("%Y%m%d_%H%M%S")
                    csv_path = out_dir / f"{ts}.csv"
                    
                    with open(csv_path, "w", newline="") as f:
                        writer = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
                        writer.writeheader()
                        writer.writerows(rows)
                    
                    logger.info("OHLC CSV (%d rows) -> %s", len(rows), csv_path)
                    total_files += 1
                    total_rows += len(rows)

            except Exception as e:
                logger.error("OHLC mode failed for %s: %s", asset, e)

    logger.info("ETL complete. mode=%s assets=%d files=%d rows=%d out=%s", mode, len(assets), total_files, total_rows, args.out)


if __name__ == "__main__":
    main()
