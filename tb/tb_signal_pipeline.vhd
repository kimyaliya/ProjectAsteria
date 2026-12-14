
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library std;
use std.textio.all;

use work.sky_rom_data_pkg.all;

entity tb_signal_pipeline is
end entity tb_signal_pipeline;

architecture sim of tb_signal_pipeline is

    signal clk         : std_logic := '0';
    signal rst         : std_logic := '1';
    signal sample_tick : std_logic := '0';

    signal source_sel   : std_logic := '1';
    signal inject_pulse : std_logic := '0';
    signal surprise_en  : std_logic := '0';

    signal noise_lvl : unsigned(1 downto 0)
        := "00";

    signal raw_sample   : signed(11 downto 0);
    signal clean_sample : signed(11 downto 0);

    signal sample_valid  : std_logic;
    signal bump_active   : std_logic;
    signal bump_injected : std_logic;

    signal finished : boolean := false;

    type int_array is array (natural range <>)
        of integer;

    constant WEIGHTS : int_array(0 to 15) := (
        1, 2, 3, 5, 7, 9, 11, 12,
        12, 11, 9, 7, 5, 3, 2, 1
    );

    constant BUMP_ROM : int_array(0 to 31) := (
         11,  19,  32,  51,
         80, 120, 173, 242,
        325, 421, 526, 633,
        734, 820, 883, 916,
        916, 883, 820, 734,
        633, 526, 421, 325,
        242, 173, 120,  80,
         51,  32,  19,  11
    );

    -- Round like JavaScript Math.round
    function round100(value : integer)
        return integer is

        variable adjusted : integer;

    begin

        adjusted := value + 50;

        return
            (adjusted - (adjusted mod 100)) / 100;

    end function;

    -- Limit to signed 12-bit range
    function saturate12(value : integer)
        return integer is
    begin

        if value > 2047 then
            return 2047;
        elsif value < -2048 then
            return -2048;
        else
            return value;
        end if;

    end function;

begin

    -- 25 MHz clock
    clk <= not clk after 20 ns
           when not finished else '0';

    DUT : entity work.signal_pipeline
        port map (
            clk           => clk,
            rst           => rst,
            sample_tick   => sample_tick,

            source_sel    => source_sel,
            noise_lvl     => noise_lvl,
            inject_pulse  => inject_pulse,
            surprise_en   => surprise_en,

            raw_sample    => raw_sample,
            clean_sample  => clean_sample,
            sample_valid  => sample_valid,

            bump_active   => bump_active,
            bump_injected => bump_injected
        );

    stimulus : process

        -- Export complete pipeline results
        file results_file : text open write_mode is
            "D:/project_asteria/data/pipeline_samples.csv";

        variable line_out : line;

        -- Independent reference model
        variable ref_lfsr :
            std_logic_vector(31 downto 0)
            := x"ACE13579";

        variable feedback : std_logic;

        variable history : int_array(0 to 15)
            := (others => 110);

        variable address_index : integer := 0;

        variable bump_index : integer := -1;
        variable manual_flag : std_logic := '0';

        variable expected_active : std_logic;
        variable expected_injected : std_logic;

        variable ref_rom   : integer;
        variable ref_noise : integer;
        variable ref_bump  : integer;

        variable centered : integer;
        variable scale    : integer;
        variable acc      : integer;

        variable expected_raw   : integer;
        variable expected_clean : integer;

        variable level_value : integer;
        variable selected_source : std_logic;
        variable surprise_mode : std_logic;

        variable manual_request : boolean;

        variable manual_count   : integer := 0;
        variable surprise_count : integer := 0;

        variable held_raw   : signed(11 downto 0);
        variable held_clean : signed(11 downto 0);

        -- Manual pulse between sample ticks
        procedure press_inject is
        begin

            wait until falling_edge(clk);
            inject_pulse <= '1';

            wait until rising_edge(clk);
            wait for 1 ns;

            inject_pulse <= '0';

        end procedure;

        -- Request one sample and verify timing
        procedure next_sample is
        begin

            wait until falling_edge(clk);

            sample_tick <= '1';

            -- Edge N
            wait until rising_edge(clk);
            wait for 1 ns;

            sample_tick <= '0';

            assert sample_valid = '0'
                report "Output valid too early at N"
                severity failure;

            -- Edge N+1
            wait until rising_edge(clk);
            wait for 1 ns;

            assert sample_valid = '0'
                report "Output valid too early at N+1"
                severity failure;

            -- Edge N+2
            wait until rising_edge(clk);
            wait for 1 ns;

            assert sample_valid = '1'
                report "Missing valid at N+2"
                severity failure;

        end procedure;

    begin

        -- ========================================
        -- TEST 1: RESET
        -- ========================================

        wait for 100 ns;
        wait until falling_edge(clk);

        assert raw_sample = to_signed(110, 12)
            severity failure;

        assert clean_sample = to_signed(110, 12)
            severity failure;

        assert sample_valid = '0'
            severity failure;

        rst <= '0';

        report "PASS: Pipeline reset";

        -- CSV header
        write(line_out, string'(
            "sample,source,noise_level,rom,noise,bump,raw,clean"
        ));

        writeline(results_file, line_out);

        -- ========================================
        -- TEST 2: COMPLETE PIPELINE
        -- ========================================

        for i in 0 to 1023 loop

            -- Change settings during simulation
            if i >= 200 and i < 400 then

                selected_source := '0';

            else

                selected_source := '1';

            end if;

            level_value := (i / 100) mod 4;

            if i >= 250 then
                surprise_mode := '1';
            else
                surprise_mode := '0';
            end if;

            source_sel <= selected_source;

            noise_lvl <= to_unsigned(
                level_value, 2
            );

            surprise_en <= surprise_mode;

            -- Manual injections at known positions
            manual_request := (i = 10 or i = 150);

            if manual_request then
                press_inject;
            end if;

            -- ------------------------------------
            -- REFERENCE: SKY ROM
            -- ------------------------------------

            if selected_source = '0' then

                ref_rom := to_integer(
                    signed(SKY_DATA(address_index))
                );

            else

                ref_rom := to_integer(
                    signed(SKY_DATA(
                        4096 + address_index
                    ))
                );

            end if;

            address_index :=
                (address_index + 1) mod 4096;

            -- ------------------------------------
            -- REFERENCE: LFSR NOISE
            -- ------------------------------------

            feedback :=
                ref_lfsr(31) xor
                ref_lfsr(21) xor
                ref_lfsr(1) xor
                ref_lfsr(0);

            ref_lfsr :=
                ref_lfsr(30 downto 0) & feedback;

            if ref_lfsr = x"00000000" then
                ref_lfsr := x"00000001";
            end if;

            centered :=
                to_integer(unsigned(
                    ref_lfsr(5 downto 0))) +
                to_integer(unsigned(
                    ref_lfsr(11 downto 6))) +
                to_integer(unsigned(
                    ref_lfsr(17 downto 12))) +
                to_integer(unsigned(
                    ref_lfsr(23 downto 18))) -
                126;

            case level_value is

                when 0 => scale := 0;
                when 1 => scale := 75;
                when 2 => scale := 190;
                when others => scale := 360;

            end case;

            ref_noise :=
                round100(centered * scale);

            -- ------------------------------------
            -- REFERENCE: BUMP PLAYER
            -- ------------------------------------

            if bump_index = -1 then

                if manual_request then

                    bump_index := 0;
                    manual_flag := '1';

                    manual_count :=
                        manual_count + 1;

                elsif surprise_mode = '1' and
                    ref_lfsr(7 downto 0) = x"A5" then

                    bump_index := 0;
                    manual_flag := '0';

                    surprise_count :=
                        surprise_count + 1;

                end if;

            end if;

            ref_bump := 0;
            expected_active := '0';
            expected_injected := '0';

            if bump_index >= 0 then

                ref_bump := BUMP_ROM(bump_index);

                expected_active := '1';
                expected_injected := manual_flag;

                if bump_index = 31 then

                    bump_index := -1;

                else

                    bump_index := bump_index + 1;

                end if;

            end if;

            -- ------------------------------------
            -- REFERENCE: SATURATING ADDER
            -- ------------------------------------

            expected_raw := saturate12(
                ref_rom + ref_noise + ref_bump
            );

            -- ------------------------------------
            -- REFERENCE: FIR FILTER
            -- ------------------------------------

            for k in 15 downto 1 loop

                history(k) := history(k - 1);

            end loop;

            history(0) := expected_raw;

            acc := 0;

            for k in 0 to 15 loop

                acc := acc +
                    history(k) * WEIGHTS(k);

            end loop;

            expected_clean := round100(acc);

            -- ------------------------------------
            -- RUN ACTUAL HARDWARE
            -- ------------------------------------

            next_sample;

            assert raw_sample =
                to_signed(expected_raw, 12)

                report "Raw mismatch at sample " &
                    integer'image(i) &
                    " expected " &
                    integer'image(expected_raw) &
                    " received " &
                    integer'image(
                        to_integer(raw_sample)
                    )

                severity failure;

            assert clean_sample =
                to_signed(expected_clean, 12)

                report "FIR mismatch at sample " &
                    integer'image(i) &
                    " expected " &
                    integer'image(expected_clean) &
                    " received " &
                    integer'image(
                        to_integer(clean_sample)
                    )

                severity failure;

            assert bump_active = expected_active
                report "Bump active mismatch"
                severity failure;

            assert bump_injected =
                expected_injected
                report "Bump type mismatch"
                severity failure;

            -- ------------------------------------
            -- EXPORT VERIFIED RESULTS
            -- ------------------------------------

            write(line_out, i);
            write(line_out, string'(","));

            if selected_source = '0' then
                write(line_out, 0);
            else
                write(line_out, 1);
            end if;

            write(line_out, string'(","));
            write(line_out, level_value);

            write(line_out, string'(","));
            write(line_out, ref_rom);

            write(line_out, string'(","));
            write(line_out, ref_noise);

            write(line_out, string'(","));
            write(line_out, ref_bump);

            write(line_out, string'(","));
            write(line_out, to_integer(raw_sample));

            write(line_out, string'(","));
            write(line_out, to_integer(clean_sample));

            writeline(results_file, line_out);

            -- Verify valid pulse lasts one cycle
            held_raw := raw_sample;
            held_clean := clean_sample;

            wait until rising_edge(clk);
            wait for 1 ns;

            assert sample_valid = '0'
                report "Valid pulse did not clear"
                severity failure;

            assert raw_sample = held_raw
                severity failure;

            assert clean_sample = held_clean
                severity failure;

            -- Progress messages
            if (i + 1) mod 256 = 0 then

                report "PASS: Verified samples " &
                    integer'image(i + 1);

            end if;

        end loop;

        -- ========================================
        -- FINAL CHECKS
        -- ========================================

        assert manual_count = 2
            report "Manual injection coverage failed"
            severity failure;

        assert surprise_count > 0
            report "No surprise events tested"
            severity failure;

        report "PASS: Source A and B switching";
        report "PASS: All four noise levels";

        report "PASS: Manual injections = " &
            integer'image(manual_count);

        report "PASS: Surprise injections = " &
            integer'image(surprise_count);

        report "PASS: Raw and filtered output alignment";

        report "PASS: Sample valid timing";

        file_close(results_file);

        report "ALL DSP PIPELINE TESTS PASSED"
            severity note;

        finished <= true;

        wait;

    end process;

end architecture sim;
