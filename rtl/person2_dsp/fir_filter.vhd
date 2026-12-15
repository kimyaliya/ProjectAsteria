
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity fir_filter is
    port (
        clk          : in  std_logic;
        rst          : in  std_logic;
        sample_tick  : in  std_logic;

        raw_sample   : in  signed(11 downto 0);
        clean_sample : out signed(11 downto 0)
    );
end entity fir_filter;

architecture rtl of fir_filter is

    -- Number of FIR filter taps
    constant FIR_TAPS : integer := 16;

    -- Sum of all coefficients
    constant FIR_SUM : integer := 100;

    -- Coefficient array
    type coeff_array is array (0 to 15)
        of integer range 0 to 12;

    constant COEFF : coeff_array := (
        1, 2, 3, 5, 7, 9, 11, 12,
        12, 11, 9, 7, 5, 3, 2, 1
    );

    -- Store the latest 16 input samples
    type sample_array is array (0 to 15)
        of integer range -2048 to 2047;

    signal history : sample_array :=
        (others => 110);

begin

    process(clk)

        variable next_history : sample_array;

        variable acc : integer range
            -204800 to 204700;

        variable rounded : integer range
            -2048 to 2047;

    begin

        if rising_edge(clk) then

            if rst = '1' then

                history <= (others => 110);
                clean_sample <= to_signed(110, 12);

            elsif sample_tick = '1' then

                -- STEP 1: Shift previous samples
                next_history := history;

                for i in FIR_TAPS - 1 downto 1 loop

                    next_history(i) :=
                        history(i - 1);

                end loop;

                -- Insert newest sample
                next_history(0) :=
                    to_integer(raw_sample);

                -- Update sample history
                history <= next_history;

                -- STEP 2: Multiply and accumulate
                acc := 0;

                for i in 0 to FIR_TAPS - 1 loop

                    acc := acc +
                        next_history(i) * COEFF(i);

                end loop;

                -- STEP 3: Normalize and round
                -- Match JavaScript Math.round

                if acc + 50 >= 0 then

                    rounded := (acc + 50) / FIR_SUM;

                else

                    rounded :=
                        -((-acc - 50 + 99) / FIR_SUM);

                end if;

                -- STEP 4: Output filtered sample
                clean_sample <= to_signed(rounded, 12);

            end if;

        end if;

    end process;

end architecture rtl;
