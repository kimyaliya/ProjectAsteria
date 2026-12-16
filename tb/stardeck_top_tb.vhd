library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use STD.ENV.ALL;

entity stardeck_top_tb is
end stardeck_top_tb;

architecture Behavioral of stardeck_top_tb is

    signal sysclk : std_logic := '0';
    signal sw     : std_logic_vector(3 downto 0) := "1000";
    signal btn    : std_logic_vector(3 downto 0) := "0000";

    signal led           : std_logic_vector(3 downto 0);
    signal buzzer        : std_logic;
    signal hdmi_tx_clk_p : std_logic;
    signal hdmi_tx_clk_n : std_logic;
    signal hdmi_tx_p     : std_logic_vector(2 downto 0);
    signal hdmi_tx_n     : std_logic_vector(2 downto 0);

begin

    sysclk <= not sysclk after 4 ns;

    DUT : entity work.stardeck_top
        port map (
            sysclk        => sysclk,
            sw            => sw,
            btn           => btn,
            led           => led,
            buzzer        => buzzer,
            hdmi_tx_clk_p => hdmi_tx_clk_p,
            hdmi_tx_clk_n => hdmi_tx_clk_n,
            hdmi_tx_p     => hdmi_tx_p,
            hdmi_tx_n     => hdmi_tx_n
        );

    stimulus : process
    begin

        report "TEST 1: System startup";

        sw(3) <= '1';
        wait for 1 us;

        sw(3) <= '0';
        wait for 1 ms;

        assert led(1) = '0'
            report "FAIL: Bump active during startup"
            severity failure;

        assert led(2) = '0'
            report "FAIL: Incorrect default source"
            severity failure;

        assert led(3) = '0'
            report "FAIL: Incorrect default filter state"
            severity failure;

        report "PASS: System startup";

        report "TEST 2: HDMI clock";

        wait until rising_edge(hdmi_tx_clk_p) for 10 us;

        assert hdmi_tx_clk_p = '1'
            report "FAIL: HDMI clock not detected"
            severity failure;

        wait for 1 ns;

        assert hdmi_tx_clk_n = '0'
            report "FAIL: HDMI differential clock"
            severity failure;

        wait until falling_edge(hdmi_tx_clk_p) for 10 us;

        assert hdmi_tx_clk_p = '0'
            report "FAIL: HDMI clock not toggling"
            severity failure;

        report "PASS: HDMI clock detected";

        report "TEST 3: Skip boot and enable filter";

        btn(2) <= '1';
        sw(0) <= '1';

        wait for 20 ms;

        btn(2) <= '0';

        assert led(3) = '1'
            report "FAIL: Filter not enabled"
            severity failure;

        report "PASS: Filter enabled";

        report "TEST 4: Manual flare injection";

        btn(3) <= '1';

        wait for 20 ms;

        btn(3) <= '0';

        if led(1) /= '1' then
            wait until led(1) = '1' for 30 ms;
        end if;

        assert led(1) = '1'
            report "FAIL: Manual flare not detected"
            severity failure;

        report "PASS: Manual flare activated";

        report "TEST 5: System reset";

        sw(3) <= '1';
        sw(0) <= '0';

        wait for 1 us;

        assert led(1) = '0'
            report "FAIL: Bump not cleared by reset"
            severity failure;

        assert led(3) = '0'
            report "FAIL: Filter not cleared by reset"
            severity failure;

        report "PASS: System reset";

        sw(3) <= '0';

        report "ALL INTEGRATED SMOKE TESTS PASSED";

        stop;
        wait;

    end process;

end Behavioral;
