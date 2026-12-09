library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity stardeck_top is
    Port ( clk : in  STD_LOGIC;
           led : out STD_LOGIC_VECTOR (3 downto 0) );
end stardeck_top;

architecture Behavioral of stardeck_top is
    signal counter : unsigned(26 downto 0) := (others => '0');
begin
    process(clk)
    begin
        if rising_edge(clk) then
            counter <= counter + 1;
        end if;
    end process;

    led(0) <= counter(26);
    led(3 downto 1) <= (others => '0');
end Behavioral;