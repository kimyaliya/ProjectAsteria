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
end package stardeck_pkg;