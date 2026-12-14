library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use ieee.numeric_std.all;

entity tb_alert_driver is
end entity tb_alert_driver;

architecture Behavioral of tb_alert_driver is
    constant CLK_PERIOD : time     := 40 ns;
    constant LED_T      : positive := 20;
    constant BEEP_T     : positive := 10;
    constant HALF_T     : positive := 2;

    signal clk_25m, sim_done : std_logic := '0';
    signal rst         : std_logic := '1';
    signal event_pulse : std_logic := '0';
    signal led_alert, buzzer : std_logic;

    signal led_high_cycles : integer := 0;
    signal buzz_toggles    : integer := 0;

    procedure check(cond : boolean; msg : string) is
    begin
        assert cond report "FAIL: " & msg severity failure;
    end procedure;
begin
    uut: entity work.alert_driver
        generic map (LED_TICKS => LED_T, BEEP_TICKS => BEEP_T, TONE_HALF => HALF_T)
        port map (clk_25m => clk_25m, rst => rst, event_pulse => event_pulse,
                  led_alert => led_alert, buzzer => buzzer);

    clk_gen: process
    begin
        while sim_done = '0' loop
            clk_25m <= '0'; wait for CLK_PERIOD / 2;
            clk_25m <= '1'; wait for CLK_PERIOD / 2;
        end loop;
        wait;
    end process;

    -- count LED-high clocks and buzzer edges
    monitor_proc: process(clk_25m)
        variable prev_buzz : std_logic := '0';
    begin
        if rising_edge(clk_25m) then
            if led_alert = '1' then led_high_cycles <= led_high_cycles + 1; end if;
            if buzzer /= prev_buzz then buzz_toggles <= buzz_toggles + 1; end if;
            prev_buzz := buzzer;
        end if;
    end process;

    stim_proc: process
        variable led_base : integer;

        procedure fire is
        begin
            wait until rising_edge(clk_25m);
            event_pulse <= '1';
            wait until rising_edge(clk_25m);
            event_pulse <= '0';
        end procedure;
    begin
        rst <= '1';
        wait for 5 * CLK_PERIOD;
        wait until rising_edge(clk_25m);
        rst <= '0';
        wait for 10 * CLK_PERIOD;

        -- Test 1: idle, nothing happens
        check(led_alert = '0' and buzzer = '0', "T1 outputs must be low at idle");
        check(led_high_cycles = 0 and buzz_toggles = 0, "T1 no activity without an event");

        -- Test 2: one event -> LED on for exactly LED_TICKS clocks, buzzer beeps then stops
        fire;
        wait for 5 * CLK_PERIOD;
        check(led_alert = '1', "T2 LED should be on right after the event");
        check(buzz_toggles >= 1, "T2 buzzer should already be toggling");
        wait for 40 * CLK_PERIOD;
        check(led_alert = '0', "T2 LED should be off again");
        check(led_high_cycles = LED_T,
              "T2 LED high for " & integer'image(led_high_cycles) & " cycles, expected " & integer'image(LED_T));
        check(buzzer = '0', "T2 buzzer must be low after the beep");
        check(buzz_toggles >= 4 and buzz_toggles <= 2 * BEEP_T / HALF_T,
              "T2 beep toggle count out of range: " & integer'image(buzz_toggles));

        -- Test 3: no activity once finished
        wait for 40 * CLK_PERIOD;
        check(buzz_toggles <= 2 * BEEP_T / HALF_T, "T3 buzzer kept toggling after the beep ended");

        -- Test 4: second event during an active alert restarts the timers
        led_base := led_high_cycles;
        wait for 2 * CLK_PERIOD;
        fire;
        wait for 8 * CLK_PERIOD;
        fire;
        wait for 60 * CLK_PERIOD;
        check(led_alert = '0', "T4 LED off at the end");
        check(led_high_cycles - led_base > LED_T and led_high_cycles - led_base <= 2 * LED_T - 1,
              "T4 retrigger should extend the LED, got " & integer'image(led_high_cycles - led_base));
        check(buzzer = '0', "T4 buzzer low at the end");

        report "PASS: All alert_driver tests passed successfully!" severity note;
        sim_done <= '1';
        wait;
    end process;
end architecture Behavioral;
