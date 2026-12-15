library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use ieee.numeric_std.all;

entity input_conditioner is
    generic (
        DEBOUNCE_TICKS : positive := 375_000;
        ACTIVE_LOW     : boolean  := false
    );
    port (
        clk_25m   : in  std_logic;
        rst       : in  std_logic; -- active-high sync reset
        raw_btn   : in  std_logic; -- bouncy button input from outside
        pulse_out : out std_logic; -- 1-clock pulse when a press is confirmed
        level_out : out std_logic  -- debounced button state
    );
end entity input_conditioner;

architecture Behavioral of input_conditioner is
    -- 2-Flip Flop sync chain to avoid metastability from async button presses
    signal sync_ff1, sync_ff2 : std_logic := '0';
    signal btn_norm           : std_logic := '0';

    signal deb_state          : std_logic := '0';
    signal deb_cnt            : integer range 0 to DEBOUNCE_TICKS := 0;
    signal deb_state_prev     : std_logic := '0';
begin

    -- flip polarity if the input is active-low so internal logic always sees '1' as pressed
    btn_norm <= not sync_ff2 when ACTIVE_LOW else sync_ff2;

    process(clk_25m)
    begin
        if rising_edge(clk_25m) then
            if rst = '1' then
                sync_ff1       <= '0';
                sync_ff2       <= '0';
                deb_state      <= '0';
                deb_cnt        <= 0;
                deb_state_prev <= '0';
                pulse_out      <= '0';
            else
                -- Synchronize raw button into clk_25m domain
                sync_ff1 <= raw_btn;
                sync_ff2 <= sync_ff1;

                -- Debounce counter: wait until input stays different long enough
                if btn_norm = deb_state then
                    deb_cnt <= 0;
                else
                    if deb_cnt >= DEBOUNCE_TICKS - 1 then
                        deb_state <= btn_norm;
                        deb_cnt   <= 0;
                    else
                        deb_cnt <= deb_cnt + 1;
                    end if;
                end if;

                -- fire a 1-cycle pulse on rising edge of debounced state
                deb_state_prev <= deb_state;
                if (deb_state = '1') and (deb_state_prev = '0') then
                    pulse_out <= '1';
                else
                    pulse_out <= '0';
                end if;
            end if;
        end if;
    end process;

    level_out <= deb_state;

end architecture Behavioral;