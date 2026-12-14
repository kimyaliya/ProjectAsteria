
import math
from pathlib import Path


ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data"
RTL = ROOT / "rtl" / "person2_dsp"

DATA.mkdir(parents=True, exist_ok=True)
RTL.mkdir(parents=True, exist_ok=True)

ROM_LEN = 4096


# Limit values to the signed 12-bit range
def quantize(value):
    return max(-2048, min(2047, math.floor(value + 0.5)))


# SOURCE A: GOES-like synthetic flare profiles
def generate_source_a():

    samples = []

    # Position, amplitude, rise, decay
    flares = [
        (90,   820,  10, 38),
        (260,  460,   8, 26),
        (450, 1120,  12, 48),
        (670,  680,   9, 32),
        (880,  980,  11, 44),
        (1120, 520,   7, 25),
        (1350, 1180, 13, 52)
    ]

    for i in range(ROM_LEN):

        t = i % 1500

        # Background brightness
        value = (
            110
            + 25 * math.sin(i * 0.025)
            + 12 * math.cos(i * 0.07)
        )

        for position, amplitude, rise, decay in flares:

            dt = t - position

            # Rapid Gaussian rise
            if -2 * rise <= dt < 0:
                value += amplitude * math.exp(
                    -0.5 * (dt / rise)**2
                )

            # Slower exponential decay
            elif 0 <= dt < 4 * decay:
                value += amplitude * math.exp(
                    -dt / decay
                )

        samples.append(quantize(value))

    return samples


# SOURCE B: Predictable calibration bumps
def generate_source_b():

    samples = []

    for i in range(ROM_LEN):

        distance = i % 180 - 90

        value = 100

        if abs(distance) < 40:
            value += 860 * math.exp(
                -0.5 * (distance / 9.5)**2
            )

        samples.append(quantize(value))

    return samples


# Convert a signed number to 12-bit hexadecimal
def to_hex(value):
    return f"{value & 0xFFF:03X}"


# Write memory initialization files
def write_mem(filename, samples):

    with open(DATA / filename, "w") as file:
        for value in samples:
            file.write(to_hex(value) + "\n")


# Generate a VHDL package containing both ROMs
def write_vhdl_package(source_a, source_b):

    samples = source_a + source_b

    with open(RTL / "sky_rom_data_pkg.vhd", "w") as file:

        file.write(
            "library ieee;\n"
            "use ieee.std_logic_1164.all;\n\n"
            "package sky_rom_data_pkg is\n"
            "    type sky_memory_t is array "
            "(0 to 8191) of std_logic_vector(11 downto 0);\n"
            "    constant SKY_DATA : sky_memory_t := (\n"
        )

        for i, value in enumerate(samples):

            comma = "," if i < len(samples) - 1 else ""

            file.write(
                f'        {i} => x"{to_hex(value)}"{comma}\n'
            )

        file.write(
            "    );\n"
            "end package;\n"
        )


# MAIN PROGRAM
source_a = generate_source_a()
source_b = generate_source_b()

write_mem("sky_a.mem", source_a)
write_mem("sky_b.mem", source_b)

write_vhdl_package(source_a, source_b)

(DATA / "source_a_provenance.txt").write_text(
    "Source A: synthetic GOES-like profiles from the "
    "team HTML simulator. Not actual NOAA observations.\n"
)

print("PROJECT ASTERIA - ROM GENERATION COMPLETE")

print("Source A samples:", len(source_a))
print("Source B samples:", len(source_b))

print("Source A first 5:", source_a[:5])
print("Source B first 5:", source_b[:5])

print("Source B peak:", source_b[90])

print("Total ROM values:", len(source_a + source_b))

print("VHDL package generated successfully!")
