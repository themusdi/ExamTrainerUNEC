#!/usr/bin/env python3
"""Audit what the supplied real UNEC PDF baseline covers (and what it does not).

Reads the recorded Python reference dump in
``flutter/test/real_pdf/UNEC__1766473181.reference.json.gz`` and, when available,
inspects the PDF boxes/fonts with pypdf. It prints a coverage report for RC1
final verification. It never changes the PDF or the reference dump.

Run from the flutter/ directory:

    python tool/audit_real_pdf_coverage.py
"""

from __future__ import annotations

import collections
import gzip
import hashlib
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PDF = ROOT.parent / "example" / "UNEC__1766473181.pdf"
REF = ROOT / "test" / "real_pdf" / "UNEC__1766473181.reference.json.gz"
AZ_RE = re.compile(r"[əğışİöşüçƏĞIİÖŞÜÇ]")
MATH_SYMBOLS = "√•∑≤≥≠±×÷∞→←↔∈∉⊂⊃∪∩"
MATH_RE = re.compile("[" + re.escape(MATH_SYMBOLS) + "]")


def main() -> int:
    ref = json.loads(gzip.open(REF, "rt", encoding="utf-8").read())
    pages = ref["pages"]
    questions = ref["questions"]
    items = ref["items"]

    print("== File ==")
    print("PDF:", PDF)
    sha = hashlib.sha256(PDF.read_bytes()).hexdigest()
    print("size_bytes:", PDF.stat().st_size)
    print("sha256:", sha)
    print("reference_sha256:", ref.get("sha256"), "match:", sha == ref.get("sha256"))
    print("pages:", len(pages), "items:", len(items), "questions:", len(questions))

    rotations = collections.Counter(p.get("rotation") for p in pages)
    sizes = collections.Counter((round(p["width"], 2), round(p["height"], 2)) for p in pages)
    print("\n== Page geometry (reference) ==")
    print("rotations:", dict(sorted(rotations.items())))
    print("page_sizes_pt:", dict(sizes))
    line_counts = [len(p["lines"]) for p in pages]
    image_counts = [len(p["images"]) for p in pages]
    print("lines_total:", sum(line_counts), "images_total:", sum(image_counts))
    print("pages_without_lines:", sum(1 for n in line_counts if n == 0))
    print("pages_without_images:", sum(1 for n in image_counts if n == 0))
    print("min/max_lines_per_page:", min(line_counts), max(line_counts))
    print("min/max_images_per_page:", min(image_counts), max(image_counts))

    heights = collections.Counter(
        round(l["bottom"] - l["top"], 1) for p in pages for l in p["lines"]
    )
    print("line_heights_pt_top10:", heights.most_common(10))

    # A simple single-column check: a second column would have many lines
    # starting well to the right of the left margin. Count pages with >= 3
    # lines starting beyond x=300 pt (the body column starts near 7 pt).
    right_start_pages = sum(
        1 for p in pages if sum(1 for l in p["lines"] if l["x0"] > 300) >= 3
    )
    print("pages_with_3plus_lines_starting_x_gt_300:", right_start_pages)

    print("\n== Text content ==")
    texts = [l["text"] for p in pages for l in p["lines"]]
    az_lines = [t for t in texts if AZ_RE.search(t)]
    print("lines_with_azerbaijani_chars:", len(az_lines))
    print("azerbaijani_examples:", [t[:90] for t in az_lines[:5]])
    math_lines = [t for t in texts if MATH_RE.search(t)]
    print("lines_with_math_or_bullet_symbols:", len(math_lines))
    print("math_examples:", [t[:90] for t in math_lines[:5]])

    print("\n== Questions ==")
    nums = [q["num"] for q in questions]
    print("question_numbers_min_max:", min(nums), max(nums))
    missing = sorted(set(range(min(nums), max(nums) + 1)) - set(nums))
    dupes = sorted(n for n, c in collections.Counter(nums).items() if c > 1)
    print("missing_question_numbers:", missing[:20], "count:", len(missing))
    print("duplicate_question_numbers:", dupes[:20], "count:", len(dupes))
    opt_counts = collections.Counter(len(q["opts"]) for q in questions)
    print("option_count_distribution:", dict(sorted(opt_counts.items())))
    stem_items = sum(len(q["stem"]) for q in questions)
    opt_items = sum(len(o["items"]) for q in questions for o in q["opts"])
    stem_images = sum(1 for q in questions for it in q["stem"] if it["k"] == "i")
    opt_images = sum(
        1 for q in questions for o in q["opts"] for it in o["items"] if it["k"] == "i"
    )
    print("stem_items:", stem_items, "option_items:", opt_items)
    print("stem_images:", stem_images, "option_images:", opt_images)

    # Optional PDF metadata/font audit with pypdf.
    print("\n== PDF boxes/fonts (pypdf) ==")
    try:
        from pypdf import PdfReader
    except Exception as exc:  # pragma: no cover - optional dependency
        print("pypdf unavailable:", exc)
        return 0
    reader = PdfReader(str(PDF))
    meta = reader.metadata or {}
    print("producer:", meta.get("/Producer"))
    print("creator:", meta.get("/Creator"))
    print("creation_date:", meta.get("/CreationDate"))
    print("encrypted:", bool(reader.is_encrypted))
    mediabox = collections.Counter(
        tuple(round(float(v), 2) for v in p.mediabox) for p in reader.pages
    )
    cropbox = collections.Counter(
        tuple(round(float(v), 2) for v in p.cropbox) for p in reader.pages
    )
    print("mediaboxes:", dict(mediabox))
    print("cropboxes:", dict(cropbox))
    basefonts = collections.Counter()
    for page in reader.pages:
        try:
            res = page.get("/Resources")
            if res is None:
                continue
            fonts = res.get("/Font")
            if fonts is None:
                continue
            fonts = fonts.get_object()
            for ref in fonts.values():
                obj = ref.get_object()
                basefonts[str(obj.get("/BaseFont"))] += 1
        except Exception:
            continue
    print("basefonts:", dict(basefonts))
    return 0


if __name__ == "__main__":
    sys.exit(main())
