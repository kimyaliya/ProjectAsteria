
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity signal_pipeline is
    port (
        clk          : in std_logic;
        rst          : in std_logic;
        sample_tick  : in std_logic;

        -- Settings from Person 3 / Person 4
        source_sel   : in std_logic;
        noise_lvl    : in unsigned(1 downto 0);
        inject_pulse : in std_logic;
        surprise_en  : in std_logic;

        -- Outputs to Person 1 and Person 3
        raw_sample   : out signed(11 downto 0);
        clean_sample : out signed(11 downto 0);
        sample_valid : out std_logic;

        -- Additional event information
        bump_active   : out std_logic;
        bump_injected : out std_logic
    );
end entity signal_pipeline;

architecture rtl of signal_pipeline is

    -- Outputs from individual modules
    signal rom_data   : signed(11 downto 0);
    signal noise_data : signed(11 downto 0);
    signal bump_data  : signed(11 downto 0);

    signal random_state :
        std_logic_vector(31 downto 0);

    -- Alignment registers
    signal rom_aligned   : signed(11 downto 0);
    signal noise_aligned : signed(11 downto 0);

    signal raw_comb : signed(11 downto 0);

    -- Bump player status
    signal active_internal   : std_logic;
    signal injected_internal : std_logic;

    signal surprise_latched : std_logic := '0';

    -- Pipeline timing
    signal tick_d1 : std_logic := '0';
    signal tick_d2 : std_logic := '0';

begin


    U_ROM : entity work.sky_rom
        port map (
            clk         => clk,
            rst         => rst,
            sample_tick => sample_tick,
            source_sel  => source_sel,
            rom_sample  => rom_data
        );


    U_NOISE : entity work.lfsr_noise
        port map (
            clk          => clk,
            rst          => rst,
            sample_tick  => sample_tick,
            noise_lvl    => noise_lvl,
            noise_sample => noise_data,
            lfsr_state   => random_state
        );

    U_BUMP : entity work.bump_player
        port map (
            clk           => clk,
            rst           => rst,
            sample_tick   => tick_d1,
            inject_pulse  => inject_pulse,
            surprise_en   => surprise_latched,
            lfsr_state    => random_state,
            bump_sample   => bump_data,
            bump_active   => active_internal,
            bump_injected => injected_internal
        );


    U_ADDER : entity work.saturating_adder
        port map (
            rom_sample   => rom_aligned,
            noise_sample => noise_aligned,
            bump_sample  => bump_data,
            raw_sample   => raw_comb
        );

    
    U_FIR : entity work.fir_filter
        port map (
            clk          => clk,
            rst          => rst,
            sample_tick  => tick_d2,
            raw_sample   => raw_comb,
            clean_sample => clean_sample
        );



    process(clk)
    begin

        if rising_edge(clk) then

            if rst = '1' then

                tick_d1 <= '0';
                tick_d2 <= '0';

                sample_valid <= '0';

                surprise_latched <= '0';

                rom_aligned <= (others => '0');
                noise_aligned <= (others => '0');

                raw_sample <= to_signed(110, 12);

                bump_active <= '0';
                bump_injected <= '0';

            else

                -- Delay sample enable signals
                tick_d1 <= sample_tick;
                tick_d2 <= tick_d1;

                -- Indicate that outputs are ready
                sample_valid <= tick_d2;

                -- Capture settings for the sample
                if sample_tick = '1' then

                    surprise_latched <= surprise_en;

                end if;

                -- Align ROM and noise with bump data
                if tick_d1 = '1' then

                    rom_aligned <= rom_data;
                    noise_aligned <= noise_data;

                end if;

                -- Register raw output alongside FIR output
                if tick_d2 = '1' then

                    raw_sample <= raw_comb;

                    bump_active <= active_internal;
                    bump_injected <= injected_internal;

                end if;

            end if;

        end if;

    end process;

end architecture rtl;
