
import csv
from pathlib import Path

# PROJECT ASTERIA
# Person 2 - FIR verification

ROOT = Path(__file__).resolve().parent.parent

CSV_FILE = ROOT / "data" / "fir_samples.csv"

WEIGHTS = [
    1, 2, 3, 5, 7, 9, 11, 12,
    12, 11, 9, 7, 5, 3, 2, 1
]

assert sum(WEIGHTS) == 100

# Match the VHDL reset values
history = [110] * 16

raw_values = []
vhdl_values = []
python_values = []
errors = []

with open(CSV_FILE, newline="") as file:

    reader = csv.DictReader(file)

    for row in reader:

        raw = int(row["raw"])
        actual = int(row["clean"])

        # Shift sample history
        history = [raw] + history[:-1]

        # Calculate weighted sum
        accumulator = sum(
            value * weight
            for value, weight
            in zip(history, WEIGHTS)
        )

        # Match JavaScript rounding
        expected = (accumulator + 50) // 100

        raw_values.append(raw)
        vhdl_values.append(actual)
        python_values.append(expected)

        errors.append(abs(actual - expected))

assert len(errors) == 256, "Incomplete simulation data"

mismatches = sum(error != 0 for error in errors)

print("PROJECT ASTERIA - FIR VERIFICATION")
print("----------------------------------")
print("Samples checked:", len(errors))
print("Mismatches:", mismatches)
print("Maximum error:", max(errors))

if mismatches == 0:
    print("PASS: VHDL matches Python exactly!")
else:
    print("FAIL: Output mismatch detected")

# Optional graph generation
try:

    import matplotlib.pyplot as plt

    plt.figure(figsize=(12, 5))

    plt.plot(
        raw_values,
        label="Raw signal",
        alpha=0.6
    )

    plt.plot(
        vhdl_values,
        label="VHDL FIR output",
        linewidth=2
    )

    plt.plot(
        python_values,
        "--",
        label="Python reference"
    )

    plt.axhline(
        600,
        linestyle=":",
        label="Threshold +600"
    )

    plt.title("Project Asteria - FIR Verification")
    plt.xlabel("Sample index")
    plt.ylabel("Signal amplitude")

    plt.legend()
    plt.grid(alpha=0.3)
    plt.tight_layout()

    output = ROOT / "docs" / "plots" / "fir_result.png"

    output.parent.mkdir(
        parents=True,
        exist_ok=True
    )

    plt.savefig(output, dpi=200)

    print("Graph saved to:", output)

    plt.show()

except ImportError:

    print("Matplotlib not installed.")
    print("Numerical verification is still complete.")

if mismatches:
    raise SystemExit(1)
