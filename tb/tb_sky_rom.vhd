
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.sky_rom_data_pkg.all;

entity tb_sky_rom is
end entity tb_sky_rom;

architecture sim of tb_sky_rom is

    signal clk         : std_logic := '0';
    signal rst         : std_logic := '1';
    signal sample_tick : std_logic := '0';
    signal source_sel  : std_logic := '0';

    signal rom_sample : signed(11 downto 0);

    signal finished : boolean := false;

begin

    -- Generate 25 MHz clock
    clk <= not clk after 20 ns
           when not finished else '0';

    -- Connect our actual circuit
    DUT : entity work.sky_rom
        port map (
            clk         => clk,
            rst         => rst,
            sample_tick => sample_tick,
            source_sel  => source_sel,
            rom_sample  => rom_sample
        );

    stimulus : process

        -- Generate one sample tick
        procedure next_sample is
        begin
            wait until falling_edge(clk);
            sample_tick <= '1';

            wait until rising_edge(clk);
            wait for 1 ns;

            sample_tick <= '0';
        end procedure;

        variable held_sample : signed(11 downto 0);

    begin

        -- Reset the circuit
        wait for 100 ns;
        wait until falling_edge(clk);
        rst <= '0';

        -- TEST 1: Source A playback
        source_sel <= '0';

        for i in 0 to 4095 loop

            next_sample;

            assert rom_sample = signed(SKY_DATA(i))
                report "Source A mismatch at sample "
                    & integer'image(i)
                severity failure;

        end loop;

        report "PASS: Source A playback";

        -- TEST 2: Counter wraparound
        next_sample;

        assert rom_sample = signed(SKY_DATA(0))
            report "Counter wraparound failed"
            severity failure;

        report "PASS: Counter wraparound";

        -- TEST 3: Hold output without sample tick
        held_sample := rom_sample;

        wait for 200 ns;

        assert rom_sample = held_sample
            report "Sample enable failed"
            severity failure;

        report "PASS: Sample enable";

        -- TEST 4: Change source without resetting
        source_sel <= '1';

        next_sample;

        assert rom_sample = signed(SKY_DATA(4097))
            report "Source switching failed"
            severity failure;

        report "PASS: Source switching";

        -- Reset address counter
        wait until falling_edge(clk);
        rst <= '1';

        wait until rising_edge(clk);
        wait until falling_edge(clk);
        rst <= '0';

        -- TEST 5: Source B playback
        for i in 0 to 4095 loop

            next_sample;

            assert rom_sample =
                signed(SKY_DATA(4096 + i))
                report "Source B mismatch at sample "
                    & integer'image(i)
                severity failure;

            if i = 90 then

                assert rom_sample = to_signed(960, 12)
                    report "Synthetic peak mismatch"
                    severity failure;

                report "PASS: Synthetic peak = 960";

            end if;

        end loop;

        report "PASS: Source B playback";

        report "ALL SKY ROM TESTS PASSED"
            severity note;

        finished <= true;

        wait;

    end process;

end architecture sim;
