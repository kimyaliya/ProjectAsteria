library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- Alert driver (Person 3): turns the 1-clock event_pulse into
--   * an LED that stays on for LED_TICKS clocks (visible flash)
--   * a short beep: a square wave on the buzzer pin for BEEP_TICKS clocks
-- A new event while an alert is running restarts both timers.
-- Defaults are for a 25 MHz clock: LED 0.5 s, beep 0.2 s at 1 kHz.
entity alert_driver is
    generic (
        LED_TICKS  : positive := 12_500_000;
        BEEP_TICKS : positive := 5_000_000;
        TONE_HALF  : positive := 12_500       -- clocks per half period: 25e6 / (2*1000)
    );
    port (
        clk_25m     : in  std_logic;
        rst         : in  std_logic;
        event_pulse : in  std_logic;
        led_alert   : out std_logic;
        buzzer      : out std_logic
    );
end entity alert_driver;

architecture Behavioral of alert_driver is
    signal led_cnt  : integer range 0 to LED_TICKS  := 0;
    signal beep_cnt : integer range 0 to BEEP_TICKS := 0;
    signal tone_cnt : integer range 0 to TONE_HALF  := 0;
    signal tone_q   : std_logic := '0';
begin

    led_alert <= '1' when led_cnt > 0 else '0';
    buzzer    <= tone_q when beep_cnt > 0 else '0';   -- idle pin stays low

    process(clk_25m)
    begin
        if rising_edge(clk_25m) then
            if rst = '1' then
                led_cnt  <= 0;
                beep_cnt <= 0;
                tone_cnt <= 0;
                tone_q   <= '0';
            else
                -- LED stretch: reload on event, then count down
                if event_pulse = '1' then
                    led_cnt <= LED_TICKS;
                elsif led_cnt > 0 then
                    led_cnt <= led_cnt - 1;
                end if;

                -- beep length + tone generator
                if event_pulse = '1' then
                    beep_cnt <= BEEP_TICKS;
                    tone_cnt <= 0;
                    tone_q   <= '0';
                elsif beep_cnt > 0 then
                    beep_cnt <= beep_cnt - 1;
                    if tone_cnt >= TONE_HALF - 1 then
                        tone_cnt <= 0;
                        tone_q   <= not tone_q;
                    else
                        tone_cnt <= tone_cnt + 1;
                    end if;
                else
                    tone_cnt <= 0;
                    tone_q   <= '0';
                end if;
            end if;
        end if;
    end process;

end architecture Behavioral;
