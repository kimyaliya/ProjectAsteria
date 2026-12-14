library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Person 3's whole part in one block, so the top level only instantiates this:
--   8 x input_conditioner (6 buttons + 2 switches) -> control_fsm
--   peak_detector_fsm (reads the settings) -> alert_driver
entity control_block is
    generic (
        DEBOUNCE_TICKS   : positive := 375_000;   -- 15 ms at 25 MHz
        BTN_ACTIVE_LOW   : boolean  := true;      -- buttons to GND with pull-ups
        SW_ACTIVE_LOW    : boolean  := true;
        BOOT_FRAMES      : positive := 120;
        COOLDOWN_SAMPLES : positive := 16;
        LED_TICKS        : positive := 12_500_000;
        BEEP_TICKS       : positive := 5_000_000;
        TONE_HALF        : positive := 12_500
    );
    port (
        clk_25m       : in  std_logic;
        rst           : in  std_logic;
        frame_tick    : in  std_logic;
        sample_tick   : in  std_logic;
        raw_sample    : in  std_logic_vector(11 downto 0);
        clean_sample  : in  std_logic_vector(11 downto 0);
        -- raw pins from the console
        btn_left      : in  std_logic;
        btn_right     : in  std_logic;
        btn_up        : in  std_logic;
        btn_down      : in  std_logic;
        btn_select    : in  std_logic;
        btn_inject    : in  std_logic;
        sw_filter     : in  std_logic;
        sw_surprise   : in  std_logic;
        -- to Person 1 (video)
        screen_sel    : out std_logic_vector(1 downto 0);
        highlight_sel : out std_logic_vector(2 downto 0);
        -- settings
        filter_en     : out std_logic;
        noise_lvl     : out std_logic_vector(1 downto 0);
        source_sel    : out std_logic;
        threshold     : out std_logic_vector(11 downto 0);
        surprise_en   : out std_logic;
        inject_pulse  : out std_logic;
        -- detection
        event_pulse   : out std_logic;
        event_amp     : out std_logic_vector(11 downto 0);
        -- console feedback
        led_alert     : out std_logic;
        buzzer        : out std_logic
    );
end entity control_block;

architecture Behavioral of control_block is
    signal btn_raw_v : std_logic_vector(5 downto 0);
    signal btn_p     : std_logic_vector(5 downto 0);  -- 0 left,1 right,2 up,3 down,4 select,5 inject
    signal sw_raw_v  : std_logic_vector(1 downto 0);
    signal sw_lvl    : std_logic_vector(1 downto 0);  -- 0 filter, 1 surprise

    signal filter_i    : std_logic;
    signal threshold_i : std_logic_vector(11 downto 0);
    signal event_i     : std_logic;
begin
    btn_raw_v <= btn_inject & btn_select & btn_down & btn_up & btn_right & btn_left;
    sw_raw_v  <= sw_surprise & sw_filter;

    gen_btn : for i in 0 to 5 generate
        u_cond : entity work.input_conditioner
            generic map (DEBOUNCE_TICKS => DEBOUNCE_TICKS, ACTIVE_LOW => BTN_ACTIVE_LOW)
            port map (clk_25m => clk_25m, rst => rst, raw_btn => btn_raw_v(i),
                      pulse_out => btn_p(i), level_out => open);
    end generate;

    gen_sw : for i in 0 to 1 generate
        u_cond : entity work.input_conditioner
            generic map (DEBOUNCE_TICKS => DEBOUNCE_TICKS, ACTIVE_LOW => SW_ACTIVE_LOW)
            port map (clk_25m => clk_25m, rst => rst, raw_btn => sw_raw_v(i),
                      pulse_out => open, level_out => sw_lvl(i));
    end generate;

    u_ctrl : entity work.control_fsm
        generic map (BOOT_FRAMES => BOOT_FRAMES)
        port map (
            clk_25m => clk_25m, rst => rst, frame_tick => frame_tick,
            btn_left => btn_p(0), btn_right => btn_p(1), btn_up => btn_p(2),
            btn_down => btn_p(3), btn_select => btn_p(4), btn_inject => btn_p(5),
            sw_filter => sw_lvl(0), sw_surprise => sw_lvl(1),
            screen_sel => screen_sel, highlight_sel => highlight_sel,
            filter_en => filter_i, noise_lvl => noise_lvl, source_sel => source_sel,
            threshold => threshold_i, surprise_en => surprise_en,
            inject_pulse => inject_pulse
        );

    u_peak : entity work.peak_detector_fsm
        generic map (COOLDOWN_SAMPLES => COOLDOWN_SAMPLES)
        port map (
            clk_25m => clk_25m, rst => rst, sample_tick => sample_tick,
            filter_en => filter_i, raw_sample => raw_sample,
            clean_sample => clean_sample, threshold => threshold_i,
            event_pulse => event_i, event_amp => event_amp, state_dbg => open
        );

    u_alert : entity work.alert_driver
        generic map (LED_TICKS => LED_TICKS, BEEP_TICKS => BEEP_TICKS, TONE_HALF => TONE_HALF)
        port map (clk_25m => clk_25m, rst => rst, event_pulse => event_i,
                  led_alert => led_alert, buzzer => buzzer);

    -- internal copies go out to the ports (an out port can't be read inside)
    filter_en   <= filter_i;
    threshold   <= threshold_i;
    event_pulse <= event_i;
end architecture Behavioral;
