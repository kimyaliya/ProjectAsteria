library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

package stardeck_pkg is
    -- Sample format: signed 12-bit
    constant SAMPLE_W : integer := 12;

    -- Screen: 640x480 visible, 800x525 total
    constant H_VISIBLE : integer := 640;
    constant V_VISIBLE : integer := 480;
    constant H_TOTAL   : integer := 800;
    constant V_TOTAL   : integer := 525;

    -- Threshold width (agree with Person 3)
    constant THRESH_W  : integer := 12;

    subtype sample_t is signed(SAMPLE_W-1 downto 0);
    
     -- Screen codes: control_fsm (P3) -> video (P1)
    constant SCREEN_BOOT     : std_logic_vector(1 downto 0) := "00";
    constant SCREEN_SCOPE    : std_logic_vector(1 downto 0) := "01";
    constant SCREEN_SETTINGS : std_logic_vector(1 downto 0) := "10";
    constant SCREEN_LOG      : std_logic_vector(1 downto 0) := "11";

    -- Rows of the settings screen (highlight_sel value)
    constant ROW_FILTER   : integer := 0;
    constant ROW_NOISE    : integer := 1;
    constant ROW_SOURCE   : integer := 2;
    constant ROW_THRESH   : integer := 3;
    constant ROW_SURPRISE : integer := 4;
    constant NUM_ROWS     : integer := 5;
end package stardeck_pkg;