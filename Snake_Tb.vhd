library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- Klawisze podawane wprost (jak z PS2_Kbd), krok weza co 20 taktow.  Tcl: restart, run 150 us
entity Snake_Tb is
end Snake_Tb;

architecture Sim of Snake_Tb is
  signal clk      : std_logic := '0';
  signal key_rdy  : std_logic := '0';
  signal key_code : std_logic_vector(7 downto 0) := x"00";
  signal key_e0   : std_logic := '0';
  signal key_f0   : std_logic := '0';
  signal score_o  : std_logic_vector(7 downto 0);
  signal state_o  : std_logic_vector(1 downto 0);
  signal head_r, apple_r : integer range 0 to 5;
  signal head_c, apple_c : integer range 0 to 20;
begin
  clk <= not clk after 5 ns;

  UUT : entity work.Snake_Game
    generic map (PERIOD_START => 20, PERIOD_MIN => 10, PERIOD_STEP => 2, OVER_WAIT => 2)
    port map (clk => clk, key_rdy => key_rdy, key_code => key_code, key_e0 => key_e0, key_f0 => key_f0,
              Goto00 => open, ASCII_WE => open, ASCII => open,
              score_o => score_o, state_o => state_o,
              head_r_o => head_r, head_c_o => head_c, apple_r_o => apple_r, apple_c_o => apple_c);

  process
    procedure tap (code : in std_logic_vector(7 downto 0); ext : in std_logic := '0') is
    begin
      wait until falling_edge(clk);
      key_code <= code;  key_e0 <= ext;  key_f0 <= '0';  key_rdy <= '1';
      wait until falling_edge(clk);
      key_rdy <= '0';
      wait for 30 ns;
      key_f0 <= '1';  key_rdy <= '1';
      wait until falling_edge(clk);
      key_rdy <= '0';  key_f0 <= '0';
    end procedure;

    variable n : integer := 0;
  begin
    wait for 100 ns;
    tap(x"29");                              -- start
    wait for 100 ns;
    tap(x"1C");                              -- A przy ruchu w prawo: ma byc zignorowane
    wait for 300 ns;
    assert state_o = "01" report "BLAD: zawrocenie przerwalo gre" severity error;

    while state_o = "01" and n < 400 loop    -- autopilot: do jablka, najpierw pionowo
      wait for 200 ns;
      n := n + 1;
      if    head_r < apple_r then tap(x"1B");
      elsif head_r > apple_r then tap(x"1D");
      elsif head_c < apple_c then tap(x"23");
      elsif head_c > apple_c then tap(x"1C");
      end if;
    end loop;

    if state_o = "01" then                   -- jesli zyje, rozbij o sciane (strzalki)
      tap(x"75", '1');  wait for 2 us;
      tap(x"6B", '1');  wait for 5 us;
    end if;

    wait until state_o = "10" for 8 us;
    assert state_o = "10" report "BLAD: nie doszlo do konca gry" severity error;
    report "wynik po grze 1: " & integer'image(to_integer(unsigned(score_o)));

    wait for 1 us;
    tap(x"29");                              -- nowa gra
    wait for 200 ns;
    assert state_o = "01" report "BLAD: nowa gra sie nie zaczela" severity error;
    assert score_o = x"00" report "BLAD: wynik sie nie wyzerowal" severity error;
    wait for 1 us;
    report "=== KONIEC SYMULACJI ===";
    wait;
  end process;
end Sim;
