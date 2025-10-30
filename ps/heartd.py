#!/usr/bin/env python3
import argparse
import csv
import json
import os
import struct
import wave
import sys
import time
from datetime import datetime, timezone
from typing import Iterable, Tuple, Optional

import requests


def iso_utc_now() -> str:
    return datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")


def read_csv(path: str) -> Iterable[Tuple[Optional[float], int]]:
    with open(path, "r", newline="") as f:
        reader = csv.reader(f)
        for row in reader:
            if not row:
                continue
            # Support formats: value OR timestamp,value
            if len(row) == 1:
                ts = None
                val = int(float(row[0]))
            else:
                try:
                    ts = float(row[0])
                    val = int(float(row[1]))
                except ValueError:
                    # Skip header or malformed lines
                    continue
            yield ts, val


def read_jsonl(path: str) -> Iterable[Tuple[Optional[float], int]]:
    with open(path, "r") as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            try:
                obj = json.loads(line)
            except json.JSONDecodeError:
                continue
            ts = obj.get("timestamp")
            if isinstance(ts, (int, float)):
                tsf = float(ts)
            else:
                tsf = None
            val = int(obj["value"]) if "value" in obj else None
            if val is None:
                continue
            yield tsf, val


def read_wav(path: str) -> Iterable[Tuple[Optional[float], int]]:
    with wave.open(path, 'rb') as wf:
        n_channels = wf.getnchannels()
        sampwidth = wf.getsampwidth()
        if n_channels != 1 or sampwidth != 2:
            raise ValueError("WAV must be mono PCM 16-bit")
        n_frames = wf.getnframes()
        frames = wf.readframes(n_frames)
        # Unpack little-endian signed 16-bit
        for (val,) in struct.iter_unpack('<h', frames):
            yield None, int(val)


def choose_reader(path: str, fmt: str):
    fmt = fmt.lower()
    if fmt == "auto":
        if path.endswith(".csv"):
            return read_csv
        if path.endswith(".jsonl") or path.endswith(".ndjson"):
            return read_jsonl
        if path.endswith(".wav"):
            return read_wav
        raise ValueError("Unsupported file extension; use --format to specify csv or jsonl")
    if fmt == "csv":
        return read_csv
    if fmt in ("jsonl", "ndjson"):
        return read_jsonl
    if fmt == "wav":
        return read_wav
    raise ValueError(f"Unsupported format: {fmt}")


def post_batch(api_url: str, token: Optional[str], device_id: str, sample_rate: int, samples: list, features: Optional[dict], verify_tls: bool) -> None:
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    payload = {
        "deviceId": device_id,
        "timestamp": iso_utc_now(),
        "sampleRateHz": sample_rate,
        "samples": samples,
        "features": features or {},
    }
    backoff = 0.5
    while True:
        try:
            resp = requests.post(api_url, headers=headers, json=payload, timeout=10, verify=verify_tls)
            resp.raise_for_status()
            return
        except Exception as e:
            print(f"[WARN] POST failed, retrying in {backoff:.2f}s: {e}", file=sys.stderr)
            time.sleep(backoff)
            backoff = min(backoff * 2.0, 8.0)


def main():
    parser = argparse.ArgumentParser(description="Heart monitor PS client with file playback")
    parser.add_argument("--input-file", required=True, help="Path to CSV or JSONL samples")
    parser.add_argument("--format", default="auto", choices=["auto", "csv", "jsonl", "wav"], help="Input format")
    parser.add_argument("--rate", type=int, default=0, help="Sample rate Hz (0=auto for WAV)")
    parser.add_argument("--batch", type=int, default=250, help="Samples per POST batch")
    parser.add_argument("--burst", action="store_true", help="Run as fast as possible (no real-time pacing)")
    parser.add_argument("--loop", action="store_true", help="Loop input file")
    parser.add_argument("--api-url", required=True, help="API endpoint URL (e.g., https://api.example.com/v1/telemetry/heart)")
    parser.add_argument("--device-id", default="genesys-zu5uv-dev", help="Device identifier to include in payload")
    parser.add_argument("--no-verify-tls", action="store_true", help="Disable TLS certificate verification")

    args = parser.parse_args()

    token = os.getenv("HEART_API_TOKEN")
    verify_tls = not args.no_verify_tls

    reader_fn = choose_reader(args.input_file, args.format)

    inferred_rate = None
    if reader_fn is read_wav:
        with wave.open(args.input_file, 'rb') as wf:
            inferred_rate = wf.getframerate()
    rate = inferred_rate if (inferred_rate and args.rate == 0) else (args.rate or 500)
    tick_s = 0.0 if args.burst else 1.0 / float(rate)
    while True:
        batch = []
        t_next = time.perf_counter()
        for ts, val in reader_fn(args.input_file):
            batch.append(int(val))
            if not args.burst:
                t_next += tick_s
                dt = t_next - time.perf_counter()
                if dt > 0:
                    time.sleep(dt)
            if len(batch) >= args.batch:
                try:
                    post_batch(args.api_url, token, args.device_id, rate, batch, None, verify_tls)
                    batch.clear()
                except Exception as e:
                    print(f"[ERROR] POST failed: {e}", file=sys.stderr)
                    time.sleep(1)
        if batch:
            try:
                post_batch(args.api_url, token, args.device_id, rate, batch, None, verify_tls)
            except Exception as e:
                print(f"[ERROR] POST failed (final batch): {e}", file=sys.stderr)
        if not args.loop:
            break


if __name__ == "__main__":
    main()


