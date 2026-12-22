#!/usr/bin/env python3
"""Verify the Android release signer and print the two lines for AppVerifier."""

import argparse
import re
import sys


# Verified against both official v5.5.1 APKs. Review any key rotation explicitly.
PACKAGE_NAME = "com.zuancrisp.mosix"
CERTIFICATE_SHA256 = (
    "F4:00:9D:B0:18:02:1C:BE:D8:A2:C0:CC:70:85:DE:43:"
    "16:69:65:F6:47:36:DF:19:A2:C9:E6:38:2A:53:5A:0C"
)


def verification_info() -> str:
    return f"{PACKAGE_NAME}\n{CERTIFICATE_SHA256}"


def verify(package: str, report: str) -> None:
    """Check the identity after apksigner has verified the APK signatures."""
    if package != PACKAGE_NAME:
        raise ValueError(f"Expected Android package {PACKAGE_NAME}, got {package!r}")
    lines = report.splitlines()
    counts = [line for line in lines if line.startswith("Number of signers:")]
    if counts != ["Number of signers: 1"]:
        raise ValueError("Expected exactly one APK signer")

    # Build Tools 37 labels the signer by scheme. Older versions use its index.
    certificates = [line for line in lines if "certificate SHA-256 digest:" in line]
    if len(certificates) != 1:
        raise ValueError("Expected exactly one signing certificate SHA-256 digest")
    match = re.fullmatch(
        r"(?:V3\.0 Signer:|Signer #1) certificate SHA-256 digest: ([a-fA-F0-9]{64})",
        certificates[0],
    )
    if not match or match[1].upper() != CERTIFICATE_SHA256.replace(":", ""):
        raise ValueError("APK signing certificate does not match the Mosix release certificate")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--print-info", action="store_true",
                      help="Print release verification info")
    mode.add_argument("--verify-package", metavar="PACKAGE",
                      help="Check this package and the apksigner report on stdin")
    args = parser.parse_args()
    if args.print_info:
        print(verification_info())
    else:
        try:
            verify(args.verify_package, sys.stdin.read())
        except ValueError as error:
            print(f"ERROR: {error}", file=sys.stderr)
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
