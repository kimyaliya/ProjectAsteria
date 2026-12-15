# Project Asteria / StarDeck

Combined source snapshot from `shannisa-data` (DSP), `kimmers-hud` (video/HUD), and `side` (control, alerts and system integration). Target: Digilent Zybo Z7-10, XC7Z010-1CLG400C, Vivado 2026.1.

## Create the combined Vivado project

1. Install/register Digilent's `vivado-library` IP repository (rgb2dvi 1.4). Obtain it from https://github.com/Digilent/vivado-library. The two original XCI configurations are in `ip/`; generated output products are intentionally not included.
2. Open Vivado. In the Tcl Console, adjust the two paths below to your own locations. The first path points to the unpacked Digilent IP library, not the project.

```tcl
set ::env(DIGILENT_IP_REPO) {D:/vivado-library-master}
source {D:/ProjectAsteria/create_project.tcl}
```

The script creates `build/asteria/asteria.xpr`, adds all 17 RTL files, 11 testbenches, board constraints and the two IPs, and selects `stardeck_top` as synthesis top. The default simulation top is `tb_signal_pipeline`. Reopen the generated XPR for subsequent sessions instead of rerunning the script. If IP setup fails, close the project and move the newly generated `build/asteria` directory out of the way before retrying.

## Simulation

For an individual DSP test, close any running simulation, then use the Vivado Tcl Console:

```tcl
set_property top tb_signal_pipeline [get_filesets sim_1]
update_compile_order -fileset sim_1
launch_simulation
run all
```

The FIR and pipeline testbenches now write their CSVs to the simulator's working directory (normally `build/asteria/asteria.sim/sim_1/behav/xsim`). Copy the newly generated CSV into `data/` before running `py scripts/verify_fir.py` or `py scripts/plot_pipeline.py` from PowerShell. Existing exported CSVs and plots are preserved from the P2 archive, not fresh results of this merge. Some control testbenches have a free-running clock; use a bounded simulation duration if `run all` does not terminate.

## Changes made while combining

- Preserved every handwritten VHDL source and testbench, all P2 data, Python scripts and plots, and both original XCI definitions. HUD RTL moved to `rtl/person1_hud/`; the integration top remains `src/stardeck_top.vhd`.
- Replaced machine-specific Vivado restoration script with a combined script; consolidated ignore rules. Excluded cached netlists, generated project files and other build output. Kept both XDC files (only `project_asteria.xdc` is active; `zybo.xdc` is empty).
- Peak detector consumes `sample_valid`, not the DSP input strobe. DSP sample divider is 208333 (about 120 Hz), and the scope writes one column per valid sample.
- Removed signed conversion overflow warning; HUD receives the unscaled 12-bit nonnegative threshold, with updated double-dabble conversion and footer labels.
- Corrected the red/blue/green ordering for the supplied Digilent rgb2dvi IP and delayed video timing by one pixel clock to match the registered rendering outputs. Added synchronized reset release. Widened peak subtraction to 13 bits.
- Removed absolute Windows paths from two DSP testbenches. No functional changes to the five DSP modules or `signal_pipeline`.

## Still to finish / verify

This is a combined source baseline, NOT a validated bitstream. Vivado synthesis, implementation, clock/IP compatibility, constraints, physical display alignment and board testing have not been run here. `stardeck_top_tb.vhd` remains the original empty placeholder. Complete an integrated system test before hardware release.

The current control branch's defaults remain filter OFF, noise 0, threshold 384, increment 32 (0..1600), so its existing tests remain meaningful. The team must agree on the final defaults (latest table proposes ON, 1, 600, step 64), change the FSM and update its tests together. Threshold text currently assumes the control block's nonnegative range. SW3 remains reset, SW2 unused, and the existing LED mappings remain unchanged. Settings/boot/event-log graphical screens are not implemented; source/noise menu settings can change internally but are not rendered as a menu. Peak cooldown/rearm policy and classification of filtered injected events remain to be agreed. Source A remains synthetic GOES-like data. Verify buzzer electrical compatibility before connecting a physical device.

## Git

This archive is a snapshot without `.git` or commit history. Safest: use a fresh clone of the existing team repository, create an integration branch from current `main`, copy the *contents* of this folder into the clone (preserve `.git`), review `git status` and `git diff --cached`, commit and push the branch, then open a pull request to `main`. Do not replace the repository's `.git`, force push, or delete unrelated files. If you need original branch commit history, perform real Git merges first, then overlay the cleaned snapshot and review tracked generated-file removals separately.
