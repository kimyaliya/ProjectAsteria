
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity bump_player is
    port (
        clk          : in  std_logic;
        rst          : in  std_logic;
        sample_tick  : in  std_logic;

        inject_pulse : in  std_logic;
        surprise_en  : in  std_logic;

        lfsr_state   : in  std_logic_vector(31 downto 0);

        bump_sample  : out signed(11 downto 0);
        bump_active  : out std_logic;
        bump_injected : out std_logic
    );
end entity bump_player;

architecture rtl of bump_player is

    -- 32-sample Gaussian bump ROM
    type bump_rom_t is array (0 to 31)
        of integer range 0 to 920;

    constant BUMP_ROM : bump_rom_t := (
         11,  19,  32,  51,
         80, 120, 173, 242,
        325, 421, 526, 633,
        734, 820, 883, 916,
        916, 883, 820, 734,
        633, 526, 421, 325,
        242, 173, 120,  80,
         51,  32,  19,  11
    );

    -- FSM states
    type state_t is (IDLE, PLAYING);

    signal state : state_t := IDLE;

    -- ROM address counter
    signal bump_index : integer range 0 to 31 := 0;

    -- Remember a manual button press
    signal pending_inject : std_logic := '0';

    -- Remember whether the bump was manually injected
    signal injected_flag : std_logic := '0';

begin

    process(clk)
    begin

        if rising_edge(clk) then

            if rst = '1' then

                state <= IDLE;
                bump_index <= 0;

                pending_inject <= '0';
                injected_flag <= '0';

                bump_sample <= (others => '0');
                bump_active <= '0';
                bump_injected <= '0';

            else

                -- Capture short manual injection pulses
                -- even between sample ticks
                if state = IDLE and
                   inject_pulse = '1' then

                    pending_inject <= '1';

                end if;

                -- Advance only when a sample is requested
                if sample_tick = '1' then

                    case state is

                        when IDLE =>

                            bump_sample <= (others => '0');
                            bump_active <= '0';
                            bump_injected <= '0';

                            -- Manual injection has priority
                            if pending_inject = '1' or
                               inject_pulse = '1' then

                                bump_sample <=
                                    to_signed(BUMP_ROM(0), 12);

                                bump_active <= '1';
                                bump_injected <= '1';

                                injected_flag <= '1';
                                pending_inject <= '0';

                                bump_index <= 1;
                                state <= PLAYING;

                            -- Automatic surprise bump
                            elsif surprise_en = '1' and
                                  lfsr_state(7 downto 0)
                                  = x"A5" then

                                bump_sample <=
                                    to_signed(BUMP_ROM(0), 12);

                                bump_active <= '1';
                                bump_injected <= '0';

                                injected_flag <= '0';

                                bump_index <= 1;
                                state <= PLAYING;

                            end if;

                        when PLAYING =>

                            -- Read the next ROM value
                            bump_sample <= to_signed(
                                BUMP_ROM(bump_index), 12
                            );

                            bump_active <= '1';
                            bump_injected <= injected_flag;

                            -- Return to IDLE after 32 samples
                            if bump_index = 31 then

                                bump_index <= 0;
                                state <= IDLE;

                            else

                                bump_index <= bump_index + 1;

                            end if;

                    end case;

                end if;

            end if;

        end if;

    end process;

end architecture rtl;
