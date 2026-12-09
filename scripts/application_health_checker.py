
#!/usr/bin/env python3

import argparse
import time
import ssl
import logging
import urllib.request
import urllib.error
from pathlib import Path

# Configuration
CHECK_INTERVAL = 10
TIMEOUT = 5

LOG_FILE = Path(__file__).resolve().parent / "application_health.log"

logging.basicConfig(
    filename=LOG_FILE,
    level=logging.INFO,
    format="%(asctime)s - %(levelname)s - %(message)s"
)


# Check application availability
def check_application(url, context):
    start_time = time.monotonic()

    try:
        request = urllib.request.Request(
            url,
            headers={"User-Agent": "Application-Health-Checker/1.0"}
        )

        with urllib.request.urlopen(
            request,
            timeout=TIMEOUT,
            context=context
        ) as response:

            status_code = response.getcode()

            response_time = (
                time.monotonic() - start_time
            ) * 1000

            if 200 <= status_code < 300:
                message = (
                    f"UP | {url} | HTTP {status_code} | "
                    f"Response Time: {response_time:.2f} ms"
                )

                print(f"[OK] {message}")
                logging.info(message)

            else:
                message = (
                    f"DOWN | {url} | HTTP {status_code}"
                )

                print(f"[ALERT] {message}")
                logging.warning(message)

    except urllib.error.HTTPError as error:
        message = f"DOWN | {url} | HTTP {error.code}"

        print(f"[ALERT] {message}")
        logging.warning(message)

    except (urllib.error.URLError, TimeoutError, OSError) as error:
        message = f"DOWN | {url} | {error}"

        print(f"[ALERT] {message}")
        logging.error(message)


# Main function
def main():
    parser = argparse.ArgumentParser(
        description="Application Health Checker"
    )

    parser.add_argument(
        "url",
        help="Application URL to monitor"
    )

    parser.add_argument(
        "--cacert",
        help="Trusted TLS certificate file",
        default=None
    )

    args = parser.parse_args()

    context = ssl.create_default_context(
        cafile=args.cacert
    )

    print("Application Health Checker Started")
    print(f"Target URL: {args.url}")
    print(f"Check Interval: {CHECK_INTERVAL} seconds")
    print(f"Log File: {LOG_FILE}")
    print("Press Ctrl+C to stop monitoring\n")

    while True:
        check_application(args.url, context)
        time.sleep(CHECK_INTERVAL)


if __name__ == "__main__":
    try:
        main()

    except KeyboardInterrupt:
        print("\nApplication Health Checker Stopped")
