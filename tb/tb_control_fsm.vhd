library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use ieee.numeric_std.all;
use work.stardeck_pkg.all;

entity tb_control_fsm is
end entity tb_control_fsm;

architecture Behavioral of tb_control_fsm is
    constant CLK_PERIOD : time := 40 ns;

    signal clk_25m, sim_done : std_logic := '0';
    signal rst        : std_logic := '1';
    signal frame_tick : std_logic := '0';
    signal btn_right, btn_up, btn_select, btn_inject : std_logic := '0';
    signal sw_filter, sw_surprise : std_logic := '0';

    signal screen_sel    : std_logic_vector(1 downto 0);
    signal highlight_sel : std_logic_vector(2 downto 0);
    signal filter_en, source_sel, surprise_en, inject_pulse : std_logic;
    signal noise_lvl     : std_logic_vector(1 downto 0);
    signal threshold     : std_logic_vector(11 downto 0);

    signal inject_count  : integer := 0;
    signal thr_max_seen  : integer := 0;
    signal thr_min_seen  : integer := 2047;

    procedure check(cond : boolean; msg : string) is
    begin
        assert cond report "FAIL: " & msg severity failure;
    end procedure;
begin
    uut: entity work.control_fsm
        generic map (BOOT_FRAMES => 3, THRESH_DEFAULT => 384, THRESH_MIN => 0,
                     THRESH_MAX => 1600, THRESH_STEP => 32)
        port map (clk_25m => clk_25m, rst => rst, frame_tick => frame_tick,
                  btn_right => btn_right, btn_up => btn_up,
                  btn_select => btn_select, btn_inject => btn_inject,
                  sw_filter => sw_filter, sw_surprise => sw_surprise,
                  screen_sel => screen_sel, highlight_sel => highlight_sel,
                  filter_en => filter_en, noise_lvl => noise_lvl, source_sel => source_sel,
                  threshold => threshold, surprise_en => surprise_en,
                  inject_pulse => inject_pulse);

    clk_gen: process
    begin
        while sim_done = '0' loop
            clk_25m <= '0'; wait for CLK_PERIOD / 2;
            clk_25m <= '1'; wait for CLK_PERIOD / 2;
        end loop;
        wait;
    end process;

    -- inject_pulse must be exactly 1 clock wide; threshold must never leave 0..1600
    monitor_proc: process(clk_25m)
        variable prev_inj : std_logic := '0';
        variable thr      : integer;
    begin
        if rising_edge(clk_25m) then
            if inject_pulse = '1' then
                inject_count <= inject_count + 1;
                assert prev_inj = '0' report "FAIL: inject_pulse wider than 1 clock" severity failure;
            end if;
            prev_inj := inject_pulse;
            thr := to_integer(unsigned(threshold));
            if thr > thr_max_seen then thr_max_seen <= thr; end if;
            if thr < thr_min_seen then thr_min_seen <= thr; end if;
        end if;
    end process;

    stim_proc: process
        -- one-clock pulse on a button, then a few idle clocks so outputs settle
        procedure press(signal b : out std_logic) is
        begin
            wait until rising_edge(clk_25m);
            b <= '1';
            wait until rising_edge(clk_25m);
            b <= '0';
            wait for 3 * CLK_PERIOD;
        end procedure;

        procedure do_reset is
        begin
            rst <= '1';
            wait for 5 * CLK_PERIOD;
            wait until rising_edge(clk_25m);
            rst <= '0';
            wait for 2 * CLK_PERIOD;
        end procedure;

        procedure frame is
        begin
            wait until rising_edge(clk_25m);
            frame_tick <= '1';
            wait until rising_edge(clk_25m);
            frame_tick <= '0';
            wait for 2 * CLK_PERIOD;
        end procedure;

        variable thr0 : integer;
    begin
        do_reset;

        -- Test 1: reset state, boot screen times out after BOOT_FRAMES frames
        check(screen_sel = SCREEN_BOOT, "T1 should start on BOOT screen");
        check(filter_en = '0' and surprise_en = '0' and source_sel = '0' and noise_lvl = "00",
              "T1 settings should start at defaults");
        check(to_integer(unsigned(threshold)) = 384, "T1 default threshold should be 384");
        press(btn_inject);
        check(inject_count = 0, "T1 inject must be ignored on BOOT screen");
        press(btn_right); press(btn_up);
        check(screen_sel = SCREEN_BOOT, "T1 right/up must be ignored on BOOT screen");
        frame; frame;
        check(screen_sel = SCREEN_BOOT, "T1 still on BOOT after 2 of 3 frames");
        frame;
        check(screen_sel = SCREEN_SCOPE, "T1 should reach SCOPE after 3 frames");

        -- Test 2: select skips the boot screen
        do_reset;
        check(screen_sel = SCREEN_BOOT, "T2 back on BOOT after reset");
        press(btn_select);
        check(screen_sel = SCREEN_SCOPE, "T2 select should skip BOOT");

        -- Test 3: threshold on the scope screen: up raises, select lowers (step 32, clamped 0..1600)
        press(btn_up);
        check(to_integer(unsigned(threshold)) = 416, "T3 up should add 32");
        press(btn_select); press(btn_select);
        check(to_integer(unsigned(threshold)) = 352, "T3 two selects should subtract 64");
        for i in 1 to 60 loop press(btn_up); end loop;
        check(to_integer(unsigned(threshold)) = 1600, "T3 threshold should clamp at 1600");
        for i in 1 to 60 loop press(btn_select); end loop;
        check(to_integer(unsigned(threshold)) = 0, "T3 threshold should clamp at 0");
        for i in 1 to 12 loop press(btn_up); end loop;
        check(to_integer(unsigned(threshold)) = 384, "T3 back to 384");

        -- Test 4: screen navigation with the single right button (SCOPE -> SETTINGS -> LOG -> SCOPE)
        press(btn_right); check(screen_sel = SCREEN_SETTINGS, "T4 right: SCOPE -> SETTINGS");
        press(btn_right); check(screen_sel = SCREEN_LOG,      "T4 right: SETTINGS -> LOG");
        -- up and select do nothing on the LOG screen
        thr0 := to_integer(unsigned(threshold));
        press(btn_up); press(btn_select);
        check(screen_sel = SCREEN_LOG, "T4 up/select must not leave the LOG screen");
        check(to_integer(unsigned(threshold)) = thr0, "T4 up/select on LOG must not change the threshold");
        press(btn_right); check(screen_sel = SCREEN_SCOPE,    "T4 right: LOG -> SCOPE");

        -- Test 5: every setting on the settings screen
        press(btn_right);   -- SETTINGS
        check(highlight_sel = "000", "T5 highlight starts on filter row");

        press(btn_select); check(filter_en = '1', "T5 select toggles filter on");
        press(btn_select); check(filter_en = '0', "T5 select toggles filter off");

        press(btn_up);     check(highlight_sel = "001", "T5 up moves highlight to noise row");
        press(btn_select); check(noise_lvl = "01", "T5 noise 1");
        press(btn_select); check(noise_lvl = "10", "T5 noise 2");
        press(btn_select); check(noise_lvl = "11", "T5 noise 3");
        press(btn_select); check(noise_lvl = "00", "T5 noise wraps to 0");
        press(btn_select); check(noise_lvl = "01", "T5 noise back to 1");

        press(btn_up);     check(highlight_sel = "010", "T5 up moves highlight to source row");
        press(btn_select); check(source_sel = '1', "T5 source B");
        press(btn_select); check(source_sel = '0', "T5 source A");

        press(btn_up);     check(highlight_sel = "011", "T5 up moves highlight to threshold row");
        thr0 := to_integer(unsigned(threshold));
        press(btn_select);
        check(to_integer(unsigned(threshold)) = thr0 + 32, "T5 select on threshold row adds 32");

        press(btn_up);     check(highlight_sel = "100", "T5 up moves highlight to surprise row");
        press(btn_select); check(surprise_en = '1', "T5 surprise on");
        press(btn_select); check(surprise_en = '0', "T5 surprise off");
        press(btn_up);     check(highlight_sel = "000", "T5 up from the last row wraps to row 0");

        -- up on SETTINGS moves the highlight only, it must not move the threshold
        thr0 := to_integer(unsigned(threshold));
        press(btn_up);
        check(to_integer(unsigned(threshold)) = thr0, "T5 up on settings must not change threshold");

        -- Test 6: flip switches write the settings
        sw_filter <= '1'; wait for 4 * CLK_PERIOD;
        check(filter_en = '1', "T6 filter switch up -> filter on");
        sw_filter <= '0'; wait for 4 * CLK_PERIOD;
        check(filter_en = '0', "T6 filter switch down -> filter off");
        sw_surprise <= '1'; wait for 4 * CLK_PERIOD;
        check(surprise_en = '1', "T6 surprise switch up -> surprise on");
        sw_surprise <= '0'; wait for 4 * CLK_PERIOD;
        check(surprise_en = '0', "T6 surprise switch down -> surprise off");

        -- Test 7: inject on every non-boot screen gives exactly one pulse each
        press(btn_inject);                         -- SETTINGS
        check(inject_count = 1, "T7 inject on SETTINGS");
        press(btn_right); press(btn_inject);       -- LOG
        check(inject_count = 2, "T7 inject on LOG");
        press(btn_right); press(btn_inject);       -- SCOPE
        check(inject_count = 3, "T7 inject on SCOPE");

        -- Test 8: threshold never left its allowed range
        check(thr_max_seen <= 1600, "T8 threshold went above 1600");
        check(thr_min_seen >= 0, "T8 threshold went below 0");

        report "PASS: All control_fsm tests passed successfully!" severity note;
        sim_done <= '1';
        wait;
    end process;
end architecture Behavioral;
