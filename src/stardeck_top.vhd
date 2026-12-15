library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity stardeck_top is
    Port (
        sysclk        : in  STD_LOGIC;
        sw            : in  STD_LOGIC_VECTOR (3 downto 0);
        btn           : in  STD_LOGIC_VECTOR (3 downto 0);
        led           : out STD_LOGIC_VECTOR (3 downto 0);
        buzzer        : out STD_LOGIC;
        hdmi_tx_clk_p : out STD_LOGIC;
        hdmi_tx_clk_n : out STD_LOGIC;
        hdmi_tx_p     : out STD_LOGIC_VECTOR (2 downto 0);
        hdmi_tx_n     : out STD_LOGIC_VECTOR (2 downto 0)
    );
end stardeck_top;

architecture Behavioral of stardeck_top is

    -- Component Declarations
    component clk_wiz_0 is
        port (
            clk_in1  : in  std_logic;
            reset    : in  std_logic;
            clk_out1 : out std_logic;
            clk_out2 : out std_logic;
            locked   : out std_logic
        );
    end component;

    component rgb2dvi_0 is
        port (
            TMDS_Clk_p  : out std_logic;
            TMDS_Clk_n  : out std_logic;
            TMDS_Data_p : out std_logic_vector(2 downto 0);
            TMDS_Data_n : out std_logic_vector(2 downto 0);
            aRst        : in  std_logic;
            vid_pData   : in  std_logic_vector(23 downto 0);
            vid_pVDE    : in  std_logic;
            vid_pHSync  : in  std_logic;
            vid_pVSync  : in  std_logic;
            PixelClk    : in  std_logic;
            SerialClk   : in  std_logic
        );
    end component;

    component control_block is
        generic (
            DEBOUNCE_TICKS   : positive := 375_000;
            BTN_ACTIVE_LOW   : boolean  := true;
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
            btn_right     : in  std_logic;
            btn_up        : in  std_logic;
            btn_select    : in  std_logic;
            btn_inject    : in  std_logic;
            sw_filter     : in  std_logic;
            sw_surprise   : in  std_logic;
            screen_sel    : out std_logic_vector(1 downto 0);
            highlight_sel : out std_logic_vector(2 downto 0);
            filter_en     : out std_logic;
            noise_lvl     : out std_logic_vector(1 downto 0);
            source_sel    : out std_logic;
            threshold     : out std_logic_vector(11 downto 0);
            surprise_en   : out std_logic;
            inject_pulse  : out std_logic;
            event_pulse   : out std_logic;
            event_amp     : out std_logic_vector(11 downto 0);
            led_alert     : out std_logic;
            buzzer        : out std_logic
        );
    end component;

    component signal_pipeline is
        port (
            clk           : in  std_logic;
            rst           : in  std_logic;
            sample_tick   : in  std_logic;
            source_sel    : in  std_logic;
            noise_lvl     : in  unsigned(1 downto 0);
            inject_pulse  : in  std_logic;
            surprise_en   : in  std_logic;
            raw_sample    : out signed(11 downto 0);
            clean_sample  : out signed(11 downto 0);
            sample_valid  : out std_logic;
            bump_active   : out std_logic;
            bump_injected : out std_logic
        );
    end component;

    component video_timing_gen is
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
    end component;

    component scope_renderer is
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
    end component;

    component text_overlay is
        port (
            clk         : in  std_logic;
            rst         : in  std_logic;
            pixel_x     : in  std_logic_vector(9 downto 0);
            pixel_y     : in  std_logic_vector(9 downto 0);
            threshold   : in  std_logic_vector(11 downto 0);
            event_pulse : in  std_logic;
            view_mode   : in  std_logic;
            src_sel     : in  std_logic;
            noise_lvl   : in  std_logic_vector(1 downto 0);
            text_on     : out std_logic;
            text_r      : out std_logic_vector(7 downto 0);
            text_g      : out std_logic_vector(7 downto 0);
            text_b      : out std_logic_vector(7 downto 0)
        );
    end component;

    -- Internal Signals    
    -- Clocks & Reset
    signal clk_25       : std_logic;
    signal clk_125      : std_logic;
    signal pll_locked   : std_logic;
    signal sys_rst      : std_logic;
    signal reset_pipe : std_logic_vector(1 downto 0) := "11";
    attribute ASYNC_REG : string;
    attribute ASYNC_REG of reset_pipe : signal is "TRUE";

    -- Sample rate strobe
    constant SAMPLE_DIV : integer := 208_333;
    signal sample_cnt   : integer range 0 to SAMPLE_DIV - 1 := 0;
    signal sample_tick  : std_logic := '0';

    -- Control Block Signals
    signal screen_sel    : std_logic_vector(1 downto 0);
    signal highlight_sel : std_logic_vector(2 downto 0);
    signal filter_en     : std_logic;
    signal noise_lvl_slv : std_logic_vector(1 downto 0);
    signal noise_lvl_u2  : unsigned(1 downto 0);
    signal source_sel    : std_logic;
    signal threshold_s12 : std_logic_vector(11 downto 0);
    signal surprise_en   : std_logic;
    signal inject_pulse  : std_logic;
    signal event_pulse   : std_logic;
    signal event_amp_s12 : std_logic_vector(11 downto 0);
    signal led_alert_sig : std_logic;
    signal buzzer_sig    : std_logic;

    -- Signal Pipeline Outputs
    signal raw_s12       : signed(11 downto 0);
    signal clean_s12     : signed(11 downto 0);
    signal sample_valid  : std_logic;
    signal bump_active   : std_logic;
    signal bump_injected : std_logic;

    -- Converted 10-bit Unsigned Signals for Video Blocks
    signal raw_u10       : std_logic_vector(9 downto 0);
    signal clean_u10     : std_logic_vector(9 downto 0);
    signal thr_u10       : std_logic_vector(9 downto 0);
    signal view_mode_sig : std_logic;

    -- Video Timing Signals
    signal pixel_x      : std_logic_vector(9 downto 0);
    signal pixel_y      : std_logic_vector(9 downto 0);
    signal hsync        : std_logic;
    signal vsync        : std_logic;
    signal video_on     : std_logic;
    signal frame_tick   : std_logic;
    signal hsync_d, vsync_d, video_on_d : std_logic;

    -- Scope & Text RGB Signals
    signal scope_on     : std_logic;
    signal scope_r      : std_logic_vector(7 downto 0);
    signal scope_g      : std_logic_vector(7 downto 0);
    signal scope_b      : std_logic_vector(7 downto 0);

    signal text_on      : std_logic;
    signal text_r       : std_logic_vector(7 downto 0);
    signal text_g       : std_logic_vector(7 downto 0);
    signal text_b       : std_logic_vector(7 downto 0);

    signal vid_r        : std_logic_vector(7 downto 0);
    signal vid_g        : std_logic_vector(7 downto 0);
    signal vid_b        : std_logic_vector(7 downto 0);
    signal vid_pdata    : std_logic_vector(23 downto 0);

    -- Helper function: map 12-bit signed (-2048..+2047) to 10-bit unsigned (0..1023)
    function s12_to_u10(s : signed(11 downto 0)) return std_logic_vector is
        variable biased : integer range 0 to 4095;
    begin
        biased := to_integer(s) + 2048;
        return std_logic_vector(to_unsigned(biased / 4, 10));
    end function;

begin

    -- Reset when PLL is not locked or sw(3) is flipped up
    process(clk_25, pll_locked, sw)
    begin
        if pll_locked = '0' or sw(3) = '1' then
            reset_pipe <= "11";
        elsif rising_edge(clk_25) then
            reset_pipe <= reset_pipe(0) & '0';
        end if;
    end process;
    sys_rst <= reset_pipe(1);

    -- Clock Generation (clk_wiz_0) & Sample Tick Generator
    u_clk_wiz : clk_wiz_0
        port map (
            clk_in1  => sysclk,
            reset    => '0',
            clk_out1 => clk_25,
            clk_out2 => clk_125,
            locked   => pll_locked
        );

    process(clk_25)
    begin
        if rising_edge(clk_25) then
            if sys_rst = '1' then
                sample_cnt  <= 0;
                sample_tick <= '0';
            else
                if sample_cnt = SAMPLE_DIV - 1 then
                    sample_cnt  <= 0;
                    sample_tick <= '1';
                else
                    sample_cnt  <= sample_cnt + 1;
                    sample_tick <= '0';
                end if;
            end if;
        end if;
    end process;

    -- Control & Peak Detection Wrapper (4 Buttons)
    u_control : control_block
        generic map (
            DEBOUNCE_TICKS => 375_000,
            BTN_ACTIVE_LOW => false,
            SW_ACTIVE_LOW => false
        )
        port map (
            clk_25m       => clk_25,
            rst           => sys_rst,
            frame_tick    => frame_tick,
            sample_tick   => sample_valid,
            raw_sample    => std_logic_vector(raw_s12),
            clean_sample  => std_logic_vector(clean_s12),
            btn_right     => btn(0),
            btn_up        => btn(1),
            btn_select    => btn(2),
            btn_inject    => btn(3),
            sw_filter     => sw(0),
            sw_surprise   => sw(1),
            screen_sel    => screen_sel,
            highlight_sel => highlight_sel,
            filter_en     => filter_en,
            noise_lvl     => noise_lvl_slv,
            source_sel    => source_sel,
            threshold     => threshold_s12,
            surprise_en   => surprise_en,
            inject_pulse  => inject_pulse,
            event_pulse   => event_pulse,
            event_amp     => event_amp_s12,
            led_alert     => led_alert_sig,
            buzzer        => buzzer_sig
        );

    noise_lvl_u2  <= unsigned(noise_lvl_slv);
    view_mode_sig <= filter_en;

    -- Signal Pipeline Wrapper
    u_signal_pipe : signal_pipeline
        port map (
            clk           => clk_25,
            rst           => sys_rst,
            sample_tick   => sample_tick,
            source_sel    => source_sel,
            noise_lvl     => noise_lvl_u2,
            inject_pulse  => inject_pulse,
            surprise_en   => surprise_en,
            raw_sample    => raw_s12,
            clean_sample  => clean_s12,
            sample_valid  => sample_valid,
            bump_active   => bump_active,
            bump_injected => bump_injected
        );

    raw_u10   <= s12_to_u10(raw_s12);
    clean_u10 <= s12_to_u10(clean_s12);
    thr_u10   <= s12_to_u10(signed(threshold_s12));

    -- Board LEDs & Buzzer
    led(0) <= led_alert_sig;
    led(1) <= bump_active;
    led(2) <= source_sel;
    led(3) <= filter_en;
    buzzer <= buzzer_sig;

    -- Video Pipeline + HDMI TX Encoder
    u_video_timing : video_timing_gen
        port map (
            clk        => clk_25,
            rst        => sys_rst,
            pixel_x    => pixel_x,
            pixel_y    => pixel_y,
            hsync      => hsync,
            vsync      => vsync,
            video_on   => video_on,
            frame_tick => frame_tick
        );

    u_scope_renderer : scope_renderer
        port map (
            clk          => clk_25,
            rst          => sys_rst,
            pixel_x      => pixel_x,
            pixel_y      => pixel_y,
            raw_sample   => raw_u10,
            clean_sample => clean_u10,
            sample_valid => sample_valid,
            threshold    => thr_u10,
            view_mode    => view_mode_sig,
            scope_on     => scope_on,
            scope_r      => scope_r,
            scope_g      => scope_g,
            scope_b      => scope_b
        );

    u_text_overlay : text_overlay
        port map (
            clk         => clk_25,
            rst         => sys_rst,
            pixel_x     => pixel_x,
            pixel_y     => pixel_y,
            threshold   => threshold_s12,
            event_pulse => event_pulse,
            view_mode   => view_mode_sig,
            src_sel     => source_sel,
            noise_lvl   => noise_lvl_slv,
            text_on     => text_on,
            text_r      => text_r,
            text_g      => text_g,
            text_b      => text_b
        );

    process(text_on, text_r, text_g, text_b, scope_on, scope_r, scope_g, scope_b)
    begin
        if text_on = '1' then
            vid_r <= text_r;
            vid_g <= text_g;
            vid_b <= text_b;
        elsif scope_on = '1' then
            vid_r <= scope_r;
            vid_g <= scope_g;
            vid_b <= scope_b;
        else
            vid_r <= x"05";
            vid_g <= x"08";
            vid_b <= x"0F";
        end if;
    end process;

    vid_pdata <= vid_r & vid_b & vid_g;

    process(clk_25)
    begin
        if rising_edge(clk_25) then
            if sys_rst = '1' then
                hsync_d <= '1';
                vsync_d <= '1';
                video_on_d <= '0';
            else
                hsync_d <= hsync;
                vsync_d <= vsync;
                video_on_d <= video_on;
            end if;
        end if;
    end process;

    u_rgb2dvi : rgb2dvi_0
        port map (
            TMDS_Clk_p  => hdmi_tx_clk_p,
            TMDS_Clk_n  => hdmi_tx_clk_n,
            TMDS_Data_p => hdmi_tx_p,
            TMDS_Data_n => hdmi_tx_n,
            aRst        => sys_rst,
            vid_pData   => vid_pdata,
            vid_pVDE    => video_on_d,
            vid_pHSync  => hsync_d,
            vid_pVSync  => vsync_d,
            PixelClk    => clk_25,
            SerialClk   => clk_125
        );

end Behavioral;