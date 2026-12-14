

import csv
from pathlib import Path
import matplotlib.pyplot as plt

ROOT = Path(__file__).resolve().parent.parent

CSV_FILE = ROOT / "data" / "pipeline_samples.csv"
OUTPUT = ROOT / "docs" / "plots"

OUTPUT.mkdir(parents=True, exist_ok=True)

with open(CSV_FILE, newline="") as file:
    rows = list(csv.DictReader(file))

assert len(rows) == 1024, "Incomplete simulation"

samples = [int(r["sample"]) for r in rows]
rom = [int(r["rom"]) for r in rows]
noise = [int(r["noise"]) for r in rows]
bump = [int(r["bump"]) for r in rows]
raw = [int(r["raw"]) for r in rows]
clean = [int(r["clean"]) for r in rows]

plt.figure(figsize=(14, 6))
plt.plot(samples, raw, label="Raw signal", alpha=0.65)
plt.plot(samples, clean, label="FIR filtered", linewidth=2)
plt.axhline(600, linestyle="--", label="Threshold +600")
plt.title("Project Asteria - Complete DSP Pipeline")
plt.xlabel("Sample index")
plt.ylabel("Signed 12-bit amplitude")
plt.legend()
plt.grid(alpha=0.25)
plt.tight_layout()
plt.savefig(OUTPUT / "pipeline_raw_vs_clean.png", dpi=200)

plt.figure(figsize=(14, 4))
plt.plot(samples, rom)
plt.title("Sky ROM Output")
plt.xlabel("Sample index")
plt.ylabel("Amplitude")
plt.grid(alpha=0.25)
plt.tight_layout()
plt.savefig(OUTPUT / "pipeline_rom.png", dpi=200)

plt.figure(figsize=(14, 4))
plt.plot(samples, noise)
plt.title("LFSR Noise Output")
plt.xlabel("Sample index")
plt.ylabel("Noise amplitude")
plt.grid(alpha=0.25)
plt.tight_layout()
plt.savefig(OUTPUT / "pipeline_noise.png", dpi=200)

plt.figure(figsize=(14, 4))
plt.plot(samples, bump)
plt.title("Manual and Surprise Bump Output")
plt.xlabel("Sample index")
plt.ylabel("Bump amplitude")
plt.grid(alpha=0.25)
plt.tight_layout()
plt.savefig(OUTPUT / "pipeline_bumps.png", dpi=200)

print("PROJECT ASTERIA")
print("Samples plotted:", len(samples))
print("Raw amplitude range:", min(raw), max(raw))
print("Clean amplitude range:", min(clean), max(clean))
print("Graphs saved to:", OUTPUT)

plt.show()
