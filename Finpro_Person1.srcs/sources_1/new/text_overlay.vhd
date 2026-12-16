library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity text_overlay is
    port (
        clk         : in  std_logic;
        rst         : in  std_logic;
        pixel_x     : in  std_logic_vector(9 downto 0);
        pixel_y     : in  std_logic_vector(9 downto 0);
        threshold   : in  std_logic_vector(9 downto 0);
        event_pulse : in  std_logic;
        view_mode   : in  std_logic;
        src_sel     : in  std_logic;
        noise_lvl   : in  std_logic_vector(1 downto 0);
        text_on     : out std_logic;
        text_r      : out std_logic_vector(7 downto 0);
        text_g      : out std_logic_vector(7 downto 0);
        text_b      : out std_logic_vector(7 downto 0)
    );
end entity text_overlay;

architecture Behavioral of text_overlay is
    type glyph_t is array (0 to 15) of std_logic_vector(7 downto 0);
    type font_rom_t is array (0 to 43) of glyph_t;

    constant FONT_ROM : font_rom_t := (
        0  => (x"00",x"00",x"00",x"00",x"00",x"00",x"00",x"00",x"00",x"00",x"00",x"00",x"00",x"00",x"00",x"00"), -- ' '
        1  => (x"00",x"00",x"18",x"3C",x"66",x"66",x"66",x"7E",x"66",x"66",x"66",x"66",x"00",x"00",x"00",x"00"), -- 'A'
        2  => (x"00",x"00",x"7C",x"66",x"66",x"66",x"7C",x"66",x"66",x"66",x"66",x"7C",x"00",x"00",x"00",x"00"), -- 'B'
        3  => (x"00",x"00",x"3C",x"66",x"60",x"60",x"60",x"60",x"60",x"60",x"66",x"3C",x"00",x"00",x"00",x"00"), -- 'C'
        4  => (x"00",x"00",x"78",x"6C",x"66",x"66",x"66",x"66",x"66",x"66",x"6C",x"78",x"00",x"00",x"00",x"00"), -- 'D'
        5  => (x"00",x"00",x"7E",x"60",x"60",x"60",x"7C",x"60",x"60",x"60",x"60",x"7E",x"00",x"00",x"00",x"00"), -- 'E'
        6  => (x"00",x"00",x"7E",x"60",x"60",x"60",x"7C",x"60",x"60",x"60",x"60",x"60",x"00",x"00",x"00",x"00"), -- 'F'
        7  => (x"00",x"00",x"3C",x"66",x"60",x"60",x"6E",x"66",x"66",x"66",x"66",x"3E",x"00",x"00",x"00",x"00"), -- 'G'
        8  => (x"00",x"00",x"66",x"66",x"66",x"66",x"7E",x"66",x"66",x"66",x"66",x"66",x"00",x"00",x"00",x"00"), -- 'H'
        9  => (x"00",x"00",x"3C",x"18",x"18",x"18",x"18",x"18",x"18",x"18",x"18",x"3C",x"00",x"00",x"00",x"00"), -- 'I'
        10 => (x"00",x"00",x"1E",x"0C",x"0C",x"0C",x"0C",x"0C",x"6C",x"6C",x"6C",x"38",x"00",x"00",x"00",x"00"), -- 'J'
        11 => (x"00",x"00",x"66",x"6C",x"78",x"70",x"70",x"78",x"6C",x"66",x"66",x"66",x"00",x"00",x"00",x"00"), -- 'K'
        12 => (x"00",x"00",x"60",x"60",x"60",x"60",x"60",x"60",x"60",x"60",x"60",x"7E",x"00",x"00",x"00",x"00"), -- 'L'
        13 => (x"00",x"00",x"63",x"77",x"7F",x"6B",x"63",x"63",x"63",x"63",x"63",x"63",x"00",x"00",x"00",x"00"), -- 'M'
        14 => (x"00",x"00",x"66",x"76",x"7E",x"7E",x"6E",x"66",x"66",x"66",x"66",x"66",x"00",x"00",x"00",x"00"), -- 'N'
        15 => (x"00",x"00",x"3C",x"66",x"66",x"66",x"66",x"66",x"66",x"66",x"66",x"3C",x"00",x"00",x"00",x"00"), -- 'O'
        16 => (x"00",x"00",x"7C",x"66",x"66",x"66",x"7C",x"60",x"60",x"60",x"60",x"60",x"00",x"00",x"00",x"00"), -- 'P'
        17 => (x"00",x"00",x"3C",x"66",x"66",x"66",x"66",x"66",x"66",x"6E",x"3C",x"0E",x"00",x"00",x"00",x"00"), -- 'Q'
        18 => (x"00",x"00",x"7C",x"66",x"66",x"66",x"7C",x"78",x"6C",x"66",x"66",x"66",x"00",x"00",x"00",x"00"), -- 'R'
        19 => (x"00",x"00",x"3C",x"66",x"60",x"30",x"18",x"0C",x"06",x"06",x"66",x"3C",x"00",x"00",x"00",x"00"), -- 'S'
        20 => (x"00",x"00",x"7E",x"18",x"18",x"18",x"18",x"18",x"18",x"18",x"18",x"18",x"00",x"00",x"00",x"00"), -- 'T'
        21 => (x"00",x"00",x"66",x"66",x"66",x"66",x"66",x"66",x"66",x"66",x"66",x"3C",x"00",x"00",x"00",x"00"), -- 'U'
        22 => (x"00",x"00",x"66",x"66",x"66",x"66",x"66",x"66",x"66",x"3C",x"18",x"18",x"00",x"00",x"00",x"00"), -- 'V'
        23 => (x"00",x"00",x"63",x"63",x"63",x"63",x"63",x"6B",x"7F",x"77",x"63",x"63",x"00",x"00",x"00",x"00"), -- 'W'
        24 => (x"00",x"00",x"66",x"66",x"3C",x"18",x"18",x"3C",x"66",x"66",x"66",x"66",x"00",x"00",x"00",x"00"), -- 'X'
        25 => (x"00",x"00",x"66",x"66",x"66",x"3C",x"18",x"18",x"18",x"18",x"18",x"18",x"00",x"00",x"00",x"00"), -- 'Y'
        26 => (x"00",x"00",x"7E",x"06",x"0C",x"18",x"30",x"60",x"60",x"60",x"60",x"7E",x"00",x"00",x"00",x"00"), -- 'Z'
        27 => (x"00",x"00",x"3C",x"66",x"6E",x"76",x"66",x"66",x"66",x"66",x"66",x"3C",x"00",x"00",x"00",x"00"), -- '0'
        28 => (x"00",x"00",x"18",x"38",x"78",x"18",x"18",x"18",x"18",x"18",x"18",x"7E",x"00",x"00",x"00",x"00"), -- '1'
        29 => (x"00",x"00",x"3C",x"66",x"06",x"0C",x"18",x"30",x"60",x"60",x"66",x"7E",x"00",x"00",x"00",x"00"), -- '2'
        30 => (x"00",x"00",x"3C",x"66",x"06",x"06",x"1C",x"06",x"06",x"06",x"66",x"3C",x"00",x"00",x"00",x"00"), -- '3'
        31 => (x"00",x"00",x"0C",x"1C",x"3C",x"6C",x"6C",x"7E",x"0C",x"0C",x"0C",x"1E",x"00",x"00",x"00",x"00"), -- '4'
        32 => (x"00",x"00",x"7E",x"60",x"60",x"7C",x"06",x"06",x"06",x"06",x"66",x"3C",x"00",x"00",x"00",x"00"), -- '5'
        33 => (x"00",x"00",x"3C",x"60",x"60",x"7C",x"66",x"66",x"66",x"66",x"66",x"3C",x"00",x"00",x"00",x"00"), -- '6'
        34 => (x"00",x"00",x"7E",x"66",x"06",x"0C",x"18",x"18",x"18",x"18",x"18",x"18",x"00",x"00",x"00",x"00"), -- '7'
        35 => (x"00",x"00",x"3C",x"66",x"66",x"66",x"3C",x"66",x"66",x"66",x"66",x"3C",x"00",x"00",x"00",x"00"), -- '8'
        36 => (x"00",x"00",x"3C",x"66",x"66",x"66",x"3E",x"06",x"06",x"06",x"0C",x"38",x"00",x"00",x"00",x"00"), -- '9'
        37 => (x"00",x"00",x"00",x"00",x"18",x"18",x"00",x"00",x"00",x"18",x"18",x"00",x"00",x"00",x"00",x"00"), -- ':'
        38 => (x"00",x"00",x"00",x"00",x"18",x"18",x"7E",x"18",x"18",x"00",x"00",x"00",x"00",x"00",x"00",x"00"), -- '+'
        39 => (x"00",x"00",x"00",x"00",x"00",x"00",x"7E",x"00",x"00",x"00",x"00",x"00",x"00",x"00",x"00",x"00"), -- '-'
        40 => (x"00",x"00",x"00",x"66",x"3C",x"FF",x"3C",x"66",x"00",x"00",x"00",x"00",x"00",x"00",x"00",x"00"), -- '*'
        41 => (x"00",x"00",x"18",x"18",x"18",x"18",x"18",x"18",x"00",x"18",x"18",x"00",x"00",x"00",x"00",x"00"), -- '!'
        42 => (x"00",x"00",x"3C",x"30",x"30",x"30",x"30",x"30",x"30",x"30",x"30",x"3C",x"00",x"00",x"00",x"00"), -- '['
        43 => (x"00",x"00",x"3C",x"0C",x"0C",x"0C",x"0C",x"0C",x"0C",x"0C",x"0C",x"3C",x"00",x"00",x"00",x"00")  -- ']'
    );

    -- 16x16 Star Mascot ROM: 0=transparent, 1=bright yellow, 2=warm gold/orange, 3=highlight white, 4=brown outline, 5=eye black
    type star_row_t is array (0 to 15) of integer range 0 to 5;
    type star_rom_t is array (0 to 15) of star_row_t;

    -- updated star mascot
    constant STAR_ROM : star_rom_t := (
        0  => (0,0,0,0,0,0,0,4,4,0,0,0,0,0,0,0),
        1  => (0,0,0,0,0,0,4,3,1,4,0,0,0,0,0,0),
        2  => (0,0,0,0,0,0,4,1,1,4,0,0,0,0,0,0),
        3  => (0,4,4,4,4,4,1,1,1,1,4,4,4,4,4,0),
        4  => (4,3,1,1,1,1,1,1,1,1,1,1,1,1,4,0),
        5  => (0,4,1,1,1,5,1,1,1,5,1,1,1,4,0,0),
        6  => (0,0,4,1,1,5,1,1,1,5,1,1,4,0,0,0),
        7  => (0,0,0,4,1,1,1,1,1,1,1,2,4,0,0,0),
        8  => (0,0,0,4,1,1,1,2,2,1,1,2,4,0,0,0),
        9  => (0,0,4,1,1,1,2,0,0,2,1,1,2,4,0,0),
        10 => (0,4,1,1,2,2,0,0,0,0,2,2,1,2,4,0),
        11 => (0,4,1,2,0,0,0,0,0,0,0,0,2,2,4,0),
        12 => (4,1,2,0,0,0,0,0,0,0,0,0,0,2,4,0),
        13 => (4,4,4,0,0,0,0,0,0,0,0,0,0,4,4,0),
        14 => (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
        15 => (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0)
    );

    constant STAR_X_MIN : integer := 192;
    constant STAR_Y_MIN : integer := 72;

    function char_to_code(c : character) return integer is
    begin
        case c is
            when 'A' => return 1;  
            when 'B' => return 2;  
            when 'C' => return 3;
            when 'D' => return 4;  
            when 'E' => return 5;  
            when 'F' => return 6;
            when 'G' => return 7;  
            when 'H' => return 8;  
            when 'I' => return 9;
            when 'J' => return 10; 
            when 'K' => return 11; 
            when 'L' => return 12;
            when 'M' => return 13; 
            when 'N' => return 14; 
            when 'O' => return 15;
            when 'P' => return 16; 
            when 'Q' => return 17; 
            when 'R' => return 18;
            when 'S' => return 19; 
            when 'T' => return 20; 
            when 'U' => return 21;
            when 'V' => return 22; 
            when 'W' => return 23; 
            when 'X' => return 24;
            when 'Y' => return 25; 
            when 'Z' => return 26;
            when '0' => return 27; 
            when '1' => return 28; 
            when '2' => return 29;
            when '3' => return 30; 
            when '4' => return 31; 
            when '5' => return 32;
            when '6' => return 33; 
            when '7' => return 34; 
            when '8' => return 35;
            when '9' => return 36;
            when ':' => return 37; 
            when '+' => return 38; 
            when '-' => return 39;
            when '*' => return 40; 
            when '!' => return 41; 
            when '[' => return 42;
            when ']' => return 43;
            when others => return 0;
        end case;
    end function;

    constant TITLE_STR  : string(1 to 8)  := "STARDECK";
    constant MODE0_STR  : string(1 to 12) := "MODE:RAW+CLN";
    constant MODE1_STR  : string(1 to 12) := "MODE:CLEAN  ";
    constant BANNER_STR : string(1 to 24) := "SIGNAL DETECTED! >-<";
    constant FOOTER_STR : string(1 to 55) := "[BTN0] MODE   [BTN1] THR+   [BTN2] NOISE   [BTN3] FLARE";

    constant ALERT_HOLD_MAX : integer := 50000000;
    signal alert_timer      : integer range 0 to ALERT_HOLD_MAX := 0;

    signal bcd_thou : integer range 0 to 9 := 0;
    signal bcd_hund : integer range 0 to 9 := 5;
    signal bcd_tens : integer range 0 to 9 := 1;
    signal bcd_ones : integer range 0 to 9 := 2;
begin
    process(clk)
        variable px        : integer;
        variable py        : integer;
        variable code      : integer;
        variable char_idx  : integer;
        variable glyph_r   : integer;
        variable glyph_c   : integer;
        variable ink       : std_logic;
        variable star_px   : integer;
        variable star_py   : integer;
        variable star_code : integer range 0 to 5;
        variable shift_reg : unsigned(25 downto 0);
    begin
        if rising_edge(clk) then
            if rst = '1' then
                alert_timer <= 0;
                bcd_thou    <= 0;
                bcd_hund    <= 5;
                bcd_tens    <= 1;
                bcd_ones    <= 2;
                text_on     <= '0';
                text_r      <= (others => '0');
                text_g      <= (others => '0');
                text_b      <= (others => '0');
            else
                if event_pulse = '1' then
                    alert_timer <= ALERT_HOLD_MAX;
                elsif alert_timer > 0 then
                    alert_timer <= alert_timer - 1;
                end if;

                shift_reg := (others => '0');
                shift_reg(9 downto 0) := unsigned(threshold);
                for i in 0 to 9 loop
                    if shift_reg(13 downto 10) >= 5 then
                        shift_reg(13 downto 10) := shift_reg(13 downto 10) + 3;
                    end if;
                    if shift_reg(17 downto 14) >= 5 then
                        shift_reg(17 downto 14) := shift_reg(17 downto 14) + 3;
                    end if;
                    if shift_reg(21 downto 18) >= 5 then
                        shift_reg(21 downto 18) := shift_reg(21 downto 18) + 3;
                    end if;
                    if shift_reg(25 downto 22) >= 5 then
                        shift_reg(25 downto 22) := shift_reg(25 downto 22) + 3;
                    end if;
                    shift_reg := shift_reg(24 downto 0) & '0';
                end loop;
                bcd_ones <= to_integer(shift_reg(13 downto 10));
                bcd_tens <= to_integer(shift_reg(17 downto 14));
                bcd_hund <= to_integer(shift_reg(21 downto 18));
                bcd_thou <= to_integer(shift_reg(25 downto 22));

                px        := to_integer(unsigned(pixel_x));
                py        := to_integer(unsigned(pixel_y));
                code      := 0;
                ink       := '0';
                star_code := 0;

                -- TOP
                if (px < 640) and (py < 40) then
                    text_on <= '1';

                    if (py >= 12) and (py <= 27) then
                        glyph_r := py - 12;

                        -- "STARDECK" 
                        if (px >= 16) and (px <= 79) then
                            char_idx := (px - 16) / 8;
                            glyph_c  := (px - 16) mod 8;
                            code     := char_to_code(TITLE_STR(char_idx + 1));

                        -- "MODE:RAW+CLN" or "MODE:CLEAN  " 
                        elsif (px >= 112) and (px <= 207) then
                            char_idx := (px - 112) / 8;
                            glyph_c  := (px - 112) mod 8;
                            if view_mode = '0' then
                                code := char_to_code(MODE0_STR(char_idx + 1));
                            else
                                code := char_to_code(MODE1_STR(char_idx + 1));
                            end if;

                        -- "SRC:A" or "SRC:B" 
                        elsif (px >= 240) and (px <= 279) then
                            char_idx := (px - 240) / 8;
                            glyph_c  := (px - 240) mod 8;
                            case char_idx is
                                when 0 => code := 19; -- 'S'
                                when 1 => code := 18; -- 'R'
                                when 2 => code := 3;  -- 'C'
                                when 3 => code := 37; -- ':'
                                when others =>
                                    if src_sel = '0' then code := 1; else code := 2; end if;
                            end case;

                        -- "NOISE:0..3" 
                        elsif (px >= 312) and (px <= 367) then
                            char_idx := (px - 312) / 8;
                            glyph_c  := (px - 312) mod 8;
                            case char_idx is
                                when 0 => code := 14; -- 'N'
                                when 1 => code := 15; -- 'O'
                                when 2 => code := 9;  -- 'I'
                                when 3 => code := 19; -- 'S'
                                when 4 => code := 5;  -- 'E'
                                when 5 => code := 37; -- ':'
                                when others => code := 27 + to_integer(unsigned(noise_lvl));
                            end case;

                        -- "THR:0512" 
                        elsif (px >= 408) and (px <= 471) then
                            char_idx := (px - 408) / 8;
                            glyph_c  := (px - 408) mod 8;
                            case char_idx is
                                when 0 => code := 20; -- 'T'
                                when 1 => code := 8;  -- 'H'
                                when 2 => code := 18; -- 'R'
                                when 3 => code := 37; -- ':'
                                when 4 => code := 27 + bcd_thou;
                                when 5 => code := 27 + bcd_hund;
                                when 6 => code := 27 + bcd_tens;
                                when others => code := 27 + bcd_ones;
                            end case;
                        end if;

                        if code /= 0 then
                            ink := FONT_ROM(code)(glyph_r)(7 - glyph_c);
                        end if;
                    end if;

                    if ink = '1' then
                        if px <= 79 then
                            -- CYAAN
                            text_r <= x"00";
                            text_g <= x"F5";
                            text_b <= x"FF";
                        else
                            -- whiet
                            text_r <= x"F1";
                            text_g <= x"F5";
                            text_b <= x"F9";
                        end if;
                    elsif py = 39 then
                        text_r <= x"2D";
                        text_g <= x"41";
                        text_b <= x"5F";
                    else
                        text_r <= x"0B";
                        text_g <= x"12";
                        text_b <= x"21";
                    end if;

                -- ALERT banner
                elsif (alert_timer > 0) and (px >= 180) and (px <= 459) and (py >= 64) and (py <= 95) then
                    text_on <= '1';

                    if (px >= STAR_X_MIN) and (px < STAR_X_MIN + 16) and (py >= STAR_Y_MIN) and (py < STAR_Y_MIN + 16) then
                        star_px   := px - STAR_X_MIN;
                        star_py   := py - STAR_Y_MIN;
                        star_code := STAR_ROM(star_py)(star_px);
                    end if;

                    if (py >= 72) and (py <= 87) and (px >= 224) and (px <= 415) then
                        glyph_r  := py - 72;
                        char_idx := (px - 224) / 8;
                        glyph_c  := (px - 224) mod 8;
                        code     := char_to_code(BANNER_STR(char_idx + 1));
                        if code /= 0 then
                            ink := FONT_ROM(code)(glyph_r)(7 - glyph_c);
                        end if;
                    end if;

                    if (py = 64) or (py = 95) or (px = 180) or (px = 459) then
                        -- strawberry pink
                        text_r <= x"F9";
                        text_g <= x"D1";
                        text_b <= x"D9";
                    elsif star_code /= 0 then
                        case star_code is
                            when 1 =>
                                -- bright star yellow
                                text_r <= x"FF";
                                text_g <= x"E6";
                                text_b <= x"00";
                            when 2 =>
                                -- orange shading
                                text_r <= x"F5";
                                text_g <= x"9E";
                                text_b <= x"0B";
                            when 3 =>
                                -- highlight white
                                text_r <= x"FF";
                                text_g <= x"FA";
                                text_b <= x"CD";
                            when 4 =>
                                -- brown outline
                                text_r <= x"78";
                                text_g <= x"35";
                                text_b <= x"0F";
                            when others =>
                                -- eye black
                                text_r <= x"00";
                                text_g <= x"00";
                                text_b <= x"00";
                        end case;
                    elsif ink = '1' then
                        -- pinky pinky text
                        text_r <= x"F9";
                        text_g <= x"D1";
                        text_b <= x"D9";
                    else
                        -- carry my matcha 
                        text_r <= x"83";
                        text_g <= x"8F";
                        text_b <= x"58";
                    end if;

                -- the controls
                elsif (px < 640) and (py >= 440) and (py < 480) then
                    text_on <= '1';

                    if (py >= 452) and (py <= 467) and (px >= 100) and (px <= 539) then
                        glyph_r  := py - 452;
                        char_idx := (px - 100) / 8;
                        glyph_c  := (px - 100) mod 8;
                        code     := char_to_code(FOOTER_STR(char_idx + 1));
                        if code /= 0 then
                            ink := FONT_ROM(code)(glyph_r)(7 - glyph_c);
                        end if;
                    end if;

                    if ink = '1' then
                        text_r <= x"CB";
                        text_g <= x"D5";
                        text_b <= x"E1";
                    elsif py = 440 then
                        text_r <= x"2D";
                        text_g <= x"41";
                        text_b <= x"5F";
                    else
                        text_r <= x"0B";
                        text_g <= x"12";
                        text_b <= x"21";
                    end if;

                -- transparent outside HUD / Banner / Footer
                else
                    text_on <= '0';
                    text_r  <= (others => '0');
                    text_g  <= (others => '0');
                    text_b  <= (others => '0');
                end if;
            end if;
        end if;
    end process;
end architecture Behavioral;