
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library std;
use std.textio.all;

entity tb_fir_filter is
end entity tb_fir_filter;

architecture sim of tb_fir_filter is

    signal clk         : std_logic := '0';
    signal rst         : std_logic := '1';
    signal sample_tick : std_logic := '0';

    signal raw_sample : signed(11 downto 0)
        := (others => '0');

    signal clean_sample : signed(11 downto 0);

    signal finished : boolean := false;

    type int_array is array (0 to 15) of integer;

    -- Expected response to a 1000-amplitude impulse
    constant IMPULSE_EXPECTED : int_array := (
        10, 20, 30, 50, 70, 90, 110, 120,
        120, 110, 90, 70, 50, 30, 20, 10
    );

begin

    -- Generate 25 MHz clock
    clk <= not clk after 20 ns
           when not finished else '0';

    DUT : entity work.fir_filter
        port map (
            clk          => clk,
            rst          => rst,
            sample_tick  => sample_tick,
            raw_sample   => raw_sample,
            clean_sample => clean_sample
        );

    stimulus : process

        -- Save actual simulation results
        file results_file : text open write_mode is
            "D:/project_asteria/data/fir_samples.csv";

        variable line_out : line;

        variable running_sum : integer;
        variable input_value : integer;
        variable flare       : integer;
        variable noise       : integer;

        variable held_output : signed(11 downto 0);

        -- Apply one input sample
        procedure tick(value : integer) is
        begin

            wait until falling_edge(clk);

            raw_sample <= to_signed(value, 12);
            sample_tick <= '1';

            wait until rising_edge(clk);
            wait for 1 ns;

            sample_tick <= '0';

        end procedure;

        -- Check the filtered output
        procedure check_output(
            expected : integer
        ) is
        begin

            assert clean_sample =
                to_signed(expected, 12)

                report "FIR mismatch: expected " &
                    integer'image(expected) &
                    " received " &
                    integer'image(
                        to_integer(clean_sample)
                    )

                severity failure;

        end procedure;

        -- Reset the filter
        procedure reset_filter is
        begin

            wait until falling_edge(clk);

            rst <= '1';
            sample_tick <= '0';

            wait until rising_edge(clk);
            wait for 1 ns;

            check_output(110);

            wait until falling_edge(clk);

            rst <= '0';

        end procedure;

        -- Fill the history registers with zeros
        procedure clear_history is
        begin

            for i in 1 to 16 loop
                tick(0);
            end loop;

            check_output(0);

        end procedure;

    begin

        reset_filter;



        for i in 1 to 16 loop
            tick(200);
        end loop;

        check_output(200);

        report "PASS: Constant input";

      

        clear_history;

        tick(1000);
        check_output(IMPULSE_EXPECTED(0));

        for i in 1 to 15 loop

            tick(0);
            check_output(IMPULSE_EXPECTED(i));

        end loop;

        tick(0);
        check_output(0);

        report "PASS: All 16 impulse response taps";

       

        running_sum := 0;

        for i in 0 to 15 loop

            tick(1000);

            running_sum :=
                running_sum + IMPULSE_EXPECTED(i);

            check_output(running_sum);

        end loop;

        check_output(1000);

        report "PASS: Step response";

        

        for i in 1 to 16 loop
            tick(-500);
        end loop;

        check_output(-500);

        report "PASS: Negative input";

        -- Check negative rounding
        clear_history;

        tick(-150);
        check_output(-1);

        clear_history;

        tick(-50);
        check_output(0);

        clear_history;

        tick(50);
        check_output(1);

        report "PASS: Signed rounding";

       

        for i in 1 to 16 loop
            tick(2047);
        end loop;

        check_output(2047);

        for i in 1 to 16 loop
            tick(-2048);
        end loop;

        check_output(-2048);

        report "PASS: Numerical boundaries";


        held_output := clean_sample;

        raw_sample <= to_signed(1200, 12);

        wait for 200 ns;

        assert clean_sample = held_output
            report "FIR changed without sample tick"
            severity failure;

        report "PASS: Sample enable";



        reset_filter;

        write(line_out,
            string'("sample,raw,clean"));

        writeline(results_file, line_out);

        for i in 0 to 255 loop

            -- Simulated triangular flare
            flare := 0;

            if i >= 80 and i <= 120 then

                flare :=
                    900 - abs(i - 100) * 45;

            end if;

            -- Deterministic test noise
            noise := (i * 73 mod 251) - 125;

            input_value := 110 + flare + noise;

            tick(input_value);

            -- Write actual output to CSV
            write(line_out, i);
            write(line_out, string'(","));

            write(line_out, input_value);
            write(line_out, string'(","));

            write(line_out,
                to_integer(clean_sample));

            writeline(results_file, line_out);

        end loop;

        file_close(results_file);

        report "PASS: Signal data exported";

        -- Final reset verification
        reset_filter;

        report "PASS: Reset";

        report "ALL FIR FILTER TESTS PASSED"
            severity note;

        finished <= true;

        wait;

    end process;

end architecture sim;
