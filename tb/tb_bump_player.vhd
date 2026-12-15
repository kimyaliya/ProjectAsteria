
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_bump_player is
end entity tb_bump_player;

architecture sim of tb_bump_player is

    signal clk          : std_logic := '0';
    signal rst          : std_logic := '1';
    signal sample_tick  : std_logic := '0';

    signal inject_pulse : std_logic := '0';
    signal surprise_en  : std_logic := '0';

    signal lfsr_state : std_logic_vector(31 downto 0)
        := x"ACE13579";

    signal bump_sample   : signed(11 downto 0);
    signal bump_active   : std_logic;
    signal bump_injected : std_logic;

    signal finished : boolean := false;

    type int_array is array (0 to 31) of integer;

    constant EXPECTED : int_array := (
         11,  19,  32,  51,
         80, 120, 173, 242,
        325, 421, 526, 633,
        734, 820, 883, 916,
        916, 883, 820, 734,
        633, 526, 421, 325,
        242, 173, 120,  80,
         51,  32,  19,  11
    );

begin

    -- 25 MHz clock
    clk <= not clk after 20 ns
           when not finished else '0';

    DUT : entity work.bump_player
        port map (
            clk           => clk,
            rst           => rst,
            sample_tick   => sample_tick,
            inject_pulse  => inject_pulse,
            surprise_en   => surprise_en,
            lfsr_state    => lfsr_state,
            bump_sample   => bump_sample,
            bump_active   => bump_active,
            bump_injected => bump_injected
        );

    stimulus : process

        -- Generate one enabled sample
        procedure next_sample is
        begin
            wait until falling_edge(clk);
            sample_tick <= '1';

            wait until rising_edge(clk);
            wait for 1 ns;

            sample_tick <= '0';
        end procedure;

        -- Generate a button pulse between sample ticks
        procedure press_inject is
        begin
            wait until falling_edge(clk);
            inject_pulse <= '1';

            wait until rising_edge(clk);
            wait for 1 ns;

            inject_pulse <= '0';
        end procedure;

    begin

        -- Initial reset
        wait for 100 ns;
        wait until falling_edge(clk);
        rst <= '0';

        -- TEST 1: Idle output
        next_sample;

        assert bump_sample = to_signed(0, 12)
            report "Idle output is not zero"
            severity failure;

        assert bump_active = '0'
            severity failure;

        report "PASS: Idle output";

        -- TEST 2: Manual injection between ticks
        press_inject;

        assert bump_sample = to_signed(0, 12)
            report "Output changed without sample tick"
            severity failure;

        -- Wait before providing a sample tick
        wait for 200 ns;

        for i in 0 to 31 loop

            next_sample;

            assert bump_sample =
                to_signed(EXPECTED(i), 12)

                report "Manual bump mismatch at index "
                    & integer'image(i)

                severity failure;

            assert bump_active = '1'
                severity failure;

            assert bump_injected = '1'
                severity failure;

            -- Additional button press during playback
            if i = 5 then
                press_inject;

                assert bump_sample =
                    to_signed(EXPECTED(i), 12)
                    report "Output did not hold"
                    severity failure;
            end if;

        end loop;

        report "PASS: Manual injection";
        report "PASS: All 32 bump samples";

        -- Check that extra button press was ignored
        next_sample;

        assert bump_sample = to_signed(0, 12)
            severity failure;

        assert bump_active = '0'
            report "Unexpected second bump"
            severity failure;

        report "PASS: Extra injection ignored";

        -- TEST 3: Surprise disabled
        surprise_en <= '0';
        lfsr_state <= x"123456A5";

        next_sample;

        assert bump_sample = to_signed(0, 12)
            report "Surprise triggered while disabled"
            severity failure;

        report "PASS: Surprise disabled";

        -- TEST 4: Surprise enabled, wrong random value
        surprise_en <= '1';
        lfsr_state <= x"12345600";

        next_sample;

        assert bump_sample = to_signed(0, 12)
            report "Incorrect surprise trigger"
            severity failure;

        report "PASS: Surprise pattern comparison";

        -- TEST 5: Valid surprise trigger
        lfsr_state <= x"123456A5";

        for i in 0 to 31 loop

            next_sample;

            assert bump_sample =
                to_signed(EXPECTED(i), 12)

                report "Surprise bump mismatch at index "
                    & integer'image(i)

                severity failure;

            assert bump_active = '1'
                severity failure;

            assert bump_injected = '0'
                report "Surprise marked as manual"
                severity failure;

            lfsr_state <= x"12345600";

        end loop;

        report "PASS: Surprise injection";

        next_sample;

        assert bump_sample = to_signed(0, 12)
            severity failure;

        -- TEST 6: Reset during playback
        press_inject;
        next_sample;
        next_sample;

        wait until falling_edge(clk);
        rst <= '1';

        wait until rising_edge(clk);
        wait for 1 ns;

        assert bump_sample = to_signed(0, 12)
            report "Reset did not clear bump"
            severity failure;

        assert bump_active = '0'
            severity failure;

        assert bump_injected = '0'
            severity failure;

        report "PASS: Reset during playback";

        -- Final result
        report "ALL BUMP PLAYER TESTS PASSED"
            severity note;

        finished <= true;

        wait;

    end process;

end architecture sim;
