
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_saturating_adder is
end entity tb_saturating_adder;

architecture sim of tb_saturating_adder is

    signal rom_sample : signed(11 downto 0)
        := (others => '0');

    signal noise_sample : signed(11 downto 0)
        := (others => '0');

    signal bump_sample : signed(11 downto 0)
        := (others => '0');

    signal raw_sample : signed(11 downto 0);

    signal finished : boolean := false;

begin

    DUT : entity work.saturating_adder
        port map (
            rom_sample   => rom_sample,
            noise_sample => noise_sample,
            bump_sample  => bump_sample,
            raw_sample   => raw_sample
        );

    stimulus : process

        -- Apply inputs and verify the result
        procedure check_sum(
            a        : integer;
            b        : integer;
            c        : integer;
            expected : integer
        ) is
        begin

            rom_sample   <= to_signed(a, 12);
            noise_sample <= to_signed(b, 12);
            bump_sample  <= to_signed(c, 12);

            wait for 100 ns;

            assert raw_sample =
                to_signed(expected, 12)

                report "Adder mismatch: " &
                    integer'image(a) & " + " &
                    integer'image(b) & " + " &
                    integer'image(c) &
                    " expected " &
                    integer'image(expected) &
                    " received " &
                    integer'image(
                        to_integer(raw_sample)
                    )

                severity failure;

        end procedure;

    begin

        -- TEST 1: Normal addition
        check_sum(100, 40, 0, 140);
        check_sum(1200, 100, 500, 1800);

        report "PASS: Normal addition";

        -- TEST 2: Negative noise
        check_sum(100, -40, 0, 60);
        check_sum(50, -100, 0, -50);

        report "PASS: Signed arithmetic";

        -- TEST 3: Positive saturation
        check_sum(1000, 300, 916, 2047);
        check_sum(1200, 454, 916, 2047);
        check_sum(2047, 2047, 2047, 2047);

        report "PASS: Positive saturation";

        -- TEST 4: Negative saturation
        check_sum(-1900, -300, 0, -2048);
        check_sum(-2048, -2048, -2048, -2048);

        report "PASS: Negative saturation";

        -- TEST 5: Exact boundary values
        check_sum(2000, 47, 0, 2047);
        check_sum(-2000, -48, 0, -2048);
        check_sum(2047, 1, 0, 2047);
        check_sum(-2048, -1, 0, -2048);

        report "PASS: Boundary values";

        -- TEST 6: Zero inputs
        check_sum(0, 0, 0, 0);
        check_sum(100, -100, 0, 0);

        report "PASS: Zero output";

        -- TEST 7: Return to normal after clipping
        check_sum(2047, 100, 100, 2047);
        check_sum(100, 20, 30, 150);

        report "PASS: Recovery from saturation";

        report "ALL SATURATING ADDER TESTS PASSED"
            severity note;

        finished <= true;

        wait;

    end process;

end architecture sim;
