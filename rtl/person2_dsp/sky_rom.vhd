
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.sky_rom_data_pkg.all;

entity sky_rom is
    port (
        clk         : in  std_logic;
        rst         : in  std_logic;
        sample_tick : in  std_logic;
        source_sel  : in  std_logic;
        rom_sample  : out signed(11 downto 0)
    );
end entity sky_rom;

architecture rtl of sky_rom is

    -- 12-bit address counter
    signal addr : unsigned(11 downto 0)
        := (others => '0');

    -- 13-bit combined address
    signal rom_addr : unsigned(12 downto 0);

    -- Memory containing our generated data
    signal rom : sky_memory_t := SKY_DATA;

    -- Request block RAM implementation
    attribute rom_style : string;
    attribute rom_style of rom : signal is "block";

begin

    -- Select Source A or Source B
    rom_addr(12) <= source_sel;
    rom_addr(11 downto 0) <= addr;

    -- Address counter
    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                addr <= (others => '0');
            elsif sample_tick = '1' then
                addr <= addr + 1;
            end if;
        end if;
    end process;

    -- Read a sample from ROM
    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '0' and sample_tick = '1' then
                rom_sample <= signed(
                    rom(to_integer(rom_addr))
                );
            end if;
        end if;
    end process;

end architecture rtl;
