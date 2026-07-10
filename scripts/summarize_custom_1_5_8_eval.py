#!/usr/bin/env python3
"""Build a compact official-versus-finetuned metrics report."""

import argparse
import json
from pathlib import Path


METRICS = (
    ("Success rate", "eval/success/success_rate", ".4f"),
    ("Progress rate", "eval/success/progress_rate", ".4f"),
    ("MPJPE local (mm)", "eval/all/mpjpe_l", ".2f"),
    ("MPJPE global (mm)", "eval/all/mpjpe_g", ".2f"),
)


def parse_args():
    parser = argparse.ArgumentParser()
    parser.add_argument("--official", type=Path, required=True)
    parser.add_argument("--finetuned", type=Path, required=True)
    parser.add_argument("--output", type=Path)
    return parser.parse_args()


def load_metrics(path):
    with path.open(encoding="utf-8") as file:
        return json.load(file)


def format_value(metrics, key, spec):
    value = metrics.get(key)
    return "n/a" if value is None else format(float(value), spec)


def main():
    args = parse_args()
    rows = (
        ("official/sonic_release", load_metrics(args.official)),
        ("finetuned/sonic_custom_1_5_8_ft_gpu7_676", load_metrics(args.finetuned)),
    )
    lines = [
        "# Custom 1/5/8 checkpoint comparison",
        "",
        "Both checkpoints were evaluated on the same 676 motions with the G1 encoder.",
        "",
        "| Checkpoint | " + " | ".join(label for label, _, _ in METRICS) + " |",
        "|---|" + "---:|" * len(METRICS),
    ]
    for name, metrics in rows:
        values = [format_value(metrics, key, spec) for _, key, spec in METRICS]
        lines.append(f"| {name} | " + " | ".join(values) + " |")
    report = "\n".join(lines) + "\n"
    print(report, end="")
    if args.output is not None:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(report, encoding="utf-8")


if __name__ == "__main__":
    main()
