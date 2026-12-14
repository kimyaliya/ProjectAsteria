library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.stardeck_pkg.all;

-- Control FSM + settings registers (Person 3).
-- Screens: BOOT -> SCOPE <-> SETTINGS <-> LOG   (left/right cycle the last three)
--   BOOT     : waits BOOT_FRAMES frame_ticks, or select skips it
--   SCOPE    : up/down move the threshold
--   SETTINGS : up/down move the highlighted row, select changes that row
--   LOG      : nothing to change yet (event log is an extra)
-- Inject works on every screen except BOOT.
-- The flip switches write filter_en / surprise_en whenever they change;
-- select on the settings screen toggles the same registers (last action wins).
entity control_fsm is
    generic (
        BOOT_FRAMES    : positive := 120;   -- about 2 s at 60 fps
        THRESH_DEFAULT : natural  := 384;
        THRESH_MIN     : natural  := 0;
        THRESH_MAX     : natural  := 1600;  -- must be <= 2047
        THRESH_STEP    : positive := 32
    );
    port (
        clk_25m       : in  std_logic;
        rst           : in  std_logic;  -- active-high sync reset
        frame_tick    : in  std_logic;
        -- conditioned inputs (1-clock pulses, switches are levels)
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
        inject_pulse  : out std_logic
    );
end entity control_fsm;

architecture Behavioral of control_fsm is
    type screen_type is (S_BOOT, S_SCOPE, S_SETTINGS, S_LOG);
    signal state : screen_type := S_BOOT;

    signal boot_cnt : integer range 0 to BOOT_FRAMES := 0;
    signal row      : integer range 0 to NUM_ROWS - 1 := 0;

    signal filter_r   : std_logic := '0';
    signal source_r   : std_logic := '0';
    signal surprise_r : std_logic := '0';
    signal noise_r    : unsigned(1 downto 0) := (others => '0');
    signal thr_r      : integer range 0 to 2047 := THRESH_DEFAULT;

    signal sw_filter_prev, sw_surprise_prev : std_logic := '0';
begin

    screen_sel <= SCREEN_BOOT     when state = S_BOOT     else
                  SCREEN_SCOPE    when state = S_SCOPE    else
                  SCREEN_SETTINGS when state = S_SETTINGS else
                  SCREEN_LOG;

    highlight_sel <= std_logic_vector(to_unsigned(row, 3));
    filter_en     <= filter_r;
    noise_lvl     <= std_logic_vector(noise_r);
    source_sel    <= source_r;
    threshold     <= std_logic_vector(to_unsigned(thr_r, 12));
    surprise_en   <= surprise_r;
    
        process(clk_25m)
    begin
        if rising_edge(clk_25m) then
            if rst = '1' then
                state            <= S_BOOT;
                boot_cnt         <= 0;
                row              <= 0;
                filter_r         <= '0';
                source_r         <= '0';
                surprise_r       <= '0';
                noise_r          <= (others => '0');
                thr_r            <= THRESH_DEFAULT;
                sw_filter_prev   <= '0';
                sw_surprise_prev <= '0';
                inject_pulse     <= '0';
            else
                -- defaults every clock: the pulse is only high when we set it below
                inject_pulse     <= '0';
                sw_filter_prev   <= sw_filter;
                sw_surprise_prev <= sw_surprise;

                -- flip switches: any change writes the setting
                if sw_filter /= sw_filter_prev then
                    filter_r <= sw_filter;
                end if;
                if sw_surprise /= sw_surprise_prev then
                    surprise_r <= sw_surprise;
                end if;

                case state is
                    when S_BOOT =>
                        if btn_select = '1' then
                            state <= S_SCOPE;              -- skip the boot screen
                        elsif frame_tick = '1' then
                            if boot_cnt >= BOOT_FRAMES - 1 then
                                state <= S_SCOPE;
                            else
                                boot_cnt <= boot_cnt + 1;
                            end if;
                        end if;

                    when others =>
                        if btn_inject = '1' then
                            inject_pulse <= '1';
                        end if;

                        if btn_right = '1' then
                            case state is
                                when S_SCOPE    => state <= S_SETTINGS;
                                when S_SETTINGS => state <= S_LOG;
                                when others     => state <= S_SCOPE;
                            end case;
                        elsif btn_left = '1' then
                            case state is
                                when S_SCOPE    => state <= S_LOG;
                                when S_SETTINGS => state <= S_SCOPE;
                                when others     => state <= S_SETTINGS;
                            end case;
                        else
                            case state is
                                when S_SCOPE =>
                                    if btn_up = '1' then
                                        if thr_r + THRESH_STEP > THRESH_MAX then
                                            thr_r <= THRESH_MAX;
                                        else
                                            thr_r <= thr_r + THRESH_STEP;
                                        end if;
                                    elsif btn_down = '1' then
                                        if thr_r < THRESH_MIN + THRESH_STEP then
                                            thr_r <= THRESH_MIN;
                                        else
                                            thr_r <= thr_r - THRESH_STEP;
                                        end if;
                                    end if;

                                when S_SETTINGS =>
                                    if btn_up = '1' then
                                        if row = 0 then
                                            row <= NUM_ROWS - 1;
                                        else
                                            row <= row - 1;
                                        end if;
                                    elsif btn_down = '1' then
                                        if row = NUM_ROWS - 1 then
                                            row <= 0;
                                        else
                                            row <= row + 1;
                                        end if;
                                    elsif btn_select = '1' then
                                        case row is
                                            when ROW_FILTER   => filter_r   <= not filter_r;
                                            when ROW_NOISE    => noise_r    <= noise_r + 1;  -- 3 wraps to 0
                                            when ROW_SOURCE   => source_r   <= not source_r;
                                            when ROW_SURPRISE => surprise_r <= not surprise_r;
                                            when others =>   -- ROW_THRESH: step up, wrap to minimum
                                                if thr_r + THRESH_STEP > THRESH_MAX then
                                                    thr_r <= THRESH_MIN;
                                                else
                                                    thr_r <= thr_r + THRESH_STEP;
                                                end if;
                                        end case;
                                    end if;

                                when others => null;   -- LOG: nothing yet
                            end case;
                        end if;
                end case;
            end if;
        end if;
    end process;

end architecture Behavioral;
