library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use ieee.numeric_std.all;

entity tb_input_conditioner is
end entity tb_input_conditioner;

architecture Behavioral of tb_input_conditioner is
    constant CLK_PERIOD     : time     := 40 ns; -- 25 MHz clock
    constant TB_DEB_TICKS   : positive := 10;    -- small count so sim doesn't take forever

    signal clk_25m          : std_logic := '0';
    signal rst              : std_logic := '1';
    signal raw_btn          : std_logic := '0';
    signal pulse_out        : std_logic;
    signal level_out        : std_logic;

    signal pulse_count      : integer := 0;
    signal sim_done         : boolean := false;
begin
    uut: entity work.input_conditioner
        generic map (
            DEBOUNCE_TICKS => TB_DEB_TICKS,
            ACTIVE_LOW     => false
        )
        port map (
            clk_25m   => clk_25m,
            rst       => rst,
            raw_btn   => raw_btn,
            pulse_out => pulse_out,
            level_out => level_out
        );

    -- 25 MHz clock
    clk_gen: process
    begin
        while not sim_done loop
            clk_25m <= '0';
            wait for CLK_PERIOD / 2;
            clk_25m <= '1';
            wait for CLK_PERIOD / 2;
        end loop;
        wait;
    end process;

    -- Count pulses and make sure pulse_out is only 1 clock cycle wide
    monitor_proc: process(clk_25m)
        variable prev_pulse : std_logic := '0';
    begin
        if rising_edge(clk_25m) then
            if rst = '1' then
                pulse_count <= 0;
                prev_pulse  := '0';
            else
                if pulse_out = '1' then
                    pulse_count <= pulse_count + 1;
                    assert prev_pulse = '0'
                        report "FAIL: pulse_out stayed high for more than 1 clock cycle!"
                        severity failure;
                end if;
                prev_pulse := pulse_out;
            end if;
        end if;
    end process;

    stim_proc: process
    begin
        -- Start in reset, then release after 5 cycles
        rst     <= '1';
        raw_btn <= '0';
        wait for 5 * CLK_PERIOD;
        wait until rising_edge(clk_25m);
        rst <= '0';
        wait for 5 * CLK_PERIOD;

        -- Test 1: quick noise blip, shorter than debounce window, so nothing should trigger
        raw_btn <= '1';
        wait for 3 * CLK_PERIOD;
        raw_btn <= '0';
        wait for 15 * CLK_PERIOD;

        assert pulse_count = 0
            report "FAIL Test 1: Short glitch caused a false pulse!"
            severity failure;

        -- Test 2: messy button press with some bounce, then hold it down
        raw_btn <= '1'; wait for 2 * CLK_PERIOD;
        raw_btn <= '0'; wait for 1 * CLK_PERIOD;
        raw_btn <= '1'; wait for 4 * CLK_PERIOD;
        raw_btn <= '0'; wait for 2 * CLK_PERIOD;
        raw_btn <= '1'; -- finally stays pressed
        wait for 25 * CLK_PERIOD;

        assert pulse_count = 1
            report "FAIL Test 2: Expected 1 pulse on bouncy press + hold, got " & integer'image(pulse_count)
            severity failure;
        assert level_out = '1'
            report "FAIL Test 2: level_out should stay '1' while held!"
            severity failure;

        -- Test 3: release with a bit of bounce, then do a clean second press
        raw_btn <= '0'; wait for 2 * CLK_PERIOD;
        raw_btn <= '1'; wait for 2 * CLK_PERIOD;
        raw_btn <= '0'; -- let go
        wait for 20 * CLK_PERIOD;

        assert pulse_count = 1
            report "FAIL Test 3: Release bounce triggered an extra pulse!"
            severity failure;
        assert level_out = '0'
            report "FAIL Test 3: level_out should go back to '0' after release!"
            severity failure;

        -- second press
        raw_btn <= '1';
        wait for 20 * CLK_PERIOD;
        raw_btn <= '0';
        wait for 20 * CLK_PERIOD;

        assert pulse_count = 2
            report "FAIL Test 3: Expected 2 pulses total after second press, got " & integer'image(pulse_count)
            severity failure;

        report "PASS: All input_conditioner tests passed successfully!" severity note;
        sim_done <= true;
        wait;
    end process;

end architecture Behavioral;