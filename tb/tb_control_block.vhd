library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use ieee.numeric_std.all;
use work.stardeck_pkg.all;

-- Integration test: raw (active-low) buttons -> input_conditioner ->
-- control_fsm -> peak_detector_fsm -> alert_driver.
entity tb_control_block is
end entity tb_control_block;

architecture Behavioral of tb_control_block is
    constant CLK_PERIOD : time := 40 ns;

    signal clk_25m, sim_done : std_logic := '0';
    signal rst          : std_logic := '1';
    signal frame_tick   : std_logic := '0';
    signal sample_tick  : std_logic := '0';
    signal raw_sample   : std_logic_vector(11 downto 0) := (others => '0');
    signal clean_sample : std_logic_vector(11 downto 0) := (others => '0');
    -- buttons idle high (pull-up), pressed = low; switch is active-high here
    signal btn_left, btn_right, btn_up, btn_down, btn_select, btn_inject : std_logic := '1';
    signal sw_filter, sw_surprise : std_logic := '0';

    signal screen_sel    : std_logic_vector(1 downto 0);
    signal highlight_sel : std_logic_vector(2 downto 0);
    signal filter_en, source_sel, surprise_en, inject_pulse, event_pulse, led_alert, buzzer : std_logic;
    signal noise_lvl     : std_logic_vector(1 downto 0);
    signal threshold, event_amp : std_logic_vector(11 downto 0);

    signal event_count  : integer := 0;
    signal inject_count : integer := 0;
    signal last_amp     : integer := 0;
    signal led_seen     : boolean := false;
    signal buzz_toggles : integer := 0;

    procedure check(cond : boolean; msg : string) is
    begin
        assert cond report "FAIL: " & msg severity failure;
    end procedure;
begin
    uut: entity work.control_block
        generic map (DEBOUNCE_TICKS => 8, BTN_ACTIVE_LOW => true, SW_ACTIVE_LOW => false,
                     BOOT_FRAMES => 3, COOLDOWN_SAMPLES => 4,
                     LED_TICKS => 60, BEEP_TICKS => 30, TONE_HALF => 3)
        port map (clk_25m => clk_25m, rst => rst, frame_tick => frame_tick,
                  sample_tick => sample_tick, raw_sample => raw_sample, clean_sample => clean_sample,
                  btn_left => btn_left, btn_right => btn_right, btn_up => btn_up,
                  btn_down => btn_down, btn_select => btn_select, btn_inject => btn_inject,
                  sw_filter => sw_filter, sw_surprise => sw_surprise,
                  screen_sel => screen_sel, highlight_sel => highlight_sel,
                  filter_en => filter_en, noise_lvl => noise_lvl, source_sel => source_sel,
                  threshold => threshold, surprise_en => surprise_en, inject_pulse => inject_pulse,
                  event_pulse => event_pulse, event_amp => event_amp,
                  led_alert => led_alert, buzzer => buzzer);

    clk_gen: process
    begin
        while sim_done = '0' loop
            clk_25m <= '0'; wait for CLK_PERIOD / 2;
            clk_25m <= '1'; wait for CLK_PERIOD / 2;
        end loop;
        wait;
    end process;

    monitor_proc: process(clk_25m)
        variable prev_buzz : std_logic := '0';
    begin
        if rising_edge(clk_25m) then
            if event_pulse = '1' then
                event_count <= event_count + 1;
                last_amp    <= to_integer(signed(event_amp));
            end if;
            if inject_pulse = '1' then inject_count <= inject_count + 1; end if;
            if led_alert = '1' then led_seen <= true; end if;
            if buzzer /= prev_buzz then buzz_toggles <= buzz_toggles + 1; end if;
            prev_buzz := buzzer;
        end if;
    end process;

    stim_proc: process
        -- physical press: held low long enough to pass the debouncer, then released
        procedure press(signal b : out std_logic) is
        begin
            b <= '0'; wait for 20 * CLK_PERIOD;
            b <= '1'; wait for 20 * CLK_PERIOD;
        end procedure;

        procedure frame is
        begin
            wait until rising_edge(clk_25m);
            frame_tick <= '1';
            wait until rising_edge(clk_25m);
            frame_tick <= '0';
            wait for 2 * CLK_PERIOD;
        end procedure;

        -- one sample: set both inputs, pulse sample_tick for 1 clock, wait 4 clocks
        procedure feed(r, c : integer) is
        begin
            raw_sample   <= std_logic_vector(to_signed(r, 12));
            clean_sample <= std_logic_vector(to_signed(c, 12));
            wait until rising_edge(clk_25m);
            sample_tick <= '1';
            wait until rising_edge(clk_25m);
            sample_tick <= '0';
            wait for 4 * CLK_PERIOD;
        end procedure;

        -- bump with peak 800 on one channel (other flat), padded to clear the cooldown
        procedure bump(on_raw : boolean) is
            type int_arr is array (natural range <>) of integer;
            constant shape : int_arr(0 to 9) := (0, 0, 200, 500, 800, 600, 300, 0, 0, 0);
        begin
            for i in shape'range loop
                if on_raw then feed(shape(i), 0); else feed(0, shape(i)); end if;
            end loop;
            for i in 1 to 8 loop feed(0, 0); end loop;
        end procedure;
    begin
        rst <= '1';
        wait for 5 * CLK_PERIOD;
        wait until rising_edge(clk_25m);
        rst <= '0';
        wait for 20 * CLK_PERIOD;

        -- Test 1: idle active-low pins cause nothing
        check(screen_sel = SCREEN_BOOT, "T1 should be on BOOT, idle pull-ups must not press anything");
        check(inject_count = 0, "T1 no inject from idle pins");

        -- Test 2: boot ends after 3 frames
        frame; frame; frame;
        check(screen_sel = SCREEN_SCOPE, "T2 should reach SCOPE");

        -- Test 3: filter OFF -> detector watches the raw signal
        bump(true);
        check(event_count = 1, "T3 raw bump should give exactly 1 event, got " & integer'image(event_count));
        check(last_amp = 800, "T3 event_amp should be 800, got " & integer'image(last_amp));
        check(led_seen, "T3 alert LED should have lit");
        check(buzz_toggles >= 2, "T3 buzzer should have beeped");

        -- Test 4: filter switch ON -> detector watches clean signal only
        sw_filter <= '1';
        wait for 30 * CLK_PERIOD;
        check(filter_en = '1', "T4 filter switch should set filter_en");
        bump(true);
        check(event_count = 1, "T4 raw-only bump must be ignored with filter on");
        bump(false);
        check(event_count = 2, "T4 clean bump should give event #2, got " & integer'image(event_count));

        -- Test 5: inject button (physical, active-low) gives exactly one pulse
        press(btn_inject);
        check(inject_count = 1, "T5 inject should give exactly 1 pulse, got " & integer'image(inject_count));

        -- Test 6: raising the threshold above the bump hides it
        for i in 1 to 14 loop press(btn_up); end loop;     -- 384 + 14*32 = 832 > 800
        check(to_integer(unsigned(threshold)) = 832, "T6 threshold should be 832");
        bump(false);
        check(event_count = 2, "T6 bump below threshold must not fire, got " & integer'image(event_count));
        for i in 1 to 14 loop press(btn_down); end loop;
        bump(false);
        check(event_count = 3, "T6 bump fires again after lowering threshold");

        -- Test 7: navigation through the real conditioners
        press(btn_right);
        check(screen_sel = SCREEN_SETTINGS, "T7 right -> SETTINGS");
        press(btn_select);
        check(filter_en = '0', "T7 select on filter row toggles filter (switch was on -> off)");
        press(btn_left);
        check(screen_sel = SCREEN_SCOPE, "T7 left -> SCOPE");

        report "PASS: All control_block tests passed successfully!" severity note;
        sim_done <= '1';
        wait;
    end process;
end architecture Behavioral;