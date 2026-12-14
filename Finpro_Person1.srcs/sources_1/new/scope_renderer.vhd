library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity scope_renderer is
    port (
        clk          : in  std_logic;
        rst          : in  std_logic;
        pixel_x      : in  std_logic_vector(9 downto 0);
        pixel_y      : in  std_logic_vector(9 downto 0);
        raw_sample   : in  std_logic_vector(9 downto 0);
        clean_sample : in  std_logic_vector(9 downto 0);
        sample_valid : in  std_logic;
        threshold    : in  std_logic_vector(9 downto 0);
        view_mode    : in  std_logic; 
        scope_on     : out std_logic;
        scope_r      : out std_logic_vector(7 downto 0);
        scope_g      : out std_logic_vector(7 downto 0);
        scope_b      : out std_logic_vector(7 downto 0)
    );
end entity scope_renderer;

architecture Behavioral of scope_renderer is
    type wave_ram_t is array (0 to 1023) of std_logic_vector(17 downto 0);
    signal wave_ram : wave_ram_t := (others => std_logic_vector(to_unsigned(240, 9)) & std_logic_vector(to_unsigned(240, 9)));
    attribute ram_style : string;
    attribute ram_style of wave_ram : signal is "block";

    constant SCROLL_DIV : integer := 208333;
    signal scroll_cnt   : integer range 0 to SCROLL_DIV - 1 := 0;
    signal wr_ptr       : integer range 0 to 639 := 0;

    signal latched_raw   : unsigned(9 downto 0) := to_unsigned(512, 10);
    signal latched_clean : unsigned(9 downto 0) := to_unsigned(512, 10);

    signal rd_addr    : integer range 0 to 1023 := 0;
    signal ram_dout   : std_logic_vector(17 downto 0) := (others => '0');
    signal prev_raw_y : integer range 0 to 479 := 240;
    signal prev_cln_y : integer range 0 to 479 := 240;

    function sample_to_y(s : unsigned(9 downto 0)) return unsigned is
        variable prod : unsigned(18 downto 0);
    begin
        prod := s * to_unsigned(399, 9);
        return to_unsigned(439, 9) - prod(18 downto 10);
    end function;
begin
    process(pixel_x, wr_ptr)
        variable px     : integer;
        variable next_x : integer;
        variable sum    : integer;
    begin
        px := to_integer(unsigned(pixel_x));
        if px < 639 then
            next_x := px + 1;
        else
            next_x := 0;
        end if;

        sum := wr_ptr + next_x;
        if sum >= 640 then
            rd_addr <= sum - 640;
        else
            rd_addr <= sum;
        end if;
    end process;

    process(clk)
        variable px         : integer;
        variable py         : integer;
        variable curr_raw_y : integer;
        variable curr_cln_y : integer;
        variable raw_min    : integer;
        variable raw_max    : integer;
        variable cln_min    : integer;
        variable cln_max    : integer;
        variable thr_y      : integer;
        variable new_raw_y  : unsigned(8 downto 0);
        variable new_cln_y  : unsigned(8 downto 0);
    begin
        if rising_edge(clk) then
            if rst = '1' then
                scroll_cnt    <= 0;
                wr_ptr        <= 0;
                latched_raw   <= to_unsigned(512, 10);
                latched_clean <= to_unsigned(512, 10);
                prev_raw_y    <= 240;
                prev_cln_y    <= 240;
                scope_on      <= '0';
                scope_r       <= (others => '0');
                scope_g       <= (others => '0');
                scope_b       <= (others => '0');
            else
                if sample_valid = '1' then
                    latched_raw   <= unsigned(raw_sample);
                    latched_clean <= unsigned(clean_sample);
                end if;

                if scroll_cnt = SCROLL_DIV - 1 then
                    scroll_cnt <= 0;
                    new_raw_y  := sample_to_y(latched_raw);
                    new_cln_y  := sample_to_y(latched_clean);
                    wave_ram(wr_ptr) <= std_logic_vector(new_raw_y) & std_logic_vector(new_cln_y);
                    if wr_ptr = 639 then
                        wr_ptr <= 0;
                    else
                        wr_ptr <= wr_ptr + 1;
                    end if;
                else
                    scroll_cnt <= scroll_cnt + 1;
                end if;

                ram_dout <= wave_ram(rd_addr);

                px := to_integer(unsigned(pixel_x));
                py := to_integer(unsigned(pixel_y));

                curr_raw_y := to_integer(unsigned(ram_dout(17 downto 9)));
                curr_cln_y := to_integer(unsigned(ram_dout(8 downto 0)));

                if px = 0 then
                    raw_min := curr_raw_y;
                    raw_max := curr_raw_y;
                    cln_min := curr_cln_y;
                    cln_max := curr_cln_y;
                else
                    if prev_raw_y < curr_raw_y then
                        raw_min := prev_raw_y;
                        raw_max := curr_raw_y;
                    else
                        raw_min := curr_raw_y;
                        raw_max := prev_raw_y;
                    end if;

                    if prev_cln_y < curr_cln_y then
                        cln_min := prev_cln_y;
                        cln_max := curr_cln_y;
                    else
                        cln_min := curr_cln_y;
                        cln_max := prev_cln_y;
                    end if;
                end if;

                if px < 640 then
                    prev_raw_y <= curr_raw_y;
                    prev_cln_y <= curr_cln_y;
                end if;

                thr_y := to_integer(sample_to_y(unsigned(threshold)));

                if (px < 640) and (py >= 40) and (py <= 439) then
                    scope_on <= '1';

                    -- blue
                    if (py >= cln_min - 1) and (py <= cln_max + 1) then
                        scope_r <= x"20";
                        scope_g <= x"A8";
                        scope_b <= x"FF";

                    -- PINK!!! >_<
                    elsif (view_mode = '0') and (py >= raw_min) and (py <= raw_max) then
                        scope_r <= x"FF";
                        scope_g <= x"4D";
                        scope_b <= x"B8";

                    -- PURPLLLEEEE
                    elsif (py = thr_y) and (pixel_x(3) = '0') then
                        scope_r <= x"B8";
                        scope_g <= x"4D";
                        scope_b <= x"FF";

                    -- 4. Center Crosshairs & Border Lines
                    elsif (py = 40) or (py = 439) or (py = 240) or (px = 320) then
                        scope_r <= x"26";
                        scope_g <= x"34";
                        scope_b <= x"4A";

                    -- 5. Major Grid Lines (every 64 px X, 50 px Y)
                    elsif ((px mod 64) = 0) or (((py - 40) mod 50) = 0) then
                        scope_r <= x"16";
                        scope_g <= x"20";
                        scope_b <= x"30";

                    -- 6. Space-Black Scope Canvas
                    else
                        scope_r <= x"05";
                        scope_g <= x"08";
                        scope_b <= x"0F";
                    end if;
                else
                    scope_on <= '0';
                    scope_r  <= (others => '0');
                    scope_g  <= (others => '0');
                    scope_b  <= (others => '0');
                end if;
            end if;
        end if;
    end process;
end architecture Behavioral;