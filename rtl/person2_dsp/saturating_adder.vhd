
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity saturating_adder is
    port (
        rom_sample   : in signed(11 downto 0);
        noise_sample : in signed(11 downto 0);
        bump_sample  : in signed(11 downto 0);

        raw_sample   : out signed(11 downto 0)
    );
end entity saturating_adder;

architecture rtl of saturating_adder is

    constant MAX_VALUE : signed(13 downto 0)
        := to_signed(2047, 14);

    constant MIN_VALUE : signed(13 downto 0)
        := to_signed(-2048, 14);

begin

    process(rom_sample, noise_sample, bump_sample)

        variable sum_value : signed(13 downto 0);

    begin

        -- Extend all inputs to 14 bits before adding
        sum_value :=
            resize(rom_sample, 14) +
            resize(noise_sample, 14) +
            resize(bump_sample, 14);

        -- Positive saturation
        if sum_value > MAX_VALUE then

            raw_sample <= to_signed(2047, 12);

        -- Negative saturation
        elsif sum_value < MIN_VALUE then

            raw_sample <= to_signed(-2048, 12);

        -- Normal result
        else

            raw_sample <= resize(sum_value, 12);

        end if;

    end process;

end architecture rtl;
