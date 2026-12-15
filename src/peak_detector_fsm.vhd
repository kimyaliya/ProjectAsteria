library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use ieee.numeric_std.all;

entity peak_detector_fsm is
    generic (
        COOLDOWN_SAMPLES : positive := 16;
        DROP_MARGIN      : signed(11 downto 0) := to_signed(32, 12);
        DROP_TOL_SAMPLES : positive := 3
    );
    port (
        clk_25m      : in  std_logic;
        rst          : in  std_logic;
        sample_tick  : in  std_logic;
        filter_en    : in  std_logic;
        raw_sample   : in  std_logic_vector(11 downto 0);
        clean_sample : in  std_logic_vector(11 downto 0);
        threshold    : in  std_logic_vector(11 downto 0);
        event_pulse  : out std_logic;
        event_amp    : out std_logic_vector(11 downto 0);
        state_dbg    : out std_logic_vector(1 downto 0) -- optional
    );
end entity peak_detector_fsm;

architecture Behavioral of peak_detector_fsm is
    type state_type is (IDLE, RISING, PEAK, COOLDOWN);

    signal state       : state_type := IDLE;
    signal active_samp : signed(11 downto 0) := (others => '0');
    signal thresh_s    : signed(11 downto 0) := (others => '0');
    signal peak_val    : signed(11 downto 0) := (others => '0');
    signal cool_cnt    : integer range 0 to COOLDOWN_SAMPLES := 0;
    signal drop_cnt    : integer range 0 to DROP_TOL_SAMPLES := 0;
begin

    -- choose filtered or raw sample depending on filter_en
    active_samp <= signed(clean_sample) when filter_en = '1' else signed(raw_sample);
    thresh_s    <= signed(threshold);

    state_dbg <= "00" when state = IDLE     else
                 "01" when state = RISING   else
                 "10" when state = PEAK     else
                 "11";

    process(clk_25m)
    begin
        if rising_edge(clk_25m) then
            if rst = '1' then
                state       <= IDLE;
                peak_val    <= (others => '0');
                event_amp   <= (others => '0');
                event_pulse <= '0';
                cool_cnt    <= 0;
                drop_cnt    <= 0;
            else
                -- keep event_pulse strictly 1 clock wide
                event_pulse <= '0';

                case state is
                    when IDLE =>
                        drop_cnt <= 0;
                        cool_cnt <= 0;
                        if sample_tick = '1' then
                            if active_samp > thresh_s then
                                peak_val <= active_samp;
                                state    <= RISING;
                            end if;
                        end if;

                    when RISING =>
                        if sample_tick = '1' then
                            if active_samp > peak_val then
                                -- found a higher point, keep tracking
                                peak_val <= active_samp;
                                drop_cnt <= 0;
                            else
                                if active_samp <= thresh_s then
                                    -- back under threshold, lock in the peak
                                    state <= PEAK;
                                elsif (resize(peak_val, 13) - resize(active_samp, 13)) >= resize(DROP_MARGIN, 13) then
                                    -- clear drop from the peak
                                    state <= PEAK;
                                else
                                    -- Tiny wiggle ? give it a few samples before calling the peak
                                    if drop_cnt >= DROP_TOL_SAMPLES - 1 then
                                        state <= PEAK;
                                    else
                                        drop_cnt <= drop_cnt + 1;
                                    end if;
                                end if;
                            end if;
                        end if;

                    when PEAK =>
                        -- aave peak amplitude and fire a 1-cycle pulse
                        event_amp   <= std_logic_vector(peak_val);
                        event_pulse <= '1';
                        cool_cnt    <= 0;
                        state       <= COOLDOWN;

                    when COOLDOWN =>
                        -- ignore extra samples for a bit so ripples won't re-trigger
                        if sample_tick = '1' then
                            if cool_cnt >= COOLDOWN_SAMPLES - 1 then
                                cool_cnt <= 0;
                                state    <= IDLE;
                            else
                                cool_cnt <= cool_cnt + 1;
                            end if;
                        end if;
                end case;
            end if;
        end if;
    end process;

end architecture Behavioral;