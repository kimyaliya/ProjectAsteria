library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity video_timing_gen is
    port (
        clk        : in  std_logic; 
        rst        : in  std_logic; 
        pixel_x    : out std_logic_vector(9 downto 0);
        pixel_y    : out std_logic_vector(9 downto 0);
        hsync      : out std_logic;
        vsync      : out std_logic;
        video_on   : out std_logic;
        frame_tick : out std_logic
    );
end entity video_timing_gen;

architecture Behavioral of video_timing_gen is
    constant H_ACTIVE : integer := 640;
    constant H_FP     : integer := 16;
    constant H_SYNC   : integer := 96;
    constant H_BP     : integer := 48;
    constant H_TOTAL  : integer := H_ACTIVE + H_FP + H_SYNC + H_BP; 

    constant V_ACTIVE : integer := 480;
    constant V_FP     : integer := 10;
    constant V_SYNC   : integer := 2;
    constant V_BP     : integer := 33;
    constant V_TOTAL  : integer := V_ACTIVE + V_FP + V_SYNC + V_BP; 

    signal h_cnt : integer range 0 to H_TOTAL - 1 := 0;
    signal v_cnt : integer range 0 to V_TOTAL - 1 := 0;
begin
    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                h_cnt <= 0;
                v_cnt <= 0;
            else
                if h_cnt = H_TOTAL - 1 then
                    h_cnt <= 0;
                    if v_cnt = V_TOTAL - 1 then
                        v_cnt <= 0;
                    else
                        v_cnt <= v_cnt + 1;
                    end if;
                else
                    h_cnt <= h_cnt + 1;
                end if;
            end if;
        end if;
    end process;

    pixel_x <= std_logic_vector(to_unsigned(h_cnt, 10));
    pixel_y <= std_logic_vector(to_unsigned(v_cnt, 10));

    hsync <= '0' when (h_cnt >= H_ACTIVE + H_FP) and (h_cnt < H_ACTIVE + H_FP + H_SYNC) else '1';
    vsync <= '0' when (v_cnt >= V_ACTIVE + V_FP) and (v_cnt < V_ACTIVE + V_FP + V_SYNC) else '1';

    video_on   <= '1' when (h_cnt < H_ACTIVE) and (v_cnt < V_ACTIVE) else '0';
    frame_tick <= '1' when (h_cnt = 0) and (v_cnt = V_ACTIVE) else '0';
end architecture Behavioral;