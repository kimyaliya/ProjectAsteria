
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library std;
use std.textio.all;

entity tb_lfsr_noise is
end entity tb_lfsr_noise;

architecture sim of tb_lfsr_noise is

    signal clk         : std_logic := '0';
    signal rst         : std_logic := '1';
    signal sample_tick : std_logic := '0';

    signal noise_lvl : unsigned(1 downto 0)
        := "01";

    signal noise_sample : signed(11 downto 0);

    signal lfsr_state : std_logic_vector(31 downto 0);

    signal finished : boolean := false;

    constant SEED : std_logic_vector(31 downto 0)
        := x"ACE13579";

    type int_array is array (0 to 7) of integer;

    type state_array is array (0 to 7)
        of std_logic_vector(31 downto 0);

    -- Expected first eight LFSR states
    constant EXPECTED_STATE : state_array := (
        x"59C26AF3",
        x"B384D5E6",
        x"6709ABCC",
        x"CE135798",
        x"9C26AF31",
        x"384D5E63",
        x"709ABCC6",
        x"E135798D"
    );

    -- Expected noise values for each level
    constant EXPECTED_0 : int_array :=
        (0, 0, 0, 0, 0, 0, 0, 0);

    constant EXPECTED_1 : int_array :=
        (41, -14, -29, -11, 26, 5, 9, -29);

    constant EXPECTED_2 : int_array :=
        (103, -36, -74, -28, 65, 11, 23, -74);

    constant EXPECTED_3 : int_array :=
        (194, -68, -140, -54, 122, 22, 43, -140);

begin

    -- 25 MHz clock
    clk <= not clk after 20 ns
           when not finished else '0';

    DUT : entity work.lfsr_noise
        port map (
            clk          => clk,
            rst          => rst,
            sample_tick  => sample_tick,
            noise_lvl    => noise_lvl,
            noise_sample => noise_sample,
            lfsr_state   => lfsr_state
        );

    stimulus : process

        file noise_file : text
            open write_mode is "lfsr_noise_samples.txt";

        variable output_line : line;

        variable held_state :
            std_logic_vector(31 downto 0);

        variable held_noise : signed(11 downto 0);

        variable expected : int_array;
        variable noise_value : integer;

        -- Generate one sample enable
        procedure next_sample is
        begin

            wait until falling_edge(clk);
            sample_tick <= '1';

            wait until rising_edge(clk);
            wait for 1 ns;

            sample_tick <= '0';

        end procedure;

        -- Reset the LFSR
        procedure reset_lfsr is
        begin

            wait until falling_edge(clk);

            rst <= '1';
            sample_tick <= '0';

            wait until rising_edge(clk);
            wait for 1 ns;

            assert lfsr_state = SEED
                report "LFSR reset failed"
                severity failure;

            assert noise_sample = to_signed(0, 12)
                report "Noise reset failed"
                severity failure;

            wait until falling_edge(clk);
            rst <= '0';

        end procedure;

    begin

        -- Test all four noise levels
        for level in 0 to 3 loop

            reset_lfsr;

            noise_lvl <= to_unsigned(level, 2);

            case level is

                when 0 =>
                    expected := EXPECTED_0;

                when 1 =>
                    expected := EXPECTED_1;

                when 2 =>
                    expected := EXPECTED_2;

                when others =>
                    expected := EXPECTED_3;

            end case;

            for i in 0 to 4095 loop

                next_sample;

                noise_value := to_integer(noise_sample);

                -- Verify the first eight exact values
                if i < 8 then

                    assert lfsr_state = EXPECTED_STATE(i)
                        report "LFSR state mismatch"
                        severity failure;

                    assert noise_value = expected(i)
                        report "Noise value mismatch"
                        severity failure;

                end if;

                -- Check that LFSR never locks at zero
                assert lfsr_state /= x"00000000"
                    report "LFSR entered zero state"
                    severity failure;

                -- Check output limits
                case level is

                    when 0 =>
                        assert noise_value = 0
                            severity failure;

                    when 1 =>
                        assert abs(noise_value) <= 95
                            severity failure;

                    when 2 =>
                        assert abs(noise_value) <= 239
                            severity failure;

                    when others =>
                        assert abs(noise_value) <= 454
                            severity failure;

                end case;

                -- Export noise values for later plotting
                write(output_line, level);
                write(output_line, string'(" "));
                write(output_line, noise_value);
                writeline(noise_file, output_line);

            end loop;

            report "PASS: Noise level "
                & integer'image(level);

        end loop;

        -- Check behavior when sample_tick is disabled
        held_state := lfsr_state;
        held_noise := noise_sample;

        wait for 200 ns;

        assert lfsr_state = held_state
            report "LFSR changed without sample tick"
            severity failure;

        assert noise_sample = held_noise
            report "Noise changed without sample tick"
            severity failure;

        report "PASS: Sample enable";

        -- Final reset test
        reset_lfsr;

        report "PASS: Reset and seed";

        report "ALL LFSR NOISE TESTS PASSED"
            severity note;

        file_close(noise_file);

        finished <= true;

        wait;

    end process;

end architecture sim;
