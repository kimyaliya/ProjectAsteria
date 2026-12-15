
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity lfsr_noise is
    port (
        clk         : in  std_logic;
        rst         : in  std_logic;
        sample_tick : in  std_logic;

        noise_lvl   : in  unsigned(1 downto 0);

        noise_sample : out signed(11 downto 0);

        lfsr_state   : out std_logic_vector(31 downto 0)
    );
end entity lfsr_noise;

architecture rtl of lfsr_noise is

    -- Initial non-zero LFSR seed
    constant SEED : std_logic_vector(31 downto 0)
        := x"ACE13579";

    -- 32-bit shift register
    signal lfsr_reg : std_logic_vector(31 downto 0)
        := SEED;

begin

    -- Make the current random state available
    lfsr_state <= lfsr_reg;

    process(clk)

        variable feedback  : std_logic;
        variable next_lfsr : std_logic_vector(31 downto 0);

        variable s1 : integer range 0 to 63;
        variable s2 : integer range 0 to 63;
        variable s3 : integer range 0 to 63;
        variable s4 : integer range 0 to 63;

        variable centered : integer range -126 to 126;

        variable scaled  : integer range -45360 to 45360;
        variable rounded : integer range -454 to 454;

    begin

        if rising_edge(clk) then

            if rst = '1' then

                lfsr_reg <= SEED;
                noise_sample <= (others => '0');

            elsif sample_tick = '1' then

                -- STEP 1: Generate feedback bit
                feedback :=
                    lfsr_reg(31) xor
                    lfsr_reg(21) xor
                    lfsr_reg(1)  xor
                    lfsr_reg(0);

                -- STEP 2: Shift left and insert feedback
                next_lfsr :=
                    lfsr_reg(30 downto 0) & feedback;

                -- Prevent all-zero lockup
                if next_lfsr = x"00000000" then
                    next_lfsr := x"00000001";
                end if;

                lfsr_reg <= next_lfsr;

                -- STEP 3: Extract four 6-bit values
                s1 := to_integer(
                    unsigned(next_lfsr(5 downto 0))
                );

                s2 := to_integer(
                    unsigned(next_lfsr(11 downto 6))
                );

                s3 := to_integer(
                    unsigned(next_lfsr(17 downto 12))
                );

                s4 := to_integer(
                    unsigned(next_lfsr(23 downto 18))
                );

                -- STEP 4: Center noise around zero
                centered := s1 + s2 + s3 + s4 - 126;

                -- STEP 5: Apply selected noise level
                case noise_lvl is

                    when "00" =>
                        scaled := 0;

                    when "01" =>
                        scaled := centered * 75;

                    when "10" =>
                        scaled := centered * 190;

                    when "11" =>
                        scaled := centered * 360;

                    when others =>
                        scaled := 0;

                end case;

                -- STEP 6: Divide by 100 and round
                -- Match JavaScript Math.round behavior

                if scaled + 50 >= 0 then

                    rounded := (scaled + 50) / 100;

                else

                    rounded :=
                        -((-scaled - 50 + 99) / 100);

                end if;

                -- STEP 7: Convert to signed 12-bit output
                noise_sample <= to_signed(rounded, 12);

            end if;

        end if;

    end process;

end architecture rtl;
